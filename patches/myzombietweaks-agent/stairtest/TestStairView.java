import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassHierarchyResolver;
import java.lang.classfile.ClassModel;
import java.lang.classfile.constantpool.ClassEntry;
import java.lang.classfile.constantpool.FieldRefEntry;
import java.lang.classfile.constantpool.MemberRefEntry;
import java.lang.classfile.constantpool.PoolEntry;
import java.lang.constant.ClassDesc;
import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import zombie.CombatManager;
import zombie.ZomboidFileSystem;
import zombie.characters.IsoPlayer;
import zombie.characters.IsoZombie;
import zombie.iso.*;
import zombie.iso.SpriteDetails.*;
import zombie.iso.areas.IsoRoom;
import zombie.network.GameClient;
import zombie.vehicles.BaseVehicle;

/**
 * Stair view (jar 1.2.12): the next floor is drawn, and the character is back in place whatever happens.
 * Usage: java -cp AGENT:TEST:STUBS TestStairView STUB_DIR [GAME_JAR [OVERRIDE_DIR]] - with the game jar the real classes are
 * patched and verified and every game member StairView uses is looked up; OVERRIDE_DIR holds the classes of PZ Optimization.
 */
public final class TestStairView {
    private static final String[] PATCHED = {"zombie/iso/IsoWorld", "zombie/iso/fboRenderChunk/FBORenderCell",
        "zombie/iso/fboRenderChunk/FBORenderTrees", "zombie/iso/LightingJNI", "zombie/iso/weather/fx/WeatherFxMask"};
    private static final String TORCH = "pzopt/TorchSource"; // optional

    private static void check(String name, boolean ok) {
        if (!ok) throw new AssertionError(name + " " + (Trace.seen.isEmpty() ? "" : Trace.seen));
    }

    private static byte[] transform(ClassLoader loader, String name, byte[] bytes) throws Exception {
        Constructor<?> ctor = Class.forName("MyZombieTweaksAgent$Transformer").getDeclaredConstructor();
        ctor.setAccessible(true);
        Object transformer = ctor.newInstance();
        Method m = transformer.getClass().getMethod("transform", Module.class, ClassLoader.class, String.class, Class.class,
            java.security.ProtectionDomain.class, byte[].class);
        m.setAccessible(true);
        return (byte[]) m.invoke(transformer, null, loader, name, null, null, bytes);
    }

    private static boolean broken() throws Exception {
        Field f = Class.forName("MyZombieTweaksRuntime").getDeclaredField("stairViewBroken");
        f.setAccessible(true);
        boolean was = f.getBoolean(null);
        f.setBoolean(null, false);
        return was;
    }

    // Everything below runs in a child loader that holds StairView and the patched stubs.
    public static final class Scene implements Runnable {
        private static final IsoCell MAP = new IsoCell();
        private static final IsoPlayer ME = new IsoPlayer(), OTHER = new IsoPlayer();
        private static final IsoWorld WORLD = IsoWorld.instance;
        private static IsoGridSquare steps, above, landing;

        private static IsoGridSquare square(int x, int y, int z) {
            IsoGridSquare s = new IsoGridSquare();
            s.x = x; s.y = y; s.z = z;
            MAP.squares.put(x + "," + y + "," + z, s);
            return s;
        }

        private static void set(Object who, String name, float value) throws Exception {
            Field f = IsoMovingObject.class.getDeclaredField(name);
            f.setAccessible(true);
            f.setFloat(who, value);
        }

        // One frame on the steps of a staircase going north; returns the level the tiles were drawn from
        private static String frame(float z, float angle) throws Exception {
            Trace.seen.clear();
            IsoCamera.FrameState f = IsoCamera.frameState;
            f.frameCount++;
            set(ME, "x", 10.4f); set(ME, "y", 20.3f); set(ME, "z", z);
            ME.setCurrent(steps);
            ME.angle = angle;
            f.camCharacter = ME;
            f.camCharacterX = 10.4f; f.camCharacterY = 20.3f; f.camCharacterZ = z;
            f.camCharacterSquare = steps;
            try {
                WORLD.render();
            } finally {
                check("back in place", ME.getX() == 10.4f && ME.getY() == 20.3f && ME.getZ() == z && ME.getCurrentSquare() == steps
                    && f.camCharacterX == 10.4f && f.camCharacterY == 20.3f && f.camCharacterZ == z && f.camCharacterSquare == steps);
            }
            return Trace.seen.get("tiles");
        }

