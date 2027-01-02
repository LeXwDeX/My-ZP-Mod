package zombie.iso;
import zombie.iso.sprite.IsoSprite;
public class IsoObject {
    public IsoGridSquare square;
    public IsoSprite sprite = new IsoSprite();
    public IsoSprite getSprite() { return sprite; }
    public IsoCell getCell() { return null; }
}
