package.path = "/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/shared/?.lua;" .. package.path

SandboxVars = { MyZombieTweaks = { CombatTuningEnabled = true } }
Perks = { Reloading = 1 }
WeaponReloadType = { SHOTGUN = 1, REVOLVER = 2, BOLT_ACTION_NO_MAG = 3, DOUBLE_BARREL_SHOTGUN = 4 }
ZombRand = function(n) return n - 1 end

local xp = 0
addXp = function(_, _, value) xp = xp + value end
isServer = function() return true end

local ammo = 0
local level = 0
local gun = {}
function gun:getModData() return { MZT_CT_OrigMagazine = "Base.9mmClip" } end
function gun:getWeaponReloadType() return 0 end
function gun:getCurrentAmmoCount() return ammo end

local character = {}
character.vars = {}
function character:getPerkLevel() return level end
function character:setVariable(key, value) self.vars[key] = value end

local scheduledEvent = nil
emulateAnimEvent = function(netAction, ms, event, parameter)
    scheduledEvent = { ms = ms, event = event, parameter = parameter }
end

ISReloadWeaponAction = {}
function ISReloadWeaponAction.initVars(self)
    self.character:setVariable("ReloadSpeed", 0.8)
end
function ISReloadWeaponAction.animEvent(self)
    ammo = 10
end
function ISReloadWeaponAction.serverStart(self)
    self:initVars()
end
function ISReloadWeaponAction.ejectSpentRounds(self) end
function ISReloadWeaponAction.getDuration(self) return -1 end

dofile("/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/shared/MZTCombatTuning.lua")
assert(MZT_RELOAD_TIMING_INSTALLED == true, "reload timing hook not installed")
assert(MZT_RELOAD_XP_INSTALLED == true, "reload XP hook not installed")

ISReloadWeaponAction.initVars({ gun = gun, character = character })
assert(math.abs(character.vars.ReloadSpeed - (1500 / 3000)) < 0.0001,
    "level 0 should target 3 seconds with the 1.5s handgun animation, got " .. tostring(character.vars.ReloadSpeed))

ISReloadWeaponAction.animEvent({ gun = gun, character = character }, "loadFinished", nil)
assert(xp == 8, "expected 2.5 bullets worth of low-level XP (8 deterministic), got " .. tostring(xp))

-- Reloading 8 => 3.0 - 8 * 0.2 = 1.4s. The server event must match the
-- animation duration and the progress-bar maxTime exactly.
level = 8
local action = setmetatable({
    gun = gun,
    character = character,
    netAction = {},
    bullets = {},
}, { __index = ISReloadWeaponAction })
ISReloadWeaponAction.serverStart(action)
assert(math.abs(character.vars.ReloadSpeed - (1500 / 1400)) < 0.0001,
    "level 8 should speed the 1.5s handgun animation to 1.4s")
assert(action.maxTime == 1400, "progress-bar maxTime should be 1400ms")
assert(action.useProgressBar == true, "reload must use the native progress bar")
assert(ISReloadWeaponAction.getDuration(action) == 1400,
    "LuaTimedActionNew must see the 1400ms target duration")
assert(scheduledEvent and scheduledEvent.ms == 1300 and scheduledEvent.event == "loadFinished",
    "server loadFinished event must be scheduled one tick early at 1300ms")

print("RELOAD_TIMING_XP_TEST_OK speed=" .. tostring(character.vars.ReloadSpeed) .. " xp=" .. tostring(xp))