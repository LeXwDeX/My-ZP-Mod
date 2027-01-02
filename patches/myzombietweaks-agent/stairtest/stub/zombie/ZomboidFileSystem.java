package zombie;
import java.util.*;
public final class ZomboidFileSystem {
    public static final ZomboidFileSystem instance = new ZomboidFileSystem();
    public static List<String> mods = new ArrayList<>();
    public List<String> getModIDs() { return mods; }
}