        private static void steps(IsoObjectType type) {
            steps.types.clear();
            steps.types.add(type);
            above.room = null;
            above.roomId = -1;
            above.properties.flags.add(IsoFlagType.exterior);
        }

        public void run() {
            try {
                test();
            } catch (Exception error) {
                throw new RuntimeException(error);
            }
        }

        private static void test() throws Exception {
            final float up = (float) (-Math.PI / 2), down = -up;
            IsoMovingObject.map = MAP;
            WORLD.currentCell = MAP;
            IsoPlayer.players[0] = ME;
            IsoPlayer.players[1] = OTHER;
            steps = square(10, 20, 0);
            above = square(10, 20, 1);
            landing = square(10, 19, 1);
            landing.room = new IsoRoom();
            landing.roomId = 77;
            IsoObject upper = new IsoObject(), lower = new IsoObject();
            upper.square = above;
            lower.square = steps;
            WORLD.cell.upper = upper;
            WORLD.cell.lower = lower;
            CombatManager.head = 0.6f;
            steps(IsoObjectType.stairsTN);

            final String real = "0.8/0 camera 0.8/0", next = "1.0/1 camera 1.0/1";
            check("the next floor is drawn", next.equals(frame(0.8f, up)));
            check("from the first step of the drawing", next.equals(Trace.seen.get("start")) && "1.0/1 camera 0.8/0".equals(Trace.seen.get("mask")));
            check("trees fade around the real place", "1.0/1 camera 0.8/0".equals(Trace.seen.get("trees")));
            check("the character is drawn on the steps", "0.8/0 camera 1.0/1".equals(Trace.seen.get("players")) && next.equals(Trace.seen.get("after players")));
            check("the real place returns right after the tiles", real.equals(Trace.seen.get("after tiles")));
            check("rain mask", "1.0/1 camera 0.8/0".equals(Trace.seen.get("fx")));
            check("only the next floor can be faded", WORLD.cell.upperObscures && !WORLD.cell.lowerObscures);
            check("the square above the steps joins the room", above.room == landing.room && above.roomId == 77 && !above.has(IsoFlagType.exterior));

            check("the torch of PZ Optimization rises with it", next.equals(Trace.seen.get("lamp")));

            pzopt.VisPolyAsync.on = true;
            for (int first = 0; first < 2; first++) {
                WORLD.cell.first = first;
                if (first == 1) steps.zombie = new IsoZombie(); // the torch stays down, so its hook has to wait
                int seen = 0; // the wait gives up after 5 ms, so a busy computer may miss a few
                for (int n = 0; n < 40; n++) {
                    frame(0.8f, up);
                    if ("1.0/1.0".equals(Trace.seen.get("vision"))) seen++;
                }
                check("the vision thread saw the next floor, hook " + first + ": " + seen + " of 40", seen >= 5);
                steps.zombie = null;
            }
            pzopt.VisPolyAsync.on = false;
            WORLD.cell.first = 0;

            float[] z = new float[3];
            Thread other = new Thread(() -> {
                StairView.cellEnter();
                z[0] = ME.getZ();
                z[1] = IsoCamera.frameState.camCharacterZ;
                StairView.cellExit();
                StairView.lightEnter(0);
                z[2] = ME.getZ();
                StairView.lightExit();
            });
            frame(0.8f, up);
            other.start();
            other.join();
            check("other threads change nothing", z[0] == 0.8f && z[1] == 0.8f && z[2] == 0.8f && ME.getZ() == 0.8f && IsoCamera.frameState.camCharacterZ == 0.8f);

            GameClient.client = true;
            set(OTHER, "z", 0.5f);
            OTHER.setCurrent(steps);
            LightingJNI.update(OTHER);
            check("own torch lights the next floor", Trace.seen.get("light").startsWith("1.0/0") && Trace.seen.get("torch0").startsWith("1.0/0"));
            check("torches of others stay", Trace.seen.get("torch1").startsWith("0.5/0"));
            check("light restored", ME.getZ() == 0.8f && OTHER.getZ() == 0.5f);
            GameClient.client = false;
            IsoCamera.frameState.frameCount++;
            LightingJNI.update(OTHER);
            check("an old frame does nothing", Trace.seen.get("light").startsWith("0.8/0"));

            steps.zombie = new IsoZombie();
            frame(0.8f, up);
            LightingJNI.update(OTHER);
            check("torch stays with a zombie on the steps", Trace.seen.get("light").startsWith("0.8/0"));
            steps.zombie = null;

            check("not when going down", real.equals(frame(0.8f, down)) && !WORLD.cell.upperObscures);
            check("not with the head below the floor", "0.3/0 camera 0.3/0".equals(frame(0.3f, up)));
            ME.vehicle = new BaseVehicle();
            check("not in a vehicle", real.equals(frame(0.8f, up)));
            ME.vehicle = null;
            steps.types.clear();
            check("not on a floor", real.equals(frame(0.8f, up)));
            steps(IsoObjectType.stairsBN);
            check("not without a floor above", real.equals(frame(0.8f, up)) && next.equals(frameWith(square(10, 17, 1), 0.8f, up)));
            check("no torch on the lower steps", lightAfterFrame(up).startsWith("0.8/0"));
            check("nor the one of PZ Optimization", "0.8/0 camera 1.0/1".equals(Trace.seen.get("lamp")));
            steps(IsoObjectType.stairsTW);
            square(9, 20, 1);
            check("stairs to the west", next.equals(frame(0.8f, (float) Math.PI)) && real.equals(frame(0.8f, 0f)));

            steps(IsoObjectType.stairsTN);
            WORLD.cell.skipTiles = true;
            check("no tiles drawn", frame(0.8f, up) == null);
            WORLD.cell.skipTiles = false;
            for (String step : List.of("mask", "start", "tiles", "trees", "lamp", "players", "after players", "after tiles", "fx")) {
                Trace.fail = step;
                try {
                    frame(0.8f, up);
                    check("error at " + step + " passes through", false);
                } catch (IllegalStateException expected) {
                    check("same error", step.equals(expected.getMessage()));
                }
            }
            Trace.fail = null;
            check("works after errors of the game", next.equals(frame(0.8f, up)));

            for (String id : List.of("Staircast", "PeekAView")) {
                ZomboidFileSystem.mods = List.of("Other", id);
                WORLD.currentCell = new IsoCell();
                check("left to " + id, real.equals(frame(0.8f, up)));
            }
            ZomboidFileSystem.mods = List.of("Other");
            WORLD.currentCell = MAP;
            check("on again without them", next.equals(frame(0.8f, up)));

            ZomboidFileSystem.mods = null;
            WORLD.currentCell = new IsoCell();
            check("an own error switches it off", real.equals(frame(0.8f, up)));
            ZomboidFileSystem.mods = List.of();
            check("for good", real.equals(frame(0.8f, up)));
        }

