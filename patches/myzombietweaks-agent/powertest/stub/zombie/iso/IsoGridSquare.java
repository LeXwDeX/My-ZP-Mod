package zombie.iso;

public final class IsoGridSquare {
    public boolean generator;
    public boolean noPower;
    public boolean haveElectricity() { return generator; }
    public boolean isNoPower() { return noPower; }
    public boolean hasGridPower() { return !isNoPower() && zombie.SandboxOptions.getInstance().doesPowerGridExist(); }
}
