import java.nio.file.*;
import java.util.regex.*;
import se.krka.kahlua.j2se.J2SEPlatform;
import se.krka.kahlua.luaj.compiler.LuaCompiler;
import se.krka.kahlua.vm.*;

/** Runs MZTSableLuzWrap.lua and the CN texts on the game's own Lua engine: one character is one unit there, not bytes. */
public class SableLuzWrapKahlua {
    public static void main(String[] a) throws Exception {
        Path root = Path.of(a[0], "mods/MyZombieTweaks/common/media/lua");
        KahluaTable env = J2SEPlatform.getInstance().newEnvironment();
        KahluaThread thread = new KahluaThread(J2SEPlatform.getInstance(), env);
        KahluaTable tr = J2SEPlatform.getInstance().newTable();
        Matcher m = Pattern.compile("\"(IGUI_[^\"]+)\": \"((?:[^\"\\\\]|\\\\.)*)\"").matcher(Files.readString(root.resolve("shared/Translate/CN/IG_UI.json")));
        while (m.find()) tr.rawset(m.group(1), m.group(2));
        env.rawset("TR", tr);
        for (String[] s : new String[][] { { Files.readString(Path.of(a[0], "tests/kahlua/sableluz_wrap_before.lua")), "before" },
                { Files.readString(root.resolve("client/MZTSableLuzWrap.lua")), "MZTSableLuzWrap.lua" },
                { Files.readString(Path.of(a[0], "tests/kahlua/sableluz_wrap_after.lua")), "after" } }) {
            Object[] r = thread.pcall(LuaCompiler.loadstring(s[0], s[1], env), new Object[0]);
            if (r[0] != Boolean.TRUE) { System.out.println("FAIL " + s[1] + ": " + r[1] + " " + (r.length > 2 ? r[2] : "")); System.exit(1); }
            if (s[1].equals("after")) System.out.println(r[1]);
        }
    }
}
