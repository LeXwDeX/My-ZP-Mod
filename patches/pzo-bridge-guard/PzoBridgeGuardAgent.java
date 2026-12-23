import java.lang.classfile.ClassFile;
import java.lang.classfile.ClassModel;
import java.lang.classfile.CodeModel;
import java.lang.classfile.MethodModel;
import java.lang.classfile.instruction.InvokeInstruction;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.Instrumentation;
import java.lang.reflect.AccessFlag;
import java.security.ProtectionDomain;
import java.util.List;

/**
 * Server-side PzoBridgeGuardAgent: PZOServerEngine 4.7.3 no longer runs Lua from its own thread.
 *
 * PZOEngineBridge.initialize() starts the thread PZO-Kahlua-Bridge-Hook. It hands attemptAttach(true) to
 * GameThreadQueue, which only the client's main loop drains; on a dedicated server the task falls back after 60 s to
 * the hook thread itself and runs Lua while the main thread does (Kahlua is not thread-safe). All it adds to the
 * server is client UI (a main menu tickbox, a notice window): the PZOEngine globals are already bound on the main
 * thread by onLuaEnvCreated(), before mods load. So the thread's body is emptied and the thread ends at once.
 *
 * Fixed upstream in PZO 5.0.3 (PZO-Launcher issue 107): remove this agent when the server moves to that or later.
 * It must be registered before PZO's premain, which loads the class: inject through JAVA_TOOL_OPTIONS.
 */
public final class PzoBridgeGuardAgent {
    static final String TARGET = "com/pzoptimizer/PZOEngineBridge";
    static final String THREAD_BODY = "lambda$initialize$0";
    private static final String LOG = "[PzoBridgeGuard] ";

    private PzoBridgeGuardAgent() {
    }

    public static void premain(String args, Instrumentation inst) {
        inst.addTransformer(new Transformer());
    }

    static final class Transformer implements ClassFileTransformer {
        @Override
        public byte[] transform(Module module, ClassLoader loader, String className,
                                Class<?> classBeingRedefined, ProtectionDomain protectionDomain, byte[] bytes) {
            if (!TARGET.equals(className)) {
                return null;
            }
            try {
                ClassFile classFile = ClassFile.of();
                ClassModel target = classFile.parse(bytes);
                String problem = problem(target);
                if (problem != null) {
                    System.err.println(LOG + "PZOEngineBridge left unchanged: " + problem);
                    return null;
                }
                byte[] patched = classFile.transformClass(target, (builder, element) -> {
                    if (element instanceof MethodModel method && isThreadBody(method)) {
                        builder.transformMethod(method, (body, part) -> {
                            if (part instanceof CodeModel) {
                                body.withCode(code -> code.return_());
                            } else {
                                body.with(part);
                            }
                        });
                    } else {
                        builder.with(element);
                    }
                });
                System.out.println(LOG + "Patched PZOEngineBridge: PZO-Kahlua-Bridge-Hook no longer runs Lua");
                return patched;
            } catch (RuntimeException | LinkageError error) {
                System.err.println(LOG + "PZOEngineBridge left unchanged: " + error);
                return null;
            }
        }

        private static boolean isThreadBody(MethodModel method) {
            return method.methodName().equalsString(THREAD_BODY) && method.methodType().equalsString("()V");
        }

        /** Null for the known shape, else what is different. */
        private static String problem(ClassModel target) {
            List<MethodModel> bodies = target.methods().stream().filter(Transformer::isThreadBody).toList();
            if (bodies.size() != 1 || !bodies.get(0).flags().has(AccessFlag.STATIC)
                || !calls(bodies.get(0), "com/pzoptimizer/GameThreadQueue", "runOnGameThread")) {
                return "no " + THREAD_BODY + "()V that queues the Lua work";
            }
            // the main-thread binding is what makes the thread unnecessary
            boolean boundOnMain = target.methods().stream().anyMatch(method ->
                method.methodName().equalsString("onLuaEnvCreated") && method.methodType().equalsString("()V")
                    && calls(method, TARGET, "attemptAttach"));
            return boundOnMain ? null : "no onLuaEnvCreated() that binds the globals";
        }

        private static boolean calls(MethodModel method, String owner, String name) {
            return method.code().stream().flatMap(CodeModel::elementStream).anyMatch(element ->
                element instanceof InvokeInstruction call && call.owner().asInternalName().equals(owner)
                    && call.name().equalsString(name));
        }
    }
}
