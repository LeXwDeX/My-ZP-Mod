import java.io.ByteArrayOutputStream;
import java.io.PrintStream;
import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassModel;
import java.lang.constant.ClassDesc;
import java.lang.constant.MethodTypeDesc;
import java.lang.reflect.Constructor;
import java.lang.reflect.Method;
import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

/**
 * Behavior test for the ServerPlayerDB patch (jar 1.2.3) that needs no game jar: stub classes with the same names and
 * the same method shape are compiled, rewritten by the agent's real transformer, verified with ClassFile.verify, then
 * loaded and run.  Usage: java -cp <agent classes>:<test classes> TestServerPlayerDbPatch <stub classes dir>
 */
public final class TestServerPlayerDbPatch {
    private static final String DB = "zombie/savefile/ServerPlayerDB";
    private static final String DB_DOT = "zombie.savefile.ServerPlayerDB";
    private static final String NCD_DOT = "zombie.savefile.ServerPlayerDB$NetworkCharacterData";

    private static final class ByteLoader extends URLClassLoader {
        private final Map<String, byte[]> overrides;

        ByteLoader(URL[] urls, Map<String, byte[]> overrides) {
            super(urls, TestServerPlayerDbPatch.class.getClassLoader());
            this.overrides = overrides;
        }

        @Override
        protected Class<?> loadClass(String name, boolean resolve) throws ClassNotFoundException {
            byte[] bytes = overrides.get(name);
            if (bytes != null) {
                synchronized (getClassLoadingLock(name)) {
                    Class<?> loaded = findLoadedClass(name);
                    if (loaded == null) {
                        loaded = defineClass(name, bytes, 0, bytes.length);
                    }
                    return loaded;
                }
            }
            if (name.startsWith("zombie.")) {
                synchronized (getClassLoadingLock(name)) {
                    Class<?> loaded = findLoadedClass(name);
                    return loaded != null ? loaded : findClass(name);
                }
            }
            return super.loadClass(name, resolve);
        }
    }

    private static void check(String name, boolean cond) {
        if (!cond) {
            throw new AssertionError(name);
        }
    }

    private static byte[] transform(ClassLoader loader, byte[] bytes, String className) throws Exception {
        Class<?> agent = Class.forName("MyZombieTweaksAgent$Transformer");
        Constructor<?> ctor = agent.getDeclaredConstructor();
        ctor.setAccessible(true);
        Object transformer = ctor.newInstance();
        Method m = agent.getMethod("transform", Module.class, ClassLoader.class, String.class, Class.class,
            java.security.ProtectionDomain.class, byte[].class);
        m.setAccessible(true);
        return (byte[]) m.invoke(transformer, null, loader, className, null, null, bytes);
    }

    private static String captureErr(ThrowingRunnable run) throws Exception {
        PrintStream real = System.err;
        ByteArrayOutputStream buf = new ByteArrayOutputStream();
        System.setErr(new PrintStream(buf, true, "UTF-8"));
        try {
            run.run();
        } finally {
            System.setErr(real);
        }
        return buf.toString("UTF-8");
    }

    private interface ThrowingRunnable {
        void run() throws Exception;
    }

    private static Object data(ClassLoader loader, String user, String name, int index, byte[] buffer) throws Exception {
        Class<?> ncd = loader.loadClass(NCD_DOT);
        return ncd.getConstructor(String.class, String.class, int.class, byte[].class).newInstance(user, name, index, buffer);
    }

    @SuppressWarnings("unchecked")
    private static List<String> log(Class<?> db) throws Exception {
        return (List<String>) db.getField("LOG").get(null);
    }

