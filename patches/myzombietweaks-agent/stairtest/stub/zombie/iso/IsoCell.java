package zombie.iso;
import java.util.*;
public class IsoCell {
    public final Map<String, IsoGridSquare> squares = new HashMap<>();
    public IsoGridSquare getGridSquare(int x, int y, int z) { return squares.get(x + "," + y + "," + z); }
}
