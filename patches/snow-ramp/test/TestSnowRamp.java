import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassHierarchyResolver;
import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/**
 * Behavior test for SnowRampAgent without the game jar: the stub ClimateManager goes through the real transformer,
 * is verified, loaded and run.  Usage: java -cp <agent>:<test> TestSnowRamp <stub classes dir> [<real ClimateManager.class> <game cp>]
 */
public final class TestSnowRamp {
    private static final String NAME = "zombie/iso/weather/ClimateManager";

    private static final class StubLoader extends URLClassLoader {
        StubLoader(Path dir) throws Exception {
            super(new URL[] {dir.toUri().toURL()}, TestSnowRamp.class.getClassLoader());
        }

        Class<?> define(byte[] bytes) {
            return defineClass(NAME.replace('/', '.'), bytes, 0, bytes.length);
        }
    }

    private static Object climate;
    private static Object cell;
    private static Object time;

    private static void check(String name, boolean ok) {
        if (!ok) {
            throw new AssertionError(name);
        }
    }

    private static void near(String name, double want, double got) {
        check(name + ": expected " + want + ", got " + got, Math.abs(want - got) < 1e-4);
    }

    private static void set(Object on, String field, Object value) throws Exception {
        on.getClass().getField(field).set(on, value);
    }

    private static float cover() throws Exception {
        return climate.getClass().getField("snowFracNow").getFloat(climate);
    }

    private static int target() throws Exception {
        return cell.getClass().getField("target").getInt(cell);
    }

    private static void tick(int minute) throws Exception {
        set(time, "minutes", minute);
        set(climate, "tickIsHourChange", minute == 0);
        climate.getClass().getMethod("tick").invoke(climate);
    }

    /** One game hour, every minute; the cover the clients are sent at 0, 10, ... 50. */
    private static List<Float> hour(float fall, float melt) throws Exception {
        set(climate, "snowFall", fall);
        set(climate, "snowMeltStrength", melt);
        List<Float> sent = new ArrayList<>();
        for (int minute = 0; minute < 60; minute++) {
            tick(minute);
            if (minute % 10 == 0) {
                sent.add(cover());
            }
        }
        return sent;
    }

    /** The class with a constant-pool string (member name or type) replaced everywhere. */
    private static byte[] rename(byte[] bytes, String from, String to) {
        String text = new String(bytes, java.nio.charset.StandardCharsets.ISO_8859_1);
        String prefix = "" + (char) 1 + (char) 0;
        String old = prefix + (char) from.length() + from;
        check("constant present: " + from, text.contains(old));
        return text.replace(old, prefix + (char) to.length() + to).getBytes(java.nio.charset.StandardCharsets.ISO_8859_1);
    }

    private static void start(float strength, float cover) throws Exception {
        SnowRampAgent.reset();
        set(climate, "snowStrength", strength);
        set(climate, "snowFracNow", cover);
        set(climate, "snowFall", 0f);
        set(climate, "snowMeltStrength", 0f);
    }

