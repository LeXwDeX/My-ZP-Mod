import java.lang.reflect.Field;
import java.util.ArrayList;
import sun.misc.Unsafe;
import zombie.characters.BodyDamage.BodyDamage;
import zombie.characters.IsoPlayer;
import zombie.inventory.InventoryItem;
import zombie.inventory.ItemContainer;
import zombie.inventory.types.InventoryContainer;
import zombie.iso.IsoGridSquare;
import zombie.iso.objects.IsoWorldInventoryObject;
import zombie.network.GameClient;
import zombie.network.fields.ContainerID;

public final class TestMyZombieTweaksAgent {
    private static Unsafe unsafe;

    private static Unsafe getUnsafe() throws Exception {
        if (unsafe == null) {
            Field f = Unsafe.class.getDeclaredField("theUnsafe");
            f.setAccessible(true);
            unsafe = (Unsafe) f.get(null);
        }
        return unsafe;
    }

    private static void assertEq(String name, float expected, float actual) {
        if (Math.abs(expected - actual) > 0.01f) {
            throw new AssertionError(name + ": expected " + expected + ", got " + actual);
        }
    }

    private static void assertTrue(String name, boolean cond) {
        if (!cond) {
            throw new AssertionError(name + ": assertion failed");
        }
    }

    private static void setField(Class<?> cls, Object obj, String name, Object val) throws Exception {
        Field f = cls.getDeclaredField(name);
        f.setAccessible(true);
        f.set(obj, val);
    }

    private static void setIntField(Class<?> cls, Object obj, String name, int val) throws Exception {
        Field f = cls.getDeclaredField(name);
        f.setAccessible(true);
        f.setInt(obj, val);
    }

    private static void setFloatField(Class<?> cls, Object obj, String name, float val) throws Exception {
        Field f = cls.getDeclaredField(name);
        f.setAccessible(true);
        f.setFloat(obj, val);
    }

    private static void setBoolField(Class<?> cls, Object obj, String name, boolean val) throws Exception {
        Field f = cls.getDeclaredField(name);
        f.setAccessible(true);
        f.setBoolean(obj, val);
    }

    private static InventoryItem makeItem(float weight) throws Exception {
        InventoryItem item = (InventoryItem) getUnsafe().allocateInstance(InventoryItem.class);
        setField(InventoryItem.class, item, "name", "TestItem");
        setFloatField(InventoryItem.class, item, "actualWeight", weight);
        setFloatField(InventoryItem.class, item, "weight", weight);
        setBoolField(InventoryItem.class, item, "customWeight", true);
        return item;
    }

    private static InventoryContainer makeBag(float ownWeight) throws Exception {
        InventoryContainer bag = (InventoryContainer) getUnsafe().allocateInstance(InventoryContainer.class);
        setField(InventoryItem.class, bag, "name", "TestBag");
        setFloatField(InventoryItem.class, bag, "actualWeight", ownWeight);
        setFloatField(InventoryItem.class, bag, "weight", ownWeight);
        setBoolField(InventoryItem.class, bag, "customWeight", true);
        ItemContainer c = new ItemContainer();
        c.containingItem = bag;
        setField(InventoryContainer.class, bag, "container", c);
        return bag;
    }

    private static IsoPlayer makePlayer(ItemContainer inv, IsoGridSquare sq) throws Exception {
        IsoPlayer p = (IsoPlayer) getUnsafe().allocateInstance(IsoPlayer.class);
        setField(zombie.characters.IsoGameCharacter.class, p, "inventory", inv);
        setField(zombie.iso.IsoMovingObject.class, p, "current", sq);
        return p;
    }

    private static void testCanSeeGuard() throws Exception {
        long before = MyZombieTweaksRuntime.getCanSeeSuppressed();
        IsoPlayer viewer = (IsoPlayer) getUnsafe().allocateInstance(IsoPlayer.class);
        IsoPlayer target = (IsoPlayer) getUnsafe().allocateInstance(IsoPlayer.class);

        // The vanilla body throws NullPointerException on any null it meets (a null sprite on a
        // square between the players is the real-world trigger); the guard must turn it into "visible".
        assertTrue("null target treated as visible", viewer.checkCanSeeClient((IsoPlayer) null));
        assertTrue("bare players treated as visible", viewer.checkCanSeeClient(target));
        assertTrue("suppressed counter grew",
            MyZombieTweaksRuntime.getCanSeeSuppressed() - before == 2L);
    }

