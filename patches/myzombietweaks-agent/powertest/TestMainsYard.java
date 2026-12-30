import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassHierarchyResolver;
import java.lang.constant.ClassDesc;
import java.lang.reflect.Constructor;
import java.lang.reflect.Method;
import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/**
 * The fenced yard of the Anruisi army base has mains power (jar 1.2.8).
 * Usage: java -cp AGENT:TEST:STUBS TestMainsYard STUB_DIR [GAME_JAR] - with the game jar the real class is patched and verified.
 */
public final class TestMainsYard {
    private static final String NAME = "zombie/iso/IsoGridSquare";

    private static void check(String name, boolean ok) {
        if (!ok) throw new AssertionError(name);
    }

    private static byte[] transform(ClassLoader loader, byte[] bytes) throws Exception {
        Constructor<?> ctor = Class.forName("MyZombieTweaksAgent$Transformer").getDeclaredConstructor();
        ctor.setAccessible(true);
        Object transformer = ctor.newInstance();
        Method m = transformer.getClass().getMethod("transform", Module.class, ClassLoader.class, String.class, Class.class,
            java.security.ProtectionDomain.class, byte[].class);
        m.setAccessible(true);
        return (byte[]) m.invoke(transformer, null, loader, NAME, null, null, bytes);
    }

    public static void main(String[] args) throws Exception {
        Path stubs = Path.of(args[0]);
        ClassLoader app = TestMainsYard.class.getClassLoader();
        byte[] patched = transform(app, Files.readAllBytes(stubs.resolve(NAME + ".class")));
        check("stub patched", patched != null);
        Class<?> square = new ClassLoader(app) {
            Class<?> make() { return defineClass("zombie.iso.IsoGridSquare", patched, 0, patched.length); }
        }.make();
        Method have = square.getMethod("haveElectricity");
        java.util.function.Function<int[], Object> at = p -> {
            try {
                return square.getConstructor(int.class, int.class, int.class).newInstance(p[0], p[1], p[2]);
            } catch (ReflectiveOperationException error) {
                throw new AssertionError(error);
            }
        };
        for (int[] p : new int[][] {{12339, 11653, 0}, {12338, 11652, 0}, {12351, 11668, 0}}) check("in the yard", (Boolean) have.invoke(at.apply(p)));
        for (int[] p : new int[][] {{12337, 11653, 0}, {12352, 11660, 0}, {12339, 11651, 0}, {12339, 11669, 0}, {12339, 11653, 1}, {12339, 11653, -1}})
            check("outside it", !(Boolean) have.invoke(at.apply(p)));
        Object far = at.apply(new int[] {5, 5, 0});
        square.getField("generator").setBoolean(far, true);
        check("a generator works as before", (Boolean) have.invoke(far));
        Class.forName("zombie.SandboxOptions").getField("grid").setBoolean(null, false);
        check("off when the town has no power", !(Boolean) have.invoke(at.apply(new int[] {12339, 11653, 0})));
        check("unknown shape is left alone", transform(app, ClassFile.of().build(ClassDesc.of("zombie.iso.IsoGridSquare"), b -> { })) == null);
        check("garbage is left alone", transform(app, new byte[] {1, 2, 3}) == null);
        if (args.length > 1) {
            try (URLClassLoader jar = new URLClassLoader(new URL[] {Path.of(args[1]).toUri().toURL()}, null)) {
                byte[] real = transform(jar, jar.getResourceAsStream(NAME + ".class").readAllBytes());
                check("real class patched", real != null);
                List<?> problems = ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                    ClassHierarchyResolver.ofResourceParsing(jar).orElse(ClassHierarchyResolver.defaultResolver()))).verify(real);
                check("real class verifies: " + problems, problems.isEmpty());
                System.out.println("real class verified");
            }
        }
        System.out.println("Mains yard patch tests passed");
    }
}
