package zombie.iso;

public final class IsoGridSquare {
    public int x;
    public int y;
    public int z;
    public boolean generator;
    public IsoGridSquare(int x, int y, int z) { this.x = x; this.y = y; this.z = z; }
    public boolean haveElectricity() { return generator; }
}
