package zombie.iso;
import java.util.*;
import zombie.characters.IsoZombie;
import zombie.core.properties.PropertyContainer;
import zombie.iso.SpriteDetails.*;
import zombie.iso.areas.IsoRoom;
public final class IsoGridSquare {
    public IsoRoom room;
    public long roomId = -1;
    public int x, y, z;
    public IsoZombie zombie;
    public final Set<IsoObjectType> types = new HashSet<>();
    public final PropertyContainer properties = new PropertyContainer();
    public long getRoomID() { return roomId; }
    public boolean has(IsoFlagType flag) { return properties.flags.contains(flag); }
    public boolean has(IsoObjectType type) { return types.contains(type); }
    public PropertyContainer getProperties() { return properties; }
    public boolean HasElevatedFloor() { return HasStairs(); }
    public boolean HasStairs() { return !types.isEmpty(); }
    public boolean HasStairsNorth() { return has(IsoObjectType.stairsTN) || has(IsoObjectType.stairsMN) || has(IsoObjectType.stairsBN); }
    public IsoZombie getZombie() { return zombie; }
}
