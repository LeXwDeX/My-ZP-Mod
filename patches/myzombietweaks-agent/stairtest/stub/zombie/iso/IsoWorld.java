package zombie.iso;
import zombie.iso.fboRenderChunk.FBORenderCell;
import zombie.iso.weather.fx.WeatherFxMask;
public class IsoWorld {
    public static IsoWorld instance = new IsoWorld();
    public IsoCell currentCell;
    private boolean drawWorld = true;
    public final FBORenderCell cell = new FBORenderCell();
    public void render() { renderInternal(); }
    private void renderInternal() {
        if (!drawWorld) return;
        WeatherFxMask.initMask();
        cell.renderInternal();
        WeatherFxMask.renderFxMask(0);
    }
}
