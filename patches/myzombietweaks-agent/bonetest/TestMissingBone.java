import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassHierarchyResolver;
import java.lang.constant.ClassDesc;
import java.lang.reflect.Constructor;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/**
 * Behavior test for the CombatManager patch (jar 1.2.6).
 * Usage: TestMissingBone STUB_DIR [GAME_JAR [CombatManager.class ...]] - real classes are transformed and verified only.
 */
public final class TestMissingBone {
    private static final String NAME = "zombie/CombatManager";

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

    private static void verifyReal(ClassLoader jar, byte[] bytes, String what) throws Exception {
        byte[] patched = transform(jar, bytes);
        check(what + " patched", patched != null);
        List<?> problems = ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
            ClassHierarchyResolver.ofResourceParsing(jar).orElse(ClassHierarchyResolver.defaultResolver()))).verify(patched);
        check(what + " verifies: " + problems, problems.isEmpty());
        System.out.println("real class verified: " + what);
    }

    private static int run(ClassLoader loader, float[] bones, int bone) throws Exception {
        Class<?> person = loader.loadClass("zombie.characters.IsoGameCharacter");
        Object target = person.getConstructor().newInstance();
        Object player = person.getField("player").get(target);
        player.getClass().getField("bones").set(player, bones);
        Object manager = loader.loadClass("zombie.CombatManager").getConstructor().newInstance();
        return (Integer) manager.getClass().getMethod("check", person, int.class).invoke(manager, target, bone);
    }

    public static void main(String[] args) throws Exception {
        Path stubs = Path.of(args[0]);
        byte[] original = Files.readAllBytes(stubs.resolve(NAME + ".class"));
        try (URLClassLoader raw = new URLClassLoader(new URL[] {stubs.toUri().toURL()}, null)) {
            boolean crashed = false;
            try {
                run(raw, new float[] {0f}, -1);
            } catch (InvocationTargetException error) {
                crashed = error.getCause() instanceof ArrayIndexOutOfBoundsException;
            }
            check("the unpatched stub crashes like the game", crashed);
            byte[] patched = transform(raw, original);
            check("stub patched", patched != null);
            ClassLoader loader = new URLClassLoader(new URL[] {stubs.toUri().toURL()}, null) {
                @Override protected Class<?> findClass(String name) throws ClassNotFoundException {
                    return name.equals("zombie.CombatManager")
                        ? defineClass(name, patched, 0, patched.length) : super.findClass(name);
                }
            };
            check("missing bone, root in reach", run(loader, new float[] {0f, 9f}, -1) == 0);
            check("missing bone, root out of reach", run(loader, new float[] {9f, 0f}, -1) == -1);
            check("no bones at all", run(loader, new float[] {}, -1) == -1);
            check("known bone hit", run(loader, new float[] {9f, 0f}, 1) == 1);
            check("known bone missed", run(loader, new float[] {0f, 9f}, 1) == -1);
            byte[] other = ClassFile.of().build(ClassDesc.of("zombie.CombatManager"), b -> { });
            check("unknown shape is left alone", transform(raw, other) == null);
            check("garbage is left alone", transform(raw, new byte[] {1, 2, 3}) == null);
        }
        if (args.length > 1) {
            try (URLClassLoader jar = new URLClassLoader(new URL[] {Path.of(args[1]).toUri().toURL()}, null)) {
                verifyReal(jar, jar.getResourceAsStream(NAME + ".class").readAllBytes(), "game");
                for (int i = 2; i < args.length; i++) verifyReal(jar, Files.readAllBytes(Path.of(args[i])), args[i]);
            }
        }
        System.out.println("Missing bone patch tests passed");
    }
}
