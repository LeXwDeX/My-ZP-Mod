package svide.rebows;

import zombie.characters.IsoGameCharacter;
import zombie.inventory.types.HandWeapon;

/** The parts of the real class the patch touches: the cap is read twice, a flinch sets painTimer, knockDown has three exits. */
public class REZed {
    REZedType dc;
    float dcHealth = 1000f, dcHealthMax = 1000f;
    private float painTimer;
    public int flinches, falls;
    public boolean rolls = true, down;

    public REZed(String type) { dc = new REZedType(type); }

    public float health() { return dcHealth; }

    public void takeDCDamage(float damage, HandWeapon weapon, IsoGameCharacter by, boolean head) {
        if (dc.meleeCap > 0f) damage = Math.min(damage, dcHealthMax * dc.meleeCap);
        dcHealth -= damage;
        if (!staggers(true, 0.5f)) {
            painTimer = 0.15f;
            return;
        }
        painTimer = dc.minTimeBetweenPainAnims;
        flinches++;
    }

    private boolean staggers(boolean melee, float chance) { return rolls; }

    public void shove(IsoGameCharacter by) { shoveFlinch(by); }

    private void shoveFlinch(IsoGameCharacter by) {
        if (dcHealth <= 0f) return;
        painTimer = dc.minTimeBetweenPainAnims;
        flinches++;
    }

    public boolean knockDown() {
        if (dc.type.equals("dog")) return down;
        if (dcHealth <= 0f) return false;
        falls++;
        return true;
    }
}