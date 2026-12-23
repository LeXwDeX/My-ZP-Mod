import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Consumer;
import se.krka.kahlua.luaj.compiler.LuaCompiler;
import zombie.Lua.LuaManager;
import zombie.characterTextures.BloodBodyPartType;
import zombie.characters.animals.AnimalAllele;
import zombie.characters.animals.AnimalGene;
import zombie.inventory.InventoryItem;
import zombie.inventory.InventoryItemFactory;
import zombie.inventory.types.Clothing;
import zombie.inventory.types.Food;
import zombie.inventory.types.InventoryContainer;
import zombie.inventory.types.Literature;
import zombie.inventory.types.Moveable;
import zombie.inventory.types.Radio;
import zombie.scripting.ScriptManager;
import zombie.scripting.objects.Item;
import zombie.scripting.logic.ItemCodeOnCreate;

/**
 * MZTCartLoadGuard.lua against the real game: real Kahlua, real scripts, real items, no server.
 * tests/cart_load_guard.lua uses stubs, so it cannot notice that a Java method is hidden from Lua (@HiddenFromLua) or
 * rejects the way it is called; that is how the guard shipped with item:getByteData() and never worked.
 *
 * 1. every item method the guard reads is readable from Lua on every vanilla item type (nothing logged as unreadable);
 * 2. the estimate is never below what InventoryItem.save really writes, for new items and for changed ones;
 *    (clothing with a visual, animals and real corpses need a running server and are not covered here);
 * 3. a cart above the budget is refused and a normal one is not.
 *
 * Run by tools/verify.sh through tests/cartguard/run.sh (working directory = game directory).
 * Arguments: path of MZTCartLoadGuard.lua, writable cache directory.
 */
public final class CartGuardApiTest {
    private static int failures;

    private static Object lua(String code) throws Exception {
        return LuaManager.thread.call(LuaCompiler.loadstring(code, "cartguard", LuaManager.env), new Object[0]);
    }

    private static void check(boolean ok, String what) {
        if (!ok) {
            failures++;
            if (failures <= 30) {
                System.out.println("CARTGUARD FAIL " + what);
            }
        }
    }

    // what CompressIdenticalItems writes for a single item: the id count, then the item with its size
    private static int written(InventoryItem item) throws Exception {
        ByteBuffer buffer = ByteBuffer.allocate(16 << 20);
        item.saveWithSize(buffer, false);
        return buffer.position() + 4;
    }

    private static double estimate(InventoryItem item) throws Exception {
        LuaManager.env.rawset("cartItem", item);
        return ((Number) lua("local bytes = MZTCartLoadGuard.itemBytes(cartItem)\n"
            + "if instanceof(cartItem, 'InventoryContainer') then\n"
            + "  bytes = bytes + MZTCartLoadGuard.CONTAINER + MZTCartLoadGuard.estimateBytes(cartItem)\nend\nreturn bytes")).doubleValue();
    }

    private static void covers(InventoryItem item, String what) throws Exception {
        int real = written(item);
        double bytes;
        try {
            bytes = estimate(item);
        } catch (RuntimeException error) {
            check(false, what + ": the estimate failed: " + error);
            return;
        }
        check(bytes >= real, what + ": estimated " + bytes + ", the engine writes " + real);
    }

    private static InventoryItem create(String type) {
        InventoryItem item = InventoryItemFactory.CreateItem(type);
        if (item == null) {
            throw new IllegalStateException("no such item: " + type);
        }
        return item;
    }

    // a hen's fertilized egg: the engine writes every gene of the chick with it
    private static Food egg(int id) {
        Food egg = (Food) create("Base.Egg");
        egg.id = id;
        egg.motherId = id;
        egg.setFertilized(true);
        egg.setTimeToHatch(504);
        egg.setAnimalHatch("chick");
        egg.setAnimalHatchBreed("rhodeisland");
        egg.eggGenome = new HashMap<>();
        for (String name : ("maxSize meatRatio maxWeight lifeExpectancy resistance strength hungerResistance thirstResistance "
            + "aggressiveness ageToGrow fertility eggSize").split(" ")) {
            AnimalGene gene = new AnimalGene();
            gene.name = name;
            gene.allele1 = new AnimalAllele();
            gene.allele1.name = name;
            gene.allele2 = new AnimalAllele();
            gene.allele2.name = name;
            egg.eggGenome.put(name, gene);
        }
        return egg;
    }

