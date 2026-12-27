-- MZTShopCorpse: a corpse made by the server has its animal before anyone sees it.
function isServer() return true end
local picked = 0
function instanceItem(what)
    local data = {}
    return { what = what, getModData = function() return data end,
        createAndStoreDefaultDeadBody = function() picked = picked + 1 data.AnimalType = "doe" end }
end
dofile("mods/MyZombieTweaks/common/media/lua/server/MZTShopCorpse.lua")
assert(instanceItem("Base.CorpseAnimal"):getModData().AnimalType == "doe", "animal picked")
assert(instanceItem("Base.Axe").what == "Base.Axe" and picked == 1, "other items untouched")
print("OK shop_corpse")
