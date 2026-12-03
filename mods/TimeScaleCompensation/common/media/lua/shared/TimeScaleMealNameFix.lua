--[[
TimeScaleMealNameFix - Chinese names for Project Cook / vanilla evolved meals.

Project Cook replaces ISAddItemInRecipe.checkName and generates a food name from
the ingredient food types, for example "Rabbit and Vegetable Roast". In MP the
name can be generated on the server with the server language, then stored as a
custom item name; the client translation pack cannot translate that custom name.

This file wraps ISAddItemInRecipe.checkName after Project Cook has generated the
name and translates the known ingredient/recipe words. Unknown names are left
untouched. Only display names change; nutrition, recipes, items and networking
are not touched.

0.1.23: the ingredient table now covers every EvolvedRecipeName shipped with
Build 42 scripts (117 entries), and the matcher splits compound ingredient
phrases greedily by longest word, so names like
"Bacon Bits Rabbit and Potato Roast" translate without needing "and" between
every ingredient.
]]--

local ingredients = {
    -- meat / fish / protein
    ["Bacon"] = "\229\159\185\230\160\185", ["Bacon Bits"] = "\229\159\185\230\160\185\231\162\142",
    ["Baloney"] = "\233\166\153\232\130\160\231\137\135", ["Beef"] = "\231\137\155\232\130\137", ["Chicken"] = "\233\184\161\232\130\137",
    ["Chicken Nugget"] = "\233\184\161\229\157\151", ["Corned Beef"] = "\229\146\184\231\137\155\232\130\137",
    ["Duck"] = "\233\184\173\232\130\137", ["Fish"] = "\233\177\188\232\130\137", ["Fishes"] = "\233\177\188\232\130\137",
    ["Fish Finger"] = "\233\177\188\230\157\161", ["Frog"] = "\232\155\153\232\130\137", ["FrogMeat"] = "\232\155\153\232\130\137",
    ["Game"] = "\233\135\142\229\145\179", ["Goose"] = "\233\185\133\232\130\137", ["Ham"] = "\231\129\171\232\133\191\231\137\135",
    ["Hotdog"] = "\231\131\164\232\130\160", ["Meat"] = "\232\130\137", ["Meats"] = "\232\130\137",
    ["Mutton"] = "\231\190\138\232\130\137", ["Pork"] = "\231\140\170\232\130\137", ["Rabbit"] = "\229\133\148\232\130\137",
    ["Rabbits"] = "\229\133\148\232\130\137", ["Salami"] = "\230\132\143\229\164\167\229\136\169\232\133\138\232\130\160\231\137\135", ["Sardine"] = "\230\178\153\228\184\129\233\177\188",
    ["Tuna"] = "\233\135\145\230\158\170\233\177\188", ["Turkey"] = "\231\129\171\233\184\161\232\130\137", ["Venison"] = "\233\185\191\232\130\137",
    ["Egg"] = "\233\184\161\232\155\139", ["Eggs"] = "\233\184\161\232\155\139", ["Wild Egg"] = "\233\184\159\232\155\139",
    ["Oyster"] = "\231\137\161\232\155\142", ["Fried Oyster"] = "\231\130\184\231\137\161\232\155\142", ["Caviar"] = "\233\177\188\229\173\144\233\133\177",
    ["Bird"] = "\233\184\159\232\130\137",

    -- vegetables / beans / grains
    ["Bean"] = "\232\177\134\229\173\144", ["Beans"] = "\232\177\134\229\173\144", ["Black Bean"] = "\233\187\145\232\177\134",
    ["Kidney Bean"] = "\232\138\184\232\177\134", ["White Bean"] = "\231\153\189\232\177\134",
    ["Refried Bean"] = "\232\177\134\230\179\165", ["Split Pea"] = "\232\177\140\232\177\134",
    ["Chick Pea"] = "\233\185\176\229\152\180\232\177\134", ["Lentil"] = "\230\137\129\232\177\134",
    ["Broccoli"] = "\232\165\191\229\133\176\232\138\177", ["Cabbage"] = "\229\141\183\229\191\131\232\143\156", ["Cabbages"] = "\229\141\183\229\191\131\232\143\156",
    ["Carrot"] = "\232\131\161\232\144\157\229\141\156", ["Carrots"] = "\232\131\161\232\144\157\229\141\156", ["Caper"] = "\229\136\186\229\177\177\230\159\145",
    ["Chili"] = "\232\190\163\233\133\177", ["Chives"] = "\231\187\134\233\166\153\232\145\177", ["Cilantro"] = "\233\166\153\232\143\156",
    ["Corriander"] = "\233\166\153\232\143\156", ["Clover"] = "\229\155\155\229\143\182\232\141\137", ["Corn"] = "\231\142\137\231\177\179",
    ["DriedCorn"] = "\231\142\137\231\177\179", ["Cucumber"] = "\233\187\132\231\147\156", ["Cucumbers"] = "\233\187\132\231\147\156",
    ["Eggplant"] = "\232\140\132\229\173\144", ["Garlic"] = "\229\164\167\232\146\156", ["Ginger"] = "\231\148\159\229\167\156",
    ["Grape Leaf"] = "\232\145\161\232\144\132\229\143\182", ["Leek"] = "\233\159\173\232\145\177", ["Mushroom"] = "\232\152\145\232\143\135",
    ["Mushrooms"] = "\232\152\145\232\143\135", ["Nettle"] = "\232\141\168\233\186\187", ["Olive"] = "\230\169\132\230\166\132",
    ["Onion"] = "\230\180\139\232\145\177", ["Onions"] = "\230\180\139\232\145\177", ["Parsley"] = "\230\172\167\232\138\185",
    ["Pea"] = "\232\177\140\232\177\134", ["Peas"] = "\232\177\140\232\177\134", ["Pepper"] = "\232\190\163\230\164\146",
    ["Peppers"] = "\232\190\163\230\164\146", ["Pickles"] = "\230\179\161\232\143\156", ["Potato"] = "\229\156\159\232\177\134",
    ["Potatoes"] = "\229\156\159\232\177\134", ["Radish"] = "\231\186\162\232\144\157\229\141\156", ["Ramen"] = "\230\150\185\228\190\191\233\157\162",
    ["Thistle"] = "\232\147\159", ["Tomato"] = "\231\149\170\232\140\132", ["Tomatoes"] = "\231\149\170\232\140\132",
    ["Vegetable"] = "\232\148\172\232\143\156", ["Vegetables"] = "\232\148\172\232\143\156", ["Watermelon"] = "\232\165\191\231\147\156",
    ["Pumpkin"] = "\229\141\151\231\147\156", ["Pumpkins"] = "\229\141\151\231\147\156", ["Dandelion"] = "\232\146\178\229\133\172\232\139\177",
    ["Rosehip"] = "\231\142\171\231\145\176\230\158\156", ["Violet"] = "\231\180\171\231\189\151\229\133\176", ["Fry"] = "\232\150\175\230\157\161",
    ["Fried Onion Ring"] = "\231\130\184\230\180\139\232\145\177\229\156\136", ["Tato Dot"] = "\229\156\159\232\177\134\231\178\146",
    ["Poppy Seed"] = "\231\189\130\231\178\159\231\177\189", ["Pumpkin Seed"] = "\229\141\151\231\147\156\231\177\189",
    ["Sunflower Seed"] = "\232\145\181\232\138\177\231\177\189", ["Peanut"] = "\232\138\177\231\148\159",

    -- fruit / sweets
    ["Apple"] = "\232\139\185\230\158\156", ["Apples"] = "\232\139\185\230\158\156", ["Apricot"] = "\230\157\143",
    ["Banana"] = "\233\166\153\232\149\137", ["Berry"] = "\230\181\134\230\158\156", ["Berries"] = "\230\181\134\230\158\156",
    ["Blackberry"] = "\233\187\145\232\142\147", ["Blueberry"] = "\232\147\157\232\142\147", ["Strawberry"] = "\232\141\137\232\142\147",
    ["Peach"] = "\230\161\131\229\173\144", ["Pear"] = "\230\162\168", ["Orange"] = "\230\169\153\229\173\144",
    ["Grape"] = "\232\145\161\232\144\132", ["Pineapple"] = "\232\143\160\232\144\157", ["Fruit"] = "\230\176\180\230\158\156",
    ["Lemon"] = "\230\159\160\230\170\172", ["Lemons"] = "\230\159\160\230\170\172", ["Sugar"] = "\231\179\150",
    ["Honey"] = "\232\156\130\232\156\156", ["Chocolate"] = "\229\183\167\229\133\139\229\138\155",
    ["Chocolate Candy"] = "\229\183\167\229\133\139\229\138\155\231\179\150",
    ["Chocolate-Covered Coffee Bean"] = "\229\183\167\229\133\139\229\138\155\229\146\150\229\149\161\232\177\134",
    ["Caramel Candy"] = "\231\132\166\231\179\150\231\179\150\230\158\156", ["Hard Candy"] = "\230\176\180\230\158\156\231\161\172\231\179\150",
    ["Halloween Candy"] = "\228\184\135\229\156\163\232\138\130\231\179\150\230\158\156", ["Jellybean"] = "\232\177\134\229\189\162\232\189\175\231\179\150",
    ["Jujube"] = "\230\158\156\232\131\182\232\189\175\231\179\150", ["Gummy Bear"] = "\229\176\143\231\134\138\232\189\175\231\179\150",
    ["Gummy Fish"] = "\232\189\175\231\179\150\233\177\188", ["Gummy Worm"] = "\232\153\171\232\153\171\232\189\175\231\179\150",
    ["Novapop"] = "\230\177\189\230\176\180\231\179\150", ["Crackle"] = "\229\183\167\229\133\139\229\138\155\232\132\134\230\157\161",
    ["Deux"] = "\229\183\167\229\133\139\229\138\155\229\143\140\230\157\161", ["Smirkers"] = "\229\183\167\229\133\139\229\138\155\229\164\185\229\191\131\232\132\134\230\157\161",
    ["SnikSnak"] = "\229\183\167\229\133\139\229\138\155\232\132\134\230\163\146", ["Butterchunkers"] = "\229\183\167\229\133\139\229\138\155\232\177\134\233\165\188\229\185\178",
    ["Peanut Butter Puck"] = "\229\183\167\229\133\139\229\138\155\232\138\177\231\148\159\232\132\134\231\154\174\233\165\188\229\185\178",
    ["Galactic Dairy"] = "\229\183\167\229\133\139\229\138\155\231\137\155\229\165\182\230\157\161",

    -- dairy / pantry / seasoning
    ["Cheese"] = "\229\165\182\233\133\170", ["Milk"] = "\231\137\155\229\165\182", ["Evaporated Milk"] = "\230\183\161\229\165\182",
    ["Butter"] = "\233\187\132\230\178\185", ["Oil"] = "\230\178\185", ["Salt"] = "\231\155\144",
    ["Spice"] = "\233\166\153\230\150\153", ["Spices"] = "\233\166\153\230\150\153", ["Herb"] = "\233\166\153\232\141\137",
    ["Herbs"] = "\233\166\153\232\141\137", ["Vinegar"] = "\233\134\139", ["Bouillon"] = "\230\181\147\231\188\169\230\177\164\229\157\151",
    ["Basil"] = "\231\189\151\229\139\146", ["Mint"] = "\232\150\132\232\141\183", ["Oregano"] = "\231\137\155\232\135\179",
    ["Rosemary"] = "\232\191\183\232\191\173\233\166\153", ["Sage"] = "\233\188\160\229\176\190\232\141\137", ["Thyme"] = "\231\153\190\233\135\140\233\166\153",
    ["Bread"] = "\233\157\162\229\140\133", ["Pasta"] = "\230\132\143\229\164\167\229\136\169\233\157\162", ["Rice"] = "\231\177\179\233\165\173",
    ["Noodle"] = "\233\157\162\230\157\161", ["Noodles"] = "\233\157\162\230\157\161", ["Cocoa"] = "\229\143\175\229\143\175",
    ["Tea"] = "\232\140\182\229\140\133", ["Cat Food"] = "\231\140\171\231\178\174", ["Dog Food"] = "\231\139\151\231\178\174",
}

