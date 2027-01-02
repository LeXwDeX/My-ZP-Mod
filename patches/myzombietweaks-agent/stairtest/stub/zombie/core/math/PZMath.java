package zombie.core.math;
public final class PZMath {
    public static final float PI = (float) Math.PI, PI2 = (float) (Math.PI * 2);
    public static int fastfloor(float v) { return (int) Math.floor(v); }
    public static float frac(float v) { return v - fastfloor(v); }
    public static float wrap(float v, float range) { return v - range * (float) Math.floor(v / range); }
}
