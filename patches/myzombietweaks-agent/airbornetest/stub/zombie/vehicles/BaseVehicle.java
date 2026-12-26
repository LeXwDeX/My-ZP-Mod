package zombie.vehicles;

import java.util.ArrayList;

/** Same member names and descriptors as the game class; each body only records that the original code ran. */
public class BaseVehicle {
    public final zombie.core.physics.Transform jniTransform = new zombie.core.physics.Transform();
    private final ArrayList<Object> breakingObjectsList = new ArrayList<>();
    private float breakingSlowFactor;
    public float z;
    public int scans;

    public float getZ() { return z; }
    public boolean shouldCollideWithCharacters() { return true; }
    public void breakingObjects() { scans++; breakingObjectsList.add("fence"); breakingSlowFactor = 5f; }
    public void damageObjects(float damage) { if (damage > 0f) { scans++; } }
    public boolean isOnScreen() { return false; }
    public int listed() { return breakingObjectsList.size(); }
    public float slow() { return breakingSlowFactor; }
}
