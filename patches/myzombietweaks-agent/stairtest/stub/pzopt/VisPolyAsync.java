package pzopt;
import zombie.iso.*;
/** Reads the character and the camera a moment later on its own thread, like the real one. */
public final class VisPolyAsync {
    private static volatile Object job;
    public static volatile boolean on;
    public static volatile String read;
    public static void start() {
        if (!on) return;
        read = null;
        job = new Object();
        Thread t = new Thread(() -> {
            try { Thread.sleep(2); } catch (InterruptedException e) { return; }
            IsoCamera.FrameState f = IsoCamera.frameState;
            read = f.camCharacter.getZ() + "/" + f.camCharacterZ;
            job = null;
        });
        t.setDaemon(true);
        t.start();
    }
}
