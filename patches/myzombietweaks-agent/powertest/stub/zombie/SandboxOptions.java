package zombie;

public final class SandboxOptions {
    public static boolean grid = true;
    private static final SandboxOptions instance = new SandboxOptions();
    public static SandboxOptions getInstance() { return instance; }
    public static boolean broken;
    public boolean doesPowerGridExist() {
        if (broken) throw new IllegalStateException("not loaded");
        return grid;
    }
}
