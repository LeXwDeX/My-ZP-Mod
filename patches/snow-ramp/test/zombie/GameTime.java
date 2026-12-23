package zombie;

public class GameTime {
    private static final GameTime instance = new GameTime();
    public int minutes;

    public static GameTime getInstance() {
        return instance;
    }

    public int getMinutes() {
        return minutes;
    }
}
