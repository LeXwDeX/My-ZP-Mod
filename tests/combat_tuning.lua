local root = arg[1] or "mods/MyZombieTweaks/common/media/lua"
local shared = root .. "/shared/MZTCombatTuning.lua"

SandboxVars = {
    MyZombieTweaks = { CombatTuningEnabled = true },
    SimpleSuppressors = { SuppressorDurability = 3 },
}

instanceof = function(_, class)
    return class == "HandWeapon"
end

dofile(shared)

local function near(a, b)
    assert(type(a) == "number", "expected number, got " .. tostring(a))
    assert(math.abs(a - b) < 0.0001, "expected " .. tostring(b) .. ", got " .. tostring(a))
end

local function newWeapon(ranged, opts)
    local w = {
        __class = "HandWeapon",
        _md = {},
        _ranged = ranged,
        _condition = opts.condition,
        _mag = opts.mag,
        _clip = opts.clip or false,
        _insertAll = opts.insertAll or false,
        _range = opts.range,
        _hits = opts.hits,
        _angle = opts.angle,
        _push = opts.push,
        _knock = opts.knock,
    }
    function w:getModData() return self._md end
    function w:isRanged() return self._ranged end
    function w:getConditionLowerChance() return self._condition end
    function w:setConditionLowerChance(v) self._condition = v end
    function w:getMagazineType() return self._mag end
    function w:setMagazineType(v) self._mag = v end
    function w:setContainsClip(v) self._clip = v end
    function w:isInsertAllBulletsReload() return self._insertAll end
    function w:setInsertAllBulletsReload(v) self._insertAll = v end
    function w:getMaxRange() return self._range end
    function w:setMaxRange(v) self._range = v end
    function w:getMaxHitCount() return self._hits end
    function w:setMaxHitCount(v) self._hits = v end
    function w:getMinAngle() return self._angle end
    function w:setMinAngle(v) self._angle = v end
    function w:getPushBackMod() return self._push end
    function w:setPushBackMod(v) self._push = v end
    function w:getKnockdownMod() return self._knock end
    function w:setKnockdownMod(v) self._knock = v end
    return w
end

local gun = newWeapon(true, { condition = 15, mag = "Base.9mmClip", clip = true })
assert(MZTCombatTuning.applyWeapon(gun, "server") == true)
assert(gun._mag == nil, "magazine type must be removed")
assert(gun._clip == false, "clip state must be cleared")
assert(gun._insertAll == true, "converted gun must fill in one native callback")
assert(gun._md.MZT_CT_OrigInsertAllBulletsReload == false, "original insert-all flag must be preserved")
assert(gun._condition == 45, "gun wear must be 3x")
assert(gun._md.MZT_CT_OrigMagazine == "Base.9mmClip")
assert(MZTCombatTuning.applyWeapon(gun, "server") == false, "server apply must be idempotent")
assert(gun._condition == 45, "server reapply must not stack")

-- A client copy starts from the same base and receives its own side marker.
local clientGun = newWeapon(true, { condition = 15, mag = "Base.9mmClip", clip = true })
assert(MZTCombatTuning.applyWeapon(clientGun, "client") == true)
assert(clientGun._condition == 45, "client copy must reach the same target")
assert(clientGun._insertAll == true, "client copy must also fill in one native callback")
assert(clientGun._md.MZT_CT_Applied_server == nil, "client must not borrow server marker")

-- A native magazine-less gun (revolver/shotgun) must keep vanilla behavior.
local native = newWeapon(true, { condition = 15, mag = nil, insertAll = false })
assert(MZTCombatTuning.applyWeapon(native, "server") == true)
assert(native._insertAll == false, "native magazine-less guns must not be changed")

-- Weapons marked by the insert-all builds are already wear-scaled; the new
-- timing migration must restore the one-callback fill without stacking wear.
local legacy = newWeapon(true, { condition = 45, mag = nil, insertAll = false })
legacy._md.MZT_CT_Applied_server = true
legacy._md.MZT_CT_OrigMagazine = "Base.9mmClip"
legacy._md.MZT_CT_OrigInsertAllBulletsReload = false
assert(MZTCombatTuning.applyWeapon(legacy, "server") == true, "legacy marker must restore reload mode")
assert(legacy._insertAll == true, "legacy converted gun must use one-callback fill")
assert(legacy._condition == 45, "legacy wear must not be rescaled")
assert(MZTCombatTuning.applyWeapon(legacy, "server") == false, "legacy migration must be idempotent")

-- Reload timing and XP: full magazine should take 1-3 seconds and award
-- 3.5 bullets' worth of native Reloading XP.
Perks = { Reloading = 1 }
local function fakeCharacter(level)
    return { getPerkLevel = function(_, perk) return level end }
end
assert(MZTCombatTuning.reloadTargetSeconds(fakeCharacter(0)) == 3.0)
assert(MZTCombatTuning.reloadTargetSeconds(fakeCharacter(5)) == 2.0)
assert(MZTCombatTuning.reloadTargetSeconds(fakeCharacter(10)) == 1.0)

local xpAwarded = 0
addXp = function(_, perk, value) xpAwarded = xpAwarded + value end
ZombRand = function(n) return n - 1 end
MZTCombatTuning.grantReloadingBulletXp(fakeCharacter(0), 2)
assert(xpAwarded == 8, "two bullets of Reloading XP expected, got " .. tostring(xpAwarded))

local melee = newWeapon(false, {
    condition = 10,
    range = 1.0,
    hits = 2,
    angle = 0.65,
    push = 0.3,
    knock = 1.5,
})
assert(MZTCombatTuning.applyWeapon(melee, "server") == true)
near(melee._condition, 40)
near(melee._range, 1.35)
near(melee._hits, 4)
near(melee._angle, 0.52)
near(melee._push, 0.45)
near(melee._knock, 2.25)

local capped = newWeapon(false, {
    condition = 0,
    range = 1.0,
    hits = 7,
    angle = 0.65,
    push = 0.3,
    knock = 1.5,
})
MZTCombatTuning.applyWeapon(capped, "server")
assert(capped._condition == 0, "unbreakable weapons must keep zero wear")
assert(capped._hits == 8, "hit count must respect the cap")

-- magazineType is not saved: a marked gun loaded from the save must lose it again
gun._mag = "Base.9mmClip"
assert(MZTCombatTuning.applyWeapon(gun, "server") == true, "reloaded gun must be stripped again")
assert(gun._mag == nil, "magazine type restored by item load must be cleared")
assert(MZTCombatTuning.applyWeapon(gun, "server") == false, "second apply must be idempotent")

assert(MZTCombatTuning.scaledWearChance(0, 4) == nil)
assert(MZTCombatTuning.scaledWearChance(15, 3) == 45)
assert(MZTCombatTuning.scaledWearChance(2, 4) == 8)
assert(MZTCombatTuning.totalAmmo(15, 1, 42) == 58)
assert(MZTCombatTuning.totalAmmo(nil, nil, nil) == 0)

assert(MZTCombatTuning.enforceSuppressorNoWear() == true)
assert(SandboxVars.SimpleSuppressors.SuppressorDurability == 4)

print("COMBAT_TUNING_TEST_OK gun_wear=3 melee_wear=4 range=1.35 hits=4")