    private static InventoryItem makeNamedItem(String fullType, String original) throws Exception {
        InventoryItem item = makeItem(1.0f);
        setField(InventoryItem.class, item, "fullType", fullType);
        setField(InventoryItem.class, item, "originalName", original);
        setField(InventoryItem.class, item, "name", original);
        return item;
    }

    // Real LuaManager.init + real Kahlua: the bridge is reached from Lua exactly like MZTL10nHook does.
    private static Object lua(String code) throws Exception {
        Object closure = se.krka.kahlua.luaj.compiler.LuaCompiler.loadstring(code, "test", zombie.Lua.LuaManager.env);
        return zombie.Lua.LuaManager.thread.call(closure, new Object[0]);
    }

    private static void testItemNames() throws Exception {
        boolean prevClient = GameClient.client;
        try {
            zombie.ZomboidFileSystem.instance.init();
            zombie.core.Languages.instance.init();
            zombie.Lua.LuaManager.init();
            // enemies of the lightsaber mod must be kept even when the names are not localized
            java.lang.reflect.Field hooks = MyZombieTweaksRuntime.class.getDeclaredField("nameHooksInstalled");
            hooks.setAccessible(true);
            hooks.setBoolean(null, false);
            MyZombieTweaksRuntime.onLuaInit();
            assertTrue("keepZombie without the name hooks", Boolean.TRUE.equals(lua("return MZTNative.keepZombie ~= nil and MZTNative.poll == nil and MZTNative.keepZombie(nil) == false")));
            hooks.setBoolean(null, true);
            MyZombieTweaksRuntime.onLuaInit();
            assertTrue("MZTNative installed", zombie.Lua.LuaManager.env.rawget("MZTNative") != null);
            assertTrue("prepare from Lua", Boolean.TRUE.equals(lua("return MZTNative.prepare()")));

            assertTrue("English default name of a type", "Apple".equals(MyZombieTweaksRuntime.englishName(makeNamedItem("Base.Apple", "x"))));
            assertTrue("unknown fragment", lua("return MZTNative.text('No Such Fragment', true)") == null);
            // The test JVM runs in English, so a known fragment has no Chinese text either.
            assertTrue("fragment without Chinese text", lua("return MZTNative.text('Apple', true)") == null);
            // Kahlua strings are characters, not bytes: run the mod's own hasCJK here, lua5.1 cannot catch a bad range.
            String l10n = java.nio.file.Files.readString(java.nio.file.Path.of(System.getProperty("mzt.l10nLua")));
            java.util.regex.Matcher cjk = java.util.regex.Pattern.compile("function M\\.hasCJK\\(text\\)\\R(.*?)\\Rend", java.util.regex.Pattern.DOTALL).matcher(l10n);
            assertTrue("hasCJK found", cjk.find());
            String probe = "local f = function(text) " + cjk.group(1) + " end; ";
            zombie.Lua.LuaManager.env.rawset("mztProbe", "\u7c73\u996d Rice");
            assertTrue("hasCJK in Kahlua: Chinese", Boolean.TRUE.equals(lua(probe + "return f(mztProbe)")));
            assertTrue("hasCJK in Kahlua: English", Boolean.FALSE.equals(lua(probe + "return f('Rice (Cooked)')")));
            assertTrue("bad arguments", lua("return MZTNative.text(nil) or MZTNative.englishName()") == null);

            GameClient.client = false;
            InventoryItem apple = makeNamedItem("Base.Apple", "\u82f9\u679c");
            apple.setName("Apple");
            assertTrue("not a client: name untouched", "Apple".equals(apple.getDisplayName()));

            GameClient.client = true;
            apple.setName("Apple");
            assertTrue("English default name -> client default name: " + apple.getDisplayName(), "\u82f9\u679c".equals(apple.getDisplayName()));
            apple.setName("Base.Apple");
            assertTrue("full type -> client default name", "\u82f9\u679c".equals(apple.getDisplayName()));
            apple.setName("\u6211\u7684\u82f9\u679c");
            assertTrue("a Chinese custom name is kept", "\u6211\u7684\u82f9\u679c".equals(apple.getDisplayName()));
            assertTrue("nothing queued so far", lua("return MZTNative.poll()") == null);

            InventoryItem mag = makeNamedItem("Base.Magazine", "\u6742\u5fd7");
            mag.setName("GameZ: August 1987");
            assertTrue("unknown name kept until solved", "GameZ: August 1987".equals(mag.getDisplayName()));
            zombie.Lua.LuaManager.env.rawset("testItem", mag);
            zombie.Lua.LuaManager.env.rawset("testText", "\u6e38\u620f\u5fd7");
            assertTrue("queued with its raw name", Boolean.TRUE.equals(lua(
                "local i, raw = MZTNative.poll(); if i ~= testItem or raw ~= 'GameZ: August 1987' then return false end "
                + "MZTNative.remember(i, raw, testText); return MZTNative.poll() == nil")));
            InventoryItem twin = makeNamedItem("Base.Magazine", "\u6742\u5fd7");
            twin.setName("GameZ: August 1987");
            assertTrue("remembered name applied at once", "\u6e38\u620f\u5fd7".equals(twin.getDisplayName()));
            InventoryItem other = makeNamedItem("Base.Book", "\u4e66");
            other.setName("GameZ: August 1987");
            assertTrue("the item type is part of the key", "GameZ: August 1987".equals(other.getDisplayName()));
            lua("local i, raw = MZTNative.poll(); MZTNative.remember(i, raw, nil)");
            other.setName("GameZ: August 1987");
            assertTrue("a name without translation is queued only once", lua("return MZTNative.poll()") == null);
            lua("MZTNative.remember(testItem, 'GameZ: August 1987')");
            lua("MZTNative.remember()");

            for (int i = 0; i < MyZombieTweaksRuntime.NAME_QUEUE_LIMIT + 50; i++) {
                other.setName("Unknown " + i);
            }
            int drained = 0;
            while (MyZombieTweaksRuntime.pollPendingName() != null) {
                drained++;
            }
            assertEq("queue bounded", MyZombieTweaksRuntime.NAME_QUEUE_LIMIT, drained);

            // load(): the wire form of an item whose baked name is English.
            GameClient.client = true;
            java.nio.ByteBuffer wire = java.nio.ByteBuffer.allocate(256);
            wire.putInt(7).put((byte) 64).putInt(8);
            zombie.GameWindow.WriteString(wire, "GameZ: August 1987");
            wire.flip();
            InventoryItem received = makeNamedItem("Base.Magazine", "\u6742\u5fd7");
            MyZombieTweaksRuntime.rememberName(received, "GameZ: August 1987", "\u6e38\u620f\u5fd7");
            received.load(wire, 252);
            assertTrue("baked English name localized on load: " + received.getDisplayName(), "\u6e38\u620f\u5fd7".equals(received.getDisplayName()));

            zombie.Lua.LuaManager.init();
            twin.setName("GameZ: August 1987");
            assertTrue("a Lua reset forgets remembered names", "GameZ: August 1987".equals(twin.getDisplayName()));
        } catch (Throwable error) {
            throw new AssertionError("item names: " + error, error);
        } finally {
            GameClient.client = prevClient;
        }
    }

