-- Items that turn into another form when worn differently cost the same and sell for the same in every form.
local ROOT = (arg and arg[1]) or "mods/MyZombieTweaks/common/media/lua"
dofile(ROOT .. "/shared/MZTZamazonPriceTable.lua")
local price, cap = MZTShop.priceTable.price, MZTShop.priceTable.cap
local function limit(x) return cap[x] or math.floor(price[x] * 0.4) end
local SIDES = { { "FannyPackFront", "FannyPackBack" }, { "_Left", "_Right" }, { "_L$", "_R" }, { "_L_", "_R_" }, { "_Reverse", "" },
    { "HoodieDOWN", "HoodieUP" }, { "HoodieDOWN", "Hoodie" }, { "PaddedDOWN", "Padded" }, { "PonchoTarpDOWN", "PonchoTarp" }, { "PonchoYellowDOWN", "PonchoYellow" } }
local pairsSeen = 0
for x, p in pairs(price) do
    for _, s in ipairs(SIDES) do
        local y, n = string.gsub(x, s[1], s[2])
        if n == 1 and price[y] and not string.find(x, "Glove") then
            pairsSeen = pairsSeen + 1
            if p ~= price[y] or limit(x) ~= limit(y) then error(x .. " " .. p .. "/" .. limit(x) .. " differs from " .. y .. " " .. price[y] .. "/" .. limit(y)) end
        end
    end
end
assert(pairsSeen > 100, "pairs found: " .. pairsSeen)
assert(price["Base.Bag_FannyPackBack_Tarp"] == price["Base.Bag_FannyPackFront_Tarp"])
print("price_forms ok " .. pairsSeen)