    private static InventoryContainer cart(int count, String type, boolean named) throws Exception {
        InventoryContainer cart = (InventoryContainer) create("Base.Bag_DuffelBag");
        for (int i = 0; i < count; i++) {
            InventoryItem item = create(type);
            item.id = 1000 + i;
            if (named) {
                item.getModData().rawset("customName", "Scrap Metal");
            }
            cart.getInventory().getItems().add(item);
        }
        return cart;
    }

    private static void verdict(InventoryContainer cart, boolean refused, String what) throws Exception {
        LuaManager.env.rawset("cartItem", cart);
        long start = System.nanoTime();
        String answer = (String) lua("local r = MZTCartLoadGuard.assess(cartItem)\n"
            + "return tostring(r.over) .. ' ' .. tostring(r.reason) .. ' ' .. tostring(r.count) .. ' pieces, bytes ' .. tostring(r.bytes)");
        long ms = (System.nanoTime() - start) / 1000000L;
        System.out.println("CARTGUARD " + what + ": over=" + answer + ", engine writes " + written(cart) + ", " + ms + " ms");
        check(answer.startsWith(String.valueOf(refused)), what + ": refused should be " + refused);
        check(answer.startsWith("true items ") || !answer.endsWith("bytes nil"), what + ": no estimate");
    }

