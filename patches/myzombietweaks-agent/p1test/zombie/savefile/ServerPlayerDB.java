package zombie.savefile;

import java.util.ArrayList;
import java.util.List;

/** Test stub with the shape of the game's ServerPlayerDB (build 42.23.0) for the one method the agent patches. */
public class ServerPlayerDB {
    public static final List<String> LOG = new ArrayList<>();
    public static byte[] row = {1, 2, 3};
    public static byte[] inserted;

    public static final class NetworkCharacterData {
        byte[] buffer;
        String username;
        int playerIndex;
        String playerName;

        public NetworkCharacterData(String username, String playerName, int playerIndex, byte[] buffer) {
            this.username = username;
            this.playerName = playerName;
            this.playerIndex = playerIndex;
            this.buffer = buffer;
        }
    }

    public void save(NetworkCharacterData data) {
        serverUpdateNetworkCharacterInt(data);
    }

    public byte[] peek(NetworkCharacterData data) {
        return data.buffer;
    }

    private void serverUpdateNetworkCharacterInt(NetworkCharacterData data) {
        if (data.playerIndex < 0 || data.playerIndex >= 4) {
            return;
        }
        LOG.add("select " + data.username);
        if (data.playerIndex == 1) {
            LOG.add("insert");
            inserted = data.buffer;
        } else {
            LOG.add("update");
            row = data.buffer;
        }
    }
}