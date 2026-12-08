-- MyZombieTweaks combat/ammo tuning.
-- Pure helpers are shared by client and server; side-specific markers prevent
-- the same item from being scaled twice when an MP item syncs both ways.

MZTCombatTuning = MZTCombatTuning or {}

MZTCombatTuning.VERSION = "0.3.4"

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

-- 0.3.3 added a native one-callback magazine fill. Weapons that were already
-- marked by 0.3.2 never re-enter applyWeapon, so migrate that older marker
-- without touching the already-applied wear/melee values.
local function ensureInsertAllBulletsReload(weapon, md)
    if md.MZT_CT_OrigMagazine == nil then
        return false
    end
    local changed = false
    local current = nil
    if type(weapon.isInsertAllBulletsReload) == "function" then
        local ok, value = pcall(function() return weapon:isInsertAllBulletsReload() end)
        if ok then current = value end
    end
    if md.MZT_CT_OrigInsertAllBulletsReload == nil and current ~= nil then
        md.MZT_CT_OrigInsertAllBulletsReload = current
        changed = true
    end
    if type(weapon.setInsertAllBulletsReload) ~= "function" then
        return changed
    end
    if current ~= true then
        local ok = pcall(function() weapon:setInsertAllBulletsReload(true) end)
        if ok then changed = true end
    end
    return changed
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
        -- Migration for weapons marked by pre-0.3.4 builds: the original
        -- magazine was already removed, so only the new native reload flag
        -- needs to be added. Existing wear/melee values stay untouched.
        return ensureInsertAllBulletsReload(weapon, md)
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
        local magazine = nil
        if type(weapon.getMagazineType) == "function" then
            local ok, value = pcall(function() return weapon:getMagazineType() end)
            if ok then magazine = value end
        end
        if type(magazine) == "string" and magazine ~= "" then
            if md.MZT_CT_OrigMagazine == nil then
                md.MZT_CT_OrigMagazine = magazine
            end
            pcall(function() weapon:setMagazineType(nil) end)
        end
        pcall(function() weapon:setContainsClip(false) end)

        -- Vanilla ISReloadWeaponAction:loadAmmo() loads one round per
        -- loadFinished callback unless this flag is set. For a gun whose
        -- detachable magazine was removed, set it so the same callback fills
        -- the whole magazine from the loose-round pool in one simulated
        -- reload. Native magazine-less guns (revolvers, shotguns, etc.) that
        -- never had a magazine are deliberately left untouched.
        ensureInsertAllBulletsReload(weapon, md)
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
