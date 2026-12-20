--[[
TimeScaleGlobals - merged into MyZombieTweaks.

Core.java calls LuaManager.LoadDirBase() (vanilla shared files and all mod
shared files) and only then calls ZomboidGlobals.Load(). Changing the
ZomboidGlobals table here changes the values Java copies into
ZomboidGlobals.hungerIncrease / thirstIncrease etc., before any player updates.

This is a one-time table edit: no OnTick, no per-player scan, no client logic.
It runs in the shared load phase on both sides, but only the server's
IsoGameCharacter.updateStats_WakeState() uses these constants in multiplayer;
the client receives authoritative stats from the server.
]]--

require "MZTTimeScale"

local FACTOR = MZTTimeScale.FACTOR
local NAMES = {
    "HungerIncrease",
    "HungerIncreaseWhenExercise",
    "HungerIncreaseWhileAsleep",
    "ThirstIncrease",
    "ThirstSleepingIncrease",
}

if not ZomboidGlobals then
    print("[MyZombieTweaks:Globals] ZomboidGlobals table missing; skipped")
    return
end

for _, name in ipairs(NAMES) do
    local value = ZomboidGlobals[name]
    if type(value) == "number" then
        ZomboidGlobals[name] = value * FACTOR
        print(string.format(
            "[MyZombieTweaks:Globals] %s: %.10f -> %.10f (x%.4f)",
            name, value, ZomboidGlobals[name], FACTOR
        ))
    else
        print("[MyZombieTweaks:Globals] " .. name .. " missing or not numeric; skipped")
    end
end

print("[MyZombieTweaks:Globals] constants applied; no per-tick code")
