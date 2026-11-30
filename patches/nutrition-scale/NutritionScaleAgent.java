import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.security.ProtectionDomain;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Server-side NutritionScaleAgent.
 *
 * The dedicated server owns Nutrition.update(). In B42 multiplayer,
 * Events.OnPlayerUpdate is local-player-only, so the Lua nutrition adjustment
 * in TimeScaleCompensation never runs for remote players. This agent patches
 * the six natural-drain float constants in zombie.characters.BodyDamage.Nutrition
 * at class-load time, after the signed game jar has been read.
 *
 * Default scale is 0.05, i.e. 5% of the unscaled rate (20x slower). Only
 * natural drain is changed; eating and admin stat edits use other code paths.
 *
 * Optional JVM property: -Dtsc.nutritionScale=0.05
 * The agent refuses to patch if any target constant is missing or duplicated,
 * or if the scale is outside the safe range 0.001..1.0.
 */
public final class NutritionScaleAgent {
    private static final String TARGET = "zombie/characters/BodyDamage/Nutrition";
    private static final double DEFAULT_SCALE = 0.05d;

    private static final float[] OLD_VALUES = {
        0.0035f,   // carbohydrates per game-world second
        0.00113f,  // lipids per game-world second
        0.00086f,  // proteins per game-world second
        0.016f,    // calories normal
        0.13f,     // calories exercise/sprint base
        0.003f,    // calories sleeping
    };

    private NutritionScaleAgent() {
    }

    public static void premain(String args, Instrumentation inst) {
        double scale = DEFAULT_SCALE;
        String configured = System.getProperty("tsc.nutritionScale");
        if (configured != null && !configured.isBlank()) {
            try {
                scale = Double.parseDouble(configured.trim());
            } catch (NumberFormatException e) {
                System.out.println("[NutritionScaleAgent] invalid tsc.nutritionScale=" + configured
                    + "; using default " + DEFAULT_SCALE);
            }
        }
        if (!(scale >= 0.001d && scale <= 1.0d)) {
            System.out.println("[NutritionScaleAgent] scale " + scale
                + " outside safe range 0.001..1.0; refusing to install");
            return;
        }

        Map<Float, Float> replacements = new LinkedHashMap<>();
        for (float oldValue : OLD_VALUES) {
            replacements.put(oldValue, oldValue * (float) scale);
        }

        System.out.println(String.format(
            "[NutritionScaleAgent] premain: installing transformer scale=%.6f (%s)",
            scale, scale == 0.05d ? "20x slower than unscaled" : "custom"
        ));
        Transformer transformer = new Transformer(replacements);
        inst.addTransformer(transformer, true);

        // If another agent loaded Nutrition before this premain, the initial
        // load was not seen by our transformer. Retransform the already-loaded
        // class once, so the patch cannot depend on agent argument order.
        String targetName = TARGET.replace('/', '.');
        for (Class<?> loaded : inst.getAllLoadedClasses()) {
            if (!targetName.equals(loaded.getName())) {
                continue;
            }
            if (!inst.isModifiableClass(loaded)) {
                System.out.println("[NutritionScaleAgent] " + targetName
                    + " is already loaded but not modifiable");
                return;
            }
            try {
                inst.retransformClasses(loaded);
                System.out.println("[NutritionScaleAgent] retransformed already-loaded "
                    + targetName);
            } catch (Throwable t) {
                System.out.println("[NutritionScaleAgent] retransform failed for "
                    + targetName + ": " + t);
            }
            return;
        }
    }

    private static final class Transformer implements ClassFileTransformer {
        private final Map<Float, Float> replacements;

        private Transformer(Map<Float, Float> replacements) {
            this.replacements = replacements;
        }

        @Override
        public byte[] transform(Module module, ClassLoader loader, String className,
                                Class<?> classBeingRedefined, ProtectionDomain protectionDomain,
                                byte[] classfileBuffer) {
            if (!TARGET.equals(className)) {
                return null;
            }

            byte[] patched = classfileBuffer.clone();
            int changed = 0;
            for (Map.Entry<Float, Float> entry : replacements.entrySet()) {
                byte[] oldBytes = floatBytes(entry.getKey());
                byte[] newBytes = floatBytes(entry.getValue());
                int first = indexOf(patched, oldBytes, 0);
                if (first < 0) {
                    System.out.println("[NutritionScaleAgent] " + className
                        + ": constant " + entry.getKey() + "f not found; left unchanged");
                    return null;
                }
                if (indexOf(patched, oldBytes, first + 1) >= 0) {
                    System.out.println("[NutritionScaleAgent] " + className
                        + ": constant " + entry.getKey() + "f is not unique; left unchanged");
                    return null;
                }
                System.arraycopy(newBytes, 0, patched, first, newBytes.length);
                changed++;
                System.out.println("[NutritionScaleAgent] " + className + ": "
                    + entry.getKey() + "f -> " + entry.getValue() + "f (offset " + first + ")");
            }
            System.out.println("[NutritionScaleAgent] " + className
                + ": patched " + changed + " nutrition constants");
            return patched;
        }
    }

    private static byte[] floatBytes(float value) {
        int bits = Float.floatToIntBits(value);
        return new byte[] {
            (byte) (bits >>> 24),
            (byte) (bits >>> 16),
            (byte) (bits >>> 8),
            (byte) bits
        };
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