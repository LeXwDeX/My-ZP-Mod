-- The listed prices replace the shop's own, crafted goods are capped, and part-full fuel containers
-- are worth the empty one.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end
local function round(n) return math.floor(n + 0.5) end

local boot = {}
Events = { OnGameBoot = { Add = function(f) table.insert(boot, f) end } }
Fluid = { Petrol = "petrol" }
function instanceof(o, class) return class == "Moveable" and o.moveable == true end
local multiplier, manual, manualCar = 100, {}, {}
local function entry(ft, dc, extra)
    local e = { fullType = ft, displayCategory = dc, categoryId = 1, price = 500 }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
end
local cards = { "Mod.CardCommon", "Mod.CardCommon2", "Mod.CardRare" }
local list = { entry("Base.PropaneTank", "Material"), entry("Base.BlowTorch", "Tool"), entry("Base.FabricRoll_DenimBlue", "Material"), entry("Base.CorpseAnimal", "Food"), entry("MeatExpansion.Elk_Whole", "Food"), entry("Mod.Turret", "Weapon"), entry("Mod.New", "WepFire"),
    entry("Mod.Gift", "Junk", { original = true, basePrice = 77 }), entry("Mod.Box", "Junk"), entry("Mod.Piece", "Junk"),
    entry("Mod.BrokenGlass", "Junk"), entry("Mod.ArmourA", "Junk"), entry("Mod.ArmourB", "Junk") }
for _, ft in ipairs(cards) do table.insert(list, entry(ft, "PokemonCard")) end
local car = { fullName = "Base.Car", basePrice = 1 }
local Z
Z = {
    sb = function(key, default) return key == "PriceMultiplier" and multiplier or default end,
    itemDisplayCategory = function(s) return s end,
    refreshEntryPrice = function(e)
        e.normalPrice = round(e.basePrice * multiplier / 100)
        e.price = manual[e.fullType] or e.normalPrice
    end,
    refreshVehiclePrice = function(i) i.normalPrice = 1; i.price = manualCar[i.fullName] or 1 end,
    PackFrom = { ["Mod.Piece"] = { kind = "unit", src = "Mod.Box", n = 10 } },
    manualPrice = function(ft) return manual[ft] end,
    manualCarPrice = function(name) return manualCar[name] end,
    manualFinal = function(n) return n end,
    isBrokenEntry = function(e) return e.fullType:find("Broken") ~= nil end,
    orderItemOk = function() return true end,
    sellOverrideState = function(ft) return ft == "Base.PropaneTank" and "deny" or nil end,
    refreshPackPrices = function()
        for ft, link in pairs(Z.PackFrom) do Z.CatalogByType[ft].price = Z.CatalogByType[link.src].price / link.n end
    end,
    sellRatio = function() return 0.25 end,
    sellUnit = function(price) return round(price * 0.38) end,
    payPrice = function(e) return e.price end,
    -- by the server's English names, which tell old newspapers from new ones
    sameCatalogEntry = function(a, b) return a == b or not (a:find("Newspaper") or b:find("Newspaper")) end,
    itemKey = function(i) return i.ft end,
    Catalog = {}, refineBegin = function() end,
    -- the shop merges the three cards into the first one
    refineStep = function()
        for _, ft in ipairs(cards) do Z.CatalogByType[ft] = Z.CatalogByType[cards[1]] end
        Z.Catalog[1] = { Z.CatalogByType[cards[1]] }
        Z.refined = true
        return true
    end,
    Furn = { install = function() setmetatable(Z.CatalogByType, { __index = function(_, k) if k == "ZF:x" then return "sofa" end end }) end },
}
Z.refreshAllPrices = function()
    for _, e in ipairs(list) do if not Z.isBrokenEntry(e) then Z.refreshEntryPrice(e) end end
    Z.refreshVehiclePrice(car)
    Z.refreshPackPrices()
end
Zamazon = Z

