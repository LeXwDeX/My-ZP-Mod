package zombie;
import zombie.iso.*;
public class CombatManager {
    public static float head; // height of the head above the feet
    public static Vector3 getBoneWorldPos(IsoMovingObject who, String bone, Vector3 out) {
        out.x = who.getX(); out.y = who.getY(); out.z = who.getZ() + head;
        return out;
    }
}
