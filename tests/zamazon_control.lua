local file, sent, hooks = nil, 0, {}
function isClient() return false end
local saved = {}
ModData = { getOrCreate = function() return saved end }
Events = {
    EveryOneMinute = { Add = function(f) table.insert(hooks, f) end },
    OnServerStarted = { Add = function() end },
}
function getFileReader()
    if not file then return nil end
    local i = 0
    return { readLine = function() i = i + 1; return file[i] end, close = function() end }
end
Zamazon = {
    SHOP_PRICE_MIN = 1, SHOP_PRICE_MAX = 1000000,
    ShopRules = { hide = {}, price = {}, priceCar = {} },
    CatalogByType = { ["Base.DeadRat"] = { fullType = "Base.DeadRat" }, ["Base.DeadRatDirty"] = { fullType = "Base.DeadRat" } },
    getVehicle = function(k) return k == "Base.Car" and {} or nil end,
    manualPriceAllowed = function() return true end,
    onShopRulesChanged = function() end,
    Srv = { ensurePrices = function() end, sendShopRules = function() sent = sent + 1 end },
}

dofile("mods/MyZombieTweaks/common/media/lua/server/MZTShopControl.lua")

local function eq(a, b, what) assert(a == b, what .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end

hooks[1]()
eq(sent, 0, "no file, no change")
file = { "# note", "price Base.DeadRat 5", "carprice Base.Car 900", "hide Base.DeadRat", "price Base.Nope 5", "price Base.DeadRat 1.5" }
local applied, rejected = MZTShop.apply(file)
eq(applied, 3, "applied")
eq(#rejected, 2, "rejected")
eq(Zamazon.ShopRules.price["Base.DeadRat"], 5, "price")
eq(Zamazon.ShopRules.priceCar["Base.Car"], 900, "car price")
eq(Zamazon.ShopRules.hide["Base.DeadRat"], true, "hidden")
file = { "unprice Base.DeadRat", "show Base.DeadRat" }
sent = 0
hooks[1](); hooks[1]()
eq(sent, 1, "unchanged file applies once")
eq(Zamazon.ShopRules.price["Base.DeadRat"], nil, "unpriced")
eq(Zamazon.ShopRules.hide["Base.DeadRat"], nil, "shown")

eq(MZTShop.apply({ "price Base.DeadRatDirty 5", "hide Base.DeadRatDirty" }), 0, "variants are rejected")
eq(MZTShop.apply({ "show Base.DeadRatDirty" }), 1, "variants can be cleaned up")

MZTShop.report()
print("OK zamazon_control")
