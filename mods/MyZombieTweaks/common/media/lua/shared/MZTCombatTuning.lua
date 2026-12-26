-- MyZombieTweaks combat/ammo tuning.
-- Pure helpers are shared by client and server; side-specific markers prevent
-- the same item from being scaled twice when an MP item syncs both ways.

MZTCombatTuning = MZTCombatTuning or {}

MZTCombatTuning.VERSION = "0.3.70"

local DEFAULTS = {
    noMagazine = true,
    firearmWearMultiplier = 3,      -- 3x fewer condition rolls than vanilla
    meleeWearMultiplier = 4,        -- 4x fewer condition rolls than vanilla
    meleeRangeMultiplier = 1.35,
    meleeMaxHitBonus = 2,
    meleeMaxHitCap = 8,
    meleeMinAngleMultiplier = 0.80,
    meleePushMultiplier = 1.50,
    meleeKnockdownMultiplier = 1.50,
}

local function numberOr(value, fallback)
    if type(value) == "number" then return value end
    return fallback
end

local function booleanOr(value, fallback)
    if type(value) == "boolean" then return value end
    return fallback
end

function MZTCombatTuning.getConfig()
    local vars = SandboxVars and SandboxVars.MyZombieTweaks
    local enabled = booleanOr(vars and vars.CombatTuningEnabled, true)
    if not enabled then return nil end
    return {
        noMagazine = booleanOr(vars and vars.NoMagazineEnabled, DEFAULTS.noMagazine),
        firearmWearMultiplier = numberOr(vars and vars.FirearmWearMultiplier, DEFAULTS.firearmWearMultiplier),
        meleeWearMultiplier = numberOr(vars and vars.MeleeWearMultiplier, DEFAULTS.meleeWearMultiplier),
        meleeRangeMultiplier = numberOr(vars and vars.MeleeRangeMultiplier, DEFAULTS.meleeRangeMultiplier),
        meleeMaxHitBonus = numberOr(vars and vars.MeleeMaxHitBonus, DEFAULTS.meleeMaxHitBonus),
        meleeMaxHitCap = numberOr(vars and vars.MeleeMaxHitCap, DEFAULTS.meleeMaxHitCap),
        meleeMinAngleMultiplier = numberOr(vars and vars.MeleeMinAngleMultiplier, DEFAULTS.meleeMinAngleMultiplier),
        meleePushMultiplier = numberOr(vars and vars.MeleePushMultiplier, DEFAULTS.meleePushMultiplier),
        meleeKnockdownMultiplier = numberOr(vars and vars.MeleeKnockdownMultiplier, DEFAULTS.meleeKnockdownMultiplier),
    }
end

-- ConditionLowerChanceOneIn is a "one in N" roll: larger N means less wear.
function MZTCombatTuning.scaledWearChance(base, multiplier)
    if type(base) ~= "number" or base <= 0 then return nil end
    if type(multiplier) ~= "number" or multiplier <= 1 then return nil end
    local scaled = math.floor(base * multiplier + 0.5)
    if scaled <= base then scaled = base + 1 end
    return scaled
end

function MZTCombatTuning.scaleMeleeStats(base, config)
    local out = {}
    if type(base) ~= "table" or type(config) ~= "table" then return out end

    if type(base.maxRange) == "number" and base.maxRange > 0 then
        out.maxRange = base.maxRange * config.meleeRangeMultiplier
    end
    if type(base.maxHitCount) == "number" and base.maxHitCount > 0 then
        local target = base.maxHitCount + config.meleeMaxHitBonus
        out.maxHitCount = math.min(target, config.meleeMaxHitCap)
    end
    if type(base.minAngle) == "number" and base.minAngle > 0 then
        out.minAngle = math.max(0.05, base.minAngle * config.meleeMinAngleMultiplier)
    end
    if type(base.pushBackMod) == "number" and base.pushBackMod > 0 then
        out.pushBackMod = base.pushBackMod * config.meleePushMultiplier
    end
    if type(base.knockdownMod) == "number" and base.knockdownMod > 0 then
        out.knockdownMod = base.knockdownMod * config.meleeKnockdownMultiplier
    end
    return out
end