local recipeSuffixes = {
    ["Stir Fry"] = "\231\130\146",
    ["Roast"] = "\231\131\164",
    ["Stew"] = "\231\130\150",
    ["Soup"] = "\230\177\164",
    ["Pie"] = "\230\180\190",
    ["Salad"] = "\230\178\153\230\139\137",
    ["Casserole"] = "\231\160\130\233\148\133",
    ["Bake"] = "\231\131\164",
    ["Curry"] = "\229\146\150\229\150\177",
    ["Omelette"] = "\231\133\142\232\155\139",
    ["Sandwich"] = "\228\184\137\230\152\142\230\178\187",
    ["Taco"] = "\229\161\148\229\143\175",
    ["Burger"] = "\230\177\137\229\160\161",
    ["Pizza"] = "\230\138\171\232\144\168",
    ["Cake"] = "\232\155\139\231\179\149",
    ["Bread"] = "\233\157\162\229\140\133",
    ["Bowl"] = "\231\162\151",
    ["Plate"] = "\231\155\152",
}

local exact = {
    ["Fish and Vegetable Roast"] = "\231\131\164\233\177\188\232\130\137\229\146\140\232\148\172\232\143\156",
    ["Lemon Rabbit and Vegetable"] = "\230\159\160\230\170\172\229\133\148\232\130\137\229\146\140\232\148\172\232\143\156",
    ["Potato and Game Roast"] = "\231\131\164\229\156\159\232\177\134\229\146\140\233\135\142\229\145\179",
    ["Rabbit and Potato Roast"] = "\231\131\164\229\133\148\232\130\137\229\146\140\229\156\159\232\177\134",
    ["Rabbit and Vegetable Roast"] = "\231\131\164\229\133\148\232\130\137\229\146\140\232\148\172\232\143\156",
}

