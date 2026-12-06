import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassModel;
import java.lang.classfile.CodeTransform;
import java.lang.classfile.CodeBuilder;
import java.lang.classfile.CodeElement;
import java.lang.classfile.Instruction;
import java.lang.classfile.MethodModel;
import java.lang.classfile.MethodTransform;
import java.lang.classfile.Opcode;
import java.lang.classfile.instruction.ConstantInstruction;
import java.lang.classfile.instruction.InvokeInstruction;
import java.lang.constant.ClassDesc;
import java.lang.constant.MethodTypeDesc;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.security.ProtectionDomain;

public final class CarryWeightAgent {
    private static final String BODY_DAMAGE = "zombie/characters/BodyDamage/BodyDamage";
    private static final String CHARACTER = "zombie/characters/IsoGameCharacter";
    private static final String PLAYER = "zombie/characters/IsoPlayer";
    private static final String CONTAINER = "zombie/inventory/ItemContainer";
    private static final ClassDesc CONTAINER_TYPE = ClassDesc.of("zombie.inventory.ItemContainer");
    private static final ClassDesc PLAYER_TYPE = ClassDesc.of("zombie.characters.IsoPlayer");
    private static final ClassDesc OBJECT_TYPE = ClassDesc.of("zombie.iso.IsoObject");
    private static final int MULTIPLIER = 12;

    private CarryWeightAgent() {
    }

    public static void premain(String args, Instrumentation instrumentation) {
        instrumentation.addTransformer(new Transformer(), true);
        for (Class<?> loaded : instrumentation.getAllLoadedClasses()) {
            String name = loaded.getName().replace('.', '/');
            if (BODY_DAMAGE.equals(name) || CONTAINER.equals(name)) {
                try {
                    instrumentation.retransformClasses(loaded);
                } catch (Exception error) {
                    System.err.println("[CarryWeightAgent] Could not retransform " + name + ": " + error);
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
                // Vanilla applies the player's trait delta, casts to int, then writes the result.
                // Match this write only. The earlier base/condition and zero-clamp writes stay intact.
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
                // This is the fallback return after Math.min(capacity, 100). Bags and vehicles
                // have their own earlier returns. Raise the fallback only for player inventories.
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

    private static final class Transformer implements ClassFileTransformer {
        @Override
        public byte[] transform(Module module, ClassLoader loader, String className,
                                Class<?> redefined, ProtectionDomain domain, byte[] bytes) {
            boolean weight = BODY_DAMAGE.equals(className);
            if (!weight && !CONTAINER.equals(className)) {
                return null;
            }

            try {
                ClassFile classFile = ClassFile.of();
                ClassModel target = classFile.parse(bytes);
                String methodName = weight ? "UpdateStrength" : "getCapacity";
                String descriptor = weight ? "()V" : "()I";
                int[] matches = {0};
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method
                        && method.methodName().equalsString(methodName)
                        && method.methodType().equalsString(descriptor)) {
                        builder.transformMethod(method, MethodTransform.transformingCode(
                            CodeTransform.ofStateful(() -> weight
                                ? new PlayerWeightTransform(matches) : new PlayerCapacityTransform(matches))));
                    } else {
                        builder.with(element);
                    }
                });
                if (matches[0] != 1) {
                    System.err.println("[CarryWeightAgent] Expected one match in " + methodName + ", found " + matches[0]);
                    return null;
                }
                System.out.println(weight
                    ? "[CarryWeightAgent] Patched BodyDamage.UpdateStrength: player carry x" + MULTIPLIER
                    : "[CarryWeightAgent] Patched ItemContainer.getCapacity: player pickups use carry threshold");
                return patched;
            } catch (RuntimeException error) {
                System.err.println("[CarryWeightAgent] Could not patch " + className + ": " + error);
                return null;
            }
        }
    }
}
