import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassHierarchyResolver;
import java.lang.constant.ClassDesc;
import java.lang.reflect.Constructor;
import java.lang.reflect.Method;
import java.net.URL;
import java.net.URLClassLoader;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import zombie.iso.MapFiles;
import zombie.iso.RoomDef;

/**
 * The rooms of the Anruisi army base follow the house in the saved world (jar 1.2.9, on the clients since 1.2.10).
 * Usage: java -cp AGENT:TEST:STUBS TestBaseRooms STUB_DIR [GAME_JAR [48_45.lotheader]] - with them the real class and map are checked.
 */
public final class TestBaseRooms {
    private static final String NAME = "zombie/iso/IsoMetaGrid$MetaGridLoaderThread";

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

    private static RoomDef room(int level, int... rects) {
        RoomDef room = new RoomDef();
        room.level = level;
        for (int i = 0; i < rects.length; i += 4) room.rects.add(new RoomDef.RoomRect(rects[i], rects[i + 1], rects[i + 2], rects[i + 3]));
        return room;
    }

    private static String line(ByteBuffer in) {
        StringBuilder text = new StringBuilder();
        for (byte b = in.get(); b != '\n'; b = in.get()) text.append((char) b);
        return text.toString();
    }

    private static MapFiles map(Path header, int cellX, int cellY) throws Exception {
        ByteBuffer in = ByteBuffer.wrap(Files.readAllBytes(header)).order(ByteOrder.LITTLE_ENDIAN);
        in.position(8);
        for (int n = in.getInt(); n > 0; n--) line(in);
        in.position(in.position() + 16);
        MapFiles files = new MapFiles();
        for (int n = in.getInt(); n > 0; n--) {
            line(in);
            int level = in.getInt();
            int[] rects = new int[4 * in.getInt()];
            for (int i = 0; i < rects.length; i++) rects[i] = in.getInt() + (i % 4 == 0 ? cellX * 256 : i % 4 == 1 ? cellY * 256 : 0);
            files.rooms.add(room(level, rects));
            in.position(in.position() + 4 + 12 * in.getInt(in.position()));
        }
        return files;
    }

    public static void main(String[] args) throws Exception {
        ClassLoader app = TestBaseRooms.class.getClassLoader();
        byte[] patched = transform(app, Files.readAllBytes(Path.of(args[0]).resolve(NAME + ".class")));
        check("stub patched", patched != null);
        Class<?> loader = new ClassLoader(app) {
            Class<?> make() { return defineClass(NAME.replace('/', '.'), patched, 0, patched.length); }
        }.make();
        Constructor<?> ctor = loader.getDeclaredConstructor();
        ctor.setAccessible(true);
        Object thread = ctor.newInstance();
        Method load = loader.getDeclaredMethod("loadCell", MapFiles.class, int.class, int.class);
        load.setAccessible(true);

        MapFiles files = new MapFiles();
        RoomDef north = room(0, 12338, 11655, 5, 3), two = room(0, 12343, 11655, 5, 3, 12346, 11658, 2, 1);
        RoomDef changed = room(0, 12338, 11655, 6, 3), other = room(1, 12338, 11655, 5, 3), far = room(0, 5, 5, 5, 3), none = room(0, 12338, 11652, 5, 3);
        files.rooms.addAll(List.of(north, two, changed, other, far, none));
        load.invoke(thread, files, 48, 45);
        check("moved before its bounds are computed", north.rects.get(0).y == 11652 && north.y == 11652 && north.x == 12338);
        check("both parts", two.rects.get(0).y == 11652 && two.rects.get(1).y == 11655);
        check("counts as entered", north.explored && north.doneSpawn);
        check("others stay", changed.y == 11655 && other.y == 11655 && far.y == 5 && none.y == 11652 && !far.explored && !changed.explored);
        java.io.PrintStream out = System.out, err = System.err;
        java.io.PrintStream closed = new java.io.PrintStream(java.io.OutputStream.nullOutputStream()) {
            @Override public void println(String text) { throw new NoClassDefFoundError("the game's log is not ready"); }
        };
        byte[] quiet;
        MapFiles silent = new MapFiles();
        for (int i = 0; i < 24; i++) silent.rooms.add(room(0, 12338, 11655, 5, 3));
        System.setOut(closed);
        System.setErr(closed);
        try {
            quiet = transform(app, Files.readAllBytes(Path.of(args[0]).resolve(NAME + ".class")));
            load.invoke(thread, silent, 48, 45);
        } finally {
            System.setOut(out);
            System.setErr(err);
        }
        check("patched although the log cannot be written yet", quiet != null);
        check("rooms move although the log cannot be written yet", silent.rooms.stream().allMatch(r -> r.y == 11652));
        java.io.ByteArrayOutputStream late = new java.io.ByteArrayOutputStream();
        System.setOut(new java.io.PrintStream(late, true));
        try {
            Method flush = Class.forName("MyZombieTweaksRuntime").getDeclaredMethod("writeLateLog");
            flush.setAccessible(true);
            flush.invoke(null);
        } finally {
            System.setOut(out);
        }
        check("the lines are written later", late.toString().contains("Patched the map loader") && late.toString().contains("24 rooms match"));
        check("unknown shape is left alone", transform(app, ClassFile.of().build(ClassDesc.of("zombie.iso.X"), b -> { })) == null);
        check("garbage is left alone", transform(app, new byte[] {1, 2, 3}) == null);

        if (args.length > 1) {
            try (URLClassLoader jar = new URLClassLoader(new URL[] {Path.of(args[1]).toUri().toURL()}, null)) {
                byte[] real = transform(jar, jar.getResourceAsStream(NAME + ".class").readAllBytes());
                check("real class patched", real != null);
                List<?> problems = ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                    ClassHierarchyResolver.ofResourceParsing(jar).orElse(ClassHierarchyResolver.defaultResolver()))).verify(real);
                check("real class verifies: " + problems, problems.isEmpty());
                Class<?> def = jar.loadClass("zombie.iso.RoomDef"), rect = jar.loadClass("zombie.iso.RoomDef$RoomRect");
                for (String f : List.of("level", "explored", "doneSpawn", "rects")) def.getField(f);
                for (String f : List.of("x", "y", "w", "h")) rect.getField(f);
            }
        }
        if (args.length > 2) {
            MapFiles real = map(Path.of(args[2]), 48, 45);
            load.invoke(thread, real, 48, 45);
            long moved = real.rooms.stream().filter(r -> r.explored).count();
            check("the map of today has all 24 rooms, found " + moved, moved == 24);
            check("the two rooms without power are rooms", real.rooms.stream().anyMatch(r -> r.level == 0 && holds(r, 12339, 11653))
                && real.rooms.stream().anyMatch(r -> r.level == 0 && holds(r, 12349, 11656)));
        }
        System.out.println("Base room tests passed");
    }

    private static boolean holds(RoomDef room, int x, int y) {
        return room.rects.stream().anyMatch(r -> x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h);
    }
}
