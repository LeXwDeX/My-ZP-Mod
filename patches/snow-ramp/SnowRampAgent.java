import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassHierarchyResolver;
import java.lang.classfile.ClassModel;
import java.lang.classfile.CodeBuilder;
import java.lang.classfile.CodeElement;
import java.lang.classfile.CodeTransform;
import java.lang.classfile.MethodModel;
import java.lang.classfile.MethodTransform;
import java.lang.classfile.Opcode;
import java.lang.classfile.instruction.FieldInstruction;
import java.lang.classfile.instruction.InvokeInstruction;
import java.lang.classfile.instruction.ReturnInstruction;
import java.lang.constant.ClassDesc;
import java.lang.constant.ConstantDescs;
import java.lang.constant.MethodTypeDesc;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.security.ProtectionDomain;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Server-side SnowRampAgent: new ground snow builds up over the game hour instead of appearing at the hour change.
 *
 * Vanilla (42.23.0) ClimateManager.updateSnow adds the hour's snowfall to snowStrength at the hour change and sets
 * snowFracNow = min(1, snowStrength / 7.5) in one go. Clients draw the snowFracNow the server sends every ten game
 * minutes, so the whole ground changes look once an hour. This agent runs at the end of updateSnow and walks
 * snowFracNow up to that value in five steps, at minutes 10, 20, 30, 40 and 50. The clients need no change.
 *
 * Decreases stay as vanilla sets them (ImmersiveSnow stages the melt on its own), and snowStrength, the real amount
 * of snow, is never touched. The first update after a server start always counts as an hour change (lastHourStamp is
 * not saved), so the cover loaded from the save is noted at the start of updateSnow, before vanilla replaces it: a
 * restart in the middle of a build-up carries on from there.
 */
public final class SnowRampAgent {
    private static final String TARGET = "zombie/iso/weather/ClimateManager";
    private static final int KNOWN_RETURNS = 3; // MP client, forced snow, normal end

    private static final List<String> NEEDED_IN_UPDATE_SNOW = List.of(
        "GETFIELD " + TARGET + ".snowFracNow F",
        "PUTFIELD " + TARGET + ".snowFracNow F",
        "GETFIELD " + TARGET + ".tickIsHourChange Z",
        "GETSTATIC zombie/iso/IsoWorld.instance Lzombie/iso/IsoWorld;",
        "GETFIELD zombie/iso/IsoWorld.currentCell Lzombie/iso/IsoCell;",
        "INVOKEVIRTUAL zombie/iso/IsoCell.setSnowTarget (I)V");
    private static final List<String> NEEDED_IN_CLASS = List.of(
        "GETFIELD " + TARGET + ".gt Lzombie/GameTime;",
        "INVOKEVIRTUAL zombie/GameTime.getMinutes ()I");

    private static final ClassDesc CLIMATE = ClassDesc.of("zombie.iso.weather.ClimateManager");
    private static final ClassDesc GAME_TIME = ClassDesc.of("zombie.GameTime");
    private static final ClassDesc WORLD = ClassDesc.of("zombie.iso.IsoWorld");
    private static final ClassDesc CELL = ClassDesc.of("zombie.iso.IsoCell");
    private static final ClassDesc SELF = ClassDesc.of("SnowRampAgent");

    static final int SLOTS_PER_HOUR = 6;
    static final float MIN_STEP = 0.02f; // a small change takes fewer steps: each one redraws the whole ground

    // updateSnow only runs on the server's main thread
    private static float shown = Float.NaN; // the cover after the last update
    private static float full;              // the cover vanilla set, reached at :50
    private static int lastSlot = -1;
    private static boolean changed;

    private SnowRampAgent() {
    }

    public static void premain(String args, Instrumentation inst) {
        System.out.println("[SnowRampAgent] premain: installing ClimateManager transformer");
        inst.addTransformer(new Transformer());
    }

    /** Start of updateSnow: on the first one, the cover loaded from the save. */
    public static void before(float cover) {
        if (Float.isNaN(shown)) {
            shown = cover;
        }
    }

    /** The cover to show now. cover: snowFracNow as vanilla left it (at the hour change the full new value). */
    public static float next(float cover, boolean hourChange, int minute) {
        int slot = minute / (60 / SLOTS_PER_HOUR);
        float now = cover;
        if (hourChange) {
            full = cover;
            if (shown < cover) {
                now = shown;
            }
            lastSlot = 0;
        } else if (cover != shown) {
            full = cover; // set by something else, such as forced snow turned off: taken as it is
        }
        if (slot != lastSlot) {
            lastSlot = slot;
            if (slot > 0 && now < full) {
                int left = SLOTS_PER_HOUR - slot;
                float step = Math.max((full - now) / left, MIN_STEP);
                now = left <= 1 ? full : Math.min(full, now + step);
            }
        }
        changed = now != cover;
        shown = now;
        return now;
    }

    /** Whether the last next() differs from what vanilla left, so the cell's snow target has to follow. */
    public static boolean changed() {
        return changed;
    }

    static void reset() {
        shown = Float.NaN;
        full = 0f;
        lastSlot = -1;
        changed = false;
    }

