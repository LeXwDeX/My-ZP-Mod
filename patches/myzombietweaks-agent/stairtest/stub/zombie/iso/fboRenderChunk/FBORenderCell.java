package zombie.iso.fboRenderChunk;
import zombie.iso.*;
public final class FBORenderCell {
    public boolean skipTiles;
    public int first; // what runs while the vision thread is busy: 0 trees, 1 torch, 2 players
    public IsoObject upper, lower;
    public boolean upperObscures, lowerObscures;
    public void renderInternal() {
        Trace.see("start", IsoCamera.frameState.camCharacter);
        if (skipTiles) return;
        renderTilesInternal(0);
        Trace.see("after tiles", IsoCamera.frameState.camCharacter);
    }
    private void renderTilesInternal(int playerIndex) {
        try {
            Trace.see("tiles", IsoCamera.frameState.camCharacter);
            upperObscures = isPotentiallyObscuringObject(upper);
            lowerObscures = isPotentiallyObscuringObject(lower);
            pzopt.VisPolyAsync.start();
            switch (first) {
                case 0 -> new FBORenderTrees().init();
                case 1 -> pzopt.TorchSource.renderFrame();
                default -> { }
            }
            String afterFirst = pzopt.VisPolyAsync.read;
            if (first < 2 && pzopt.VisPolyAsync.on) Trace.seen.put("vision", afterFirst);
            if (first != 0) new FBORenderTrees().init();
            if (first != 1) pzopt.TorchSource.renderFrame();
            renderPlayers(playerIndex);
            Trace.see("after players", IsoCamera.frameState.camCharacter);
        } catch (UnsupportedOperationException never) {
            throw never;
        }
    }
    private void renderPlayers(int playerIndex) { Trace.see("players", IsoCamera.frameState.camCharacter); }
    private boolean isPotentiallyObscuringObject(IsoObject object) { return false; }
}