        private static String frameWith(IsoGridSquare ignored, float z, float angle) throws Exception {
            return frame(z, angle);
        }

        private static String lightAfterFrame(float angle) throws Exception {
            check("drawn", frame(0.8f, angle) != null);
            LightingJNI.update(OTHER);
            return Trace.seen.get("light");
        }
    }

    public static void main(String[] args) throws Exception {
        Path stubs = Path.of(args[0]);
        URL[] path = new URL[System.getProperty("java.class.path").split(java.io.File.pathSeparator).length];
        int n = 0;
        for (String entry : System.getProperty("java.class.path").split(java.io.File.pathSeparator)) path[n++] = Path.of(entry).toUri().toURL();
        ClassLoader app = TestStairView.class.getClassLoader();
        Map<String, byte[]> patched = new TreeMap<>();
        for (String name : PATCHED) {
            byte[] bytes = transform(app, name, Files.readAllBytes(stubs.resolve(name + ".class")));
            check("stub patched " + name, bytes != null);
            patched.put(name.replace('/', '.'), bytes);
        }
        patched.put(TORCH.replace('/', '.'), transform(app, TORCH, Files.readAllBytes(stubs.resolve(TORCH + ".class"))));
        check("stub patched " + TORCH, patched.get(TORCH.replace('/', '.')) != null);
        check("nothing broken", !broken());
        try (URLClassLoader scene = new URLClassLoader(path, ClassLoader.getPlatformClassLoader()) {
            @Override
            protected Class<?> findClass(String name) throws ClassNotFoundException {
                byte[] bytes = patched.get(name);
                return bytes != null ? defineClass(name, bytes, 0, bytes.length) : super.findClass(name);
            }
        }) {
            ((Runnable) scene.loadClass("TestStairView$Scene").getConstructor().newInstance()).run();
        }
        System.out.println("scene passed");

        for (String name : PATCHED) {
            check("unknown shape is left alone", transform(app, name, ClassFile.of().build(ClassDesc.of(name.replace('/', '.')), b -> { })) == null && broken());
        }
        check("garbage is left alone", transform(app, PATCHED[0], new byte[] {1, 2, 3}) == null && broken());
        check("without the torch of PZ Optimization the rest still works",
            transform(app, TORCH, ClassFile.of().build(ClassDesc.of("pzopt.TorchSource"), b -> { })) == null && !broken());
        System.setProperty("tsc.stairView", "0");
        check("switch", transform(app, PATCHED[0], Files.readAllBytes(stubs.resolve(PATCHED[0] + ".class"))) == null && !broken());
        System.clearProperty("tsc.stairView");

        if (args.length > 1) real(Path.of(args[1]), null);
        if (args.length > 2) real(Path.of(args[1]), Path.of(args[2]));
        System.out.println("Stair view tests passed");
    }