    private static final class RampTransform implements CodeTransform {
        private int returns;

        @Override
        public void atStart(CodeBuilder code) {
            code.aload(0).getfield(CLIMATE, "snowFracNow", ConstantDescs.CD_float)
                .invokestatic(SELF, "before", MethodTypeDesc.of(ConstantDescs.CD_void, ConstantDescs.CD_float));
        }

        @Override
        public void accept(CodeBuilder code, CodeElement element) {
            if (element instanceof ReturnInstruction && ++returns == KNOWN_RETURNS) {
                code.aload(0)
                    .aload(0).getfield(CLIMATE, "snowFracNow", ConstantDescs.CD_float)
                    .aload(0).getfield(CLIMATE, "tickIsHourChange", ConstantDescs.CD_boolean)
                    .aload(0).getfield(CLIMATE, "gt", GAME_TIME)
                    .invokevirtual(GAME_TIME, "getMinutes", MethodTypeDesc.of(ConstantDescs.CD_int))
                    .invokestatic(SELF, "next", MethodTypeDesc.of(ConstantDescs.CD_float,
                        ConstantDescs.CD_float, ConstantDescs.CD_boolean, ConstantDescs.CD_int))
                    .putfield(CLIMATE, "snowFracNow", ConstantDescs.CD_float)
                    .invokestatic(SELF, "changed", MethodTypeDesc.of(ConstantDescs.CD_boolean))
                    .ifThen(then -> then
                        .getstatic(WORLD, "instance", WORLD)
                        .getfield(WORLD, "currentCell", CELL)
                        .aload(0).getfield(CLIMATE, "snowFracNow", ConstantDescs.CD_float)
                        .loadConstant(100.0f).fmul().f2i()
                        .invokevirtual(CELL, "setSnowTarget", MethodTypeDesc.of(ConstantDescs.CD_void, ConstantDescs.CD_int)));
            }
            code.with(element);
        }
    }

    static final class Transformer implements ClassFileTransformer {
        @Override
        public byte[] transform(Module module, ClassLoader loader, String className,
                                Class<?> classBeingRedefined, ProtectionDomain protectionDomain, byte[] bytes) {
            if (!TARGET.equals(className)) {
                return null;
            }
            try {
                ClassFile classFile = loader == null ? ClassFile.of()
                    : ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(ClassHierarchyResolver.ofClassLoading(loader)));
                ClassModel target = classFile.parse(bytes);
                String problem = problem(target);
                if (problem != null) {
                    System.err.println("[SnowRampAgent] ClimateManager left unchanged: " + problem);
                    return null;
                }
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method && isUpdateSnow(method)) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(RampTransform::new)));
                    } else {
                        builder.with(element);
                    }
                });
                System.out.println("[SnowRampAgent] Patched ClimateManager.updateSnow: new snow builds up over the hour");
                return patched;
            } catch (RuntimeException | LinkageError error) {
                System.err.println("[SnowRampAgent] ClimateManager left unchanged: " + error);
                return null;
            }
        }

        private static boolean isUpdateSnow(MethodModel method) {
            return method.methodName().equalsString("updateSnow") && method.methodType().equalsString("()V");
        }

        /**
         * Null for the known shape, else what is different. Every field and method the added code uses must already
         * be used by the class itself with the same owner, name and type, so the patch cannot fail to link later.
         */
        private static String problem(ClassModel target) {
            Set<String> snow = new HashSet<>();
            Set<String> all = new HashSet<>();
            for (MethodModel method : target.methods()) {
                method.code().ifPresent(code -> code.forEach(element -> {
                    String ref = switch (element) {
                        case FieldInstruction f -> f.opcode() + " " + f.owner().asInternalName() + "." + f.name().stringValue() + " " + f.type().stringValue();
                        case InvokeInstruction i -> i.opcode() + " " + i.owner().asInternalName() + "." + i.name().stringValue() + " " + i.type().stringValue();
                        default -> null;
                    };
                    if (ref != null) {
                        all.add(ref);
                        if (isUpdateSnow(method)) {
                            snow.add(ref);
                        }
                    }
                }));
            }
            for (String ref : NEEDED_IN_UPDATE_SNOW) {
                if (!snow.contains(ref)) {
                    return "updateSnow() has no " + ref;
                }
            }
            for (String ref : NEEDED_IN_CLASS) {
                if (!all.contains(ref)) {
                    return "no " + ref;
                }
            }
            List<MethodModel> methods = target.methods().stream().filter(Transformer::isUpdateSnow).toList();
            if (methods.size() != 1 || methods.get(0).code().isEmpty()) {
                return "no updateSnow()";
            }
            long returns = 0;
            CodeElement last = null;
            for (CodeElement element : methods.get(0).code().get()) {
                if (element instanceof ReturnInstruction) {
                    returns++;
                }
                if (element instanceof java.lang.classfile.Instruction) {
                    last = element;
                }
            }
            if (returns != KNOWN_RETURNS || !(last instanceof ReturnInstruction ret && ret.opcode() == Opcode.RETURN)) {
                return "updateSnow() has " + returns + " returns, expected " + KNOWN_RETURNS;
            }
            return null;
        }
    }
}
