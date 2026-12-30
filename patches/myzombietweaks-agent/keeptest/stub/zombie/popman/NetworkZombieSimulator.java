package zombie.popman;

public class NetworkZombieSimulator {
    private static final NetworkZombieSimulator instance = new NetworkZombieSimulator();
    public static NetworkZombieSimulator getInstance() { return instance; }
    public void becomeLocal(zombie.characters.IsoZombie z) { z.owner = "me"; }
}
