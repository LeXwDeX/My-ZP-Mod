package zombie;

public final class SandboxOptions {
    public static boolean grid = true;
    private static final SandboxOptions instance = new SandboxOptions();
    public static SandboxOptions getInstance() { return instance; }
    public boolean doesPowerGridExist() { return grid; }
}
