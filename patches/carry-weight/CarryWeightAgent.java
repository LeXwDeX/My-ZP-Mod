import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassModel;
import java.lang.classfile.CodeTransform;
import java.lang.classfile.CodeBuilder;
import java.lang.classfile.CodeElement;
import java.lang.classfile.Instruction;
import java.lang.classfile.MethodModel;
import java.lang.classfile.MethodTransform;
import java.lang.classfile.Opcode;
import java.lang.classfile.instruction.InvokeInstruction;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.security.ProtectionDomain;

public final class CarryWeightAgent {
    private static final String TARGET = "zombie/characters/BodyDamage/BodyDamage";
    private static final String CHARACTER = "zombie/characters/IsoGameCharacter";
    private static final String PLAYER = "zombie/characters/IsoPlayer";
    private static final double MULTIPLIER = 1.5;

    private CarryWeightAgent() {
    }

    public static void premain(String args, Instrumentation instrumentation) {
        instrumentation.addTransformer(new Transformer(), true);
        for (Class<?> loaded : instrumentation.getAllLoadedClasses()) {
            if (loaded.getName().equals(TARGET.replace('/', '.'))) {
                try {
                    instrumentation.retransformClasses(loaded);
                } catch (Exception error) {
                    System.err.println("[CarryWeightAgent] Could not retransform BodyDamage: " + error);
                }
                break;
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
                    code.i2d().ldc(MULTIPLIER).dmul().ldc(0.5).dadd().d2i();
                    matches[0]++;
                }
                thirdPrevious = secondPrevious;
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
            if (!TARGET.equals(className)) {
                return null;
            }

            try {
                ClassFile classFile = ClassFile.of();
                ClassModel bodyDamage = classFile.parse(bytes);
                int[] matches = {0};
                byte[] patched = classFile.transformClass(bodyDamage, (builder, element) -> {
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
                    System.err.println("[CarryWeightAgent] Expected one player weight write, found " + matches[0]);
                    return null;
                }
                System.out.println("[CarryWeightAgent] Patched BodyDamage.UpdateStrength: player carry x1.5");
                return patched;
            } catch (RuntimeException error) {
                System.err.println("[CarryWeightAgent] Could not patch BodyDamage: " + error);
                return null;
            }
        }
    }
}
