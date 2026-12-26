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
 * Behavior test for the BaseVehicle patch (jar 1.2.5): stubs are rewritten by the real transformer, loaded and run.
 * Usage: TestAirborneVehicle STUB_DIR [GAME_JAR [BaseVehicle.class ...]] - real classes are transformed and verified only.
 */
public final class TestAirborneVehicle {
    private static final String NAME = "zombie/vehicles/BaseVehicle";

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

    public static void main(String[] args) throws Exception {
        Path stubs = Path.of(args[0]);
        byte[] original = Files.readAllBytes(stubs.resolve(NAME + ".class"));
        try (URLClassLoader raw = new URLClassLoader(new URL[] {stubs.toUri().toURL()}, null)) {
            byte[] patched = transform(raw, original);
            check("stub patched", patched != null);
            ClassLoader loader = new URLClassLoader(new URL[] {stubs.toUri().toURL()}, null) {
                @Override protected Class<?> findClass(String name) throws ClassNotFoundException {
                    return name.equals("zombie.vehicles.BaseVehicle")
                        ? defineClass(name, patched, 0, patched.length) : super.findClass(name);
                }
            };
            Class<?> type = loader.loadClass("zombie.vehicles.BaseVehicle");
            Class<?> camera = loader.loadClass("zombie.iso.IsoCamera");
            Class<?> person = loader.loadClass("zombie.characters.IsoGameCharacter");
            Object pilot = person.getConstructor().newInstance();
            // level, z, own vehicle, hits things, drawn (the stub's own culling always says no)
            Object[][] cases = {
                {0f, 0f, false, true, false}, {0.9f, 0f, true, true, false}, {1.1f, 0f, false, false, true},
                {12.6f, 0f, false, false, true}, {31f, 0f, true, false, true}, {4.2f, 4f, false, true, false},
                {4.2f, 4f, true, true, true}, {9f, 4f, false, false, true}, {0f, -3f, false, false, true},
            };
            for (Object[] c : cases) {
                String name = java.util.Arrays.toString(c);
                boolean hits = (Boolean) c[3];
                Object v = type.getConstructor().newInstance();
                Method breaking = type.getMethod("breakingObjects");
                breaking.invoke(v); // on the ground: something is listed and slows the vehicle
                Object transform = type.getField("jniTransform").get(v);
                Object origin = transform.getClass().getField("origin").get(transform);
                origin.getClass().getField("y").setFloat(origin, (Float) c[0] * 2.44949f);
                type.getField("z").setFloat(v, (Float) c[1]);
                person.getField("vehicle").set(pilot, (Boolean) c[2] ? v : null);
                camera.getField("character").set(null, pilot);
                check("characters " + name, (Boolean) type.getMethod("shouldCollideWithCharacters").invoke(v) == hits);
                breaking.invoke(v);
                type.getMethod("damageObjects", float.class).invoke(v, 30f);
                check("scans " + name, type.getField("scans").getInt(v) == (hits ? 3 : 1));
                check("slowdown " + name, (Float) type.getMethod("slow").invoke(v) == (hits ? 5f : 0f));
                check("list " + name, (Integer) type.getMethod("listed").invoke(v) == (hits ? 2 : 0));
                check("drawn " + name, type.getMethod("isOnScreen").invoke(v).equals(c[4]));
                camera.getField("character").set(null, null);
                type.getMethod("isOnScreen").invoke(v); // no camera character: must not throw
            }
            byte[] other = ClassFile.of().build(ClassDesc.of("zombie.vehicles.BaseVehicle"), b -> { });
            check("unknown shape is left alone", transform(raw, other) == null);
            check("garbage is left alone", transform(raw, new byte[] {1, 2, 3}) == null);
        }
        if (args.length > 1) {
            try (URLClassLoader jar = new URLClassLoader(new URL[] {Path.of(args[1]).toUri().toURL()}, null)) {
                verifyReal(jar, jar.getResourceAsStream(NAME + ".class").readAllBytes(), "game");
                for (int i = 2; i < args.length; i++) verifyReal(jar, Files.readAllBytes(Path.of(args[i])), args[i]);
            }
        }
        System.out.println("Airborne vehicle patch tests passed");
    }
}
