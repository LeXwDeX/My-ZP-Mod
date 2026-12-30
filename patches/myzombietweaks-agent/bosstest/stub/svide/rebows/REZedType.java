package svide.rebows;
public class REZedType {
    public final String key;   // like the real class: "Tyrant"
    public final String type;  // "retyrant"
    float meleeCap = 0.5f;
    float minTimeBetweenPainAnims = 1f;
    public REZedType(String type) { this.type = type; key = "Key of " + type; }
}
