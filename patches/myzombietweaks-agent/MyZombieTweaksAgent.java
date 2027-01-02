import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassHierarchyResolver;
import java.lang.classfile.ClassModel;
import java.lang.classfile.CodeBuilder;
import java.lang.classfile.CodeElement;
import java.lang.classfile.CodeTransform;
import java.lang.classfile.Instruction;
import java.lang.classfile.MethodModel;
import java.lang.classfile.MethodTransform;
import java.lang.classfile.Opcode;
import java.lang.classfile.TypeKind;
import java.lang.classfile.instruction.ConstantInstruction;
import java.lang.classfile.instruction.FieldInstruction;
import java.lang.classfile.instruction.InvokeDynamicInstruction;
import java.lang.classfile.instruction.InvokeInstruction;
import java.lang.constant.ClassDesc;
import java.lang.constant.ConstantDescs;
import java.lang.constant.ConstantDesc;
import java.lang.constant.MethodTypeDesc;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.security.ProtectionDomain;
import java.util.Map;
import java.util.Set;

public final class MyZombieTweaksAgent {
    private static final String BODY_DAMAGE = "zombie/characters/BodyDamage/BodyDamage";
    private static final String CHARACTER = "zombie/characters/IsoGameCharacter";
    private static final String DEAD_BODY = "zombie/iso/objects/IsoDeadBody";
    private static final String PLAYER = "zombie/characters/IsoPlayer";
    private static final String CONTAINER = "zombie/inventory/ItemContainer";
    private static final String INVENTORY_ITEM = "zombie/inventory/InventoryItem";
    private static final String SCRIPT_ITEM = "zombie/scripting/objects/Item";
    private static final String CONTAINER_ID = "zombie/network/fields/ContainerID";
    private static final String DEBUG_TYPE = "zombie/debug/DebugType";
    private static final String DEBUG_LOG = "zombie/debug/DebugLog";
    private static final String SERVER_PLAYER_DB = "zombie/savefile/ServerPlayerDB";
    private static final String LUA_MANAGER = "zombie/Lua/LuaManager";
    private static final String BASE_VEHICLE = "zombie/vehicles/BaseVehicle";
    private static final String COMBAT_MANAGER = "zombie/CombatManager";
    private static final String GRID_SQUARE = "zombie/iso/IsoGridSquare";
    private static final String MAP_LOADER = "zombie/iso/IsoMetaGrid$MetaGridLoaderThread";
    private static final String RE_CREATURE = "svide/rebows/REZed"; // Workshop 3860548217, loaded by ZombieBuddy

    private static final ClassDesc STAIR_TYPE = ClassDesc.of("StairView");
    private static final ClassDesc THROWABLE_TYPE = ClassDesc.of("java.lang.Throwable");

    private static final String PZOPT_TORCH = "pzopt/TorchSource"; // only with PZ Optimization; the stair view works without this one

    private record Hook(String enter, String enterDesc, String exit) {
    }

    // class -> method -> the StairView calls around it; the arguments of "enter" are the first ones of the method
    private static final Map<String, Map<String, Hook>> STAIR_HOOKS = Map.of(
        "zombie/iso/IsoWorld", Map.of(
            "renderInternal()V", new Hook("world", "(Lzombie/iso/IsoWorld;)V", null)),
        "zombie/iso/fboRenderChunk/FBORenderCell", Map.of(
            "renderInternal()V", new Hook("cellEnter", "()V", "cellExit"),
            "renderTilesInternal(I)V", new Hook(null, null, "cellExit"),
            "renderPlayers(I)V", new Hook("playersEnter", "()V", "playersExit"),
            "isPotentiallyObscuringObject(Lzombie/iso/IsoObject;)Z", new Hook("obscures", "(Lzombie/iso/IsoObject;)Z", null)),
        "zombie/iso/fboRenderChunk/FBORenderTrees", Map.of(
            "init()V", new Hook("treesEnter", "()V", "treesExit")),
        "zombie/iso/LightingJNI", Map.of(
            "checkPlayerTorches(Lzombie/characters/IsoPlayer;I)I", new Hook("torchEnter", "(Lzombie/characters/IsoPlayer;I)V", "torchExit"),
            "updatePlayer(I)V", new Hook("lightEnter", "(I)V", "lightExit")),
        "zombie/iso/weather/fx/WeatherFxMask", Map.of(
            "initMask()V", new Hook("maskEnter", "()V", "maskExit"),
            "renderFxMask(I)V", new Hook("fxEnter", "(I)V", "fxExit")),
        PZOPT_TORCH, Map.of(
            "renderFrame()V", new Hook("lampEnter", "()V", "lampExit")));

    private static final ClassDesc CONTAINER_TYPE = ClassDesc.of("zombie.inventory.ItemContainer");
    private static final ClassDesc CONTAINER_ID_TYPE = ClassDesc.of("zombie.network.fields.ContainerID");
    private static final ClassDesc INVENTORY_ITEM_TYPE = ClassDesc.of("zombie.inventory.InventoryItem");
    private static final ClassDesc SCRIPT_ITEM_TYPE = ClassDesc.of("zombie.scripting.objects.Item");
    private static final ClassDesc PLAYER_TYPE = ClassDesc.of("zombie.characters.IsoPlayer");
    private static final ClassDesc OBJECT_TYPE = ClassDesc.of("zombie.iso.IsoObject");
    private static final ClassDesc ARRAYLIST_TYPE = ClassDesc.of("java.util.ArrayList");
    private static final ClassDesc FLOAT_TYPE = ClassDesc.of("java.lang.Float");
    private static final ClassDesc NPE_TYPE = ClassDesc.of("java.lang.NullPointerException");
    private static final ClassDesc RUNTIME_TYPE = ClassDesc.of("MyZombieTweaksRuntime");
    private static final ClassDesc NETWORK_CHARACTER_DATA_TYPE = ClassDesc.of("zombie.savefile.ServerPlayerDB$NetworkCharacterData");
    private static final ClassDesc BYTE_ARRAY_TYPE = ClassDesc.ofDescriptor("[B");
    private static final ClassDesc STRING_TYPE = ClassDesc.of("java.lang.String");