    public static void main(String[] args) throws Exception {
        SnowRampAgent.Transformer transformer = new SnowRampAgent.Transformer();
        if (args.length > 1) {
            byte[] real = Files.readAllBytes(Path.of(args[1]));
            List<URL> urls = new ArrayList<>();
            for (String part : args[2].split(":")) {
                urls.add(Path.of(part).toUri().toURL());
            }
            URLClassLoader game = new URLClassLoader(urls.toArray(new URL[0]));
            byte[] patched = transformer.transform(null, game, NAME, null, null, real);
            check("real class patched", patched != null);
            List<VerifyError> problems = ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                ClassHierarchyResolver.ofClassLoading(game))).verify(patched);
            check("real class verifies: " + problems, problems.isEmpty());
            System.out.println("real ClimateManager: patched and verified");
        }

        Path dir = Path.of(args[0]);
        StubLoader loader = new StubLoader(dir);
        byte[] original = Files.readAllBytes(dir.resolve(NAME + ".class"));
        check("other classes untouched", transformer.transform(null, loader, "zombie/iso/IsoCell", null, null, original) == null);
        byte[] patched = transformer.transform(null, loader, NAME, null, null, original);
        check("stub patched", patched != null);
        check("stub verifies", ClassFile.of().verify(patched).isEmpty());
        // a class of another shape is left alone, without an exception
        check("wrong shape", transformer.transform(null, loader, NAME, null, null,
            Files.readAllBytes(dir.resolve("zombie/iso/IsoCell.class"))) == null);
        // members the patch calls changed: left alone, or it would fail to link while the server runs
        for (String[] change : new String[][] {{"setSnowTarget", "setSnowGoal"}, {"currentCell", "currentCel2"},
                {"getMinutes", "getMinute2"}, {"tickIsHourChange", "tickIsHourChang2"}, {"snowFracNow", "snowFracNo2"}}) {
            check("renamed " + change[0], transformer.transform(null, loader, NAME, null, null,
                rename(original, change[0], change[1])) == null);
        }
        check("setSnowTarget takes a float", transformer.transform(null, loader, NAME, null, null,
            rename(original, "(I)V", "(F)V")) == null);
        check("garbage", transformer.transform(null, loader, NAME, null, null, new byte[] {1, 2, 3}) == null);

        climate = loader.define(patched).getConstructor().newInstance();
        Object world = loader.loadClass("zombie.iso.IsoWorld").getField("instance").get(null);
        cell = world.getClass().getField("currentCell").get(world);
        time = loader.loadClass("zombie.GameTime").getMethod("getInstance").invoke(null);

        // 0.2 -> 0.6: the old cover at :00, five even steps, the full value at :50 and the target follows
        start(1.5f, 0.2f);
        tick(59);
        List<Float> sent = hour(3f, 0f);
        for (int i = 0; i <= 5; i++) {
            near("build-up at :" + i + "0", 0.2 + 0.08 * i, sent.get(i));
        }
        check("exactly the vanilla cover at the end", cover() == 4.5f / 7.5f);
        check("cell target follows: " + target(), target() == (int) (cover() * 100f));
        near("snowStrength untouched", 4.5, climate.getClass().getField("snowStrength").getFloat(climate));

        // the target is only written when the cover changes: hour change (vanilla + ramp) and five steps
        int before = cell.getClass().getField("writes").getInt(cell);
        hour(3f, 0f);
        check("target writes per hour", cell.getClass().getField("writes").getInt(cell) - before == 7);
        near("full cover", 1.0, cover());

        // melt: vanilla's value at once, no step back up
        for (float value : hour(0f, 5f)) {
            near("melt is immediate", 2.5 / 7.5, value);
        }
        for (float value : hour(0f, 0f)) {
            near("dry hour stays", 2.5 / 7.5, value);
        }

        // a small change takes fewer steps
        sent = hour(0.225f, 0f);
        near("small change, first step", 2.5 / 7.5 + 0.02, sent.get(1));
        near("small change, done at :20", 2.725 / 7.5, sent.get(2));

        // restart in the middle of a build-up (0.4 on its way to 0.8): the first update is an hour change
        // whatever the minute, and carries on from the saved cover
        start(6f, 0.4f);
        climate.getClass().getField("tickIsHourChange").setBoolean(climate, false);
        set(time, "minutes", 35);
        climate.getClass().getMethod("update", int.class).invoke(climate, 14);
        near("restart: no jump, one step", 0.4 + 0.4 / 3, cover());
        set(time, "minutes", 41);
        climate.getClass().getMethod("update", int.class).invoke(climate, 14);
        set(time, "minutes", 50);
        climate.getClass().getMethod("update", int.class).invoke(climate, 14);
        near("restart done at :50", 0.8, cover());

        // forced snow turned off between hour changes: vanilla's own value is taken as it is
        start(3f, 0.4f);
        tick(5);
        set(climate, "snowFracNow", 0.6f);
        tick(12);
        near("a value set by something else stays", 0.6, cover());

        // time running fast: an hour change seen at :12, then :47, then the next hour
        start(0f, 0f);
        tick(30);
        set(climate, "snowFall", 3.75f);
        set(time, "minutes", 12);
        set(climate, "tickIsHourChange", true);
        climate.getClass().getMethod("tick").invoke(climate);
        near("late hour change steps", 0.1, cover());
        tick(47);
        near("skipped slots", 0.1 + 0.4 / 2, cover());
        tick(0);
        near("unfinished build-up goes on", 0.3, cover());
        tick(10);
        near("over the next hour", 0.34, cover());

        // forced snow and the MP client path return before the hook
        start(3f, 0.4f);
        tick(5);
        set(climate, "forceSnow", true);
        tick(20);
        near("forced snow", 0.7, cover());
        set(climate, "forceSnow", false);

        // the whole range stays within 0..1 and never goes down while it snows
        start(0f, 0f);
        tick(59);
        float last = 0f;
        for (int h = 0; h < 14; h++) {
            for (float value : hour(0.77f, 0f)) {
                check("monotonic and in range", value >= last && value <= 1f);
                last = value;
            }
        }
        near("ends at full cover", 1.0, last);
        System.out.println("SnowRamp tests passed");
    }
}
