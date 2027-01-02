-- The server's own price list for the shop (table in MZTZamazonPriceTable.lua).
-- The shop prices items by display category, but BetterSorting renames those categories, so most of
-- the catalogue ended up as "junk" at one flat price. Here the renamed categories are translated back
-- and every item gets its listed price; items without one use the middle price of their category.
-- Prices set by an admin in the shop and the PriceMultiplier sandbox option keep working.
MZTShop = MZTShop or {}

-- BetterSorting category -> the game's own category the shop knows. Unlisted ones stay in "junk".
local ALIAS = {
    FoodP = "Food",
    FoodN = "Food",
    FoodB = "Food",
    FoodA = "Food",
    CookIng = "Food",
    CookIngP = "Food",
    CookBev = "Food",
    CookBevP = "Food",
    ClothBody = "Clothing",
    ClothHead = "Clothing",
    ClothLeg = "Clothing",
    ClothUnder = "Clothing",
    ClothArm = "Clothing",
    ClothFeet = "Clothing",
    ClothAcc = "Accessory",
    ClothJew = "Accessory",
    ClothBack = "Bag",
    ClothBag = "Bag",
    WepMBluntL = "Weapon",
    WepMBluntS = "Weapon",
    WepMAxe = "Weapon",
    WepMSpear = "Weapon",
    WepMBladeL = "Weapon",
    WepMBladeS = "Weapon",
    WepMelee = "Weapon",
    WepFire = "Weapon",
    WepPart = "WeaponPart",
    WepBomb = "Explosives",
    WepAmmo = "Ammo",
    WepAmmoMag = "WeaponMagazine",
    ToolC = "Tool",
    ToolG = "Tool",
    ToolH = "Tool",
    ToolL = "Tool",
    ToolF = "Tool",
    ToolB = "Tool",
    ToolM = "Tool",
    ElecI = "Electronics",
    ElecJ = "Electronics",
    ElecL = "LightSource",
    ElecC = "Communications",
    MedM = "FirstAid",
    MedT = "FirstAid",
    MedI = "FirstAid",
    Drugs = "FirstAid",
    CraftG = "Material",
    CraftBlack = "Material",
    CraftTailor = "Material",
    CraftCarv = "Material",
    CraftMas = "Material",
    Build = "Material",
    BuildP = "Material",
    Fuel = "Material",
    FurnG = "Furniture",
    FurnD = "Furniture",
    FurnE = "Furniture",
    FurnA = "Furniture",
    FurnP = "Furniture",
    FurnF = "Furniture",
    ContH = "Container",
    ContS = "Container",
    ContB = "Container",
    ContL = "Container",
    CookImp = "Cooking",
    Clean = "Household",
    SurFarm = "Gardening",
    SurFish = "Fishing",
    SurCamp = "Camping",
    Survival = "Camping",
    SurTrap = "Trapping",
    Mech = "VehicleMaintenance",
    LitS = "SkillBook",
    SkillJournal = "SkillBook",
    LitR = "Literature",
    LitE = "Literature",
    LitC = "Literature",
    LitW = "Literature",
    MediaV = "Entertainment",
    MediaA = "Entertainment",
}
local UNKNOWN_PRICE = 50

-- items worth less than their listed price. The game has no separate item for them, so the shop sees such a piece under
-- its own key: a fuel container or blowtorch short of full is worth the empty one, a started fabric roll a single use, an animal corpse goes by its weight in kg (all
-- animals are one item, listed at the price of a large one)
local PARTIAL, SCRAPS, CORPSE = "#partial", "#scraps", "Base.CorpseAnimal"
local LESSER_PRICE = {
    ["Base.PropaneTank"] = { [PARTIAL] = 255 },
    ["Base.Propane_Refill"] = { [PARTIAL] = 40 },
    ["Base.BlowTorch"] = { [PARTIAL] = 127 },
    ["Base.PetrolCan"] = { [PARTIAL] = 65 },
    ["Base.JerryCan"] = { [PARTIAL] = 140 },
    -- recipes make these with a single use left (one garment, one round, one sinew): that is all a used one is worth
    ["Base.FabricRoll_Cotton"] = { [PARTIAL] = 8 },
    ["Base.FabricRoll_DenimBlue"] = { [PARTIAL] = 20 },
    ["Base.FabricRoll_DenimDarkBlue"] = { [PARTIAL] = 20 },
    ["Base.FabricRoll_DenimBlack"] = { [PARTIAL] = 20 },
    ["Base.GunPowder"] = { [PARTIAL] = 6 },
    ["Base.Thread_Sinew"] = { [PARTIAL] = 4 },
    [CORPSE] = { ["#medium"] = 40, ["#small"] = 20, [SCRAPS] = 4 },
}
-- Meat Expansion's carcasses, once a portion has been cut off
for _, animal in ipairs({ "Beaver", "Bison", "Elk", "GrizzlyBear", "Kangaroo", "Ostrich", "Pheasant" }) do
    LESSER_PRICE["MeatExpansion." .. animal .. "_Whole"] = { [SCRAPS] = 8 }