    public static void main(String[] args) throws Exception {
        Path stubDir = Path.of(args[0]);
        byte[] original = Files.readAllBytes(stubDir.resolve(DB + ".class"));
        URL[] urls = { stubDir.toUri().toURL() };

        // 1. the real transformer rewrites the stub, the result verifies and keeps the class shape
        ByteLoader parseLoader = new ByteLoader(urls, Map.of());
        String[] patchedErr = new String[1];
        byte[][] patched = new byte[1][];
        String out = captureErr(() -> patched[0] = transform(parseLoader, original, DB));
        check("patched bytes returned", patched[0] != null && patched[0].length > original.length);
        check("no error output while patching: " + out, out.isEmpty());
        List<?> problems = ClassFile.of().verify(patched[0]);
        check("ClassFile.verify clean: " + problems, problems.isEmpty());
        ClassModel model = ClassFile.of().parse(patched[0]);
        check("same methods", model.methods().size() == ClassFile.of().parse(original).methods().size());

        // 2. behavior: buffer == null keeps the previous row, writes nothing, logs the names; non-null saves as before
        ByteLoader loader = new ByteLoader(urls, Map.of(DB_DOT, patched[0]));
        Class<?> db = loader.loadClass(DB_DOT);
        Object instance = db.getConstructor().newInstance();
        Method save = db.getMethod("save", loader.loadClass(NCD_DOT));
        long skippedBefore = MyZombieTweaksRuntime.getCharacterSaveSkipped();

        byte[] rowBefore = (byte[]) db.getField("row").get(null);
        String err = captureErr(() -> save.invoke(instance, data(loader, "rssss", "Rogue Saint", 0, null)));
        check("update skipped: row unchanged", db.getField("row").get(null) == rowBefore);
        check("no SQL step ran: " + log(db), log(db).isEmpty());
        check("log names the user and the player: " + err, err.contains("username=rssss") && err.contains("player=Rogue Saint"));
        check("log names the skip: " + err, err.contains("character save skipped") && err.contains("previous DB row kept"));
        check("skip counted", MyZombieTweaksRuntime.getCharacterSaveSkipped() == skippedBefore + 1);

        err = captureErr(() -> save.invoke(instance, data(loader, "newbie", "New", 1, null)));
        check("insert branch skipped too", db.getField("inserted").get(null) == null && log(db).isEmpty());
        check("second skip logged: " + err, err.contains("username=newbie"));
        check("skip counted twice", MyZombieTweaksRuntime.getCharacterSaveSkipped() == skippedBefore + 2);

        byte[] fresh = {9, 9, 9, 9};
        err = captureErr(() -> save.invoke(instance, data(loader, "rssss", "Rogue Saint", 0, fresh)));
        check("update runs with data", db.getField("row").get(null) == fresh);
        check("SQL steps ran: " + log(db), log(db).equals(List.of("select rssss", "update")));
        check("no skip log for good data: " + err, err.isEmpty());
        log(db).clear();
        byte[] fresh2 = {7};
        save.invoke(instance, data(loader, "newbie", "New", 1, fresh2));
        check("insert runs with data", db.getField("inserted").get(null) == fresh2);
        check("insert SQL steps ran: " + log(db), log(db).equals(List.of("select newbie", "insert")));
        log(db).clear();
        save.invoke(instance, data(loader, "ok", "Ok", 7, fresh2));
        check("out of range index returns early as before", log(db).isEmpty());
        check("and is not counted", MyZombieTweaksRuntime.getCharacterSaveSkipped() == skippedBefore + 2);

        // other methods that read buffer are untouched
        Method peek = db.getMethod("peek", loader.loadClass(NCD_DOT));
        check("other methods untouched", peek.invoke(instance, data(loader, "x", "x", 0, null)) == null);
        check("and not counted", MyZombieTweaksRuntime.getCharacterSaveSkipped() == skippedBefore + 2);

        // 3. a changed shape: the class is left alone (null result), one line on stderr, no exception
        ClassDesc dbDesc = ClassDesc.of(DB_DOT);
        byte[] noMethod = ClassFile.of().build(dbDesc, cb -> cb.withMethodBody("other",
            MethodTypeDesc.ofDescriptor("()V"), ClassFile.ACC_PUBLIC, code -> code.return_()));
        err = captureErr(() -> check("missing method: not patched", transform(parseLoader, noMethod, DB) == null));
        check("missing method reported: " + err, err.contains("Expected 1 match in ServerPlayerDB.serverUpdateNetworkCharacterInt"));

        byte[] noBuffer = ClassFile.of().build(dbDesc, cb -> cb.withMethodBody("serverUpdateNetworkCharacterInt",
            MethodTypeDesc.ofDescriptor("(Lzombie/savefile/ServerPlayerDB$NetworkCharacterData;)V"),
            ClassFile.ACC_PRIVATE, code -> code.return_()));
        err = captureErr(() -> check("method without buffer read: not patched", transform(parseLoader, noBuffer, DB) == null));
        check("no-buffer shape reported: " + err, err.contains("no longer reads NetworkCharacterData.buffer"));

        byte[] otherSignature = ClassFile.of().build(dbDesc, cb -> cb.withMethodBody("serverUpdateNetworkCharacterInt",
            MethodTypeDesc.ofDescriptor("(I)V"), ClassFile.ACC_PRIVATE, code -> code.return_()));
        err = captureErr(() -> check("other descriptor: not patched", transform(parseLoader, otherSignature, DB) == null));
        check("other descriptor reported: " + err, err.contains("Expected 1 match"));

        byte[] garbage = { 1, 2, 3, 4, 5 };
        err = captureErr(() -> check("garbage bytes: not patched", transform(parseLoader, garbage, DB) == null));
        check("garbage reported: " + err, err.contains("Could not patch ServerPlayerDB"));

        check("other classes are not touched", transform(parseLoader, original, "zombie/savefile/Other") == null);

        System.out.println("ServerPlayerDB patch tests passed");
    }
}