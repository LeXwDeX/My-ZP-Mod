package zombie.iso;
public class IsoMovingObject extends IsoObject {
    private float x, y, z;
    protected IsoGridSquare current;
    public static IsoCell map;
    public float getX() { return x; }
    public float getY() { return y; }
    public float getZ() { return z; }
    public IsoGridSquare getCurrentSquare() { return current; }
    public void setCurrent(IsoGridSquare square) { current = square; }
    public IsoCell getCell() { return map; }
}