end

-- exactly full: a single missing use already counts as empty
local function isFull(item)
    local fluid = item:getFluidContainer()
    if fluid then return fluid:isFull() and fluid:contains(Fluid.Petrol) and not fluid:isMixture() end
    return item:getCurrentUses() >= item:getMaxUses()
end

local function corpseSize(item)
    local data = item:getModData()
    if not data.AnimalType then return nil end    -- no animal picked yet (server/MZTShopCorpse.lua)
    local kg = item:getActualWeight()
    if kg < 1 or data.skeleton or not data.parts then return SCRAPS end    -- mice, chicks, and what is left after butchering
    return kg < 15 and "#small" or kg < 50 and "#medium" or nil
end

local function lesser(item, key)
    if key == CORPSE then return corpseSize(item) end
    local prices = LESSER_PRICE[key]
    if not prices then return nil end
    if prices[PARTIAL] then return not isFull(item) and PARTIAL or nil end
    local cut = item:getModData().MeatExpansionHunting
    return cut and cut.remainingMeat and cut.maxMeat and cut.remainingMeat < cut.maxMeat and SCRAPS or nil
end

-- one card in the Chinese shop window, but several products by the server's English names ("Old Newspaper",
-- "Newspaper"): an order for one of them would not take the others, although the window counts them. Sales and bets do not
-- need this list, they name the exact type.
MZTShop.oneProduct = {
    { "Base.Newspaper", "Base.Newspaper_Recent", "Base.Newspaper_New", "Base.Newspaper_Dispatch_New", "Base.Newspaper_Herald_New",
        "Base.Newspaper_Knews_New", "Base.Newspaper_Times_New" },
    { "Base.Bag_ProtectiveCaseMilitary", "Base.Bag_ProtectiveCaseMilitary_Medical", "Base.Bag_ProtectiveCaseMilitary_Tools" },
    { "Base.Bag_ProtectiveCaseSmallMilitary", "Base.Bag_ProtectiveCaseSmallMilitary_WalkieTalkie",
        "Base.Bag_ProtectiveCaseSmallMilitary_FirstAid", "Base.Bag_ProtectiveCaseSmallMilitary_Pistol1" },
    { "Base.PastaPan", "Base.WaterSaucepanPasta" },
    { "OCP.Hairspray2Carton", "OCP.HairgelCarton" },
    { "PokemonTCG.NR043Farfetchd", "PokemonTCG.E3055Farfetchd" },
    { "PokemonTCG.RG098ProfOaksResearch", "PokemonTCG.DF080ProfessorOaksResearch", "PokemonTCG.E1149ProfessorOaksResearch" },
    { "PokemonTCG.GC086LtSurgesVoltorb", "PokemonTCG.GH084LtSurgesVoltorb" },
    { "PokemonTCG.RG070Nidoran", "PokemonTCG.E3081Nidoran", "PokemonTCG.E3082Nidoran", "PokemonTCG.JU057Nidoran", "PokemonTCG.LC082Nidoran",
        "PokemonTCG.BS2082Nidoran" },
    { "PokemonTCG.RG071Nidoran", "PokemonTCG.LC083Nidoran", "PokemonTCG.BS2083Nidoran", "PokemonTCG.E2096Nidoran", "PokemonTCG.BS055Nidoran" },
    { "PokemonTCG.BS073ImpostorProfessorOak", "PokemonTCG.BS2102ImposterProfessorOak" },
}
local product = {}
for _, group in ipairs(MZTShop.oneProduct) do
    for _, ft in ipairs(group) do product[ft] = group end
end

-- the type the server has in its catalogue for an item key: a dirty rag is its rag there, but every newspaper is its own.
-- The window's catalogue merges more, so this is noted before it does
local serverType = {}
function MZTShop.serverType(key) return serverType[key] or key end

