package zombie.characters;
public class IsoPlayer extends IsoGameCharacter {
    public static final IsoPlayer[] players = new IsoPlayer[4];
    public static IsoPlayer getInstance() { return players[0]; }
    public static int getPlayerIndex() { return 0; }
}