assert(loadfile("mods/MyZombieTweaks/common/media/lua/shared/MZTZamazonPriceTable.lua"))()
assert(next(MZTShop.priceTable.price), "the generated table loads")
for ft, cap in pairs(MZTShop.priceTable.cap) do assert(cap < MZTShop.priceTable.price[ft], "cap under price: " .. ft) end
do -- the cheapest goods are told apart at a glance
    local p = MZTShop.priceTable.price
    local dung, shirt, trousers = p["Base.Dung_Rat"], p["Base.Tshirt_DefaultTEXTURE"], p["Base.Trousers_DefaultTEXTURE"]
    assert(dung <= 2 and shirt >= dung + 10 and trousers >= shirt + 8, "cheap goods are spread out")
end
eq(MZTShop.priceTable.price["Base.SleepingBag_Camo"], 220, "sleeping bag") eq(MZTShop.priceTable.price["Base.SleepingBag_HighQuality_Brown"], 550, "good sleeping bag")
do -- full fabric rolls sell like bought goods, whatever a one-use roll costs to make; blue ones like the other denim
    local p, cap = MZTShop.priceTable.price, MZTShop.priceTable.cap
    for _, c in ipairs({ "Cotton", "DenimBlue", "DenimDarkBlue", "DenimBlack" }) do
        local ft = "Base.FabricRoll_" .. c
        assert(p[ft] >= 200 and (cap[ft] or p[ft]) >= p[ft] * 0.25, "full roll not capped: " .. ft)
    end
    eq(p["Base.FabricRoll_DenimBlue"], p["Base.FabricRoll_DenimBlack"], "denim rolls cost the same")
    -- twenty garments merge into a full roll: even at the best discount and the best sale bonuses that must not pay
    for roll, clothes in pairs({ Cotton = { "Apron_BBQ", "BoobTube", "Shirt_CropTopNoArmTINT" },
        DenimBlue = { "Shirt_NoSleeves_Crafted_Denim", "Dress_Knees_Crafted_Denim", "Shirt_Crafted_Denim", "Dress_Long_Crafted_Denim", "Bandeau_Denim" } }) do
        local ft = "Base.FabricRoll_" .. roll
        local best = math.min(round(p[ft] * 0.25 * 1.3 * 1.1 * 1.06), cap[ft] or math.huge)
        for _, c in ipairs(clothes) do assert(20 * round(p["Base." .. c] * 0.55) >= best, "a roll made of bought clothes pays: " .. c) end
    end
    assert(cap["Base.GunPowder"] == nil or cap["Base.GunPowder"] >= 14, "a full jar of gunpowder holds ten rounds' worth")
