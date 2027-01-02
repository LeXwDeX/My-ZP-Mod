package zombie.core.properties;
import java.util.*;
import zombie.iso.SpriteDetails.IsoFlagType;
public class PropertyContainer {
    public final Set<IsoFlagType> flags = new HashSet<>();
    public void unset(IsoFlagType flag) { flags.remove(flag); }
}
