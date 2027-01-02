package zombie.iso;
import zombie.characters.IsoGameCharacter;
public class IsoCamera {
    public static final FrameState frameState = new FrameState();
    public static IsoGameCharacter getCameraCharacter() { return frameState.camCharacter; }
    public static final class FrameState {
        public int frameCount, playerIndex;
        public float camCharacterX, camCharacterY, camCharacterZ;
        public IsoGameCharacter camCharacter;
        public IsoGridSquare camCharacterSquare;
    }
}