    public static void main(String[] args) throws Exception {
        zombie.network.GameServer.server = true;
        zombie.ZomboidFileSystem.instance.setCacheDir(args[1]);
        zombie.ZomboidFileSystem.instance.init();
        zombie.core.Languages.instance.init();
        zombie.core.Translator.loadFiles();
        LuaManager.init();
        ScriptManager.instance.Load();
        LuaManager.thread.call(LuaCompiler.loadstring(Files.readString(Path.of(args[0])), "MZTCartLoadGuard", LuaManager.env), new Object[0]);

        int types = 0;
        for (Item script : ScriptManager.instance.getAllItems()) {
            // an animal item without its animal cannot be saved by the engine either
            if (script.getFullName().equals("Base.Animal")) {
                continue;
            }
            InventoryItem item = InventoryItemFactory.CreateItem(script.getFullName());
            if (item != null) {
                types++;
                covers(item, script.getFullName());
                item.setWorldZRotation(33);
                item.setFavorite(true);
                covers(item, script.getFullName() + " that lay on the floor");
            }
        }
        check(types > 4000, "only " + types + " item types could be created");

        InventoryItem renamed = create("Base.Nails");
        renamed.setName("Nails of a rather long name \u94c1\u9489");
        covers(renamed, "written name");
        renamed.setCustomName(true);
        covers(renamed, "custom name");
        InventoryItem data = create("Base.Nails");
        for (int i = 0; i < 40; i++) {
            data.getModData().rawset("key" + i, i % 2 == 0 ? (Object) Double.valueOf(i) : "value " + i);
        }
        covers(data, "mod data");
        Literature notebook = (Literature) create("Base.Notebook");
        for (int i = 1; i <= 5; i++) {
            notebook.addPage(i, "some text ".repeat(60));
        }
        covers(notebook, "written notebook");
        // the engine gives them random recipes when they appear in the world; CreateItem alone does not do it here
        Map<String, Consumer<Literature>> schematics = Map.of(
            "Base.ExplosiveSchematic", ItemCodeOnCreate::onCreateExplosivesSchematic,
            "Base.MeleeWeaponSchematic", ItemCodeOnCreate::onCreateMeleeWeaponSchematic,
            "Base.ArmorSchematic", ItemCodeOnCreate::onCreateArmorSchematic,
            "Base.BSToolsSchematic", ItemCodeOnCreate::onCreateBlacksmithToolsSchematic,
            "Base.SurvivalSchematic", ItemCodeOnCreate::onCreateSurvivalSchematic,
            "Base.CookwareSchematic", ItemCodeOnCreate::onCreateCookwareSchematic);
        for (var schematic : schematics.entrySet()) {
            int recipes = 0;
            for (int i = 0; i < 300; i++) {
                Literature item = (Literature) create(schematic.getKey());
                schematic.getValue().accept(item);
                recipes += item.getLearnedRecipes() == null ? 0 : item.getLearnedRecipes().size();
                covers(item, schematic.getKey());
            }
            check(recipes >= 300, schematic.getKey() + ": made without recipes, nothing was tested");
        }
        Moveable lamp = (Moveable) create("Base.Moveable");
        lamp.setWorldSprite("lighting_indoor_01_with_a_long_sprite_name_57");
        lamp.setLight(true);
        lamp.setLightUseBattery(true);
        lamp.setLightHasBattery(true);
        lamp.setLightBulbItem("Base.LightBulbMagenta");
        lamp.setWorldZRotation(33);
        lamp.setFavorite(true);
        covers(lamp, "lamp");
        InventoryItem corpse = create("Base.CorpseMale");
        corpse.byteData = ByteBuffer.allocate(8000);
        covers(corpse, "corpse");
        covers(cart(50, "Base.Nails", true), "nested bag");
        covers(egg(1), "fertilized egg");
        Food stew = (Food) create("Base.PotOfStew");
        stew.setName("Beef, Carrot and Potato Stew");
        stew.setCustomName(true);
        stew.setChef("Some Player Name");
        stew.setSpices(new ArrayList<>(List.of("Base.Salt", "Base.Pepper", "Base.Seasoning_Basil", "Base.Seasoning_Oregano")));
        stew.setCooked(true);
        stew.setAge(2);
        stew.setHeat(1.8f);
        stew.setCookingTime(40);
        stew.setCalories(800);
        stew.setWorldZRotation(20);
        stew.setCustomWeight(true);
        covers(stew, "cooked stew");
        Clothing jacket = (Clothing) create("Base.Jacket_ArmyCamoGreen");
        for (int i = 0; i < BloodBodyPartType.MAX.index(); i++) {
            jacket.addPatchForSync(i, 5, 3, true);
        }
        jacket.setWetness(5);
        jacket.setDirtiness(4);
        jacket.setBloodLevel(5);
        covers(jacket, "patched jacket");
        InventoryItem thread = create("Base.Thread");
        thread.setCurrentUses(3);
        thread.setWorldZRotation(33);
        thread.setFavorite(true);
        covers(thread, "part-used thread");
        for (String type : List.of("Base.HamRadio1", "Base.WalkieTalkie5", "Base.TvWideScreen")) {
            Radio radio = (Radio) create(type);
            radio.getDeviceData().getDevicePresets().clearPresets();
            for (int i = 0; i < 10; i++) {
                radio.getDeviceData().getDevicePresets().addPreset("Channel name " + i, 88000 + i * 200);
            }
            covers(radio, type + " with 10 presets");
        }
        check(estimate(create("Base.Animal")) >= 4096, "an animal is not recognised");
        Moveable mannequin = (Moveable) create("Base.Moveable");
        mannequin.setWorldSprite("location_shop_mall_01_65");
        LuaManager.env.rawset("cartItem", mannequin);
        check(Boolean.TRUE.equals(lua("return IsoMannequin.isMannequinSprite(getSprite(cartItem:getWorldSprite())) ~= nil")),
            "the mannequin check cannot be called");

        verdict(cart(0, "Base.Nails", false), false, "empty cart");
        verdict(cart(500, "Base.Nails", false), false, "normal cart");
        verdict(cart(12000, "Base.Nails", false), false, "12000 nails");
        verdict(cart(9000, "Base.ScrapMetal", true), true, "9000 named scrap");
        InventoryContainer eggs = cart(0, "Base.Nails", false);
        for (int i = 0; i < 1500; i++) {
            eggs.getInventory().getItems().add(egg(1000 + i));
        }
        verdict(eggs, true, "1500 fertilized eggs");
        verdict(cart(12001, "Base.Nails", false), true, "12001 nails");

        List<String> warned = new ArrayList<>();
        var it = ((se.krka.kahlua.vm.KahluaTable) lua("return MZTCartLoadGuard.warned")).iterator();
        while (it.advance()) {
            warned.add(String.valueOf(it.getKey()));
        }
        check(warned.isEmpty(), "the guard logged: " + warned);
        System.out.println(failures == 0 ? "CARTGUARD OK " + types + " item types" : "CARTGUARD FAILED " + failures);
        System.out.flush();
        Runtime.getRuntime().halt(failures == 0 ? 0 : 1);
    }
}