-- Longest phrase first so "Bacon Bits" wins over "Bacon" and
-- "Chocolate-Covered Coffee Bean" wins over "Chocolate".
local ingredientKeys = {}
for key in pairs(ingredients) do
    ingredientKeys[#ingredientKeys + 1] = key
end
table.sort(ingredientKeys, function(a, b)
    if #a == #b then
        return a < b
    end
    return #a > #b
end)

local function trim(value)
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Split one "and"-free segment into known ingredient phrases. Greedy longest
-- match, with a space boundary so "Ham" never matches inside "Hamburger".
local function translateSegment(segment)
    segment = trim(segment)
    if segment == "" then
        return ""
    end
    for _, key in ipairs(ingredientKeys) do
        if segment == key then
            return ingredients[key]
        end
        if #segment > #key
            and segment:sub(1, #key) == key
            and segment:sub(#key + 1, #key + 1) == " "
        then
            local rest = translateSegment(segment:sub(#key + 2))
            if rest then
                return ingredients[key] .. rest
            end
        end
    end
    return nil
end

local function translateBody(body)
    -- Project Cook sometimes emits an Oxford comma: "Rabbit, Vegetable and
    -- Mushroom". Treat the comma as another "and" separator.
    body = body:gsub(",%s*", " and ")
    local parts = {}
    for part in (body .. " and "):gmatch("(.-) and ") do
        local translated = translateSegment(part)
        if not translated then
            return nil
        end
        parts[#parts + 1] = translated
    end
    if #parts == 0 then
        return nil
    end
    return table.concat(parts, "\229\146\140")
end

local function translateMealUncached(name)
    if type(name) ~= "string" then
        return name
    end
    if exact[name] then
        return exact[name]
    end

    -- Try the longest recipe suffix first ("Stir Fry" before "Fry").
    local suffixOrder = { "Stir Fry", "Roast", "Stew", "Soup", "Pie", "Salad", "Casserole", "Bake", "Curry", "Omelette", "Sandwich", "Taco", "Burger", "Pizza", "Cake", "Bread", "Bowl", "Plate" }
    for _, suffix in ipairs(suffixOrder) do
        local body = name:match("^(.-) " .. suffix .. "$")
        if body then
            local translatedBody = translateBody(body)
            if translatedBody then
                local suffixCN = recipeSuffixes[suffix]
                if suffix == "Roast" or suffix == "Stew" or suffix == "Bake" or suffix == "Curry" then
                    return suffixCN .. translatedBody
                end
                return translatedBody .. suffixCN
            end
        end
    end

    -- Names without a recognised recipe suffix, e.g. "Lemon Rabbit and Vegetable".
    local translatedBody = translateBody(name)
    if translatedBody then
        return translatedBody
    end
    return name
end

-- UI code asks for item names constantly; memoise the result by original name
-- and keep the table bounded.
local translationCache = {}
local translationCacheCount = 0

local function translateMeal(name)
    if type(name) ~= "string" then
        return name
    end
    local cached = translationCache[name]
    if cached ~= nil then
        return cached
    end
    local result = translateMealUncached(name)
    if translationCacheCount >= 800 then
        translationCache = {}
        translationCacheCount = 0
    end
    translationCache[name] = result
    translationCacheCount = translationCacheCount + 1
    return result
end

local function install()
    if not ISAddItemInRecipe or not ISAddItemInRecipe.checkName or ISAddItemInRecipe._tsMealFix then
        return
    end
    ISAddItemInRecipe._tsMealFix = true
    local original = ISAddItemInRecipe.checkName
    function ISAddItemInRecipe.checkName(baseItem, recipe)
        local result = original(baseItem, recipe)
        if baseItem then
            local ok, name = pcall(function() return baseItem:getName() end)
            if ok and name then
                local translated = translateMeal(name)
                if translated ~= name then
                    pcall(function() baseItem:setName(translated) end)
                end
            end
        end
        return result
    end
end

install()
if not ISAddItemInRecipe or not ISAddItemInRecipe._tsMealFix then
    Events.OnGameStart.Add(install)
end

-- Meals created before this fix keep the English name baked into the item.
-- Rename them in place whenever a container is opened or refreshed.
local function fixItemName(item)
    if not item then
        return
    end
    local okName, name = pcall(function() return item:getName() end)
    if not okName or type(name) ~= "string" or name == "" then
        return
    end
    local translated = translateMeal(name)
    if translated ~= name then
        pcall(function() item:setName(translated) end)
    end
end

local function scanContainer(container, depth, budget)
    if not container or depth > 3 or budget.left <= 0 then
        return
    end
    local ok, items = pcall(function() return container:getItems() end)
    if not ok or not items then
        return
    end
    for i = 0, items:size() - 1 do
        if budget.left <= 0 then
            return
        end
        budget.left = budget.left - 1
        local item = items:get(i)
        if item then
            fixItemName(item)
            local okBag, isBag = pcall(function() return item:IsInventoryContainer() end)
            if okBag and isBag then
                local okInv, inv = pcall(function() return item:getInventory() end)
                if okInv and inv then
                    scanContainer(inv, depth + 1, budget)
                end
            end
        end
    end
end

local function scanClientContainers()
    if not isClient() then
        return
    end
    local budget = { left = 800 }
    local playerObj = getSpecificPlayer(0) or getPlayer()
    if playerObj then
        scanContainer(playerObj:getInventory(), 0, budget)
    end
    if getPlayerLoot then
        for playerIndex = 0, 3 do
            local page = getPlayerLoot(playerIndex)
            if page and page.inventory then
                scanContainer(page.inventory, 0, budget)
            end
        end
    end
end

local lastScanMs = 0
local function throttledScan()
    local now = getTimestampMs and getTimestampMs() or 0
    if now - lastScanMs < 2000 then
        return
    end
    lastScanMs = now
    scanClientContainers()
end

if isClient() then
    Events.OnGameStart.Add(scanClientContainers)
    Events.OnCreatePlayer.Add(function() scanClientContainers() end)
    Events.OnRefreshInventoryWindowContainers.Add(function(_, state)
        if state == "end" then
            throttledScan()
        end
    end)
end