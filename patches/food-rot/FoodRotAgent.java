import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.security.ProtectionDomain;

/**
 * Server-side FoodRotAgent.
 *
 * PZ 42.22.2 Food.getFoodRotSpeed() uses a single 0.4f constant for
 * FoodRotSpeed=5 (the slowest sandbox value). The game jar is signed, so
 * replacing Food.class on disk triggers a SHA-256 SecurityException. This
 * agent changes the same constant in memory at class-load time, after the
 * signed jar has been read, and leaves the jar untouched.
 *
 * 0.08f = 0.4f / 5, the same slow-down factor as MZTTimeScale.SLOW (checked by tools/verify_checks.py).
 *
 * The target class contains exactly one 0.4f constant. If that ever changes
 * (game build update), the agent logs and leaves the class unmodified.
 */
public final class FoodRotAgent {
    private static final byte[] OLD_0_4F = {
        (byte) 0x3e, (byte) 0xcc, (byte) 0xcc, (byte) 0xcd
    };
    private static final byte[] NEW_0_08F = {
        (byte) 0x3d, (byte) 0xa3, (byte) 0xd7, (byte) 0x0a
    };
    private static final String TARGET = "zombie/inventory/types/Food";

    private FoodRotAgent() {
    }

    public static void premain(String args, Instrumentation inst) {
        System.out.println("[FoodRotAgent] premain: installing Food transformer");
        inst.addTransformer(new Transformer());
    }

    private static final class Transformer implements ClassFileTransformer {
        @Override
        public byte[] transform(Module module, ClassLoader loader, String className,
                                Class<?> classBeingRedefined, ProtectionDomain protectionDomain,
                                byte[] classfileBuffer) {
            if (!TARGET.equals(className)) {
                return null;
            }
            int first = indexOf(classfileBuffer, OLD_0_4F, 0);
            if (first < 0) {
                System.out.println("[FoodRotAgent] Food.class: 0.4f not found; left unchanged");
                return null;
            }
            if (indexOf(classfileBuffer, OLD_0_4F, first + 1) >= 0) {
                System.out.println("[FoodRotAgent] Food.class: multiple 0.4f constants; left unchanged");
                return null;
            }
            byte[] patched = classfileBuffer.clone();
            System.arraycopy(NEW_0_08F, 0, patched, first, NEW_0_08F.length);
            System.out.println("[FoodRotAgent] Food.class: 0.4f -> 0.08f (offset " + first + ")");
            return patched;
        }
    }

    private static int indexOf(byte[] data, byte[] needle, int from) {
        outer:
        for (int i = from; i <= data.length - needle.length; i++) {
            for (int j = 0; j < needle.length; j++) {
                if (data[i + j] != needle[j]) {
                    continue outer;
                }
            }
            return i;
        }
        return -1;
    }
}
