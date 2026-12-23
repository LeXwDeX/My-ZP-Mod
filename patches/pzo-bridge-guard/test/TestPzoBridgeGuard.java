import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassHierarchyResolver;
import java.lang.classfile.ClassModel;
import java.lang.classfile.CodeModel;
import java.lang.classfile.Instruction;
import java.lang.classfile.MethodModel;
import java.net.URL;
import java.net.URLClassLoader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/**
 * Usage: java -cp <agent>:<test> TestPzoBridgeGuard <stub classes dir> [<real PZOServerEngine.jar>]
 * The stub goes through the real transformer and is run; the real class is transformed, verified and compared.
 */
public final class TestPzoBridgeGuard {
    private static final String NAME = PzoBridgeGuardAgent.TARGET;

    /** Loads the bridge from the given bytes and everything else from the directory or jar. */
    private static final class Loader extends URLClassLoader {
        Loader(Path from) throws Exception {
            super(new URL[] {from.toUri().toURL()}, null);
        }

        Class<?> define(byte[] bytes) {
            return defineClass(NAME.replace('/', '.'), bytes, 0, bytes.length);
        }
    }

    private static void check(String name, boolean ok) {
        if (!ok) {
            throw new AssertionError(name);
        }
    }

    private static byte[] transform(byte[] bytes) {
        return new PzoBridgeGuardAgent.Transformer().transform(null, null, NAME, null, null, bytes);
    }

    /** What attached after initialize() (its thread has ended) and onLuaEnvCreated(). */
    private static List<?> run(Path dir, byte[] bytes) throws Exception {
        try (Loader loader = new Loader(dir)) {
            Class<?> bridge = loader.define(bytes);
            bridge.getMethod("initialize").invoke(null);
            Thread hook = (Thread) bridge.getField("hook").get(null);
            hook.join(5000);
            check("hook thread ended", !hook.isAlive());
            bridge.getMethod("onLuaEnvCreated").invoke(null);
            return List.copyOf((List<?>) bridge.getField("attached").get(null));
        }
    }

    /** The class with a constant-pool string of the same length replaced everywhere. */
    private static byte[] rename(byte[] bytes, String from, String to) {
        String text = new String(bytes, StandardCharsets.ISO_8859_1);
        check("constant present: " + from, from.length() == to.length() && text.contains(from));
        return text.replace(from, to).getBytes(StandardCharsets.ISO_8859_1);
    }

    private static List<String> code(MethodModel method) {
        return method.code().stream().flatMap(CodeModel::elementStream)
            .filter(Instruction.class::isInstance).map(Object::toString).toList();
    }

    private static void checkReal(Path jar) throws Exception {
        try (Loader loader = new Loader(jar)) {
            byte[] original;
            try (var in = loader.getResourceAsStream(NAME + ".class")) {
                original = in.readAllBytes();
            }
            byte[] patched = transform(original);
            check("real class patched", patched != null);
            ClassFile classFile = ClassFile.of(ClassFile.ClassHierarchyResolverOption.of(
                ClassHierarchyResolver.ofClassLoading(loader)));
            List<VerifyError> problems = classFile.verify(patched);
            check("real class verifies: " + problems, problems.isEmpty());
            ClassModel before = classFile.parse(original);
            ClassModel after = classFile.parse(patched);
            check("same methods", before.methods().size() == after.methods().size());
            int changed = 0;
            for (int i = 0; i < before.methods().size(); i++) {
                MethodModel old = before.methods().get(i);
                MethodModel now = after.methods().get(i);
                check("same method", old.methodName().equalsString(now.methodName().stringValue())
                    && old.methodType().equalsString(now.methodType().stringValue())
                    && old.flags().flagsMask() == now.flags().flagsMask());
                if (!code(old).equals(code(now))) {
                    changed++;
                    check("only the thread body changed: " + old.methodName(),
                        old.methodName().equalsString(PzoBridgeGuardAgent.THREAD_BODY) && code(now).size() == 1);
                }
            }
            check("one method changed", changed == 1);
            loader.define(patched).getMethods(); // links against the rest of the jar
            System.out.println("real PZOEngineBridge: patched and verified");
        }
    }

    public static void main(String[] args) throws Exception {
        Path dir = Path.of(args[0]);
        byte[] stub = Files.readAllBytes(dir.resolve(NAME + ".class"));
        List<String> main = List.of("main:false");
        check("unpatched stub shows the bug", run(dir, stub).equals(List.of("PZO-Kahlua-Bridge-Hook:true", "main:false")));
        byte[] patched = transform(stub);
        check("stub patched", patched != null);
        check("patched stub only binds on the main thread", run(dir, patched).equals(main));

        check("already patched: left alone", transform(patched) == null);
        for (String[] change : new String[][] {{"runOnGameThread", "runOnGameThrea2"},
                {"onLuaEnvCreated", "onLuaEnvCreate2"}, {"lambda$initialize$0", "lambda$initializ2$0"}}) {
            check("renamed " + change[0], transform(rename(stub, change[0], change[1])) == null);
        }
        check("not a class", transform(new byte[] {1, 2, 3}) == null);
        check("other classes untouched", new PzoBridgeGuardAgent.Transformer().transform(null, null,
            "com/pzoptimizer/GameThreadQueue", null, null, stub) == null);

        if (args.length > 1) {
            checkReal(Path.of(args[1]));
        }
        System.out.println("PZO_BRIDGE_GUARD_TEST_OK");
    }
}