function MZTCombatTuning.totalAmmo(loaded, chamber, loose)
    loaded = tonumber(loaded) or 0
    chamber = tonumber(chamber) or 0
    loose = tonumber(loose) or 0
    return math.max(0, loaded) + math.max(0, chamber) + math.max(0, loose)
end

local function remember(md, key, value)
    if md[key] == nil and type(value) == "number" then
        md[key] = value
    end
end

local function setNumber(weapon, setter, value)
    if type(value) ~= "number" or type(weapon[setter]) ~= "function" then return false end
    local ok = pcall(function() weapon[setter](weapon, value) end)
    return ok
end

-- Converted magazine guns fill the magazine in one native load callback, but
-- the full reload action must still take between 1.0 and 3.0 seconds based on
-- the Reloading skill. The native animation's m_SpeedScale is ReloadSpeed, so
-- override the action's calculated speed after vanilla initVars() has selected
-- the gun and set up its bullets.
local RELOAD_BASE_BY_TYPE = {
    SHOTGUN = 700,
    REVOLVER = 767,
    BOLT_ACTION_NO_MAG = 1767,
    DOUBLE_BARREL_SHOTGUN = 2133,
}

-- Natural length of the native load animation at ReloadSpeed = 1.0.
-- The server event and the animation must use the same clock: if the event is
-- shorter than animMs / ReloadSpeed, the action ends while the animation is
-- still playing and the client sees a truncated reload.
function MZTCombatTuning.reloadBaseMs(gun)
    if not gun or type(gun.getWeaponReloadType) ~= "function" then
        return 1500
    end
    local ok, kind = pcall(function() return gun:getWeaponReloadType() end)
    if not ok or kind == nil or type(WeaponReloadType) ~= "table" then
        return 1500
    end
    if kind == WeaponReloadType.SHOTGUN then return RELOAD_BASE_BY_TYPE.SHOTGUN end
    if kind == WeaponReloadType.REVOLVER then return RELOAD_BASE_BY_TYPE.REVOLVER end
    if kind == WeaponReloadType.BOLT_ACTION_NO_MAG then return RELOAD_BASE_BY_TYPE.BOLT_ACTION_NO_MAG end
    if kind == WeaponReloadType.DOUBLE_BARREL_SHOTGUN then return RELOAD_BASE_BY_TYPE.DOUBLE_BARREL_SHOTGUN end
    return 1500
end

function MZTCombatTuning.reloadTargetSeconds(character)
    local level = 0
    if character and type(character.getPerkLevel) == "function" and Perks and Perks.Reloading ~= nil then
        local ok, value = pcall(function() return character:getPerkLevel(Perks.Reloading) end)
        if ok and type(value) == "number" then level = value end
    end
    level = math.max(0, math.min(10, level))
    -- Reloading 0 = 3.0 s, Reloading 10 = 1.0 s.
    return 3.0 - (level / 10) * 2.0
end

function MZTCombatTuning.isConvertedGun(gun)
    if not gun or type(gun.getModData) ~= "function" then
        return false
    end
    local ok, md = pcall(function() return gun:getModData() end)
    return ok and type(md) == "table" and md.MZT_CT_OrigMagazine ~= nil
end

-- Converted guns use one native load callback to fill the magazine; the action
-- itself is timed by the Reloading-based target above.
local function ensureFastMagazineReload(weapon, md)
    if md.MZT_CT_OrigMagazine == nil then
        return false
    end
    if md.MZT_CT_OrigInsertAllBulletsReload == nil then
        md.MZT_CT_OrigInsertAllBulletsReload = false
    end
    local current = false
    if type(weapon.isInsertAllBulletsReload) == "function" then
        local ok, value = pcall(function() return weapon:isInsertAllBulletsReload() end)
        if ok then current = value == true end
    end
    if current == true then
        return false
    end
    if type(weapon.setInsertAllBulletsReload) ~= "function" then
        return false
    end
    local ok = pcall(function() weapon:setInsertAllBulletsReload(true) end)
    return ok
end