end
do -- nothing bought here may be unpacked or made into something that sells for more, whatever the scanner and the bonuses
    local p, cap = MZTShop.priceTable.price, MZTShop.priceTable.cap
    local function total(goods, unit)
        local sum = 0
        for name, n in pairs(goods) do sum = sum + n * unit(name:find("%.") and name or "Base." .. name) end
        return sum
    end
    local loops = {
        { { WireStack = 1 }, { Wire = 12 } }, { { BarbedWireStack = 1 }, { BarbedWire = 12 } }, { { SheetRopeBundle = 1 }, { SheetRope = 12 } },
        { { CigarettePack = 1 }, { CigaretteSingle = 20 }, 2 },     -- a cigarette never sells below $1
        { { Gravelbag = 5 }, { LongJohns_Crafted_Burlap = 1 } }, { { Gravelbag = 2 }, { Bag_Gunny = 1 }, 2 },     -- thread not counted
        { { Gravelbag = 2 }, { Bag_ClothSatchel_Burlap = 1 }, 2 }, { { Gravelbag = 1 }, { Gorget_Burlap = 1 }, 1 },
        { { Kettle = 1, LongHandle = 1, DenimStrips = 2, NutsBolts = 1, Rope = 1 }, { KettleMace_Wood = 1 } },
        { { Kettle = 1, MetalPipe = 1, DenimStrips = 2, NutsBolts = 1, Rope = 1 }, { KettleMace_Metal = 1 } },
        { { Bucket = 1, LongHandle = 1, DenimStrips = 2, NutsBolts = 1 }, { BucketMace_Wood = 1 } },
        { { Bucket = 1, MetalPipe = 1, DenimStrips = 2, NutsBolts = 1 }, { BucketMace_Metal = 1 } },
    }
    for _, made in ipairs({ { GoldCup = 1 }, { Goblet_Gold = 1 }, { Hat_HockeyMask_Gold = 1 }, { Fork_Gold = 2 }, { Spoon_Gold = 2 }, { ButterKnife_Gold = 2 }, { GoldCoin = 10 } }) do
        table.insert(loops, { { Lantern_Hurricane_Gold = 1 }, made })
    end
    for _, tier in ipairs({ { 1.1, 0.9 }, { 0.8, 1.2 }, { 0.55, 1.3 * 1.1 * 1.06 } }) do
        for i, loop in ipairs(loops) do
            local cost = total(loop[1], function(ft) return math.max(1, round(p[ft] * tier[1])) end)
            local sale = total(loop[2], function(ft) return math.max(1, math.min(round(p[ft] * 0.25 * tier[2]), cap[ft] or math.huge)) end)
            assert(sale <= cost + (loop[3] or 0), "profit loop " .. i .. ": " .. cost .. " -> " .. sale)
        end
    end
    eq(p["OCP.RakeHeadCarton"], 6 * p["OCP.RakeHeadBox"], "a carton of rake heads is six boxes")
end
do -- cards go by rarity, and sealed goods cost more than their cards sell for
    local p, n = MZTShop.priceTable.price, 0
    eq(p["PokemonTCG.BS046Charmander"], 10, "common card")
    eq(p["PokemonTCG.BS004Charizard"], 300, "holo rare card")
    eq(p["PokemonTCG.DF100Charizard"], 10000, "gold star card")
    eq(p["PokemonTCG.WP009Mew"], 2000, "same name and picture as a cheaper promo card")
    eq(p["PokemonTCG.HP107WaterEnergy"], 10, "basic energy")
    for ft, price in pairs(p) do
        local set = ft:match("^PokemonTCG%.Pack(%w+)$")
        if set then
            n = n + 1
            assert(price >= 300 and math.abs(p["PokemonTCG.Box" .. set] - 36 * price) <= 100, "box of 36 packs: " .. set)
        end
    end
    eq(n, 31, "every set has a pack")
    assert(p["PokemonTCG.EmptyBoosterBox"] <= 2 and p["PokemonTCG.PTCGEmptyThemeDeck"] <= 2, "empty boxes are worthless")
end
for name in pairs(MZTShop.priceTable.car) do assert(name:find("^%w+%.%w"), "full vehicle name: " .. name) end
local listed = MZTShop.priceTable
MZTShop.priceTable = { price = { ["Base.PropaneTank"] = 665, ["Base.BlowTorch"] = 565, ["Base.FabricRoll_DenimBlue"] = 670, ["Base.CorpseAnimal"] = 60, ["MeatExpansion.Elk_Whole"] = 120, ["Mod.Turret"] = 30000, ["PokemonTCG.PackBS"] = 335, ["Mod.Box"] = 100, ["Mod.Piece"] = 11, ["Mod.BrokenGlass"] = 13, ["Mod.ArmourA"] = 90, ["Mod.ArmourB"] = 90,
        [cards[1]] = 4, [cards[2]] = 4, [cards[3]] = 310, ["Base.Newspaper"] = 18, ["Base.Newspaper_Times_New"] = 18, ["Base.Newspaper_New"] = 20 },
    cap = { ["Mod.Turret"] = 4400, ["Mod.ArmourA"] = 0 }, car = { ["Base.Car"] = 18000 }, byCategory = { Weapon = 195 } }
