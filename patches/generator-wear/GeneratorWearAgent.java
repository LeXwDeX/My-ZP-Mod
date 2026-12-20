import java.lang.classfile.ClassFile;
import java.lang.classfile.MethodTransform;
import java.lang.classfile.instruction.LoadInstruction;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.ProtectionDomain;
import java.util.HexFormat;

public final class GeneratorWearAgent implements ClassFileTransformer {
    private static final String GENERATOR_CLASS = "zombie/iso/objects/IsoGenerator";
    private static final String SUPPORTED_CLASS_SHA256 = // IsoGenerator.class, Build 42.23.0 (bda9fe80f6)
            "38e28010df9c7e58ceb3b16cc46c8ed859bde1477154f5b9fd9507161d33e9dd";
    private static final int WEAR_ROLL_BOUND = 10_000_000;

    public static void premain(String options, Instrumentation instrumentation) {
        instrumentation.addTransformer(new GeneratorWearAgent());
    }

    @Override
    public byte[] transform(ClassLoader loader, String className, Class<?> redefinedClass,
                            ProtectionDomain domain, byte[] bytecode) {
        if (!GENERATOR_CLASS.equals(className)) return null;

        try {
            byte[] patched = patchGenerator(bytecode);
            System.out.println("[GeneratorWear] Enabled: hourly wear roll 1/" + WEAR_ROLL_BOUND);
            return patched;
        } catch (RuntimeException failure) {
            System.err.println("[GeneratorWear] Disabled: " + failure.getMessage());
            return null;
        }
    }

    static byte[] patchGenerator(byte[] bytecode) {
        if (!SUPPORTED_CLASS_SHA256.equals(sha256(bytecode))) {
            throw new IllegalArgumentException("unverified IsoGenerator class fingerprint");
        }

        ClassFile classFile = ClassFile.of();
        var generator = classFile.parse(bytecode);
        int[] replacements = {0};
        byte[] patched = classFile.transformClass(generator, java.lang.classfile.ClassTransform
                .transformingMethods(method -> method.methodName().equalsString("update")
                                && method.methodType().equalsString("()V"),
                        MethodTransform.transformingCode((builder, element) -> {
                            // In the verified build this loads the bound for the hourly wear roll.
                            if (element instanceof LoadInstruction load && load.slot() == 7) {
                                builder.ldc(WEAR_ROLL_BOUND);
                                replacements[0]++;
                            } else {
                                builder.with(element);
                            }
                        })));
        if (replacements[0] != 1) {
            throw new IllegalStateException("expected exactly one hourly wear roll to patch");
        }
        return patched;
    }

    private static String sha256(byte[] bytecode) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytecode));
        } catch (NoSuchAlgorithmException failure) {
            throw new IllegalStateException("SHA-256 unavailable", failure);
        }
    }
}
