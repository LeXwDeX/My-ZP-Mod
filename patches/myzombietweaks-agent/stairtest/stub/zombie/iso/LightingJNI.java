package zombie.iso;
import zombie.characters.IsoPlayer;
public class LightingJNI {
    public static void update(IsoPlayer other) { updatePlayer(0); checkPlayerTorches(IsoPlayer.players[0], 0); checkPlayerTorches(other, 1); }
    private static int checkPlayerTorches(IsoPlayer player, int index) { Trace.see("torch" + index, player); return index; }
    public static void updatePlayer(int index) { Trace.see("light", IsoPlayer.players[index]); }
}
