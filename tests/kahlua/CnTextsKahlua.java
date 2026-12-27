import java.nio.file.*;
import se.krka.kahlua.j2se.J2SEPlatform;
import se.krka.kahlua.luaj.compiler.LuaCompiler;
import se.krka.kahlua.vm.*;

/** Runs the tests of the files that carry Chinese texts on the game's own Lua engine, which garbles characters typed into a string. */
public class CnTextsKahlua {
    static KahluaTable env;
    static KahluaThread thread;

    static void run(String source, String name) throws Exception {
        Object[] r = thread.pcall(LuaCompiler.loadstring(source, name, env), new Object[0]);
        if (r[0] != Boolean.TRUE) { System.out.println("FAIL " + name + ": " + r[1] + " " + (r.length > 2 ? r[2] : "")); System.exit(1); }
    }

    /** The tests are written for lua5.1: their expected texts are turned into the bytes the engine understands. */
    static String escaped(String s) {
        StringBuilder b = new StringBuilder();
        s.codePoints().forEach(c -> {
            if (c < 128) b.append((char) c);
            else for (byte x : new String(Character.toChars(c)).getBytes(java.nio.charset.StandardCharsets.UTF_8)) b.append(String.format("\\%03d", x & 255));
        });
        return b.toString();
    }

    public static void main(String[] a) throws Exception {
        for (int i = 1; i < a.length; i++) {
            env = J2SEPlatform.getInstance().newEnvironment();
            thread = new KahluaThread(J2SEPlatform.getInstance(), env);
            env.rawset("dofile", (JavaFunction) (frame, n) -> {
                try { run(Files.readString(Path.of(a[0], (String) frame.get(0))), (String) frame.get(0)); } catch (Exception e) { throw new RuntimeException(e); }
                return 0;
            });
            run(escaped(Files.readString(Path.of(a[0], a[i]))), a[i]);
        }
        System.out.println("CNTEXTS_KAHLUA OK " + (a.length - 1));
    }
}
