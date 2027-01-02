package zombie.iso;
import java.util.*;
/** Where the character and the camera were at each step of a frame. */
public class Trace {
    public static final Map<String, String> seen = new LinkedHashMap<>();
    public static String fail; // throw at this step
    public static void see(String step, IsoMovingObject who) {
        IsoCamera.FrameState f = IsoCamera.frameState;
        seen.put(step, who.getZ() + "/" + who.getCurrentSquare().z + " camera " + f.camCharacterZ + "/" + f.camCharacterSquare.z);
        if (step.equals(fail)) throw new IllegalStateException(step);
    }
}
