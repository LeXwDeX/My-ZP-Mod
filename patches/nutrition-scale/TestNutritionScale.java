import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.lang.reflect.Proxy;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.concurrent.atomic.AtomicReference;

/** Offline harness for NutritionScaleAgent. */
public final class TestNutritionScale {
    private static final float[] OLD_VALUES = {0.0035f, 0.00113f, 0.00086f, 0.016f, 0.13f, 0.003f};

    public static void main(String[] args) throws Exception {
        byte[] input = Files.readAllBytes(Path.of(args[0]));
        byte[] baseline = transform(input, null);
        byte[] faster = transform(input, "0.10");
        for (int i = 0; i < OLD_VALUES.length; i++) {
            float rate = OLD_VALUES[i];
            float baselineRate = rate * 0.05f;
            float expectedRate = i < 3 ? baselineRate : baselineRate * 2;
            if (count(baseline, floatBytes(baselineRate)) != 1
                    || count(faster, floatBytes(expectedRate)) != 1
                    || count(faster, floatBytes(rate)) != 0) {
                throw new AssertionError("unexpected transform for " + rate);
            }
        }
        if (Arrays.equals(baseline, faster) || createTransformer("1.01") != null) {
            throw new AssertionError("calorie override or range check failed");
        }
        Files.write(Path.of(args[1]), faster);
        System.out.println("TEST_OK: three calorie rates doubled; three macronutrient rates unchanged");
    }

    private static byte[] transform(byte[] input, String calorieScale) throws Exception {
        ClassFileTransformer transformer = createTransformer(calorieScale);
        if (transformer == null) {
            throw new AssertionError("transformer was not installed");
        }
        byte[] output = transformer.transform(null, null, "zombie/characters/BodyDamage/Nutrition",
            null, null, input);
        if (output == null || input.length != output.length) {
            throw new AssertionError("unexpected transformed class size");
        }
        return output;
    }

    private static ClassFileTransformer createTransformer(String calorieScale) {
        System.setProperty("tsc.nutritionScale", "0.05");
        if (calorieScale == null) {
            System.clearProperty("tsc.calorieScale");
        } else {
            System.setProperty("tsc.calorieScale", calorieScale);
        }
        AtomicReference<ClassFileTransformer> installed = new AtomicReference<>();
        Instrumentation instrumentation = (Instrumentation) Proxy.newProxyInstance(
            Instrumentation.class.getClassLoader(), new Class<?>[] { Instrumentation.class },
            (proxy, method, args) -> {
                return switch (method.getName()) {
                    case "addTransformer" -> {
                        installed.set((ClassFileTransformer) args[0]);
                        yield null;
                    }
                    case "getAllLoadedClasses" -> new Class<?>[0];
                    default -> throw new UnsupportedOperationException(method.getName());
                };
            });
        NutritionScaleAgent.premain(null, instrumentation);
        return installed.get();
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

    private static int count(byte[] data, byte[] needle) {
        int n = 0;
        outer:
        for (int i = 0; i <= data.length - needle.length; i++) {
            for (int j = 0; j < needle.length; j++) {
                if (data[i + j] != needle[j]) {
                    continue outer;
                }
            }
            n++;
        }
        return n;
    }
}