    private static void testContainerIdRecovery() throws Exception {
        boolean prevClient = GameClient.client;
        int prevNum = IsoPlayer.numPlayers;
        IsoPlayer prevPlayer0 = IsoPlayer.players[0];
        try {
            GameClient.client = true;

            // Square where the local player stands, holding a ground bag (id=1135969575)
            IsoGridSquare sq = (IsoGridSquare) getUnsafe().allocateInstance(IsoGridSquare.class);
            sq.x = 12026;
            sq.y = 2212;
            sq.z = 0;
            ArrayList<IsoWorldInventoryObject> worldObjs = new ArrayList<>();
            setField(IsoGridSquare.class, sq, "worldObjects", worldObjs);

            InventoryContainer groundBag = makeBag(1.0f);
            groundBag.id = 1135969575;
            IsoWorldInventoryObject wo = (IsoWorldInventoryObject) getUnsafe().allocateInstance(IsoWorldInventoryObject.class);
            wo.item = groundBag;
            worldObjs.add(wo);

            ItemContainer localInv = new ItemContainer();
            IsoPlayer localPlayer = makePlayer(localInv, sq);
            IsoPlayer remotePlayer = makePlayer(new ItemContainer(), sq);
            IsoPlayer.numPlayers = 1;
            IsoPlayer.players[0] = localPlayer;
            assertTrue("local player is local", localPlayer.isLocalPlayer());
            assertTrue("remote player is not local", !remotePlayer.isLocalPlayer());

            // 9a. Remote player's backpack miss -> suppressed cleanly, container == null
            long supBefore = MyZombieTweaksRuntime.getRemoteContainerSuppressed();
            ContainerID remoteCid = new ContainerID();
            remoteCid.containerType = ContainerID.ContainerType.InventoryContainer;
            remoteCid.player.setPlayer(remotePlayer);
            remoteCid.worldItemId = 1950952710;
            remoteCid.findObject();
            assertTrue("remote player container stays null", remoteCid.getContainer() == null);
            assertTrue("remote suppressed count incremented",
                MyZombieTweaksRuntime.getRemoteContainerSuppressed() == supBefore + 1);

            // 9b. Local player InventoryContainer miss -> recovered from the bag on the ground
            long recBefore = MyZombieTweaksRuntime.getContainerRecovered();
            ContainerID localCid = new ContainerID();
            localCid.containerType = ContainerID.ContainerType.InventoryContainer;
            localCid.player.setPlayer(localPlayer);
            localCid.worldItemId = 1135969575;
            localCid.findObject();
            assertTrue("local player floor bag recovered for InventoryContainer packet",
                localCid.getContainer() == groundBag.getItemContainer());
            assertTrue("recovered count incremented",
                MyZombieTweaksRuntime.getContainerRecovered() == recBefore + 1);

            // 9c. Local player, bag truly unknown -> still null (vanilla behaviour preserved)
            ContainerID unknownCid = new ContainerID();
            unknownCid.containerType = ContainerID.ContainerType.InventoryContainer;
            unknownCid.player.setPlayer(localPlayer);
            unknownCid.worldItemId = 99999;
            unknownCid.findObject();
            assertTrue("unknown bag stays null", unknownCid.getContainer() == null);

            // 9d. WorldObject miss after the bag was picked up -> runtime finds it in local inventory
            InventoryContainer carriedBag = makeBag(1.0f);
            carriedBag.id = 22334455;
            localInv.getItems().add(carriedBag);
            ContainerID worldCid = new ContainerID();
            worldCid.containerType = ContainerID.ContainerType.WorldObject;
            worldCid.x = 12026;
            worldCid.y = 2212;
            worldCid.z = 0;
            worldCid.worldItemId = 22334455;
            Object recovered = MyZombieTweaksRuntime.recoverMissingWorldContainer("test miss", worldCid);
            assertTrue("carried bag recovered for WorldObject packet",
                recovered == carriedBag.getItemContainer());

            System.out.println("ContainerID recovery tests PASSED (recovered="
                + MyZombieTweaksRuntime.getContainerRecovered()
                + ", remoteSuppressed=" + MyZombieTweaksRuntime.getRemoteContainerSuppressed() + ")");
        } finally {
            GameClient.client = prevClient;
            IsoPlayer.numPlayers = prevNum;
            IsoPlayer.players[0] = prevPlayer0;
        }
    }