-- the game renames placeable things it hands out as loot after their picture: "Base.Mov_DegreeSurgeon" becomes
-- "Base.location_community_medical_01_31", which is not in the catalogue. Their script still knows the listed name.
-- Furniture taken from the map ("Moveables.<picture>") is another matter, the SellCatFurniture sandbox option decides on it
local function listedKey(item, key)
    if Zamazon.CatalogByType[key] or string.find(key, "^Moveables%.") or not instanceof(item, "Moveable") then return key end
    local script = item:getScriptItem()
    local name = script and script:getFullName()
    return name and Zamazon.CatalogByType[name] and name or key
end

local function keyWith(plain, item)
    local key = listedKey(item, plain(item))
    return key .. (lesser(item, key) or "")
end
function MZTShop.itemKey(item) return keyWith(Zamazon.itemKey, item) end
function MZTShop.isPartial(item) return lesser(item, item:getFullType()) ~= nil end

-- runs shop code with the keys above; the vending machines keep using the plain ones
function MZTShop.withPartials(fn, ...)
    local Z, plain = Zamazon, Zamazon.itemKey
    Z.itemKey = function(item) return keyWith(plain, item) end
    local ok, result = pcall(fn, ...)
    Z.itemKey = plain
    if not ok then error(result, 0) end
    return result
end

-- the shop resolves furniture keys on demand the same way, so nothing that lists the catalogue sees these
local function addPartials(Z)
    local catalog = Z.CatalogByType
    local meta = getmetatable(catalog)
    local inherited = meta and meta.__index
    local entries = {}
    for ft, prices in pairs(LESSER_PRICE) do
        local whole = catalog[ft]
        for suffix in pairs(whole and prices or {}) do
            -- "original" keeps it out of bets
            entries[ft .. suffix] = { fullType = ft .. suffix, displayCategory = whole.displayCategory, whole = whole,
                categoryId = whole.categoryId, original = true, partial = suffix == PARTIAL, price = 1 }
        end
    end
    MZTShop.partials = entries
    setmetatable(catalog, { __index = function(t, k)
        if entries[k] then return entries[k] end
        if type(inherited) == "function" then return inherited(t, k) end
        return inherited and inherited[k]
    end })
end