function MZTCombatTuning.installReloadTimingHook()
    if MZT_RELOAD_TIMING_INSTALLED then
        return true
    end
    if type(ISReloadWeaponAction) ~= "table" or type(ISReloadWeaponAction.initVars) ~= "function" then
        return false
    end
    MZT_RELOAD_TIMING_INSTALLED = true
    local originalInitVars = ISReloadWeaponAction.initVars
    ISReloadWeaponAction.initVars = function(self)
        originalInitVars(self)
        if not self or not self.gun or not self.character then
            return
        end
        if not MZTCombatTuning.isConvertedGun(self.gun) then
            return
        end
        local target = MZTCombatTuning.reloadTargetSeconds(self.character)
        local base = MZTCombatTuning.reloadBaseMs(self.gun)
        if target > 0 and base > 0 then
            self.character:setVariable("ReloadSpeed", base / (target * 1000))
            self.maxTime = target * 1000
            self.useProgressBar = true
            local gunName = "gun"
            if type(self.gun.getFullType) == "function" then
                local okName, value = pcall(function() return self.gun:getFullType() end)
                if okName then gunName = tostring(value) end
            end
            print(string.format("[MyZombieTweaks:Reload] init gun=%s target=%.2fs anim=%dms speed=%.4f progress=true server=%s",
                gunName, target, base, base / (target * 1000),
                tostring(isServer and isServer())))
        end
    end

    -- The vanilla action is animation-driven (maxTime = -1). Converted guns
    -- need a real maxTime so the standard head progress bar has a duration,
    -- and it must not be stretched by vanilla's moodle/pain modifiers.
    local originalAdjustMaxTime = ISReloadWeaponAction.adjustMaxTime
    if type(originalAdjustMaxTime) == "function" then
        ISReloadWeaponAction.adjustMaxTime = function(self, maxTime)
            if self and self.gun and MZTCombatTuning.isConvertedGun(self.gun) then
                return maxTime
            end
            return originalAdjustMaxTime(self, maxTime)
        end
    end

    -- Vanilla returns -1 from getDuration() so the animation controls the
    -- action. The native progress bar and LuaTimedActionNew need the real
    -- target duration; return it only after initVars() has set maxTime.
    local originalGetDuration = ISReloadWeaponAction.getDuration
    if type(originalGetDuration) == "function" then
        ISReloadWeaponAction.getDuration = function(self)
            if self and self.gun and self.maxTime and self.maxTime > 0
                and MZTCombatTuning.isConvertedGun(self.gun) then
                return self.maxTime
            end
            return originalGetDuration(self)
        end
    end

    -- Vanilla schedules loadFinished at a short base time (1s for handguns),
    -- while the load animation is 1.5s at ReloadSpeed 1.0. That ended the
    -- action at 1.4s while the 1.5s/speed animation was still playing.
    -- Schedule the load event at the same target used by the animation.
    local originalServerStart = ISReloadWeaponAction.serverStart
    if type(originalServerStart) == "function" then
        ISReloadWeaponAction.serverStart = function(self)
            if not self or not self.gun or not self.character or not self.netAction
                or not MZTCombatTuning.isConvertedGun(self.gun) then
                return originalServerStart(self)
            end
            self:initVars()
            if isServer and isServer() then
                self:ejectSpentRounds()
                if not self.bullets then
                    self.netAction:forceComplete()
                    return
                end
            end
            local target = MZTCombatTuning.reloadTargetSeconds(self.character)
            if target > 0 and emulateAnimEvent then
                -- Server ticks are not exact; scheduling at target*1000 fires
                -- about one tick late, after the client's progress bar and
                -- animation have already finished. Schedule one tick early so
                -- the server load event lands at the same visible time.
                local targetMs = math.max(100, target * 1000 - 100)
                emulateAnimEvent(self.netAction, targetMs, "loadFinished", nil)
            else
                originalServerStart(self)
            end
        end
    end
    print("[MyZombieTweaks:Reload] timing hook installed")
    return true
end

-- Vanilla grants Reloading XP once for the single insert-all event. That is
-- one bullet's worth; a magazine reload should be worth 3.5 bullets. Add the
-- missing 2.5 bullets using vanilla's own chance/xp values.
local function rollReloadingBulletXp(character)
    if not character or type(character.getPerkLevel) ~= "function" or not Perks then
        return 0
    end
    local level = 0
    local ok, value = pcall(function() return character:getPerkLevel(Perks.Reloading) end)
    if ok and type(value) == "number" then level = value end
    if level < 5 then
        return 4
    end
    return ZombRand(3) == 0 and 1 or 0