    public static void main(String[] args) throws Exception {
        // 1. Force verification of all 4 patched classes under -Xverify:all
        Class<?> bd = BodyDamage.class;
        Class<?> ic = ItemContainer.class;
        Class<?> ii = InventoryItem.class;
        Class<?> cid = ContainerID.class;
        System.out.println("Loaded & verified classes: " + bd.getSimpleName() + ", "
            + ic.getSimpleName() + ", " + ii.getSimpleName() + ", " + cid.getSimpleName());

        // 2. Build nested container tree: outer -> innerA (4300 items) + innerB (500 items)
        ItemContainer outer = new ItemContainer();
        InventoryContainer bagA = makeBag(1.0f);
        InventoryContainer bagB = makeBag(2.0f);
        ItemContainer innerA = bagA.getInventory();
        ItemContainer innerB = bagB.getInventory();

        ArrayList<InventoryItem> itemsA = innerA.getItems();
        for (int i = 0; i < 4300; i++) {
            InventoryItem it = makeItem(0.125f);
            setField(InventoryItem.class, it, "container", innerA);
            itemsA.add(it);
        }
        ArrayList<InventoryItem> itemsB = innerB.getItems();
        for (int i = 0; i < 500; i++) {
            InventoryItem it = makeItem(0.25f);
            setField(InventoryItem.class, it, "container", innerB);
            itemsB.add(it);
        }
        setField(InventoryItem.class, bagA, "container", outer);
        setField(InventoryItem.class, bagB, "container", outer);
        outer.getItems().add(bagA);
        outer.getItems().add(bagB);

        // Warm-up + initial compute:
        // innerA = 4300 * 0.125 = 537.5
        // innerB = 500 * 0.25 = 125.0
        // outer = (1.0 + 537.5) + (2.0 + 125.0) = 665.5
        float w1 = outer.getCapacityWeight();
        assertEq("initial outer weight", 665.5f, w1);

        // 3. Repeated reads should hit cache (simulate 1 second @ 144 FPS * 4 calls/frame = 576 calls)
        long hitsBefore = MyZombieTweaksRuntime.getContentsHits();
        long missesBefore = MyZombieTweaksRuntime.getContentsMisses();
        long t0 = System.nanoTime();
        for (int i = 0; i < 576; i++) {
            float w = outer.getCapacityWeight();
            assertEq("cached outer weight", 665.5f, w);
        }
        long elapsedUs = (System.nanoTime() - t0) / 1000L;
        long hitsAfter = MyZombieTweaksRuntime.getContentsHits();
        long missesAfter = MyZombieTweaksRuntime.getContentsMisses();
        System.out.println("576 calls on 4800-item nested tree took " + elapsedUs + " us (hits+="
            + (hitsAfter - hitsBefore) + ", misses+=" + (missesAfter - missesBefore) + ")");
        if (MyZombieTweaksRuntime.getWeightTtlMs() > 0) {
            assertTrue("expected 576 cache hits", (hitsAfter - hitsBefore) == 576);
            assertTrue("expected 0 misses during burst", (missesAfter - missesBefore) == 0);
        }

        // 4. Mutating an item inside innerA via setActualWeight bubbles invalidation to innerA AND outer,
        //    while sibling innerB remains cached!
        long bHitsBefore = MyZombieTweaksRuntime.getContentsHits();
        InventoryItem firstA = itemsA.get(0);
        firstA.setActualWeight(10.125f); // +10.0f
        float wAfterMut = outer.getCapacityWeight();
        assertEq("after setActualWeight inside innerA", 675.5f, wAfterMut);
        if (MyZombieTweaksRuntime.getWeightTtlMs() > 0) {
            assertTrue("sibling bagB should hit cache on outer rebuild",
                MyZombieTweaksRuntime.getContentsHits() > bHitsBefore);
        }

        // 5. Direct items.add bypass is caught immediately via itemSize check on innerA
        InventoryItem extra = makeItem(5.0f);
        setField(InventoryItem.class, extra, "container", innerA);
        itemsA.add(extra);
        assertEq("direct list add caught on innerA", 552.5f, innerA.getContentsWeight());

        // 6. Direct field mutation without setter (e.g. passive rotting/wetness) caught after TTL
        if (MyZombieTweaksRuntime.getWeightTtlMs() > 0 && MyZombieTweaksRuntime.getWeightTtlMs() <= 100) {
            setFloatField(InventoryItem.class, extra, "actualWeight", 15.0f); // +10.0f without setter
            Thread.sleep(MyZombieTweaksRuntime.getWeightTtlMs() + 30L);
            assertEq("passive field mutation caught after TTL", 562.5f, innerA.getContentsWeight());
            assertEq("outer also sees passive change after TTL", 690.5f, outer.getCapacityWeight());
        }

        // 7. Verify ItemContainer.clear() bubbles invalidation to outer immediately
        innerB.clear();
        assertEq("after clear innerB", 0.0f, innerB.getContentsWeight());
        float expectedOuter = (MyZombieTweaksRuntime.getWeightTtlMs() > 0 && MyZombieTweaksRuntime.getWeightTtlMs() <= 100)
            ? 565.5f : 555.5f;
        assertEq("outer updated after innerB.clear bubble", expectedOuter, outer.getCapacityWeight());

        // 8. Verify InventoryItem.isFavouriteRecipeInput(null) / scriptItem == null doesn't crash
        assertTrue("null scriptItem returns false", !firstA.isFavouriteRecipeInput(null));

        // 9. Verify ContainerID.findObject() recovery & remote suppression
        testContainerIdRecovery();

        // 10. IsoPlayer.checkCanSeeClient(IsoPlayer) null-sprite NPE guard
        testCanSeeGuard();

        // 11. Item names localized on setName/load + MZTNative Lua bridge
        testItemNames();

        System.out.println("ALL TESTS PASSED!");
    }
}
