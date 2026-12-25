--[[
MZTHardArmorWaterproof - metal armour and hard plastic guards do not soak up water.

The engine keeps a wetness value for every clothing item and only WaterResistance
slows it, whatever the material; most armour scripts leave it at 0, like cotton.
Here it becomes 1.0 for metal armour and for plastic or metal guards and helmets
worn on the outside. An item reads it from its script and does not save it, so
items that already exist change too. Item scripts are loaded before Lua files.

The impact sound is the only material a script states, so it picks the items;
EXCEPT and EXTRA hold the ones it gets wrong. Leather, wood, bone, tyre, magazine
and kevlar armour stay as they are, and so does waterproof clothing (0.8).
In multiplayer the server works out wetness; clients use the value for tooltips.
]]

local RESISTANCE = 1.0

local HARD_SOUND = {
    ArmourMeleeHitMetal = true,
    ArmourMeleeHitChainmail = true,
    ArmourMeleeHitSportsPadding = true,
}

-- hard sound, but leather, cloth or underwear
local EXCEPT = {}
for _, name in ipairs({
    "Base.ElbowPad_Left_Leather", "Base.ElbowPad_Right_Leather",
    "Base.Kneepad_Left_Leather", "Base.Kneepad_Right_Leather",
    "Base.Gloves_IceHockeyGloves", "Base.Gloves_IceHockeyGloves_Black",
    "Base.Gloves_IceHockeyGloves_Blue", "Base.Gloves_IceHockeyGloves_White",
    "Base.IceHockeyNeckGuard", "Base.AthleticCup",
    "Kenshi.MercenaryLeatherArmour", "Kenshi.ConscriptLeatherArmour",
    "Kenshi.ArmouredRags", "Kenshi.ArmouredRagsColored",
}) do EXCEPT[name] = true end

-- hard plastic or metal, but the script names no sound
local EXTRA = {}
for _, name in ipairs({
    "Base.Shinpad_L", "Base.Shinpad_L_Blue", "Base.Shinpad_L_White",
    "Base.Shinpad_R", "Base.Shinpad_R_Blue", "Base.Shinpad_R_White",
    "Base.Shinpad_HockeyGoalie_L", "Base.Shinpad_HockeyGoalie_L_Blue",
    "Base.Shinpad_HockeyGoalie_L_Red", "Base.Shinpad_HockeyGoalie_L_White",
    "Base.Shinpad_HockeyGoalie_R", "Base.Shinpad_HockeyGoalie_R_Blue",
    "Base.Shinpad_HockeyGoalie_R_Red", "Base.Shinpad_HockeyGoalie_R_White",
    "Base.Hat_ArmyWWII", "Base.Hat_Fireman", "Base.Hat_BicycleHelmet",
    "Base.Hat_BaseballHelmet", "Base.Hat_BaseballHelmet_KY",
    "Base.Hat_BaseballHelmet_Rangers", "Base.Hat_BaseballHelmet_Z",
    "Base.Hat_CrashHelmet", "Base.Hat_CrashHelmet_Police", "Base.Hat_CrashHelmet_Stars",
    "Base.Hat_CrashHelmetFULL", "Base.Hat_CrashHelmetFULL_Black",
    "Base.Hat_CrashHelmetFULL_Spiked", "Base.Hat_CrashHelmetFULL_Black_Spiked",
    "Base.Hat_FootballHelmet", "Base.Hat_FootballHelmet_Blue",
    "Base.Hat_FootballHelmet_Red", "Base.Hat_FootballHelmet_White",
    "Kenshi.SamuraiHelmet", "Kenshi.AncientSamuraiHelmet", "Kenshi.IronHat",
    "Kenshi.PoliceHelmet", "Kenshi.FlaredHelmet",
    "Kenshi.SamuraiLegplates", "Kenshi.AncientSamuraiLegplates",
}) do EXTRA[name] = true end

local items = getScriptManager():getAllItems()
local changed = 0
for i = 0, items:size() - 1 do
    local item = items:get(i)
    local name = item:getFullName()
    if (EXTRA[name] or (HARD_SOUND[item:getWeaponHitArmourSound() or ""] and not EXCEPT[name]))
        and item:getWaterresist() < RESISTANCE then
        item:setWaterresist(RESISTANCE)
        changed = changed + 1
    end
end
print("[MyZombieTweaks:HardArmor] WaterResistance " .. RESISTANCE .. " set on " .. changed .. " items")
