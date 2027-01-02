package zombie.characters;
import zombie.iso.*;
import zombie.vehicles.BaseVehicle;
public abstract class IsoGameCharacter extends IsoMovingObject {
    public BaseVehicle vehicle;
    public float angle;
    public BaseVehicle getVehicle() { return vehicle; }
    public boolean hasActiveModel() { return true; }
    public float getLookAngleRadians() { return angle; }
}
