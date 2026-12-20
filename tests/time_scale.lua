-- Regression: one time-scale factor (MZTTimeScale) used by every scaled thing, each inside its own function:
-- hunger/thirst globals, campfire fuel per game minute, water pump losses (capped, never 0), food healing per update.
local origNext = _G.next
_G.next = nil
local function eq(a, b, m) if math.abs(a - b) > 1e-9 then error("ASSERTION FAILED: " .. m .. " expected=" .. tostring(b) .. " actual=" .. tostring(a)) end end
local function ok(c, m) if not c then error("ASSERTION FAILED: " .. m) end end

local ROOT = "mods/MyZombieTweaks/common/media/lua/"
function require(name) dofile(ROOT .. "shared/" .. name .. ".lua") end
print = function() end

-- ---- the factor itself
dofile(ROOT .. "shared/MZTTimeScale.lua")
eq(MZTTimeScale.SLOW, 5, "slow 5x")
eq(MZTTimeScale.FACTOR, 0.2, "factor 1/5")

-- ---- hunger / thirst constants
ZomboidGlobals = { HungerIncrease = 10, HungerIncreaseWhenExercise = 20, HungerIncreaseWhileAsleep = 5,
    ThirstIncrease = 10, ThirstSleepingIncrease = 5, FatigueIncrease = 7 }
dofile(ROOT .. "shared/TimeScaleGlobals.lua")
eq(ZomboidGlobals.HungerIncrease, 2, "hunger x0.2")
eq(ZomboidGlobals.HungerIncreaseWhenExercise, 4, "hunger exercise x0.2")
eq(ZomboidGlobals.HungerIncreaseWhileAsleep, 1, "hunger asleep x0.2")
eq(ZomboidGlobals.ThirstIncrease, 2, "thirst x0.2")
eq(ZomboidGlobals.ThirstSleepingIncrease, 1, "thirst asleep x0.2")
eq(ZomboidGlobals.FatigueIncrease, 7, "fatigue untouched")

-- ---- campfire fuel: FACTOR per game minute, independent of the game speed
local startHooks = {}
Events = { OnServerStarted = { Add = function(f) startHooks[#startHooks + 1] = f end } }
local mult = 1
function getGameTime() return { getMultiplier = function() return mult end, getMinutesPerDay = function() return 30 end } end
local function obj(lit, fuel) return { isLit = lit, fuelAmt = fuel, changed = 0, changeFireLvl = function(self) self.changed = self.changed + 1 end } end
local objs = { obj(true, 1), obj(false, 1), obj(true, 0.1) }
SCampfireSystem = { lowerFuelAmount = function() error("vanilla") end, getLuaObjectCount = function() return #objs end, getLuaObjectByIndex = function(_, i) return objs[i] end }
dofile(ROOT .. "server/TimeScaleFire.lua")
startHooks[1](); startHooks[1]()
SCampfireSystem:lowerFuelAmount()
eq(objs[1].fuelAmt, 0.8, "lit fire loses FACTOR per game minute")
eq(objs[2].fuelAmt, 1, "unlit fire untouched")
eq(objs[3].fuelAmt, 0, "fuel never below zero")
ok(objs[1].changed == 1 and objs[2].changed == 0, "fire level updated for lit fires only")
mult = 40
SCampfireSystem:lowerFuelAmount()
eq(objs[1].fuelAmt, 0.6, "same drain at another game speed")

-- ---- water pump
local pumpHooks = {}
Events = { OnServerStarted = { Add = function(f) pumpHooks[#pumpHooks + 1] = f end } }
SandboxVars = { Plumbing = { PumpFilterUsage = 0.0001, PumpEfficiencyLoss = 0.1 } }
dofile(ROOT .. "server/TimeScaleWaterPumpFix.lua")
pumpHooks[1](); pumpHooks[1]()
eq(SandboxVars.Plumbing.PumpFilterUsage, 0.00002, "pump filter x0.2, applied once")
eq(SandboxVars.Plumbing.PumpEfficiencyLoss, 0.01, "pump loss capped at 0.01")
ok(SandboxVars.Plumbing.PumpFilterUsage > 0, "pump still wears")
SandboxVars = nil
pumpHooks = {}
dofile(ROOT .. "server/TimeScaleWaterPumpFix.lua")
pumpHooks[1]() -- no WaterPipes: no error

-- ---- food healing, client: every update, FACTOR of the drain, no saw-tooth
local handlers = {}
Events = { OnPlayerUpdate = { Add = function(f) handlers.update = f end }, OnPlayerDeath = { Add = function(f) handlers.death = f end },
    OnGameStart = { Add = function(f) handlers.start = f end } }
local timer = 1000
local bd = { getHealthFromFoodTimer = function() return timer end, setHealthFromFoodTimer = function(_, v) timer = v end }
local player = { getBodyDamage = function() return bd end }
function getPlayer() return player end
dofile(ROOT .. "client/TimeScaleStats.lua")
local function tick(drain) timer = timer - drain; handlers.update(player) end
handlers.update(player)
local prev = timer
for i = 1, 60 do
    tick(1)
    ok(timer <= prev + 1e-9, "timer never rises while draining (tick " .. i .. ")")
    eq(prev - timer, 0.2, "every tick drains FACTOR x vanilla (tick " .. i .. ")")
    prev = timer
end
tick(40) -- sleeping speed: the vanilla drain is multiplied by the game speed, so is the scaled one
eq(prev - timer, 8, "drain follows the game speed")
timer = timer + 500; handlers.update(player); prev = timer
eq(prev, timer, "refill kept in full")
tick(1); eq(prev - timer, 0.2, "drain after a refill scaled")
handlers.update({}) -- other player: ignored
handlers.death(); prev = timer
tick(1); eq(prev - timer, 1, "baseline reset: the first sample after a death is not scaled")
_G.next = origNext
io.write("time_scale OK\n")
