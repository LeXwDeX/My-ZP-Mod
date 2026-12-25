-- Regression: MZTWetness cuts the engine's wetting rate (sweat and rain) to 1/5 and leaves drying and other constants alone.
local FILE = "mods/MyZombieTweaks/common/media/lua/shared/MZTWetness.lua"
local logged = {}
print = function(s) logged[#logged + 1] = s end
local function eq(a, b, m) if a ~= b then error("ASSERTION FAILED: " .. m .. " expected=" .. tostring(b) .. " actual=" .. tostring(a)) end end

ZomboidGlobals = { WetnessIncrease = 0.015, WetnessDecrease = 0.01, ThirstIncrease = 7 }
dofile(FILE)
eq(string.format("%.6f", ZomboidGlobals.WetnessIncrease), "0.003000", "wetting x0.2")
eq(ZomboidGlobals.WetnessDecrease, 0.01, "drying untouched")
eq(ZomboidGlobals.ThirstIncrease, 7, "other constants untouched")
eq(logged[1], "[MyZombieTweaks:Wetness] WetnessIncrease: 0.015000 -> 0.003000 (x0.20)", "startup log line")

-- a missing or odd value is left alone, with a log line and no error
for _, globals in ipairs({ {}, { WetnessIncrease = "0.015" } }) do
    local before = globals.WetnessIncrease
    ZomboidGlobals, logged = globals, {}
    dofile(FILE)
    eq(ZomboidGlobals.WetnessIncrease, before, "unusable value kept")
    eq(#logged, 1, "skip is logged")
end
ZomboidGlobals, logged = nil, {}
dofile(FILE)
eq(ZomboidGlobals, nil, "no table: nothing created")
eq(#logged, 1, "missing table is logged")
io.write("wetness_rate OK\n")
