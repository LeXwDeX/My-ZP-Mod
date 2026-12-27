package zombie;

import zombie.characters.IsoGameCharacter;
import zombie.inventory.types.HandWeapon;

public class CombatManager {
    private int DoSwingCollisionBoneCheck(IsoGameCharacter owner, HandWeapon weapon, IsoGameCharacter target, int bone, float radius) {
        return target.getAnimationPlayer().bones[bone] <= radius ? bone : -1;
    }

    public int check(IsoGameCharacter target, int bone) {
        return DoSwingCollisionBoneCheck(target, null, target, bone, 0.28f);
    }
}