assert(loadfile("mods/MyZombieTweaks/common/media/lua/shared/MZTZamazonPrices.lua"))()
for _, group in ipairs(MZTShop.oneProduct) do -- types shown as one card have one price, or the window would keep them apart
    for _, ft in ipairs(group) do
        assert(listed.price[ft] and listed.price[ft] == listed.price[group[1]] and listed.cap[ft] == listed.cap[group[1]], "one price: " .. ft)
    end
end
PTCGVendingData = { precio = { BS = 30 } }
for _, f in ipairs(boot) do f() end
eq(PTCGVendingData.precio.BS, 335, "card machine follows the shop")
eq(Z.itemDisplayCategory("WepFire"), "Weapon", "renamed category")
eq(Z.itemDisplayCategory("PokemonCard"), "PokemonCard", "unknown category kept")

-- what the shop does at boot
Z.CatalogByType = {}
for _, e in ipairs(list) do e.displayCategory = Z.itemDisplayCategory(e.displayCategory); Z.CatalogByType[e.fullType] = e end
Z.CatalogByType["Mod.TurretDirty"] = Z.CatalogByType["Mod.Turret"]      -- the shop does this with dirty, wet, opened... versions
Z.Furn.install()
Z.refreshAllPrices()
local by = Z.CatalogByType
eq(by["Base.PropaneTank"].price, 665, "listed price")
eq(by["Mod.New"].price, 195, "new item: middle price of its category")
eq(by["Mod.Gift"].price, 77, "the shop's own goods keep their price")
eq(by["Mod.Piece"].price, 11, "loose piece has its own price")
eq(car.price, 18000, "car")
eq(by["Mod.BrokenGlass"].price, 13, "broken goods get the listed price too")
manual["Mod.Box"], manualCar["Base.Car"] = 50, 999
Z.refreshAllPrices()
eq(by["Mod.Piece"].price, 5, "follows a box priced by hand")
eq(car.price, 999, "car priced by hand")
manual, manualCar = {}, {}
Z.refreshAllPrices()

local function sell(ft) return Z.sellUnit(by[ft].price, false, "prime", 0, false, nil, 0, ft) end
eq(sell("Mod.Turret"), 4400, "crafted goods capped")
eq(sell("Mod.TurretDirty"), 4400, "nor does a dirty one get around the cap")
eq(sell("Base.PropaneTank"), 253, "others not")
eq(sell("Mod.ArmourA"), 1, "never below $1")
eq(Z.payPrice(by["Mod.Turret"]), 17600, "bets value it by what it sells for")

-- fuel containers
local function tank(uses, ft) return { ft = ft or "Base.PropaneTank", getFullType = function(s) return s.ft end, getFluidContainer = function() end,
    getCurrentUses = function() return uses end, getMaxUses = function() return 5000 end } end
local function can(ft, full, fluid) return { ft = ft, getFluidContainer = function()
    return { isFull = function() return full end, contains = function(_, f) return f == fluid end, isMixture = function() return false end }
end } end
eq(MZTShop.itemKey(tank(5000)), "Base.PropaneTank", "full tank")
eq(MZTShop.itemKey(tank(4999)), "Base.PropaneTank#partial", "one use short")
eq(MZTShop.itemKey(tank(0)), "Base.PropaneTank#partial", "empty tank")
eq(MZTShop.itemKey(can("Base.PetrolCan", true, "petrol")), "Base.PetrolCan", "full of petrol")
eq(MZTShop.itemKey(can("Base.PetrolCan", true, "water")), "Base.PetrolCan#partial", "full of water")
eq(MZTShop.itemKey({ ft = "Mod.Box" }), "Mod.Box", "other items untouched")
-- placeable loot carries the name of its picture, its script the listed one
local function moveable(ft, script) return { ft = ft, moveable = true,
    getScriptItem = function() return script and { getFullName = function() return script end } end } end
