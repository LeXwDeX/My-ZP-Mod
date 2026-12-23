package zombie.iso;

public class IsoCell {
    public int target;
    public int writes;

    public void setSnowTarget(int value) {
        target = value;
        writes++;
    }
}
