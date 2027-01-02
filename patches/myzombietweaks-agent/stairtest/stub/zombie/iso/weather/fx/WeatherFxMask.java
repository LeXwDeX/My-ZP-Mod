package zombie.iso.weather.fx;
import zombie.characters.IsoPlayer;
import zombie.iso.*;
public class WeatherFxMask {
    public static void initMask() { Trace.see("mask", IsoCamera.frameState.camCharacter); }
    public static void renderFxMask(int index) { Trace.see("fx", IsoPlayer.players[index]); }
}
