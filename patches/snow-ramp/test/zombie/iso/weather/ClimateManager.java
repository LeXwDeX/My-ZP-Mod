package zombie.iso.weather;

import zombie.GameTime;
import zombie.iso.IsoWorld;

/** Stub with the shape of the 42.23.0 method: three returns, the last one shared by the hour and the minute path. */
public class ClimateManager {
    public static boolean client;
    public boolean forceSnow;
    public float snowFracNow;
    public float snowStrength;
    public float snowFall;
    public float snowMeltStrength;
    public boolean tickIsHourChange;
    private final GameTime gt = GameTime.getInstance();
    private int lastHourStamp = -1;

    private void updateSnow() {
        if (client) {
            IsoWorld.instance.currentCell.setSnowTarget((int) (snowFracNow * 100.0f));
            return;
        }
        if (forceSnow) {
            snowFracNow = 0.7f;
            return;
        }
        if (!tickIsHourChange) {
            if (snowFall < 0.0f) {
                snowFall = 0.0f;
            }
        } else {
            snowStrength = Math.max(0.0f, Math.min(10.0f, snowStrength + snowFall - snowMeltStrength));
            snowFracNow = snowStrength > 7.5f ? 1.0f : snowStrength / 7.5f;
            IsoWorld.instance.currentCell.setSnowTarget((int) (snowFracNow * 100.0f));
            snowFall = 0.0f;
            snowMeltStrength = 0.0f;
        }
    }

    /** As the real update(): the first one after a start is always an hour change. */
    public void update(int hour) {
        tickIsHourChange = hour != lastHourStamp && gt.getMinutes() >= 0;
        lastHourStamp = hour;
        updateSnow();
    }

    public void tick() {
        updateSnow();
    }
}