eq(MZTShop.itemKey(moveable("Mod.sprite_01_31", "Mod.Box")), "Mod.Box", "looted decoration is known by its script")
eq(MZTShop.itemKey(moveable("Mod.sprite_01_31", "Mod.Unlisted")), "Mod.sprite_01_31", "a script the shop does not list")
eq(MZTShop.itemKey(moveable("Mod.sprite_01_31")), "Mod.sprite_01_31", "no script")
eq(MZTShop.itemKey(moveable("Moveables.sprite_01_31", "Mod.Box")), "Moveables.sprite_01_31", "furniture from the map stays furniture")
eq(MZTShop.itemKey(moveable("Mod.Piece", "Mod.Box")), "Mod.Piece", "a listed type is kept")
eq(MZTShop.withPartials(function() return Z.itemKey(moveable("Mod.sprite_01_31", "Mod.Box")) end), "Mod.Box", "the same during a sale")
eq(by["Base.PropaneTank#partial"].price, 255, "empty price")
eq(MZTShop.itemKey(tank(5000, "Base.BlowTorch")), "Base.BlowTorch", "unused torch")
eq(MZTShop.itemKey(tank(4999, "Base.BlowTorch")), "Base.BlowTorch#partial", "used torch") eq(by["Base.BlowTorch#partial"].price, 127, "used torch")
eq(MZTShop.itemKey(tank(5000, "Base.FabricRoll_DenimBlue")), "Base.FabricRoll_DenimBlue", "full roll")
eq(MZTShop.itemKey(tank(1, "Base.FabricRoll_DenimBlue")), "Base.FabricRoll_DenimBlue#partial", "roll made of one garment") eq(by["Base.FabricRoll_DenimBlue#partial"].price, 20, "used roll")
eq(Z.orderItemOk(tank(4999)), false, "orders want a full one")
eq(Z.orderItemOk(tank(5000)), true, "full one accepted")
eq(Z.sellOverrideState("Base.PropaneTank#partial"), "deny", "never buy covers the part-full ones")
eq(Z.sellOverrideState("Mod.Box"), nil, "others have none")
eq(by["ZF:x"], "sofa", "furniture keys still resolve")
for ft in pairs(by) do assert(not ft:find("#"), "not listed in the catalogue") end
eq(Z.itemKey(tank(1)), "Base.PropaneTank", "plain key outside a sale")
-- animal corpses go by weight
local function corpse(kg, data)
    data = data or { AnimalType = "x", parts = true }
    return { ft = "Base.CorpseAnimal", getFullType = function(s) return s.ft end, getModData = function() return data end,
        getActualWeight = function() return kg end }
end
for _, c in ipairs({ { 150, "", 60, "deer" }, { 50, "", 60, "sheep" }, { 20, "#medium", 40, "fawn" }, { 14, "#small", 20, "raccoon" },
    { 3, "#small", 20, "rabbit" }, { 0.1, "#scraps", 4, "mouse" } }) do
    local key = MZTShop.itemKey(corpse(c[1]))
    eq(key, "Base.CorpseAnimal" .. c[2], c[4]); eq(by[key].price, c[3], c[4])
end
eq(MZTShop.itemKey(corpse(150, { AnimalType = "doe" })), "Base.CorpseAnimal#scraps", "already butchered")
eq(MZTShop.itemKey(corpse(150, { AnimalType = "doe", parts = true, skeleton = "true" })), "Base.CorpseAnimal#scraps", "skeleton")
eq(MZTShop.itemKey(corpse(0.05, {})), "Base.CorpseAnimal", "no animal picked yet")
eq(Z.orderItemOk(corpse(3)), false, "orders pay for a large one") eq(Z.orderItemOk(corpse(150)), true, "large one accepted")
eq(by["Base.CorpseAnimal#small"].partial, false, "not labelled as part-full")
-- Meat Expansion's carcasses
local function elk(left) return { ft = "MeatExpansion.Elk_Whole", getModData = function()
    return { MeatExpansionHunting = left and { remainingMeat = left, maxMeat = 11 } } end } end
