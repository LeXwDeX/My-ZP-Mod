package zombie.iso;

public final class IsoMetaGrid {
    static final class MetaGridLoaderThread extends Thread {
        void loadCell(int wx, int wy) { }
        void loadCell(MapFiles files, int wx, int wy) { for (RoomDef room : files.rooms) room.CalculateBounds(); }
    }
}