end

function MZTCombatTuning.grantReloadingBulletXp(character, bulletCount)
    if not character or not addXp then
        return 0
    end
    local total = 0
    local whole = math.floor(bulletCount)
    for _ = 1, whole do
        total = total + rollReloadingBulletXp(character)
    end
    local fraction = bulletCount - whole
    if fraction > 0 and ZombRand(1000) < fraction * 1000 then
        total = total + rollReloadingBulletXp(character)
    end
    if total > 0 then
        addXp(character, Perks.Reloading, total)
    end
    return total
end

function MZTCombatTuning.installReloadXpHook()
    if MZT_RELOAD_XP_INSTALLED then
        return true
    end
    if type(ISReloadWeaponAction) ~= "table" or type(ISReloadWeaponAction.animEvent) ~= "function" then
        return false
    end
    MZT_RELOAD_XP_INSTALLED = true
    local originalAnimEvent = ISReloadWeaponAction.animEvent
    ISReloadWeaponAction.animEvent = function(self, event, parameter)
        local before = 0
        if self and self.gun and type(self.gun.getCurrentAmmoCount) == "function" then
            local ok, value = pcall(function() return self.gun:getCurrentAmmoCount() end)
            if ok and type(value) == "number" then before = value end
        end
        local a, b, c = originalAnimEvent(self, event, parameter)
        local okAfter, after = pcall(function() return self.gun:getCurrentAmmoCount() end)
        if okAfter and type(after) == "number" then
            print(string.format("[MyZombieTweaks:Reload] event=%s before=%d after=%d server=%s",
                tostring(event), before, after, tostring(isServer and isServer())))
        end
        if event == "loadFinished"
            and isServer and isServer()
            and self and self.gun and self.character
            and MZTCombatTuning.isConvertedGun(self.gun) then
            if okAfter and type(after) == "number" and after > before then
                MZTCombatTuning.grantReloadingBulletXp(self.character, 2.5)
            end
        end
        return a, b, c
    end
    print("[MyZombieTweaks:Reload] XP hook installed")
    return true
end

pcall(function() require "TimedActions/ISReloadWeaponAction" end)
MZTCombatTuning.installReloadTimingHook()
MZTCombatTuning.installReloadXpHook()

-- Shared files can load before the timed-action module is available. Retry
-- once the game/server is fully initialized; both installers are idempotent.
if Events and Events.OnGameStart then
    Events.OnGameStart.Add(function()
        MZTCombatTuning.installReloadTimingHook()
        MZTCombatTuning.installReloadXpHook()
    end)
end

-- magazineType comes from the item script and is not saved, so a converted gun
-- loaded from the save is a magazine gun again although it is already marked.
local function stripMagazine(weapon, md)
    if type(weapon.getMagazineType) ~= "function" then return false end
    local ok, magazine = pcall(function() return weapon:getMagazineType() end)
    if not ok or type(magazine) ~= "string" or magazine == "" then return false end
    if md.MZT_CT_OrigMagazine == nil then
        md.MZT_CT_OrigMagazine = magazine
    end
    pcall(function() weapon:setMagazineType(nil) end)
    pcall(function() weapon:setContainsClip(false) end)
    return true
end