eq(MZTShop.itemKey(elk()), "MeatExpansion.Elk_Whole", "bought") eq(MZTShop.itemKey(elk(11)), "MeatExpansion.Elk_Whole", "hunted")
eq(MZTShop.itemKey(elk(10)), "MeatExpansion.Elk_Whole#scraps", "a portion cut off") eq(by["MeatExpansion.Elk_Whole#scraps"].price, 8)
eq(MZTShop.withPartials(function() return Z.itemKey(tank(1)) end), "Base.PropaneTank#partial", "own key during a sale")
eq(pcall(MZTShop.withPartials, function() error("x") end), false, "errors surface")
eq(Z.itemKey(tank(1)), "Base.PropaneTank", "restored after an error")
multiplier = 200
Z.refreshAllPrices()
eq(by["Base.PropaneTank#partial"].price, 510, "sandbox multiplier")
eq(sell("Mod.Turret"), 8800, "sandbox multiplier on the cap")
multiplier = 100
Z.refreshAllPrices()

-- items the window shows on one card stay apart when their prices differ
eq(Z.sameCatalogEntry(cards[1], cards[2]), true, "same price, same product")
eq(Z.sameCatalogEntry("Mod.ArmourA", "Mod.ArmourB"), false, "same price, different cap")
eq(Z.sameCatalogEntry(cards[1], cards[3]), false, "a common card is not sold as a rare one")
eq(Z.sameCatalogEntry("Base.Newspaper", "Base.Newspaper_Times_New"), true, "one newspaper card in the window, one product on the server")
eq(Z.sameCatalogEntry("Base.Newspaper", "Base.Newspaper_New"), false, "unless the prices differ")
eq(Z.sameCatalogEntry("Base.Newspaper", "Base.PastaPan"), false, "products stay apart")
Z.CatalogByType[cards[2] .. "Dirty"] = Z.CatalogByType[cards[2]]
MZTShop.priceTable.price["Base.Mov_PalletEmpty"], MZTShop.priceTable.price["Base.Pen"] = 19, 1
local pallet = { fullType = "Base.Mov_PalletEmpty", displayCategory = "Furniture", price = 19 }
Z.CatalogByType["Base.Mov_PalletEmpty"], Z.CatalogByType["Base.Pen"] = pallet, { fullType = "Base.Pen", displayCategory = "Junk", price = 1 }
ScriptManager = { instance = { getItem = function() return { getDisplayName = function() return "Empty Pallet" end } end } }
Z.refineBegin()
Z.CatalogByType["Base.Mov_PalletEmpty"], Z.CatalogByType["Base.Pen"] = nil, nil     -- no icon: the shop drops them
Z.refineStep()
eq(by["Base.Mov_PalletEmpty"], pallet, "furniture without an icon can still be sold") eq(pallet.name, "Empty Pallet")
eq(by["Base.Pen"], nil, "other things without one stay out")
eq(MZTShop.itemKey(moveable("Base.construction_01_5", "Base.Mov_PalletEmpty")), "Base.Mov_PalletEmpty", "a carried pallet is recognised")
eq(by[cards[2] .. "Dirty"].fullType, cards[1], "a dirty one follows its item to the card")
eq(MZTShop.serverType(cards[2] .. "Dirty"), cards[2], "and is sold as its item")
eq(by[cards[2]].fullType, cards[1], "equal ones merged")
eq(MZTShop.serverType(cards[2]), cards[2], "but the server still knows them apart")
eq(MZTShop.serverType("Mod.TurretDirty"), "Mod.Turret", "a dirty one is its clean item there")
eq(MZTShop.serverType("Base.PropaneTank#partial"), "Base.PropaneTank#partial", "own keys stay")
eq(by[cards[3]].fullType, cards[3], "the rare one is its own card")
eq(#Z.Catalog[1], 2, "and listed")
print("OK zamazon_prices")