    private static final MethodTypeDesc SIZE_DESC = MethodTypeDesc.ofDescriptor("()I");
    private static final MethodTypeDesc BEGIN_WEIGHT_DESC = MethodTypeDesc.ofDescriptor("(Ljava/lang/Object;I)J");
    private static final MethodTypeDesc STORE_WEIGHT_DESC = MethodTypeDesc.ofDescriptor("(FLjava/lang/Object;IJ)F");
    private static final MethodTypeDesc NOTE_CAN_SEE_DESC = MethodTypeDesc.ofDescriptor("(Ljava/lang/Throwable;)V");
    private static final MethodTypeDesc NOTE_CHARACTER_SAVE_SKIPPED_DESC = MethodTypeDesc.ofDescriptor("(Ljava/lang/String;Ljava/lang/String;)V");
    private static final MethodTypeDesc INVALIDATE_DESC = MethodTypeDesc.ofDescriptor("(Ljava/lang/Object;)V");
    private static final MethodTypeDesc INT_BITS_TO_FLOAT_DESC = MethodTypeDesc.ofDescriptor("(I)F");
    private static final MethodTypeDesc TRY_FAV_DESC = MethodTypeDesc.ofDescriptor("(Ljava/lang/Object;Ljava/lang/Object;)I");
    private static final MethodTypeDesc STORE_FAV_DESC = MethodTypeDesc.ofDescriptor("(ZLjava/lang/Object;Ljava/lang/Object;)Z");
    private static final MethodTypeDesc RECOVER_INV_CONTAINER_DESC = MethodTypeDesc.ofDescriptor(
        "(Ljava/lang/Object;Ljava/lang/String;[Ljava/lang/Object;Ljava/lang/Object;)Ljava/lang/Object;");
    private static final MethodTypeDesc RECOVER_WORLD_CONTAINER_DESC = MethodTypeDesc.ofDescriptor(
        "(Ljava/lang/String;Ljava/lang/Object;)Ljava/lang/Object;");

    private static final MethodTypeDesc LOCALIZE_NAME_DESC = MethodTypeDesc.ofDescriptor("(Ljava/lang/Object;Ljava/lang/String;)Ljava/lang/String;");
    private static final MethodTypeDesc VOID_DESC = MethodTypeDesc.ofDescriptor("()V");

    private static final ClassDesc BASE_VEHICLE_TYPE = ClassDesc.of("zombie.vehicles.BaseVehicle");
    private static final ClassDesc TRANSFORM_TYPE = ClassDesc.of("zombie.core.physics.Transform");
    private static final ClassDesc VECTOR3F_TYPE = ClassDesc.of("org.joml.Vector3f");
    private static final ClassDesc CHARACTER_TYPE = ClassDesc.of("zombie.characters.IsoGameCharacter");
    private static final ClassDesc ANIMATION_PLAYER_TYPE = ClassDesc.of("zombie.core.skinnedmodel.animation.AnimationPlayer");
    private static final ClassDesc CAMERA_TYPE = ClassDesc.of("zombie.iso.IsoCamera");
    private static final float LEVEL_HEIGHT = 2.44949f; // physics units per level, same constant as BaseVehicle.update

    private static final int MULTIPLIER = 12;

    private static final Set<String> CONTAINER_MUTATORS = Set.of(
        "AddItem(Lzombie/inventory/InventoryItem;)Lzombie/inventory/InventoryItem;",
        "AddItem(Ljava/lang/String;)Lzombie/inventory/InventoryItem;",
        "AddItem(Ljava/lang/String;F)Z",
        "AddItem(Ljava/lang/String;FZ)Z",
        "AddItemBlind(Lzombie/inventory/InventoryItem;)Lzombie/inventory/InventoryItem;",
        "Remove(Lzombie/inventory/InventoryItem;)V",
        "DoRemoveItem(Lzombie/inventory/InventoryItem;)V",
        "Remove(Ljava/lang/String;)V",
        "Remove(Lzombie/scripting/objects/ItemType;)Lzombie/inventory/InventoryItem;",
        "RemoveAll(Ljava/lang/String;I)Ljava/util/ArrayList;",
        "RemoveOneOf(Ljava/lang/String;Z)Lzombie/inventory/InventoryItem;",
        "clear()V",
        "removeAllItems()V",
        "emptyIt()V",
        "setItems(Ljava/util/ArrayList;)V",
        "dumpContentsInSquare(Lzombie/iso/IsoGridSquare;)V",
        "setWeightReduction(I)V",
        "load(Ljava/nio/ByteBuffer;I)Ljava/util/ArrayList;"
    );

    private static final Set<String> ITEM_WEIGHT_MUTATORS = Set.of(
        "setActualWeight(F)V",
        "setWeight(F)V",
        "setEquipParent(Lzombie/characters/IsoGameCharacter;Z)V"
    );

    private MyZombieTweaksAgent() {
    }

