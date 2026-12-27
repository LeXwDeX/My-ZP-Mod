-- Sixth Sense range shortened: 16 -> 6 squares, including the corners of the scanned area; own floor only; passive; no trait in character creation, no unlock.
MZT_SIXTH_SENSE = true -- off in the game, the patches are kept
local realPrint = print
print = function() end
local function eq(a, b, m) if a ~= b then error("ASSERTION FAILED: " .. m .. " expected " .. tostring(b) .. " got " .. tostring(a)) end end
local onStart
isServer = function() return false end
local removed = {}
local function event(name) return { Remove = function(f) removed[name] = f end } end
Events = { OnGameStart = { Add = function(f) onStart = f end },
    LevelPerk = event("LevelPerk"), EveryDays = event("EveryDays"), OnZombieDead = event("OnZombieDead") }
SandboxVars = { Moodles = { SixthSenseDynamic = true } }
SixthSenseDynamic = function() end
CharacterCreationProfession = { isTraitEnabled = function() return true end }
dofile("mods/MyZombieTweaks/common/media/lua/client/MZTSixthSenseRange.lua")

SixthSense = nil
onStart() -- without Sixth Sense: no error
eq(SixthSense, nil, "absent")

local nearest
local scanned = {}
SixthSense = { maxCheckSquare = 17, getSixthSenseDistance = function() return nearest end,
    hasSixthSense = function() return false end,
    SquareUpdate = function(_, _, z) scanned[#scanned + 1] = z end }
onStart(); onStart()
eq(SixthSense.maxCheckSquare, 6, "scan range")
for _, case in ipairs({ { 0.5, 0.5 }, { 5.9, 5.9 }, { 6, 1000 }, { 8, 1000 }, { 11.3, 1000 }, { 15.9, 1000 }, { 1000, 1000 } }) do
    nearest = case[1]
    eq(SixthSense.getSixthSenseDistance({}), case[2], "distance " .. case[1])
end
-- upstream scans z-1, z, z+1; also while standing on stairs (fractional z)
for _, playerZ in ipairs({ 0, 2, 0.5 }) do
    scanned = {}
    local player = { getZ = function() return playerZ end }
    for z = playerZ - 1, playerZ + 1 do SixthSense.SquareUpdate(0, 0, z, player, {}) end
    eq(#scanned, 1, "floors scanned at z " .. playerZ)
    eq(scanned[1], playerZ, "floor scanned at z " .. playerZ)
end
local function who(isLocal) return { isLocalPlayer = function() return isLocal end } end
eq(SixthSense.hasSixthSense(who(true)), true, "local player without the trait")
eq(SixthSense.hasSixthSense(who(false)), false, "remote player")
eq(SixthSense.hasSixthSense(nil), false, "no player")
eq(SandboxVars.Moodles.SixthSenseDynamic, false, "unlock flag")
for _, name in ipairs({ "LevelPerk", "EveryDays", "OnZombieDead" }) do eq(removed[name], SixthSenseDynamic, "unlock event " .. name) end
SixthSense.Trait = "sixth"
local function trait(kind) return { getType = function() return kind end } end
eq(CharacterCreationProfession:isTraitEnabled(trait("sixth")), false, "Sixth Sense not offered")
eq(CharacterCreationProfession:isTraitEnabled(trait("other")), true, "other traits offered")
print = realPrint
