import java.lang.reflect.Constructor;
import java.lang.reflect.Method;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.ProtectionDomain;
import java.util.LinkedHashMap;
import java.util.Map;

/** Offline harness for NutritionScaleAgent. */
public final class TestNutritionScale {
    private static final float[] OLD_VALUES = {0.0035f, 0.00113f, 0.00086f, 0.016f, 0.13f, 0.003f};

    public static void main(String[] args) throws Exception {
        byte[] input = Files.readAllBytes(Path.of(args[0]));
        System.out.println("input size=" + input.length);
        for (float value : OLD_VALUES) {
            System.out.println("input " + value + "f count=" + count(input, floatBytes(value)));
        }

        Class<?> transformerClass = Class.forName("NutritionScaleAgent$Transformer");
        Constructor<?> ctor = transformerClass.getDeclaredConstructor(Map.class);
        ctor.setAccessible(true);
        Map<Float, Float> replacements = new LinkedHashMap<>();
        for (float value : OLD_VALUES) {
            replacements.put(value, value * 0.05f);
        }
        Object transformer = ctor.newInstance(replacements);
        Method transform = transformerClass.getMethod("transform",
            Module.class, ClassLoader.class, String.class, Class.class,
            ProtectionDomain.class, byte[].class);
        transform.setAccessible(true);

        byte[] output = (byte[]) transform.invoke(transformer,
            null, null, "zombie/characters/BodyDamage/Nutrition", null, null, input);
        if (output == null) {
            throw new IllegalStateException("transformer returned null");
        }
        System.out.println("output size=" + output.length);
        for (float value : OLD_VALUES) {
            byte[] oldBytes = floatBytes(value);
            byte[] newBytes = floatBytes(value * 0.05f);
            int oldCount = count(output, oldBytes);
            int newCount = count(output, newBytes);
            System.out.println("output " + value + "f old=" + oldCount + " new=" + newCount);
            if (oldCount != 0 || newCount != 1) {
                throw new IllegalStateException("unexpected transform for " + value);
            }
        }
        if (java.util.Arrays.equals(input, output)) {
            throw new IllegalStateException("class was not changed");
        }
        Files.write(Path.of(args[1]), output);
        System.out.println("TEST_OK");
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