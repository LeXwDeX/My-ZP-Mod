--[[
MZTWetness - characters get wet at 1/5 of the vanilla speed.

ZomboidGlobals.WetnessIncrease is the engine's one rate for sweat and rain
(ClothingWetness.updateWetness, 42.23.0 bytecode); drying has its own constant,
WetnessDecrease, which stays as it is. Java copies the table in
ZomboidGlobals.Load(), after all shared Lua files have run (see
TimeScaleGlobals.lua), so one edit here is enough: no events, no per-tick code.

This is a balance value of its own, not MZTTimeScale.FACTOR (equal by chance). In multiplayer the server
works out wetness, so the server's copy is the one that counts.
]]

local FACTOR = 0.2

local value = ZomboidGlobals and ZomboidGlobals.WetnessIncrease
if type(value) ~= "number" then
    print("[MyZombieTweaks:Wetness] WetnessIncrease missing or not numeric; skipped")
    return
end

ZomboidGlobals.WetnessIncrease = value * FACTOR
print(string.format("[MyZombieTweaks:Wetness] WetnessIncrease: %.6f -> %.6f (x%.2f)",
    value, ZomboidGlobals.WetnessIncrease, FACTOR))