    private static byte[] read(URLClassLoader jar, String name) throws Exception {
        try (var in = jar.getResourceAsStream(name + ".class")) {
            return in == null ? null : in.readAllBytes();
        }
    }

    private static void real(Path game, Path overrides) throws Exception {
        URL[] urls = overrides == null ? new URL[] {game.toUri().toURL()} : new URL[] {overrides.toUri().toURL(), game.toUri().toURL()};
        try (URLClassLoader jar = new URLClassLoader(urls, null)) {
            ClassFile classFile = ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                ClassHierarchyResolver.ofResourceParsing(jar).orElse(ClassHierarchyResolver.defaultResolver())));
            for (String name : PATCHED) {
                byte[] original = read(jar, name);
                byte[] patched = transform(jar, name, original);
                check("real class patched " + name, patched != null);
                int before = classFile.verify(original).size();
                List<?> problems = classFile.verify(patched);
                check("real class verifies " + name + ": " + problems, problems.size() <= before);
            }
            if (overrides != null) {
                Path torch = overrides.toAbsolutePath().getParent().resolve("TorchSource.class"); // next to overrides/, package pzopt
                byte[] original = Files.readAllBytes(torch), patched = transform(jar, TORCH, original);
                check("real torch patched", patched != null);
                check("real torch verifies", classFile.verify(patched).size() <= classFile.verify(original).size());
            }
            check("nothing broken", !broken());
            int members = 0;
            for (PoolEntry entry : ClassFile.of().parse(TestStairView.class.getResourceAsStream("/StairView.class").readAllBytes()).constantPool()) {
                if (entry instanceof MemberRefEntry member && member.owner().asInternalName().startsWith("zombie/")) {
                    check("missing " + member.owner().asInternalName() + "." + member.name() + member.type(), has(jar, member.owner().asInternalName(),
                        member.name().stringValue(), member.type().stringValue(), member instanceof FieldRefEntry));
                    members++;
                } else if (entry instanceof ClassEntry type && type.asInternalName().startsWith("zombie/")) {
                    check("missing " + type.asInternalName(), read(jar, type.asInternalName()) != null);
                }
            }
            check("members looked up", members > 30);
            for (String field : List.of("x:F", "y:F", "z:F")) check("field " + field, has(jar, "zombie/iso/IsoMovingObject", field.substring(0, 1), "F", true));
            check("field drawWorld", has(jar, "zombie/iso/IsoWorld", "drawWorld", "Z", true));
            System.out.println("real classes verified" + (overrides == null ? "" : " with overrides") + ", " + members + " members found");
        }
    }

    private static boolean has(URLClassLoader jar, String owner, String name, String type, boolean field) throws Exception {
        byte[] bytes = owner == null || !owner.startsWith("zombie/") ? null : read(jar, owner);
        if (bytes == null) return false;
        ClassModel model = ClassFile.of().parse(bytes);
        boolean here = field
            ? model.fields().stream().anyMatch(f -> f.fieldName().equalsString(name) && f.fieldType().equalsString(type))
            : model.methods().stream().anyMatch(m -> m.methodName().equalsString(name) && m.methodType().equalsString(type));
        return here || has(jar, model.superclass().map(ClassEntry::asInternalName).orElse(null), name, type, field);
    }
}