-- side must be "client" or "server". The two sides share item modData in MP,
-- so separate markers are required; original values keep the result idempotent
-- even when the other side has already applied its copy.
function MZTCombatTuning.applyWeapon(weapon, side)
    if not weapon then return false end
    if type(instanceof) == "function" and not instanceof(weapon, "HandWeapon") then
        return false
    end
    local config = MZTCombatTuning.getConfig()
    if not config then return false end

    local md = weapon:getModData()
    if type(md) ~= "table" then return false end

    side = side or ((isServer and isServer()) and "server" or "client")
    local marker = "MZT_CT_Applied_" .. tostring(side)
    if md[marker] then
        -- Migration for weapons marked by 0.3.2-0.3.5: converted guns use one
        -- native fill callback, timed by the Reloading-based action hook.
        local stripped = false
        if config.noMagazine and md.MZT_CT_OrigMagazine ~= nil then
            stripped = stripMagazine(weapon, md)
        end
        return ensureFastMagazineReload(weapon, md) or stripped
    end

    local ranged = false
    if type(weapon.isRanged) == "function" then
        local ok, value = pcall(function() return weapon:isRanged() end)
        if ok then ranged = value == true end
    end

    -- Remove the detachable-magazine gate. Vanilla then treats the gun as a
    -- magazine-less firearm and loads loose rounds through the normal reload
    -- animation. Existing magazine items become obsolete by design.
    if ranged and config.noMagazine then
        stripMagazine(weapon, md)
        pcall(function() weapon:setContainsClip(false) end)

        -- Fill in one native load callback; the action timing hook above sets
        -- the 1-3 second Reloading-scaled duration.
        ensureFastMagazineReload(weapon, md)
    end

    -- Weapon condition: firearms wear at 1/3; melee at 1/4.
    local baseChance = nil
    if type(weapon.getConditionLowerChance) == "function" then
        local ok, value = pcall(function() return weapon:getConditionLowerChance() end)
        if ok then baseChance = value end
    end
    if type(baseChance) == "number" and baseChance > 0 then
        remember(md, "MZT_CT_OrigConditionLowerChance", baseChance)
        local base = md.MZT_CT_OrigConditionLowerChance
        local multiplier = ranged and config.firearmWearMultiplier or config.meleeWearMultiplier
        setNumber(weapon, "setConditionLowerChance", MZTCombatTuning.scaledWearChance(base, multiplier))
    end

    -- Melee reach, cleave count, arc, and stagger.
    if not ranged then
        local base = {}
        if type(weapon.getMaxRange) == "function" then
            local ok, value = pcall(function() return weapon:getMaxRange() end)
            if ok then base.maxRange = value end
        end
        if type(weapon.getMaxHitCount) == "function" then
            local ok, value = pcall(function() return weapon:getMaxHitCount() end)
            if ok then base.maxHitCount = value end
        end
        if type(weapon.getMinAngle) == "function" then
            local ok, value = pcall(function() return weapon:getMinAngle() end)
            if ok then base.minAngle = value end
        end
        if type(weapon.getPushBackMod) == "function" then
            local ok, value = pcall(function() return weapon:getPushBackMod() end)
            if ok then base.pushBackMod = value end
        end
        if type(weapon.getKnockdownMod) == "function" then
            local ok, value = pcall(function() return weapon:getKnockdownMod() end)
            if ok then base.knockdownMod = value end
        end

        remember(md, "MZT_CT_OrigMaxRange", base.maxRange)
        remember(md, "MZT_CT_OrigMaxHitCount", base.maxHitCount)
        remember(md, "MZT_CT_OrigMinAngle", base.minAngle)
        remember(md, "MZT_CT_OrigPushBackMod", base.pushBackMod)
        remember(md, "MZT_CT_OrigKnockdownMod", base.knockdownMod)

        local original = {
            maxRange = md.MZT_CT_OrigMaxRange,
            maxHitCount = md.MZT_CT_OrigMaxHitCount,
            minAngle = md.MZT_CT_OrigMinAngle,
            pushBackMod = md.MZT_CT_OrigPushBackMod,
            knockdownMod = md.MZT_CT_OrigKnockdownMod,
        }
        local target = MZTCombatTuning.scaleMeleeStats(original, config)
        setNumber(weapon, "setMaxRange", target.maxRange)
        if type(target.maxHitCount) == "number" then
            target.maxHitCount = math.floor(target.maxHitCount + 0.5)
            setNumber(weapon, "setMaxHitCount", target.maxHitCount)
        end
        setNumber(weapon, "setMinAngle", target.minAngle)
        setNumber(weapon, "setPushBackMod", target.pushBackMod)
        setNumber(weapon, "setKnockdownMod", target.knockdownMod)
    end

    md[marker] = true
    md.MZT_CT_Version = MZTCombatTuning.VERSION
    return true
end

-- SimpleSuppressors reads this sandbox value at runtime. 4 = "No wear".
function MZTCombatTuning.enforceSuppressorNoWear()
    local vars = SandboxVars and SandboxVars.SimpleSuppressors
    if type(vars) == "table" then
        vars.SuppressorDurability = 4
        return true
    end
    return false
end
