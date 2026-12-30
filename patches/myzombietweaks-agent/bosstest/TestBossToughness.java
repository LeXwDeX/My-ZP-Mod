import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassHierarchyResolver;
import java.lang.constant.ClassDesc;
import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.function.LongSupplier;

/**
 * Behavior test for the Resident Evil BOWs boss patch (jar 1.2.7).
 * Usage: TestBossToughness STUB_DIR [GAME_JAR REBOWS_JAR] - the real class is transformed and verified, and the patch must know the names of the real bosses.
 */
public final class TestBossToughness {
    private static final String NAME = "svide/rebows/REZed";
    private static long now = 1L;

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

    private static final class Creature {
        final Object it;
        final Class<?> type, weapon, person;

        Creature(ClassLoader loader, String key) throws Exception {
            type = loader.loadClass("svide.rebows.REZed");
            weapon = loader.loadClass("zombie.inventory.types.HandWeapon");
            person = loader.loadClass("zombie.characters.IsoGameCharacter");
            it = type.getConstructor(String.class).newInstance(key);
        }
        void hit(float damage) throws Exception {
            type.getMethod("takeDCDamage", float.class, weapon, person, boolean.class).invoke(it, damage, null, null, false);
        }
        void shove() throws Exception { type.getMethod("shove", person).invoke(it, (Object) null); }
        boolean knock() throws Exception { return (Boolean) type.getMethod("knockDown").invoke(it); }
        float health() throws Exception { return (Float) type.getMethod("health").invoke(it); }
        int flinches() throws Exception { return type.getField("flinches").getInt(it); }
        int falls() throws Exception { return type.getField("falls").getInt(it); }
        void rolls(boolean value) throws Exception { type.getField("rolls").setBoolean(it, value); }
    }

    private static void seconds(double s) { now += (long) (s * 1e9); }

    public static void main(String[] args) throws Exception {
        Field clock = Class.forName("MyZombieTweaksRuntime").getDeclaredField("bossClock");
        clock.setAccessible(true);
        clock.set(null, (LongSupplier) () -> now);
        Path stubs = Path.of(args[0]);
        byte[] original = Files.readAllBytes(stubs.resolve(NAME + ".class"));
        ClassLoader app = TestBossToughness.class.getClassLoader();
        try (URLClassLoader raw = new URLClassLoader(new URL[] {stubs.toUri().toURL()}, app)) {
            byte[] patched = transform(raw, original);
            check("stub patched", patched != null);
            ClassLoader loader = new URLClassLoader(new URL[] {stubs.toUri().toURL()}, app) {
                @Override protected Class<?> findClass(String name) throws ClassNotFoundException {
                    return name.equals("svide.rebows.REZed") ? defineClass(name, patched, 0, patched.length) : super.findClass(name);
                }
            };
            Creature hunter = new Creature(loader, "rehunter");
            for (int i = 0; i < 2; i++) { hunter.hit(400f); hunter.shove(); check("others fall every time", hunter.knock()); }
            check("others keep their cap", hunter.health() == 200f);
            check("others flinch every time", hunter.flinches() == 4);

            Creature tyrant = new Creature(loader, "retyrant");
            tyrant.hit(400f);
            check("tyrant: a tenth of the health at most", Math.abs(tyrant.health() - 900f) < 0.01f);
            tyrant.hit(30f);
            check("a small hit is not changed", Math.abs(tyrant.health() - 870f) < 0.01f);
            check("one flinch, then steady", tyrant.flinches() == 1);
            tyrant.shove();
            check("a shove does nothing then either", tyrant.flinches() == 1);
            seconds(8.1);
            tyrant.rolls(false);
            tyrant.hit(1f);
            check("no luck, no flinch", tyrant.flinches() == 1);
            tyrant.shove();
            tyrant.shove();
            check("a flinch again after eight seconds, once", tyrant.flinches() == 2);
            check("falls once", tyrant.knock() && !tyrant.knock() && tyrant.falls() == 1);
            seconds(19);
            check("not again before twenty seconds", !tyrant.knock());
            seconds(1.1);
            check("then again", tyrant.knock());
            tyrant.rolls(true);
            tyrant.hit(1f);
            check("steady after a fall as well", tyrant.flinches() == 2);
            Creature other = new Creature(loader, "retyrant");
            check("every boss on its own", other.knock());
            Creature lisa = new Creature(loader, "relisa"), mrx = new Creature(loader, "remrx");
            lisa.hit(400f); mrx.hit(400f);
            check("caps by kind", Math.abs(lisa.health() - 920f) < 0.01f && Math.abs(mrx.health() - 800f) < 0.01f);

            byte[] unknown = ClassFile.of().build(ClassDesc.of("svide.rebows.REZed"), b -> { });
            check("unknown shape is left alone", transform(raw, unknown) == null);
            check("garbage is left alone", transform(raw, new byte[] {1, 2, 3}) == null);
        }
        if (args.length > 2) {
            URL[] jars = {Path.of(args[1]).toUri().toURL(), Path.of(args[2]).toUri().toURL()};
            try (URLClassLoader jar = new URLClassLoader(jars, null)) {
                byte[] patched = transform(jar, jar.getResourceAsStream(NAME + ".class").readAllBytes());
                check("real class patched", patched != null);
                List<?> problems = ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                    ClassHierarchyResolver.ofResourceParsing(jar).orElse(ClassHierarchyResolver.defaultResolver()))).verify(patched);
                check("real class verifies: " + problems, problems.isEmpty());
            }
            // the game's own classes need its libraries, the list of creatures does not
            try (URLClassLoader jar = new URLClassLoader(jars, ClassLoader.getPlatformClassLoader())) {
                Class<?> kind = Class.forName("svide.rebows.REZedType", true, jar);
                Field name = kind.getDeclaredField("type"), all = kind.getDeclaredField("TYPES");
                name.setAccessible(true);
                all.setAccessible(true);
                Object types = all.get(null);
                Iterable<?> list = types instanceof java.util.Map<?, ?> map ? map.values()
                    : types instanceof Object[] array ? List.of(array) : (Iterable<?>) types;
                java.util.Set<String> bosses = new java.util.TreeSet<>();
                int count = 0;
                for (Object t : list) {
                    count++;
                    String n = (String) name.get(t);
                    if (MyZombieTweaksRuntime.bossMeleeCap(0f, n) > 0f) bosses.add(n);
                }
                check("the real bosses are known: " + bosses + " of " + count, bosses.equals(java.util.Set.of("retyrant", "relisa",
                    "reblacktiger", "remrx", "reg1", "reg2", "reg3", "renemesis")) && count > 8);
                System.out.println("real class verified, " + bosses.size() + " bosses of " + count + " creatures");
            }
        }
        System.out.println("Boss toughness patch tests passed");
    }
}