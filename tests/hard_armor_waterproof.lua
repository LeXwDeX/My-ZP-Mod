-- Regression: MZTHardArmorWaterproof raises WaterResistance to 1.0 on metal and hard plastic armour only.
local FILE = "mods/MyZombieTweaks/common/media/lua/shared/MZTHardArmorWaterproof.lua"
local logged = {}
print = function(s) logged[#logged + 1] = s end

local METAL, PAD = "ArmourMeleeHitMetal", "ArmourMeleeHitSportsPadding"
-- name, impact sound, resistance before, resistance after
local CASES = {
    { "Base.Cuirass_Metal", METAL, 0, 1 },
    { "Base.Chainmail_Hand_L", "ArmourMeleeHitChainmail", 0, 1 },
    { "Base.ElbowPad_Left", PAD, 0, 1 },
    { "Base.Hat_HardHat", PAD, 0.5, 1 },
    { "Base.Shinpad_L", nil, 0, 1 },
    { "Kenshi.PlateJacket", METAL, 0, 1 },
    { "Kenshi.SamuraiLegplates", nil, 0, 1 },
    { "Base.ElbowPad_Left_Leather", PAD, 0, 0 },
    { "Base.AthleticCup", PAD, 0, 0 },
    { "Kenshi.MercenaryLeatherArmour", METAL, 0, 0 },
    { "Base.Cuirass_Wood", "ArmourMeleeHitWood", 0, 0 },
    { "Base.GreaveTire_Left", "ArmourMeleeHitRubber", 0, 0 },
    { "Base.TM_Boilersuit_Waterproof", nil, 0.8, 0.8 },
    { "Base.PonchoGreen", nil, 1, 1 },
    { "Base.Axe", nil, 0, 0 },
}
local items = {}
for i, c in ipairs(CASES) do
    local value = c[3]
    items[i] = {
        getFullName = function() return c[1] end,
        getWeaponHitArmourSound = function() return c[2] end,
        getWaterresist = function() return value end,
        setWaterresist = function(_, v) value = v end,
    }
end
local list = { size = function() return #items end, get = function(_, i) return items[i + 1] end }
getScriptManager = function() return { getAllItems = function() return list end } end

dofile(FILE)
for i, c in ipairs(CASES) do
    local got = items[i].getWaterresist()
    if got ~= c[4] then error("ASSERTION FAILED: " .. c[1] .. " expected " .. c[4] .. " got " .. got) end
end
if not logged[1]:find("set on 7 items", 1, true) then error("ASSERTION FAILED: log " .. logged[1]) end
