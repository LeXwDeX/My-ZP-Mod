package zombie.iso;

import java.util.ArrayList;

public final class RoomDef {
    public int level, x, y;
    public boolean explored, doneSpawn;
    public final ArrayList<RoomRect> rects = new ArrayList<>();
    public void CalculateBounds() { x = rects.get(0).x; y = rects.get(0).y; }

    public static final class RoomRect {
        public int x, y, w, h;
        public RoomRect(int x, int y, int w, int h) { this.x = x; this.y = y; this.w = w; this.h = h; }
    }
}