function MZTShop.installPrices()
    local Z, T = Zamazon, MZTShop.priceTable
    if MZTShop.pricesInstalled or not (Z and Z.refreshEntryPrice and T) then return end
    MZTShop.pricesInstalled = true
    -- the card machines sold packs for $20-30: cheaper than what the shop pays for the cards inside
    local vending = PTCGVendingData and PTCGVendingData.precio
    if vending then
        for ft, listed in pairs(T.price) do
            local set = string.match(ft, "^PokemonTCG%.Pack(%w+)$")
            if set then vending[set] = listed end
        end
    end
    Z.FlatPrice = Z.FlatPrice or {}

    local function scaled(n) return math.floor(n * Z.sb("PriceMultiplier", 100) / 100 + 0.5) end

    local category = Z.itemDisplayCategory
    Z.itemDisplayCategory = function(script)
        local name = category(script)
        return ALIAS[name] or name
    end

    local refreshEntry = Z.refreshEntryPrice
    Z.refreshEntryPrice = function(entry)
        if not entry.original and not entry.furniture then
            local ft = entry.fullType
            entry.basePrice = T.price[ft] or T.byCategory[entry.displayCategory] or UNKNOWN_PRICE
            Z.FlatPrice[ft] = true      -- the list already covers rarity
        end
        return refreshEntry(entry)
    end

    local refreshVehicle = Z.refreshVehiclePrice
    Z.refreshVehiclePrice = function(info)
        refreshVehicle(info)
        local listed = T.car[info.fullName]
        if not listed then return end
        local manual = Z.manualCarPrice(info.fullName)
        info.normalPrice = math.max(1, scaled(listed))
        info.price = manual and Z.manualFinal(manual) or info.normalPrice
    end

    -- boxes and loose pieces have their own listed price; they follow each other only when an admin
    -- set one of them by hand
    local refreshPacks = Z.refreshPackPrices
    Z.refreshPackPrices = function()
        -- broken goods are not on sale, so the shop never refreshes them, but players can sell them
        for _, e in pairs(Z.CatalogByType) do
            if Z.isBrokenEntry(e) or e.sellOnly then Z.refreshEntryPrice(e) end
        end
        for ft, prices in pairs(LESSER_PRICE) do
            for suffix, listed in pairs(prices) do
                local e, whole = MZTShop.partials and MZTShop.partials[ft .. suffix], Z.CatalogByType[ft]
                if e and whole then
                    e.basePrice = listed
                    e.price = math.min(math.max(1, scaled(listed)), whole.price)
                    e.normalPrice = e.price
                end
            end
        end
        local all, linked = Z.PackFrom, {}
        for ft, link in pairs(all or {}) do
            local manual = link.src and Z.manualPrice(link.src)
            if manual or not T.price[ft] then linked[ft] = link end
        end
        Z.PackFrom = linked
        local ok, err = pcall(refreshPacks)
        Z.PackFrom = all
        if not ok then error(err, 0) end
    end

    -- crafted goods sell for no more than their materials justify
    local sellUnit = Z.sellUnit
    Z.sellUnit = function(basePrice, broken, tier, stock, holder, subLvl, subPct, ft)
        local unit = sellUnit(basePrice, broken, tier, stock, holder, subLvl, subPct, ft)
        -- a dirty or opened version of crafted goods is priced as the goods, so it has their cap too
        local entry = ft and Z.CatalogByType[ft]
        local cap = ft and (T.cap[ft] or entry and T.cap[entry.fullType])
        return cap and math.min(unit, math.max(1, scaled(cap))) or unit
    end
    -- bets and orders value an item by its price: keep crafted goods in line with what they sell for
    local payPrice = Z.payPrice
    Z.payPrice = function(entry)
        local pay = payPrice(entry)
        local cap = entry and T.cap[entry.fullType]
        return cap and math.min(pay, math.max(1, math.floor(scaled(cap) / Z.sellRatio()))) or pay
    end

    -- the server treats items with the same name as one product; not when their prices or caps differ,
    -- or a rare card would be paid while a common one of the same name is taken
    local function worth(ft) return T.price[ft] and T.price[ft] .. "|" .. (T.cap[ft] or "") end
    local same = Z.sameCatalogEntry
    Z.sameCatalogEntry = function(a, b)
        if a ~= b and worth(a) and worth(b) and worth(a) ~= worth(b) then return false end
        return product[a] ~= nil and product[a] == product[b] or same(a, b)
    end

    -- an admin's "never buy" or "always buy" for an item covers its lesser ones
    local override = Z.sellOverrideState
    if override then Z.sellOverrideState = function(ft)
        local e = MZTShop.partials and MZTShop.partials[ft]
        return override(e and e.whole.fullType or ft)
    end end

    -- orders value a container as a full one, a corpse as a large one
    local orderItemOk = Z.orderItemOk
    Z.orderItemOk = function(item, player)
        return not MZTShop.isPartial(item) and orderItemOk(item, player)
    end

    if Z.Furn and Z.Furn.install then
        local install = Z.Furn.install
        Z.Furn.install = function()
            install()
            addPartials(Z)
        end
    end

    -- the shop window merges items with the same name and icon into one card; keep those apart whose
    -- listed prices or caps differ (rare and common cards of one Pokemon, for example)
    local begin, step = Z.refineBegin, Z.refineStep
    local before
    Z.refineBegin = function()
        if not Z.refined and not Z.refineState then
            before = {}
            for ft, entry in pairs(Z.CatalogByType) do before[ft], serverType[ft] = entry, entry.fullType end
        end
        return begin()
    end
    Z.refineStep = function(ms)
        local done = step(ms)
        if done and before then
            local old, kept, types = before, {}, {}
            before = nil
            for ft in pairs(old) do table.insert(types, ft) end
            table.sort(types)
            for _, ft in ipairs(types) do
                local now = Z.CatalogByType[ft]
                local entry = old[ft]
                -- furniture without an icon of its own (an empty pallet) is no card for the window, which then forgets it
                -- altogether. The piece a player carries does have a picture, and the server buys it: keep it for sales
                if not now and entry.fullType == ft and T.price[ft] and string.find(ft, "%.Mov_") then
                    local script = ScriptManager.instance:getItem(ft)
                    entry.name, entry.sellOnly = script and script:getDisplayName() or ft, true
                    Z.CatalogByType[ft] = entry
                end
                if now and now ~= entry and entry.fullType == ft and worth(ft) and worth(ft) ~= worth(now.fullType) then
                    local key = now.fullType .. "|" .. worth(ft)
                    if not kept[key] then
                        kept[key] = entry
                        table.insert(Z.Catalog[entry.categoryId], entry)
                    end
                    Z.CatalogByType[ft] = kept[key]
                end
            end
            -- dirty, opened... versions follow their item to the card it was merged into, or two cards would sell one type
            for ft, entry in pairs(old) do
                if entry.fullType ~= ft then Z.CatalogByType[ft] = Z.CatalogByType[entry.fullType] or Z.CatalogByType[ft] end
            end
        end
        return done
    end
end

-- registered before the shop builds its catalogue, which happens in its own OnGameBoot handler
Events.OnGameBoot.Add(MZTShop.installPrices)
