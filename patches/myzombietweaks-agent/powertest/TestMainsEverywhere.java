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
 * Every square has mains power while the town has power (jar 1.2.11).
 * Usage: java -cp AGENT:TEST:STUBS TestMainsEverywhere STUB_DIR [GAME_JAR] - with the game jar the real class is patched and verified.
 */
public final class TestMainsEverywhere {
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
        ClassLoader app = TestMainsEverywhere.class.getClassLoader();
        byte[] patched = transform(app, Files.readAllBytes(stubs.resolve(NAME + ".class")));
        check("stub patched", patched != null);
        Class<?> square = new ClassLoader(app) {
            Class<?> make() { return defineClass("zombie.iso.IsoGridSquare", patched, 0, patched.length); }
        }.make();
        Method have = square.getMethod("haveElectricity"), none = square.getMethod("isNoPower"), grid = square.getMethod("hasGridPower");
        Object open = square.getConstructor().newInstance(), derelict = square.getConstructor().newInstance();
        square.getField("noPower").setBoolean(derelict, true);
        for (Object s : new Object[] {open, derelict}) {
            check("powered", (Boolean) have.invoke(s));
            check("no dead zone", !(Boolean) none.invoke(s));
            check("grid power", (Boolean) grid.invoke(s));
        }
        var town = Class.forName("zombie.SandboxOptions").getField("grid");
        town.setBoolean(null, false);
        check("the answer is kept for a moment", (Boolean) have.invoke(open));
        Thread.sleep(1100);
        check("off when the town has no power", !(Boolean) have.invoke(open) && !(Boolean) grid.invoke(open));
        check("the game's own rule applies then", (Boolean) none.invoke(derelict) && !(Boolean) none.invoke(open));
        square.getField("generator").setBoolean(open, true);
        check("a generator works as before", (Boolean) have.invoke(open));
        Class.forName("zombie.SandboxOptions").getField("broken").setBoolean(null, true);
        Thread.sleep(1100);
        check("an error falls back to the game's rule", !(Boolean) have.invoke(derelict));
        Class.forName("zombie.SandboxOptions").getField("broken").setBoolean(null, false);
        town.setBoolean(null, true);
        Thread.sleep(1100);
        check("and is not final", (Boolean) have.invoke(derelict));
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
        System.out.println("Mains patch tests passed");
    }
}
