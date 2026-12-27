-- MZTShopCorpse: a corpse made by the server has its animal before anyone sees it.
function isServer() return true end
local picked = 0
function instanceItem(what)
    local data = {}
    return { what = what, getModData = function() return data end,
        createAndStoreDefaultDeadBody = function() picked = picked + 1
            if picked < 3 then data.AnimalType, data.parts = "rr_car", false else data.AnimalType, data.parts = "doe", true end end }
end
dofile("mods/MyZombieTweaks/common/media/lua/server/MZTShopCorpse.lua")
assert(instanceItem("Base.CorpseAnimal"):getModData().AnimalType == "doe", "a real animal, not a train car")
assert(instanceItem("Base.Axe").what == "Base.Axe" and picked == 3, "other items untouched")
print("OK shop_corpse")