    public static void premain(String args, Instrumentation instrumentation) {
        instrumentation.addTransformer(new Transformer(), true);
        for (Class<?> loaded : instrumentation.getAllLoadedClasses()) {
            String name = loaded.getName().replace('.', '/');
            if (BODY_DAMAGE.equals(name) || CONTAINER.equals(name)
                || INVENTORY_ITEM.equals(name) || CONTAINER_ID.equals(name) || SERVER_PLAYER_DB.equals(name)
                || LUA_MANAGER.equals(name) || BASE_VEHICLE.equals(name) || COMBAT_MANAGER.equals(name)
                || GRID_SQUARE.equals(name) || MAP_LOADER.equals(name)
                || stairView(name)) { // PZOServerEngine loads BaseVehicle first
                try {
                    instrumentation.retransformClasses(loaded);
                } catch (Exception | LinkageError error) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not retransform " + name + ": " + error);
                }
            }
        }
    }

    private static boolean invokes(Instruction instruction, String owner, String name, String descriptor) {
        return instruction instanceof InvokeInstruction call
            && call.opcode() == Opcode.INVOKEVIRTUAL
            && call.owner().asInternalName().equals(owner)
            && call.name().equalsString(name)
            && call.type().equalsString(descriptor);
    }

    private static boolean invokesStatic(Instruction instruction, String owner, String name, String descriptor) {
        return instruction instanceof InvokeInstruction call
            && call.opcode() == Opcode.INVOKESTATIC
            && call.owner().asInternalName().equals(owner)
            && call.name().equalsString(name)
            && call.type().equalsString(descriptor);
    }

    private static boolean isReturnOpcode(Opcode op) {
        return op == Opcode.RETURN || op == Opcode.ARETURN || op == Opcode.IRETURN
            || op == Opcode.FRETURN || op == Opcode.LRETURN || op == Opcode.DRETURN;
    }

    private static final class PlayerWeightTransform implements CodeTransform {
        private final int[] matches;
        private Instruction previous;
        private Instruction secondPrevious;
        private Instruction thirdPrevious;

        private PlayerWeightTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction) {
                if (invokes(instruction, CHARACTER, "setMaxWeight", "(I)V")
                    && previous != null && previous.opcode() == Opcode.F2I
                    && secondPrevious != null && secondPrevious.opcode() == Opcode.FMUL
                    && invokes(thirdPrevious, PLAYER, "getMaxWeightDelta", "()F")) {
                    code.ldc(MULTIPLIER).imul();
                    matches[0]++;
                }
                thirdPrevious = secondPrevious;
                secondPrevious = previous;
                previous = instruction;
            }
            code.with(element);
        }
    }

    private static final class PlayerCapacityTransform implements CodeTransform {
        private final int[] matches;
        private Instruction previous;
        private Instruction secondPrevious;

        private PlayerCapacityTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction) {
                if (instruction.opcode() == Opcode.IRETURN
                    && previous instanceof InvokeInstruction call
                    && call.opcode() == Opcode.INVOKESTATIC
                    && call.owner().asInternalName().equals("java/lang/Math")
                    && call.name().equalsString("min")
                    && call.type().equalsString("(II)I")
                    && secondPrevious instanceof ConstantInstruction cap
                    && Integer.valueOf(100).equals(cap.constantValue())) {
                    var unchanged = code.newLabel();
                    code.aload(0)
                        .getfield(CONTAINER_TYPE, "parent", OBJECT_TYPE)
                        .instanceOf(PLAYER_TYPE)
                        .ifeq(unchanged)
                        .aload(0)
                        .getfield(CONTAINER_TYPE, "parent", OBJECT_TYPE)
                        .checkcast(PLAYER_TYPE)
                        .invokevirtual(PLAYER_TYPE, "getMaxWeight", MethodTypeDesc.ofDescriptor("()I"))
                        .invokestatic(ClassDesc.of("java.lang.Math"), "max", MethodTypeDesc.ofDescriptor("(II)I"))
                        .labelBinding(unchanged);
                    matches[0]++;
                }
                secondPrevious = previous;
                previous = instruction;
            }
            code.with(element);
        }
    }

    private static final class ContentsWeightCacheTransform implements CodeTransform {
        private final int[] matches;
        private int tokenSlot = -1;

        private ContentsWeightCacheTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void atStart(CodeBuilder code) {
            tokenSlot = code.allocateLocal(TypeKind.LONG);
            var miss = code.newLabel();
            code.aload(0)
                .aload(0)
                .getfield(CONTAINER_TYPE, "items", ARRAYLIST_TYPE)
                .invokevirtual(ARRAYLIST_TYPE, "size", SIZE_DESC)
                .invokestatic(RUNTIME_TYPE, "beginContentsWeight", BEGIN_WEIGHT_DESC)
                .dup2()
                .lstore(tokenSlot)
                .lconst_0()
                .lcmp()
                .iflt(miss)
                .lload(tokenSlot)
                .l2i()
                .invokestatic(FLOAT_TYPE, "intBitsToFloat", INT_BITS_TO_FLOAT_DESC)
                .freturn()
                .labelBinding(miss);
            matches[0]++;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction && instruction.opcode() == Opcode.FRETURN) {
                code.aload(0)
                    .aload(0)
                    .getfield(CONTAINER_TYPE, "items", ARRAYLIST_TYPE)
                    .invokevirtual(ARRAYLIST_TYPE, "size", SIZE_DESC)
                    .lload(tokenSlot)
                    .invokestatic(RUNTIME_TYPE, "storeContentsWeight", STORE_WEIGHT_DESC);
            }
            code.with(element);
        }
    }

    private static final class CapacityWeightCacheTransform implements CodeTransform {
        private final int[] matches;
        private int tokenSlot = -1;

        private CapacityWeightCacheTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void atStart(CodeBuilder code) {
            tokenSlot = code.allocateLocal(TypeKind.LONG);
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction
                && (invokes(instruction, CHARACTER, "getInventoryWeight", "()F")
                    || invokes(instruction, DEAD_BODY, "getInventoryWeight", "()F"))) {
                var miss = code.newLabel();
                code.aload(0)
                    .aload(0)
                    .getfield(CONTAINER_TYPE, "items", ARRAYLIST_TYPE)
                    .invokevirtual(ARRAYLIST_TYPE, "size", SIZE_DESC)
                    .invokestatic(RUNTIME_TYPE, "beginCapacityWeight", BEGIN_WEIGHT_DESC)
                    .dup2()
                    .lstore(tokenSlot)
                    .lconst_0()
                    .lcmp()
                    .iflt(miss)
                    .pop()
                    .lload(tokenSlot)
                    .l2i()
                    .invokestatic(FLOAT_TYPE, "intBitsToFloat", INT_BITS_TO_FLOAT_DESC)
                    .freturn()
                    .labelBinding(miss);
                code.with(element);
                code.aload(0)
                    .aload(0)
                    .getfield(CONTAINER_TYPE, "items", ARRAYLIST_TYPE)
                    .invokevirtual(ARRAYLIST_TYPE, "size", SIZE_DESC)
                    .lload(tokenSlot)
                    .invokestatic(RUNTIME_TYPE, "storeCapacityWeight", STORE_WEIGHT_DESC);
                matches[0]++;
                return;
            }
            code.with(element);
        }
    }

    private static final class ContainerInvalidateTransform implements CodeTransform {
        private final int[] matches;
        private boolean counted;

        private ContainerInvalidateTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction && isReturnOpcode(instruction.opcode())) {
                code.aload(0)
                    .invokestatic(RUNTIME_TYPE, "invalidateContainer", INVALIDATE_DESC);
                if (!counted) {
                    matches[0]++;
                    counted = true;
                }
            }
            code.with(element);
        }
    }

    private static final class ItemContainerInvalidateTransform implements CodeTransform {
        private final int[] matches;
        private boolean counted;

        private ItemContainerInvalidateTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction && isReturnOpcode(instruction.opcode())) {
                code.aload(0)
                    .getfield(INVENTORY_ITEM_TYPE, "container", CONTAINER_TYPE)
                    .invokestatic(RUNTIME_TYPE, "invalidateContainer", INVALIDATE_DESC);
                if (!counted) {
                    matches[0]++;
                    counted = true;
                }
            }
            code.with(element);
        }
    }

    private static final class FavRecipeCacheTransform implements CodeTransform {
        private final int[] matches;
        private int hitSlot = -1;

        private FavRecipeCacheTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void atStart(CodeBuilder code) {
            hitSlot = code.allocateLocal(TypeKind.INT);
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction
                && invokes(instruction, SCRIPT_ITEM, "isFavouriteRecipeInput", "(Lzombie/characters/IsoPlayer;)Z")) {
                var miss = code.newLabel();
                code.dup2()
                    .invokestatic(RUNTIME_TYPE, "tryGetFavRecipe", TRY_FAV_DESC)
                    .dup()
                    .iflt(miss)
                    .istore(hitSlot)
                    .pop2()
                    .iload(hitSlot)
                    .ireturn()
                    .labelBinding(miss)
                    .pop();
                code.with(element);
                code.aload(0)
                    .getfield(INVENTORY_ITEM_TYPE, "scriptItem", SCRIPT_ITEM_TYPE)
                    .aload(1)
                    .invokestatic(RUNTIME_TYPE, "storeFavRecipe", STORE_FAV_DESC);
                matches[0]++;
                return;
            }
            code.with(element);
        }
    }

    // InventoryItem.setName(String): the argument is localized before the original body stores it.
    private static final class SetNameTransform implements CodeTransform {
        private final int[] matches;

        private SetNameTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void atStart(CodeBuilder code) {
            code.aload(0)
                .aload(1)
                .invokestatic(RUNTIME_TYPE, "localizeItemName", LOCALIZE_NAME_DESC)
                .astore(1);
            matches[0]++;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            code.with(element);
        }
    }

    // InventoryItem.load(ByteBuffer, int): the name that was just read is localized before the method returns.
    private static final class LoadNameTransform implements CodeTransform {
        private final int[] matches;
        private boolean counted;

        private LoadNameTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction && instruction.opcode() == Opcode.RETURN) {
                code.aload(0)
                    .aload(0)
                    .aload(0)
                    .getfield(INVENTORY_ITEM_TYPE, "name", STRING_TYPE)
                    .invokestatic(RUNTIME_TYPE, "localizeItemName", LOCALIZE_NAME_DESC)
                    .putfield(INVENTORY_ITEM_TYPE, "name", STRING_TYPE);
                if (!counted) {
                    matches[0]++;
                    counted = true;
                }
            }
            code.with(element);
        }
    }

    private static final class LuaInitTransform implements CodeTransform {
        private final int[] matches;
        private boolean counted;

        private LuaInitTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction && instruction.opcode() == Opcode.RETURN) {
                code.invokestatic(RUNTIME_TYPE, "onLuaInit", VOID_DESC);
                if (!counted) {
                    matches[0]++;
                    counted = true;
                }
            }
            code.with(element);
        }
    }

    private static final class ContainerIdFindObjectTransform implements CodeTransform {
        private final int[] invMatches;
        private final int[] worldMatches;
        private boolean sawInvContainerMsg;
        private Instruction previous;

        private ContainerIdFindObjectTransform(int[] invMatches, int[] worldMatches) {
            this.invMatches = invMatches;
            this.worldMatches = worldMatches;
        }

        private static boolean isWorldItemMissConcat(Instruction instruction) {
            if (!(instruction instanceof InvokeDynamicInstruction indy)) {
                return false;
            }
            for (ConstantDesc arg : indy.bootstrapArgs()) {
                if (arg instanceof String s && s.contains("can't find world item with id=")) {
                    return true;
                }
            }
            return false;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction) {
                if (instruction instanceof ConstantInstruction c
                    && c.constantValue() instanceof String s
                    && s.contains("can't find inventory container with id=")) {
                    sawInvContainerMsg = true;
                }
                if (sawInvContainerMsg
                    && invokes(instruction, DEBUG_TYPE, "error", "(Ljava/lang/String;[Ljava/lang/Object;)V")) {
                    sawInvContainerMsg = false;
                    var fallback = code.newLabel();
                    code.aload(0)
                        .invokestatic(RUNTIME_TYPE, "recoverMissingInventoryContainer", RECOVER_INV_CONTAINER_DESC)
                        .dup()
                        .ifnull(fallback)
                        .checkcast(CONTAINER_TYPE)
                        .aload(0)
                        .swap()
                        .putfield(CONTAINER_ID_TYPE, "container", CONTAINER_TYPE)
                        .return_()
                        .labelBinding(fallback)
                        .pop();
                    invMatches[0]++;
                    previous = instruction;
                    return;
                }
                if (invokesStatic(instruction, DEBUG_LOG, "log", "(Ljava/lang/String;)V")
                    && isWorldItemMissConcat(previous)) {
                    var miss = code.newLabel();
                    var done = code.newLabel();
                    code.aload(0)
                        .invokestatic(RUNTIME_TYPE, "recoverMissingWorldContainer", RECOVER_WORLD_CONTAINER_DESC)
                        .dup()
                        .ifnull(miss)
                        .checkcast(CONTAINER_TYPE)
                        .aload(0)
                        .swap()
                        .putfield(CONTAINER_ID_TYPE, "container", CONTAINER_TYPE)
                        .goto_(done)
                        .labelBinding(miss)
                        .pop()
                        .labelBinding(done);
                    worldMatches[0]++;
                    previous = instruction;
                    return;
                }
                previous = instruction;
            }
            code.with(element);
        }
    }

    private static final class CanSeeGuardTransform implements CodeTransform {
        private final int[] matches;
        private java.lang.classfile.Label start;
        private java.lang.classfile.Label end;
        private java.lang.classfile.Label handler;

        private CanSeeGuardTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void atStart(CodeBuilder code) {
            start = code.newLabel();
            end = code.newLabel();
            handler = code.newLabel();
            code.labelBinding(start);
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            code.with(element);
        }

        @Override
        public void atEnd(CodeBuilder code) {
            code.labelBinding(end)
                .labelBinding(handler)
                .invokestatic(RUNTIME_TYPE, "noteCanSeeFailure", NOTE_CAN_SEE_DESC)
                .iconst_1()
                .ireturn()
                .exceptionCatch(start, end, handler, NPE_TYPE);
            matches[0]++;
        }
    }

    private static final class SkipNullCharacterSaveTransform implements CodeTransform {
        private final int[] matches;
        private final int[] bufferReads;

        private SkipNullCharacterSaveTransform(int[] matches, int[] bufferReads) {
            this.matches = matches;
            this.bufferReads = bufferReads;
        }

        @Override
        public void atStart(CodeBuilder code) {
            var ok = code.newLabel();
            code.aload(1)
                .getfield(NETWORK_CHARACTER_DATA_TYPE, "buffer", BYTE_ARRAY_TYPE)
                .ifnonnull(ok)
                .aload(1)
                .getfield(NETWORK_CHARACTER_DATA_TYPE, "username", STRING_TYPE)
                .aload(1)
                .getfield(NETWORK_CHARACTER_DATA_TYPE, "playerName", STRING_TYPE)
                .invokestatic(RUNTIME_TYPE, "noteSkippedCharacterSave", NOTE_CHARACTER_SAVE_SKIPPED_DESC)
                .return_()
                .labelBinding(ok);
            matches[0]++;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof java.lang.classfile.instruction.FieldInstruction field
                && field.opcode() == Opcode.GETFIELD
                && field.owner().asInternalName().equals("zombie/savefile/ServerPlayerDB$NetworkCharacterData")
                && field.name().equalsString("buffer")) {
                bufferReads[0]++;
            }
            code.with(element);
        }
    }

    // BaseVehicle.update() sets z to 0 (or to the floor right below) while the physics body is high in the air, and the
    // collision scans and the screen culling use that z. A vehicle counts as airborne when its physics height is more
    // than one level above its z.
    private static final class AirborneVehicleTransform implements CodeTransform {
        private final String method;
        private final int[] matches;

        private AirborneVehicleTransform(String method, int[] matches) {
            this.method = method;
            this.matches = matches;
        }

        private static CodeBuilder pushLevel(CodeBuilder code) {
            return code.aload(0)
                .getfield(BASE_VEHICLE_TYPE, "jniTransform", TRANSFORM_TYPE)
                .getfield(TRANSFORM_TYPE, "origin", VECTOR3F_TYPE)
                .getfield(VECTOR3F_TYPE, "y", java.lang.constant.ConstantDescs.CD_float)
                .ldc(LEVEL_HEIGHT)
                .fdiv();
        }

        @Override
        public void atStart(CodeBuilder code) {
            var original = code.newLabel();
            var notAirborne = code.newLabel();
            pushLevel(code).aload(0)
                .invokevirtual(BASE_VEHICLE_TYPE, "getZ", MethodTypeDesc.ofDescriptor("()F"))
                .fsub()
                .fconst_1()
                .fcmpl()
                .ifle(notAirborne);
            switch (method) {
                case "shouldCollideWithCharacters" -> code.iconst_0().ireturn();
                case "damageObjects" -> code.return_();
                case "breakingObjects" -> code.aload(0)
                    // objects still listed from before take-off would keep slowing the vehicle down
                    .getfield(BASE_VEHICLE_TYPE, "breakingObjectsList", ARRAYLIST_TYPE)
                    .invokevirtual(ARRAYLIST_TYPE, "clear", VOID_DESC)
                    .aload(0)
                    .fconst_0()
                    .putfield(BASE_VEHICLE_TYPE, "breakingSlowFactor", java.lang.constant.ConstantDescs.CD_float)
                    .return_();
                case "isOnScreen" -> code.iconst_1().ireturn();
                default -> throw new IllegalStateException(method);
            }
            code.labelBinding(notAirborne);
            if (method.equals("isOnScreen")) {
                // Standing on a high roof: z is right, but the culling always projects the vehicle at level 0.
                pushLevel(code).fconst_1()
                    .fcmpl()
                    .ifle(original)
                    .invokestatic(CAMERA_TYPE, "getCameraCharacter", MethodTypeDesc.of(CHARACTER_TYPE))
                    .ifnull(original)
                    .invokestatic(CAMERA_TYPE, "getCameraCharacter", MethodTypeDesc.of(CHARACTER_TYPE))
                    .invokevirtual(CHARACTER_TYPE, "getVehicle", MethodTypeDesc.of(BASE_VEHICLE_TYPE))
                    .aload(0)
                    .if_acmpne(original)
                    .iconst_1()
                    .ireturn();
            }
            code.labelBinding(original);
            matches[0]++;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            code.with(element);
        }
    }

    // A melee attack at the floor asks for Bip01_Head, Bip01_Spine and so on; a skeleton without that bone gives -1,
    // which was used as an array index and threw the player out of the world. Use the root bone (0) instead, or
    // answer "missed" (-1) when there are no bones at all.
    // Resident Evil BOWs bosses: a melee hit takes a limited share of the health, and flinches and falls have a pause.
    // The runtime decides by the creature's kind; all others get the original values back.
    private static final class BossToughnessTransform implements CodeTransform {
        private static final ClassDesc CREATURE = ClassDesc.of("svide.rebows.REZed");
        private static final ClassDesc KIND = ClassDesc.of("svide.rebows.REZedType");
        private static final MethodTypeDesc CAP_DESC = MethodTypeDesc.ofDescriptor("(FLjava/lang/String;)F");
        private static final MethodTypeDesc ASK_DESC = MethodTypeDesc.ofDescriptor("(Ljava/lang/Object;Ljava/lang/String;)Z");
        private static final MethodTypeDesc RESULT_DESC = MethodTypeDesc.ofDescriptor("(ZLjava/lang/Object;Ljava/lang/String;)Z");
        private static final MethodTypeDesc NOTE_DESC = MethodTypeDesc.ofDescriptor("(Ljava/lang/Object;Ljava/lang/String;)V");

        private final String method;
        private final int[] matches;

        private BossToughnessTransform(String method, int[] matches) {
            this.method = method;
            this.matches = matches;
        }

        private static CodeBuilder kind(CodeBuilder code) {
            return code.aload(0).getfield(CREATURE, "dc", KIND).getfield(KIND, "type", STRING_TYPE);
        }

        @Override
        public void atStart(CodeBuilder code) {
            if (method.equals("takeDCDamage")) return;
            var original = code.newLabel();
            boolean fall = method.equals("knockDown");
            kind(code.aload(0)).invokestatic(RUNTIME_TYPE, fall ? "bossUpright" : "bossSteady", ASK_DESC).ifeq(original);
            if (fall) code.iconst_0().ireturn();
            else code.return_();
            code.labelBinding(original);
            matches[0]++;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (method.equals("knockDown") && element instanceof Instruction instruction && instruction.opcode() == Opcode.IRETURN) {
                kind(code.aload(0)).invokestatic(RUNTIME_TYPE, "bossFalls", RESULT_DESC);
                matches[1]++;
            }
            code.with(element);
            if (method.equals("takeDCDamage")) {
                if (element instanceof FieldInstruction field && field.opcode() == Opcode.GETFIELD
                    && field.name().equalsString("meleeCap")) {
                    kind(code).invokestatic(RUNTIME_TYPE, "bossMeleeCap", CAP_DESC);
                    matches[2]++;
                } else if (element instanceof InvokeInstruction call && call.name().equalsString("staggers")
                    && call.type().equalsString("(ZF)Z")) {
                    kind(code.aload(0)).invokestatic(RUNTIME_TYPE, "bossStaggers", RESULT_DESC);
                    matches[3]++;
                }
            } else if (method.equals("shoveFlinch") && element instanceof FieldInstruction field
                && field.opcode() == Opcode.PUTFIELD && field.name().equalsString("painTimer")) {
                kind(code.aload(0)).invokestatic(RUNTIME_TYPE, "bossFlinched", NOTE_DESC);
                matches[4]++;
            }
        }
    }

    // haveElectricity() starts with: if (MyZombieTweaksRuntime.mainsEverywhere()) return true;
    // isNoPower() starts with: if (MyZombieTweaksRuntime.mainsEverywhere()) return false;
    // Lights, fridges, radios, chargers, fuel pumps and the mods all ask one of the two about a square.
    private static final class MainsTransform implements CodeTransform {
        private final int[] matches;
        private final boolean answer;

        private MainsTransform(int[] matches, boolean answer) {
            this.matches = matches;
            this.answer = answer;
        }

        @Override
        public void atStart(CodeBuilder code) {
            var original = code.newLabel();
            code.invokestatic(RUNTIME_TYPE, "mainsEverywhere", MethodTypeDesc.ofDescriptor("()Z"))
                .ifeq(original).loadConstant(answer ? 1 : 0).ireturn().labelBinding(original);
            matches[answer ? 0 : 1]++;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            code.with(element);
        }
    }

    // loadCell(MapFiles,int,int): MyZombieTweaksRuntime.alignRoom(room) right before room.CalculateBounds()
    private static final class RoomAlignTransform implements CodeTransform {
        private final int[] matches;

        private RoomAlignTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof Instruction instruction && invokes(instruction, "zombie/iso/RoomDef", "CalculateBounds", "()V")) {
                code.dup().invokestatic(RUNTIME_TYPE, "alignRoom", INVALIDATE_DESC);
                matches[0]++;
            }
            code.with(element);
        }
    }

    // "tsc.": prepare.py replaces only those on the server, where server/manifest.json turns this off
    private static boolean stairView(String className) {
        return className != null && STAIR_HOOKS.containsKey(className) && !"0".equals(System.getProperty("tsc.stairView"));
    }

    // Calls hook.enter first and hook.exit on every way out of the method, exceptions included.
    private static final class HookTransform implements CodeTransform {
        private final Hook hook;
        private final int firstSlot; // of the first argument of "enter"
        private final int[] matches;
        private java.lang.classfile.Label start;

        private HookTransform(Hook hook, int firstSlot, int[] matches) {
            this.hook = hook;
            this.firstSlot = firstSlot;
            this.matches = matches;
        }

        @Override
        public void atStart(CodeBuilder code) {
            if (hook.enter() != null) {
                MethodTypeDesc desc = MethodTypeDesc.ofDescriptor(hook.enterDesc());
                int slot = firstSlot;
                for (ClassDesc argument : desc.parameterList()) {
                    TypeKind kind = TypeKind.from(argument);
                    code.loadLocal(kind, slot);
                    slot += kind.slotSize();
                }
                code.invokestatic(STAIR_TYPE, hook.enter(), desc);
                if (desc.returnType().equals(ConstantDescs.CD_boolean)) { // true: the method answers true at once
                    var original = code.newLabel();
                    code.ifeq(original).iconst_1().ireturn().labelBinding(original);
                }
            }
            start = code.newLabel();
            code.labelBinding(start);
            matches[0]++;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (hook.exit() != null && element instanceof Instruction instruction && isReturnOpcode(instruction.opcode())) {
                code.invokestatic(STAIR_TYPE, hook.exit(), VOID_DESC);
            }
            code.with(element);
        }

        @Override
        public void atEnd(CodeBuilder code) {
            if (hook.exit() == null) return;
            var end = code.newLabel();
            code.labelBinding(end)
                .invokestatic(STAIR_TYPE, hook.exit(), VOID_DESC)
                .athrow()
                .exceptionCatch(start, end, end, THROWABLE_TYPE);
        }
    }

    private static final class MissingBoneTransform implements CodeTransform {
        private final int[] matches;

        private MissingBoneTransform(int[] matches) {
            this.matches = matches;
        }

        @Override
        public void atStart(CodeBuilder code) {
            var original = code.newLabel();
            var hasBones = code.newLabel();
            code.iload(4)
                .ifge(original)
                .aload(3)
                .invokevirtual(CHARACTER_TYPE, "getAnimationPlayer", MethodTypeDesc.of(ANIMATION_PLAYER_TYPE))
                .invokevirtual(ANIMATION_PLAYER_TYPE, "getModelTransformsCount", SIZE_DESC)
                .ifgt(hasBones)
                .iconst_m1()
                .ireturn()
                .labelBinding(hasBones)
                .iconst_0()
                .istore(4)
                .labelBinding(original);
            matches[0]++;
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            code.with(element);
        }
    }

    private static final class Transformer implements ClassFileTransformer {
        private static ClassFile classFileFor(ClassLoader loader) {
            if (loader != null) {
                return ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                    ClassHierarchyResolver.ofClassLoading(loader)));
            }
            return ClassFile.of();
        }

        @Override
        public byte[] transform(Module module, ClassLoader loader, String className,
                                Class<?> redefined, ProtectionDomain domain, byte[] bytes) {
            if (BODY_DAMAGE.equals(className)) {
                return transformBodyDamage(loader, bytes);
            }
            if (MAP_LOADER.equals(className)) {
                return transformMapLoader(loader, bytes);
            }
            if (CONTAINER.equals(className)) {
                return transformContainer(loader, bytes);
            }
            if (INVENTORY_ITEM.equals(className)) {
                // Two independent passes: a shape change in one must not disable the other.
                byte[] weight = transformInventoryItem(loader, bytes);
                byte[] names = transformItemNames(loader, weight != null ? weight : bytes);
                return names != null ? names : weight;
            }
            if (CONTAINER_ID.equals(className)) {
                return transformContainerId(loader, bytes);
            }
            if (PLAYER.equals(className)) {
                return transformPlayer(loader, bytes);
            }
            if (SERVER_PLAYER_DB.equals(className)) {
                return transformServerPlayerDb(loader, bytes);
            }
            if (LUA_MANAGER.equals(className)) {
                return transformLuaManager(loader, bytes);
            }
            if (BASE_VEHICLE.equals(className) && !"0".equals(System.getProperty("mzt.airborneVehicles"))) {
                return transformBaseVehicle(loader, bytes);
            }
            if (COMBAT_MANAGER.equals(className)) {
                return transformCombatManager(loader, bytes);
            }
            if (RE_CREATURE.equals(className)) {
                return transformBosses(loader, bytes);
            }
            if (GRID_SQUARE.equals(className)) {
                return transformGridSquare(loader, bytes);
            }
            if (stairView(className)) {
                return transformStairView(loader, className, bytes);
            }
            return null;
        }

        private static final Set<String> AIRBORNE_METHODS = Set.of(
            "shouldCollideWithCharacters()Z", "breakingObjects()V", "damageObjects(F)V", "isOnScreen()Z");
        private static final Set<String> AIRBORNE_FIELDS = Set.of(
            "jniTransform:Lzombie/core/physics/Transform;", "breakingObjectsList:Ljava/util/ArrayList;", "breakingSlowFactor:F");

        private byte[] transformBaseVehicle(ClassLoader loader, byte[] bytes) {
            try {
                // Parse class files for the hierarchy instead of loading: BaseVehicle itself is being loaded right now.
                ClassFile classFile = loader == null ? ClassFile.of() : ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                    ClassHierarchyResolver.ofResourceParsing(loader).orElse(ClassHierarchyResolver.defaultResolver())));
                ClassModel target = classFile.parse(bytes);
                long fields = target.fields().stream()
                    .filter(f -> AIRBORNE_FIELDS.contains(f.fieldName().stringValue() + ":" + f.fieldType().stringValue())).count();
                int[] matches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && AIRBORNE_METHODS.contains(method.methodName().stringValue() + method.methodType().stringValue())) {
                        String name = method.methodName().stringValue();
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new AirborneVehicleTransform(name, matches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != AIRBORNE_METHODS.size() || fields != AIRBORNE_FIELDS.size()) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected BaseVehicle shape: methods=" + matches[0] + " fields=" + fields + "; not patched");
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched BaseVehicle: airborne vehicles skip ground collisions and stay drawn");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch BaseVehicle: " + error);
                return null;
            }
        }

        // ServerPlayerDB.serverUpdateNetworkCharacterInt writes data.buffer (the serialized character) into the DB row.
        // When the engine could not serialize the character the buffer is null and the row was overwritten with NULL,
        // losing the character. The patch returns before touching the DB so the previous row stays. Any shape that is
        // not exactly the known one (one method, reads data.buffer at least once) leaves the class untouched.
        private byte[] transformServerPlayerDb(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = classFileFor(loader);
                ClassModel target = classFile.parse(bytes);
                int[] matches = {0};
                int[] bufferReads = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && method.methodName().equalsString("serverUpdateNetworkCharacterInt")
                        && method.methodType().equalsString("(Lzombie/savefile/ServerPlayerDB$NetworkCharacterData;)V")) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new SkipNullCharacterSaveTransform(matches, bufferReads))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Expected 1 match in ServerPlayerDB.serverUpdateNetworkCharacterInt(NetworkCharacterData), found " + matches[0]);
                    return null;
                }
                if (bufferReads[0] < 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] ServerPlayerDB.serverUpdateNetworkCharacterInt no longer reads NetworkCharacterData.buffer; not patched");
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched ServerPlayerDB.serverUpdateNetworkCharacterInt: skip save when buffer is null (keep previous row)");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch ServerPlayerDB: " + error);
                return null;
            }
        }

        private static final Set<String> BOSS_METHODS = Set.of("knockDown()Z",
            "takeDCDamage(FLzombie/inventory/types/HandWeapon;Lzombie/characters/IsoGameCharacter;Z)V",
            "shoveFlinch(Lzombie/characters/IsoGameCharacter;)V");

        private byte[] transformBosses(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = loader == null ? ClassFile.of() : ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                    ClassHierarchyResolver.ofResourceParsing(loader).orElse(ClassHierarchyResolver.defaultResolver())));
                ClassModel target = classFile.parse(bytes);
                int[] matches = new int[5];
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && BOSS_METHODS.contains(method.methodName().stringValue() + method.methodType().stringValue())) {
                        String name = method.methodName().stringValue();
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new BossToughnessTransform(name, matches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != 2 || matches[1] < 1 || matches[2] != 2 || matches[3] != 1 || matches[4] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected REZed shape: " + java.util.Arrays.toString(matches)
                        + "; Resident Evil bosses are not made tougher");
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched REZed: Resident Evil bosses limit melee hits, flinches and falls");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] REZed not patched, Resident Evil bosses are not made tougher: " + error);
                return null;
            }
        }

        private byte[] transformGridSquare(ClassLoader loader, byte[] bytes) {
            try {
                // IsoGridSquare itself is being loaded right now: read class files for the hierarchy, do not load.
                ClassFile classFile = loader == null ? ClassFile.of() : ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                    ClassHierarchyResolver.ofResourceParsing(loader).orElse(ClassHierarchyResolver.defaultResolver())));
                ClassModel target = classFile.parse(bytes);
                int[] matches = {0, 0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method && method.methodType().equalsString("()Z")
                        && (method.methodName().equalsString("haveElectricity") || method.methodName().equalsString("isNoPower"))) {
                        boolean answer = method.methodName().equalsString("haveElectricity");
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new MainsTransform(matches, answer))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != 1 || matches[1] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected IsoGridSquare shape: haveElectricity=" + matches[0]
                        + " isNoPower=" + matches[1] + "; mains power stays in map rooms only");
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched IsoGridSquare: mains power on every square while the town has power");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch IsoGridSquare: " + error);
                return null;
            }
        }

        private byte[] transformStairView(ClassLoader loader, String className, byte[] bytes) {
            String shortName = className.substring(className.lastIndexOf('/') + 1);
            try {
                ClassFile classFile = loader == null ? ClassFile.of() : ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                    ClassHierarchyResolver.ofResourceParsing(loader).orElse(ClassHierarchyResolver.defaultResolver())));
                ClassModel target = classFile.parse(bytes);
                Map<String, Hook> hooks = STAIR_HOOKS.get(className);
                int[] matches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    Hook hook = element instanceof MethodModel method
                        ? hooks.get(method.methodName().stringValue() + method.methodType().stringValue()) : null;
                    if (hook == null) {
                        builder.with(element);
                        return;
                    }
                    MethodModel method = (MethodModel) element;
                    boolean self = hook.enterDesc() != null && hook.enterDesc().startsWith("(L" + className + ";");
                    int firstSlot = self || method.flags().has(java.lang.reflect.AccessFlag.STATIC) ? 0 : 1;
                    builder.transformMethod(method, MethodTransform.transformingCode(
                        CodeTransform.ofStateful(() -> new HookTransform(hook, firstSlot, matches))));
                });
                if (matches[0] != hooks.size()) {
                    if (className.equals(PZOPT_TORCH)) {
                        MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected TorchSource shape: the torch of PZ Optimization rises early on the stairs");
                        return null;
                    }
                    MyZombieTweaksRuntime.stairViewBroken = true;
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected " + shortName + " shape: " + matches[0] + " of " + hooks.size()
                        + " methods; the next floor is not shown from the stairs");
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched " + shortName + ": stair view (" + matches[0] + " hooks)");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.stairViewBroken |= !className.equals(PZOPT_TORCH);
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] " + shortName + " not patched, "
                    + (className.equals(PZOPT_TORCH) ? "the torch of PZ Optimization rises early on the stairs: " : "the next floor is not shown from the stairs: ") + error);
                return null;
            }
        }

        private byte[] transformMapLoader(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = loader == null ? ClassFile.of() : ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                    ClassHierarchyResolver.ofResourceParsing(loader).orElse(ClassHierarchyResolver.defaultResolver())));
                ClassModel target = classFile.parse(bytes);
                int[] matches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method && method.methodName().equalsString("loadCell")
                        && method.methodType().equalsString("(Lzombie/iso/MapFiles;II)V")) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new RoomAlignTransform(matches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected map loader shape: " + matches[0]
                        + " room bounds; the rooms of the Anruisi base stay as on the map");
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched the map loader: rooms of the Anruisi base follow the saved house");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch the map loader: " + error);
                return null;
            }
        }

        private byte[] transformCombatManager(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = classFileFor(loader);
                ClassModel target = classFile.parse(bytes);
                int[] matches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && method.methodName().equalsString("DoSwingCollisionBoneCheck")
                        && method.methodType().equalsString("(Lzombie/characters/IsoGameCharacter;Lzombie/inventory/types/HandWeapon;Lzombie/characters/IsoGameCharacter;IF)I")) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new MissingBoneTransform(matches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Expected 1 match in CombatManager.DoSwingCollisionBoneCheck, found " + matches[0]);
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched CombatManager.DoSwingCollisionBoneCheck: missing bone guard");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch CombatManager: " + error);
                return null;
            }
        }

        private byte[] transformPlayer(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = classFileFor(loader);
                ClassModel target = classFile.parse(bytes);
                int[] matches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && method.methodName().equalsString("checkCanSeeClient")
                        && method.methodType().equalsString("(Lzombie/characters/IsoPlayer;)Z")) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new CanSeeGuardTransform(matches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Expected 1 match in IsoPlayer.checkCanSeeClient(IsoPlayer), found " + matches[0]);
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched IsoPlayer.checkCanSeeClient(IsoPlayer): null-sprite NPE guard");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch IsoPlayer: " + error);
                return null;
            }
        }

        private byte[] transformBodyDamage(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = classFileFor(loader);
                ClassModel target = classFile.parse(bytes);
                int[] matches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && method.methodName().equalsString("UpdateStrength")
                        && method.methodType().equalsString("()V")) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new PlayerWeightTransform(matches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Expected 1 match in BodyDamage.UpdateStrength, found " + matches[0]);
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched BodyDamage.UpdateStrength: player carry x" + MULTIPLIER);
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch BodyDamage: " + error);
                return null;
            }
        }

        private byte[] transformContainer(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = classFileFor(loader);
                ClassModel target = classFile.parse(bytes);
                int[] capMatches = {0};
                int[] contentsMatches = {0};
                int[] capWeightMatches = {0};
                int[] mutatorMatches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method) {
                        String name = method.methodName().stringValue();
                        String desc = method.methodType().stringValue();
                        String sig = name + desc;
                        if ("getCapacity".equals(name) && "()I".equals(desc)) {
                            builder.transformMethod(method, MethodTransform.transformingCode(
                                CodeTransform.ofStateful(() -> new PlayerCapacityTransform(capMatches))));
                        } else if ("getContentsWeight".equals(name) && "()F".equals(desc)) {
                            builder.transformMethod(method, MethodTransform.transformingCode(
                                CodeTransform.ofStateful(() -> new ContentsWeightCacheTransform(contentsMatches))));
                        } else if ("getCapacityWeight".equals(name) && "()F".equals(desc)) {
                            builder.transformMethod(method, MethodTransform.transformingCode(
                                CodeTransform.ofStateful(() -> new CapacityWeightCacheTransform(capWeightMatches))));
                        } else if (CONTAINER_MUTATORS.contains(sig)) {
                            builder.transformMethod(method, MethodTransform.transformingCode(
                                CodeTransform.ofStateful(() -> new ContainerInvalidateTransform(mutatorMatches))));
                        } else {
                            builder.with(element);
                        }
                    } else {
                        builder.with(element);
                    }
                });
                if (capMatches[0] != 1 || contentsMatches[0] != 1 || capWeightMatches[0] != 2) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected ItemContainer matches: cap=" + capMatches[0]
                        + " contents=" + contentsMatches[0]
                        + " capWeight=" + capWeightMatches[0]
                        + " mutators=" + mutatorMatches[0]);
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched ItemContainer.getCapacity: player pickups use carry threshold");
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched ItemContainer: weight cache (ttl="
                    + MyZombieTweaksRuntime.getWeightTtlMs() + "ms, capHooks=" + capWeightMatches[0]
                    + ", mutatorHooks=" + mutatorMatches[0] + ")");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch ItemContainer: " + error);
                return null;
            }
        }

        private byte[] transformInventoryItem(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = classFileFor(loader);
                ClassModel target = classFile.parse(bytes);
                int[] mutatorMatches = {0};
                int[] favMatches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method) {
                        String name = method.methodName().stringValue();
                        String desc = method.methodType().stringValue();
                        String sig = name + desc;
                        if (ITEM_WEIGHT_MUTATORS.contains(sig)) {
                            builder.transformMethod(method, MethodTransform.transformingCode(
                                CodeTransform.ofStateful(() -> new ItemContainerInvalidateTransform(mutatorMatches))));
                        } else if ("isFavouriteRecipeInput".equals(name) && "(Lzombie/characters/IsoPlayer;)Z".equals(desc)) {
                            builder.transformMethod(method, MethodTransform.transformingCode(
                                CodeTransform.ofStateful(() -> new FavRecipeCacheTransform(favMatches))));
                        } else {
                            builder.with(element);
                        }
                    } else {
                        builder.with(element);
                    }
                });
                if (favMatches[0] != 1 || mutatorMatches[0] != ITEM_WEIGHT_MUTATORS.size()) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected InventoryItem matches: fav=" + favMatches[0]
                        + " mutators=" + mutatorMatches[0]);
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched InventoryItem: weight invalidation ("
                    + mutatorMatches[0] + " hooks) + fav-recipe cache (ttl="
                    + MyZombieTweaksRuntime.getFavTtlMs() + "ms)");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch InventoryItem: " + error);
                return null;
            }
        }

        private byte[] transformItemNames(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = classFileFor(loader);
                ClassModel target = classFile.parse(bytes);
                int[] setMatches = {0};
                int[] loadMatches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && method.methodName().equalsString("setName")
                        && method.methodType().equalsString("(Ljava/lang/String;)V")) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new SetNameTransform(setMatches))));
                    } else if (element instanceof MethodModel method
                        && method.methodName().equalsString("load")
                        && method.methodType().equalsString("(Ljava/nio/ByteBuffer;I)V")) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new LoadNameTransform(loadMatches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (setMatches[0] != 1 || loadMatches[0] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected InventoryItem name hooks: setName=" + setMatches[0]
                        + " load=" + loadMatches[0]);
                    return null;
                }
                MyZombieTweaksRuntime.noteNameHooksInstalled();
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched InventoryItem: names localized on setName/load (client only)");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch InventoryItem names: " + error);
                return null;
            }
        }

        private byte[] transformLuaManager(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = classFileFor(loader);
                ClassModel target = classFile.parse(bytes);
                int[] matches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && method.methodName().equalsString("init")
                        && method.methodType().equalsString("()V")) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new LuaInitTransform(matches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Expected 1 match in LuaManager.init(), found " + matches[0]);
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched LuaManager.init: MZTNative bridge (client only)");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch LuaManager: " + error);
                return null;
            }
        }

        private byte[] transformContainerId(ClassLoader loader, byte[] bytes) {
            try {
                ClassFile classFile = classFileFor(loader);
                ClassModel target = classFile.parse(bytes);
                int[] invMatches = {0};
                int[] worldMatches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && method.methodName().equalsString("findObject")
                        && method.methodType().equalsString("()V")) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> new ContainerIdFindObjectTransform(invMatches, worldMatches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (invMatches[0] != 1 || worldMatches[0] != 1) {
                    MyZombieTweaksRuntime.warn("[MyZombieTweaks] Unexpected ContainerID.findObject matches: inv="
                        + invMatches[0] + " world=" + worldMatches[0]);
                    return null;
                }
                MyZombieTweaksRuntime.say("[MyZombieTweaks] Patched ContainerID.findObject: client bag fallback + remote player error suppression");
                return patched;
            } catch (RuntimeException error) {
                MyZombieTweaksRuntime.warn("[MyZombieTweaks] Could not patch ContainerID: " + error);
                return null;
            }
        }
    }
}
