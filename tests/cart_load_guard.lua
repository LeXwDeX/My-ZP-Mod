-- Regression tests for MZTCartLoadGuard (Unified Carts: refuse to lift a cart that is too big for the engine's
-- 1,000,000-byte item-send / character-save / login buffers) and its client message.
-- The guard budgets by estimated bytes (maxBytes 600,000, hard cap 700,000) and keeps an item-count limit (12,000).
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).

local origNext = _G.next
_G.next = nil

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local serverPath = "mods/MyZombieTweaks/common/media/lua/server/MZTCartLoadGuard.lua"
local clientPath = "mods/MyZombieTweaks/common/media/lua/client/MZTCartLoadGuardClient.lua"

local function container(items)
    return { getItems = function() return { size = function() return #items end, get = function(_, i) return items[i + 1] end } end }
end

-- a Java method seen from Kahlua: a surplus argument, even nil, is an error
local function java(args, fn)
    return function(...)
        if select("#", ...) ~= args + 1 then error("expected " .. args .. " argument(s)") end
        return fn(...)
    end
end
local function javaList(list)
    return { size = java(0, function() return #list end), get = java(1, function(_, i) return list[i + 1] end) }
end

-- An inventory item with the calls the estimator makes; `spec` overrides the defaults. Only methods that Lua really
-- sees belong here: InventoryItem.getByteData exists in Java but is hidden from Lua (@HiddenFromLua), so it must stay
-- out. Which methods are visible is checked against the real game by tests/cartguard/CartGuardApiTest.java.
local function item(spec)
    spec = spec or {}
    local it = { class = spec.class or "InventoryItem" }
    local fullType = spec.type or "Base.Plank"
    local name = spec.name or "Scrap Metal"
    local script = { getDisplayName = java(0, function() return spec.scriptName or name end) }
    it.getFullType = java(0, function() return fullType end)
    it.getScriptItem = java(0, function() return script end)
    it.getCategory = java(0, function() return spec.category or "Item" end)
    it.hasModData = java(0, function() return spec.modData ~= nil end)
    it.getModData = java(0, function() return spec.modData or {} end) -- the engine creates it when missing
    it.isCustomName = java(0, function() return spec.customName == true end)
    it.getName = java(0, function() return name end)
    it.getVisual = java(0, function() return spec.visual end)
    it.hasComponents = java(0, function() return spec.components == true end)
    it.getMaxUses = java(0, function() return spec.maxUses or 1 end)
    it.getCurrentUses = java(0, function() return spec.uses or spec.maxUses or 1 end)
    it.getCondition = java(0, function() return spec.condition or 10 end)
    it.getConditionMax = java(0, function() return spec.conditionMax or 10 end)
    if it.class == "Moveable" or it.class == "Radio" then
        it.getWorldSprite = java(0, function() return spec.sprite end)
    elseif it.class == "Food" then
        it.isFertilized = java(0, function() return spec.fertilized == true end)
        it.getSpices = java(0, function() return spec.spices and javaList(spec.spices) or nil end)
        it.getChef = java(0, function() return spec.chef end)
    elseif it.class == "Clothing" then
        it.getPatchesNumber = java(0, function() return spec.patches or 0 end)
    elseif it.class == "HandWeapon" then
        it.getAllWeaponParts = java(0, function() return javaList(spec.parts or {}) end)
    elseif it.class == "Literature" then
        it.getCustomPages = java(0, function() return javaList(spec.pages or {}) end)
        it.seePage = java(1, function(_, i) return spec.pages[i] end)
        it.getLearnedRecipes = java(0, function() return spec.recipes and javaList(spec.recipes) or nil end)
    end
    return it
end
local function bag(items, spec)
    local c = container(items)
    local it = item(spec or { type = "UnifiedCarts.TrolleyRed", category = "Container" })
    it.class = "InventoryContainer"
    it.getInventory = function() return c end
    return it
end
local function cart(items) return bag(items) end

-- 40 bytes: a plain item; alternating types so that none is merged with its neighbour
local function plainList(n, offset)
    local list = {}
    for i = 1, n do list[i] = item({ type = "Base.Item" .. ((i + (offset or 0)) % 2) }) end
    return list
end
-- 75 bytes: the incident's item, a modData table with the key customName
local function scrapList(n)
    local list = {}
    for i = 1, n do list[i] = item({ type = "Base.ScrapMetal", modData = { customName = "Scrap Metal" } }) end
    return list
end
local function identicalList(n)
    local list = {}
    for i = 1, n do list[i] = item({ type = "Base.Nails" }) end
    return list
end
local function concat(a, b)
    local out = {}
    for i = 1, #a do out[#out + 1] = a[i] end
    for i = 1, #b do out[#out + 1] = b[i] end
    return out
end

function instanceof(obj, cls)
    return type(obj) == "table" and (obj.class == cls or (obj.class == "Radio" and cls == "Moveable"))
end
function getSprite(name) return { name = name } end
IsoMannequin = { isMannequinSprite = java(0, function(sprite) return sprite.name == "mannequin_01" end) }

local serverFlag = true
function isServer() return serverFlag end
local sent = {}
function sendServerCommand(player, module, command, args) sent[#sent + 1] = { player = player, module = module, command = command, args = args } end

local logs = {}
local realPrint = print
print = function(...) logs[#logs + 1] = table.concat({ ... }, " ") end
local function countLogs(text)
    local n = 0
    for _, l in ipairs(logs) do if l:find(text, 1, true) then n = n + 1 end end
    return n
end

local registered = {}
local function eventsAdd(fn) registered[#registered + 1] = fn end
Events = { OnServerStarted = { Add = eventsAdd }, OnGameStart = { Add = eventsAdd } }

local player = { getUsername = function() return "rssss" end }

-- upstream missing: nothing happens, no error
dofile(serverPath)
local G = _G.MZTCartLoadGuard
assertEq(G.VERSION, "0.3.49", "guard version")
assertEq(G.installed, nil, "not installed without Unified Carts")
assertEq(G.install(), false, "install reports missing upstream")

-- defaults: the budget and the item limit
assertEq(G.maxItems, 12000, "default item limit")
assertEq(G.maxBytes, 600000, "default byte budget")
assertEq(G.budget(), 600000, "effective budget")
assertEq(G.HARD_MAX_BYTES, 700000, "hard maximum")

-- upstream present
local calls = { complete = 0, hands = 0, inv = 0 }
local worldFor = {}
ISUnifiedCartTake = {
    findWorldObject = function(self) return worldFor[self] end,
    complete = function(self) calls.complete = calls.complete + 1; return true end,
}
UnifiedCarts = {
    CartMove = {
        toHands = function() calls.hands = calls.hands + 1; return "cart" end,
        toInventory = function() calls.inv = calls.inv + 1; return "cart" end,
    },
}
local function worldWith(it) return { getItem = function() return it end } end
local function action(it)
    local a = setmetatable({ character = player }, { __index = ISUnifiedCartTake })
    worldFor[a] = it and worldWith(it) or nil
    return a
end

assertEq(G.install(), true, "installs")
assertEq(G.install(), true, "second install is a no-op")
local completeOnce = ISUnifiedCartTake.complete
G.install()
assertEq(ISUnifiedCartTake.complete, completeOnce, "no double wrap")
assertEq(UnifiedCarts.CartMove.toHands, ISUnifiedCartTake.toHands, "toHands alias follows the wrapper")
assertEq(UnifiedCarts.CartMove.toInventory, ISUnifiedCartTake.toInventory, "toInventory alias follows the wrapper")
assertEq(countLogs("limit 12000 items / 600000 bytes"), 1, "install log shows both limits")

-- counting
assertEq(G.countContents(cart(plainList(10))), 10, "flat contents")
assertEq(G.countContents(cart({ item(), cart(plainList(10)), item() })), 13, "nested bag counts its items and itself")
-- only 6 levels deep are counted: the 7th level and what is inside it are not
local deep = cart(plainList(100))
for _ = 1, 8 do deep = cart({ deep }) end
assertEq(G.countContents(deep), 6, "nesting depth is limited to 6 levels")
assertEq(G.countContents(item()), 0, "not a container")
assertEq(G.countContents(nil), 0, "nil item")

-- estimate: exact figures for a known layout
local function est(it) local b, c = G.estimateBytes(it); return b, c end
assertEq(est(cart({})), 0, "empty cart")
local b, c = est(cart(plainList(10)))
assertEq(b, 400, "10 distinct plain items = 40 each")
assertEq(c, 10, "estimate counts items")
b = est(cart(identicalList(10)))
assertEq(b, 40 + 9 * 8, "identical neighbours cost the merged price")
b = est(cart(scrapList(10)))
assertEq(b, 750, "customName scrap = 75 each (floor of the measured 61..112)")
b = est(cart({ item({ type = "Base.ScrapMetal", modData = { customName = "Scrap Metal" }, customName = true }) }))
assertEq(b, 40 + 35 + 14, "a modData table and a custom name both count (upper bound)")
b = est(cart({ item({ type = "Base.Long", modData = { note = string.rep("x", 300) } }) }))
assertTrue(b >= 300, "a big modData table is charged for its text")
b = est(cart({ item({ type = "Base.Magazine", name = "Old News", scriptName = "Magazine" }) }))
assertEq(b, 40 + 8 + 3, "a name the engine wrote (not a custom name) is saved too")
b = est(cart({ item({ type = "Base.Shirt", category = "Clothing", visual = {} }) }))
assertEq(b, 40 + 200 + 64, "clothing with its visual")
b = est(cart({ item({ type = "Base.Shirt", class = "Clothing", category = "Clothing", patches = 3 }) }))
assertEq(b, 40 + 64 + 24, "patches sewn on")
b = est(cart({ item({ type = "Base.Axe", class = "HandWeapon", category = "Weapon", condition = 5 }) }))
assertEq(b, 40 + 80 + 1, "weapon with changed condition")
b = est(cart({ item({ type = "Base.Rifle", class = "HandWeapon", category = "Weapon", parts = { {}, {} } }) }))
assertEq(b, 40 + 80 + 200, "attached weapon parts")
b = est(cart({ item({ type = "Base.Egg", class = "Food", category = "Food" }) }))
assertEq(b, 40 + 90, "food")
b = est(cart({ item({ type = "Base.Egg", class = "Food", category = "Food", fertilized = true }) }))
assertEq(b, 40 + 90 + 1536, "a fertilized egg carries the genes of the chick")
b = est(cart({ item({ type = "Base.Stew", class = "Food", category = "Food", spices = { "Base.Salt" }, chef = "Bob" }) }))
assertEq(b, 40 + 90 + 9 + 3 + 3 + 3, "spices and cook of a dish")
b = est(cart({ item({ type = "Base.Animal", class = "AnimalInventoryItem", category = "Animal" }) }))
assertEq(b, 40 + 4096, "animal")
b = est(cart({ item({ type = "Base.Thread", maxUses = 10 }), item({ type = "Base.Thread", maxUses = 10 }) }))
assertEq(b, 44 + 8, "two full spools are merged")
b = est(cart({ item({ type = "Base.Thread", maxUses = 10, uses = 3 }), item({ type = "Base.Thread", maxUses = 10, uses = 4 }) }))
assertEq(b, 45 + 45, "part-used ones are not")
b = est(cart({ item({ type = "Base.Bucket", components = true }) }))
assertEq(b, 40 + 130, "fluid container and other entity parts")
b = est(cart({ item({ type = "Base.Notebook", class = "Literature", category = "Literature", pages = { "abc", "defgh" } }) }))
assertEq(b, 40 + 40 + 3 + 3 + 5 + 3, "text written into a notebook")
b = est(cart({ item({ type = "Base.Book", class = "Literature", category = "Literature" }) }))
assertEq(b, 40 + 40, "a book without pages")
b = est(cart({ item({ type = "Base.ArmorSchematic", class = "Literature", category = "Literature", recipes = { "MakeA", "MakeBC" } }) }))
assertEq(b, 40 + 40 + 5 + 3 + 6 + 3, "recipes of a schematic")
b = est(cart({ item({ type = "Base.LouisvilleMap1", class = "MapItem" }) }))
assertEq(b, 40 + 1024, "map (its symbols cannot be read)")
b = est(cart({ item({ type = "Base.HamRadio1", class = "Radio", sprite = "radio_01" }) }))
assertEq(b, 40 + 320, "radio, charged once although it is a Moveable too")
-- items that carry a saved world object: getByteData is hidden from Lua, so they are recognised by what they are
b = est(cart({ item({ type = "Base.CorpseMale" }) }))
assertEq(b, 40 + 16384, "corpse")
b = est(cart({ item({ type = "Base.Moveable", class = "Moveable", sprite = "mannequin_01" }) }))
assertEq(b, 40 + 120 + 16384, "mannequin")
b = est(cart({ item({ type = "Base.Moveable", class = "Moveable", sprite = "chair_01" }) }))
assertEq(b, 40 + 120, "other furniture")
b = est(cart({ item({ type = "Base.Moveable", class = "Moveable" }) }))
assertEq(b, 40 + 120, "furniture without a sprite")
assertEq(countLogs("CartLoadGuard: "), 0, "every method above was readable")
-- nesting: inner bag = 40 + 60 + its items; outer items follow
b, c = est(cart({ bag({ item({ type = "A" }), item({ type = "B" }) }, { type = "Base.Sack", category = "Container" }), item({ type = "C" }) }))
assertEq(c, 4, "nested count")
assertEq(b, (40 + 60) + 40 + 40 + 40, "nested container: own record + container header + contents")
-- same-type neighbours inside a nested bag merge too, and a plain neighbour after a bag does not
b = est(cart({ bag(identicalList(5), { type = "Base.Sack", category = "Container" }) }))
assertEq(b, (40 + 60) + 40 + 4 * 8, "identical items inside a bag")
-- what is below the 6th level is not walked: the bag found there is charged at the rich price per item inside the 6th-level bag
local tooDeep = bag(plainList(10), { type = "Base.Sack", category = "Container" })
for _ = 1, 6 do tooDeep = bag({ tooDeep }, { type = "Base.Sack", category = "Container" }) end
b = est(cart({ tooDeep }))
assertEq(b, 6 * (40 + 60) + 75, "six walked bags plus the rich price for the one below")

-- small cart: the original runs, nothing is sent
local small = cart(plainList(100))
assertEq(action(small):complete(), true, "small cart taken")
assertEq(calls.complete, 1, "original complete ran")
assertEq(UnifiedCarts.CartMove.toHands(player, worldWith(small), "push"), "cart", "toHands passes through")
assertEq(UnifiedCarts.CartMove.toInventory(player, worldWith(small)), "cart", "toInventory passes through")
assertEq(#sent, 0, "no message for a small cart")

-- 8,000 mixed plain items and 8,000 scrap items (exactly 600,000 estimated bytes) are allowed
assertEq(action(cart(plainList(8000))):complete(), true, "8000 plain items allowed")
local scrap8000 = cart(scrapList(8000))
assertEq(est(scrap8000), 600000, "8000 scrap = exactly the budget")
assertEq(action(scrap8000):complete(), true, "the budget itself is allowed")
assertEq(#sent, 0, "nothing sent so far")

-- one more scrap item crosses the budget: refused by bytes with the numbers the player needs
local before = calls.complete
local over = cart(scrapList(8001))
assertEq(action(over):complete(), false, "8001 scrap items refused (600,075 estimated bytes)")
assertEq(calls.complete, before, "original complete not called when refused")
assertEq(#sent, 1, "one message sent")
assertEq(sent[1].module, "MyZombieTweaks", "message module")
assertEq(sent[1].command, "cartTooFull", "message command")
assertEq(sent[1].player, player, "message goes to the player")
assertEq(sent[1].args.reason, "bytes", "reason")
assertEq(sent[1].args.count, 8001, "message count")
assertEq(sent[1].args.bytes, 600075, "message bytes")
assertEq(sent[1].args.budget, 600000, "message budget")
assertEq(sent[1].args.percent, 100, "message percent of the budget")
assertEq(sent[1].args.limit, 8000, "items that fit at this cart's average size")
assertEq(sent[1].args.remove, 1, "items to take out")
assertEq(countLogs("refused UnifiedCarts.TrolleyRed with 8001 items (bytes: est 600075 bytes = 100% of budget 600000, max items 12000) for rssss"), 1, "refusal is logged")

-- about 10,000 scrap items (the incident's kind) are over the byte budget although far below the item limit
local ten = cart(scrapList(10000))
assertEq(action(ten):complete(), false, "10000 scrap items refused")
local arg = sent[#sent].args
assertEq(arg.bytes, 750000, "10000 scrap = 750,000 bytes")
assertEq(arg.percent, 125, "125 percent of the budget")
assertEq(arg.limit, 8000, "8000 would fit")
assertEq(arg.remove, 2000, "2000 to take out")

-- the incident itself: 18,593 items (14,049 renamed scrap + the rest plain), over the item limit
local incident = cart(concat(scrapList(14049), plainList(4544)))
assertEq(action(incident):complete(), false, "18593-item cart refused")
assertEq(sent[#sent].args.reason, "items", "refused by the item limit first")
assertEq(sent[#sent].args.count, 18593, "incident count")
assertEq(sent[#sent].args.limit, 12000, "incident limit")
assertEq(sent[#sent].args.remove, 6593, "incident items to remove")
assertEq(sent[#sent].args.bytes, nil, "no byte figure when the item limit decides")
assertEq(UnifiedCarts.CartMove.toHands(player, worldWith(incident), "push"), nil, "toHands refuses")
assertEq(calls.hands, 1, "original toHands not called for the big cart")
assertEq(UnifiedCarts.CartMove.toInventory(player, worldWith(incident)), nil, "toInventory refuses")
assertEq(calls.inv, 1, "original toInventory not called for the big cart")
-- and by bytes alone it is far over the budget, above what the engine really wrote (1,077,407 bytes)
local oldItems = G.maxItems
G.maxItems = 100000
local incidentBytes = est(incident)
assertTrue(incidentBytes >= 1077407, "the estimate is not below the measured size of the incident chunk")
assertTrue(incidentBytes <= 1077407 * 1.2, "and not wildly above it")
assertEq(action(incident):complete(), false, "refused by bytes too")
assertEq(sent[#sent].args.reason, "bytes", "reason bytes when the item limit is lifted")
G.maxItems = oldItems

-- item limit: 12,000 identical items are allowed (96 KB), 12,001 and 50,000 are refused by the count
assertEq(action(cart(identicalList(12000))):complete(), true, "12000 identical items allowed")
assertEq(action(cart(identicalList(12001))):complete(), false, "12001 items refused")
assertEq(sent[#sent].args.reason, "items", "count reason")
assertEq(action(cart(identicalList(50000))):complete(), false, "50000 identical items refused")
assertEq(sent[#sent].args.count, 50000, "count of the huge cart")
assertEq(sent[#sent].args.limit, 12000, "its limit is the item limit")
assertEq(sent[#sent].args.remove, 38000, "items to take out")
-- 12,000 distinct plain items (480,000 bytes) pass the byte budget
assertEq(action(cart(plainList(12000))):complete(), true, "12000 distinct plain items allowed")

-- nested contents count for both limits
assertEq(action(cart({ cart(scrapList(10000)) })):complete(), false, "nested contents count for the budget")
assertEq(sent[#sent].args.reason, "bytes", "nested bytes")
assertEq(sent[#sent].args.count, 10001, "nested count includes the bag")
assertEq(action(cart({ cart(identicalList(12000)) })):complete(), false, "nested contents count for the item limit (bag + 12000)")

-- the world object is missing: the upstream action decides
assertEq(action(nil):complete(), true, "no world object falls through")

-- the byte budget is configurable but capped
G.maxBytes = 1000000
assertEq(G.budget(), 700000, "budget capped at the hard maximum")
assertEq(action(cart(scrapList(9333))):complete(), true, "9333 scrap (699,975) allowed under the raised budget")
assertEq(action(cart(scrapList(9334))):complete(), false, "9334 scrap (700,050) refused: the cap holds")
G.maxBytes = 300000
assertEq(action(cart(scrapList(4000))):complete(), true, "a lowered budget applies: 300,000 itself")
assertEq(action(cart(scrapList(4001))):complete(), false, "a lowered budget applies: one over")
G.maxBytes = "garbage"
assertEq(G.budget(), 600000, "a bad budget falls back to the default")
G.maxBytes = 0
assertEq(G.budget(), 600000, "zero falls back to the default")
G.maxBytes = 600000

-- counting error: let the cart through, log once
local broken = { class = "InventoryContainer", getInventory = function() error("boom") end }
local sentBefore = #sent
assertEq(action(broken):complete(), true, "broken cart is let through")
assertEq(action(broken):complete(), true, "again")
assertEq(#sent, sentBefore, "no message on a counting error")
assertEq(countLogs("counting a cart failed"), 1, "counting error logged once")

-- An item method that Lua cannot see, or that fails, costs a flat charge and one log line. It never voids the
-- estimate, still covers what the field usually adds, and an oversized cart is still refused. Checked for every method the estimator reads,
-- each on an item that really has the feature.
local book = { class = "Literature", category = "Literature", pages = { string.rep("x", 500) } }
local schematic = { class = "Literature", category = "Literature", recipes = { "Base.MakeSomething", "Base.MakeSomethingElse" } }
local dish = { class = "Food", category = "Food", spices = { "Base.Salt", "Base.Pepper" }, chef = "Some Player" }
local note = { modData = { note = string.rep("x", 300) } }
local named = { name = "Old and rather long name", scriptName = "Hat", customName = true }
local fields = {
    { "hasModData", note }, { "getModData", note }, { "getName", named }, { "isCustomName", named },
    { "getVisual", { category = "Clothing", visual = {} } }, { "hasComponents", { components = true } },
    { "getCurrentUses", { maxUses = 10, uses = 3 } }, { "getMaxUses", { maxUses = 10, uses = 3 } },
    { "getCondition", { condition = 3 } }, { "getConditionMax", { condition = 3 } },
    { "getCategory", { category = "Food", class = "Food" } }, { "getCategory", { category = "Weapon" } },
    { "getCategory", { category = "Clothing" } }, { "getCategory", { category = "Animal", class = "AnimalInventoryItem" } },
    { "getWorldSprite", { class = "Moveable", sprite = "mannequin_01" } },
    { "getAllWeaponParts", { class = "HandWeapon", category = "Weapon", parts = { {}, {}, {}, {} } } },
    { "getPatchesNumber", { class = "Clothing", category = "Clothing", patches = 18 } },
    { "getCustomPages", book }, { "getLearnedRecipes", schematic }, { "seePage", book },
    { "isFertilized", { class = "Food", category = "Food", fertilized = true } }, { "getSpices", dish }, { "getChef", dish },
}
local function brokenItems(n, field, spec, how)
    local list = {}
    for i = 1, n do
        local it = item(spec)
        assertTrue(it[field] ~= nil, field .. " is a method of the stub")
        if how == "hidden" then it[field] = nil
        elseif how == "raises" then it[field] = function() error("changed") end
        else it[field] = function() return nil end end -- what Kahlua gives back when the Java method threw
        list[i] = it
    end
    return list
end
for _, how in ipairs({ "hidden", "raises", "answers nil" }) do
    for _, entry in ipairs(fields) do
        local field, spec = entry[1], entry[2] or {}
        local label = field .. " " .. how
        if how ~= "answers nil" or not G.NULLABLE[field] then
        G.warned = {}
        logs = {}
        assertTrue(est(cart(brokenItems(1, field, spec, how))) >= est(cart({ item(spec) })), label .. ": not below the readable item")
        assertEq(countLogs("item method " .. field .. " is unreadable"), 1, label .. ": logged")
        assertEq(action(cart(brokenItems(20, field, spec, how))):complete(), true, label .. ": a normal cart is taken")
        assertEq(action(cart(concat(scrapList(8001), brokenItems(1, field, spec, how)))):complete(), false, label .. ": an oversized cart is refused")
        assertEq(sent[#sent].args.reason, "bytes", label .. ": by bytes")
        assertEq(countLogs("is unreadable"), 1, label .. ": logged only once")
        assertEq(countLogs("guard skipped"), 0, label .. ": the guard is not skipped")
        end
    end
end
-- one item that cannot be estimated at all is charged a flat size
G.warned = {}
logs = {}
local odd = item({ modData = { a = 1 } })
odd.getFullType = nil
assertEq(est(cart({ odd, item() })), 1024 + 40, "flat size for an item that fails as a whole")
assertEq(countLogs("estimating an item failed"), 1, "logged")
-- the mannequin check itself is gone
G.warned = {}
local isMannequinSprite = IsoMannequin.isMannequinSprite
IsoMannequin.isMannequinSprite = nil
assertEq(est(cart({ item({ class = "Moveable", sprite = "chair_01" }) })), 40 + 120 + 16384, "furniture that cannot be checked counts as a mannequin")
assertEq(countLogs("mannequins cannot be told from other furniture"), 1, "logged")
IsoMannequin.isMannequinSprite = isMannequinSprite
-- the contents cannot be walked for the estimate: let through and logged once
local walks = 0
local halfBroken = cart({ item() })
local realInventory = halfBroken.getInventory
halfBroken.getInventory = function(self) walks = walks + 1; if walks % 2 == 0 then error("gone") end; return realInventory(self) end
sentBefore = #sent
assertEq(action(halfBroken):complete(), true, "estimate failure is let through")
assertEq(action(halfBroken):complete(), true, "again")
assertEq(#sent, sentBefore, "no message on an estimate error")
assertEq(countLogs("estimating a cart failed, guard skipped"), 1, "estimate error logged once")
-- an unreadable modData value is charged, not skipped
local weirdMod = cart({ item({ type = "X", modData = { f = function() end, t = { a = { b = { c = { d = { e = 1 } } } } } } }) })
assertTrue(est(weirdMod) >= 75, "functions and deep tables are charged")

-- the floor lookup fails (upstream changed): the original runs, logged once
local lost = setmetatable({ character = player, findWorldObject = function() error("gone") end }, { __index = ISUnifiedCartTake })
sentBefore = #sent
local completeBefore = calls.complete
assertEq(lost:complete(), true, "failed lookup falls through to the original")
assertEq(lost:complete(), true, "again")
assertEq(calls.complete, completeBefore + 2, "original ran both times")
assertEq(countLogs("finding the cart on the floor failed"), 1, "lookup failure logged once")

-- telling the player fails: the cart is still refused and left where it is
local realSend = sendServerCommand
sendServerCommand = function() error("net down") end
completeBefore = calls.complete
assertEq(action(ten):complete(), false, "still refused when the message cannot be sent")
assertEq(action(ten):complete(), false, "again")
assertEq(calls.complete, completeBefore, "original not called")
sendServerCommand = realSend
assertEq(countLogs("telling the player failed"), 1, "message failure logged once")

-- single player: no server, the client check gives the same verdict and the same numbers, shown directly
sentBefore = #sent
assertEq(action(ten):complete(), false, "server verdict for the reference cart")
local serverVerdict = sent[#sent].args
serverFlag = false
local shown = {}
_G.MZTCartLoadGuardClient = { show = function(p, count, limit, bytes, budget, remove)
    shown[#shown + 1] = { p = p, count = count, limit = limit, bytes = bytes, budget = budget, remove = remove }
end }
sentBefore = #sent
assertEq(action(ten):complete(), false, "refused in single player")
assertEq(#sent, sentBefore, "nothing sent in single player")
assertEq(#shown, 1, "client message shown directly")
assertEq(shown[1].count, serverVerdict.count, "client count matches the server's")
assertEq(shown[1].limit, serverVerdict.limit, "client limit matches the server's")
assertEq(shown[1].bytes, serverVerdict.bytes, "client bytes match the server's")
assertEq(shown[1].budget, serverVerdict.budget, "client budget matches the server's")
assertEq(shown[1].remove, serverVerdict.remove, "client remove matches the server's")
assertEq(action(scrap8000):complete(), true, "same allowed verdict in single player")
assertEq(action(cart(identicalList(12001))):complete(), false, "item limit in single player")
assertEq(shown[2].bytes, nil, "no byte figure for the item limit")
assertEq(shown[2].count, 12001, "count shown")
_G.MZTCartLoadGuardClient = nil
serverFlag = true

-- a configured item limit applies
G.maxItems = 50
assertEq(action(cart(plainList(51))):complete(), false, "lowered limit applies")
assertEq(action(cart(plainList(50))):complete(), true, "lowered limit boundary")
G.maxItems = 12000

-- the three upstream entry points are still the wrapped ones (nothing regressed back to the originals)
assertEq(UnifiedCarts.CartMove.toHands(player, worldWith(ten), "push"), nil, "riding grab refuses")
assertEq(UnifiedCarts.CartMove.toInventory(player, worldWith(ten)), nil, "direct take refuses")
assertEq(action(ten):complete(), false, "timed take refuses")

assertTrue(#registered >= 2, "install is registered for OnServerStarted and OnGameStart")

-- client: the server command becomes a halo note
local handlers = {}
Events = { OnServerCommand = { Add = function(fn) handlers[#handlers + 1] = fn end } }
local texts = {}
function getText(key, a, b, c, d)
    texts[#texts + 1] = { key = key, a = a, b = b, c = c, d = d }
    return key .. ":" .. tostring(a) .. "/" .. tostring(b) .. "/" .. tostring(c) .. "/" .. tostring(d)
end
local me = { id = "me" }
function getPlayer() return me end
local halo = {}
HaloTextHelper = { addBadText = function(p, text) halo[#halo + 1] = { p = p, text = text } end }

dofile(clientPath)
assertEq(#handlers, 1, "client handler registered")
dofile(clientPath)
assertEq(#handlers, 1, "client handler registered once")

-- item limit message: the 0.3.31 text and arguments
handlers[1]("MyZombieTweaks", "cartTooFull", { count = 18593.0, limit = 12000.0, reason = "items", remove = 6593.0 })
assertEq(#halo, 1, "halo note shown")
assertEq(halo[1].p, me, "halo note on the local player")
assertEq(texts[1].key, "IGUI_MZT_CartTooFull", "item-limit key")
assertEq(texts[1].a, "18593", "count is a whole-number string")
assertEq(texts[1].b, "12000", "limit is a whole-number string")
assertEq(halo[1].text, "IGUI_MZT_CartTooFull:18593/12000/nil/nil", "text goes to the halo note")

-- byte budget message
handlers[1]("MyZombieTweaks", "cartTooFull", { count = 10000.0, limit = 8000.0, reason = "bytes", bytes = 750000.0, budget = 600000.0, remove = 2000.0, percent = 125.0 })
assertEq(#halo, 2, "second note")
assertEq(texts[2].key, "IGUI_MZT_CartTooHeavy", "byte-budget key")
assertEq(texts[2].a, "750", "used KB")
assertEq(texts[2].b, "600", "limit KB")
assertEq(texts[2].c, "2000", "items to take out")
assertEq(texts[2].d, "10000", "items in the cart")
assertEq(halo[2].text, "IGUI_MZT_CartTooHeavy:750/600/2000/10000", "text goes to the halo note")
-- sizes round up so that the shown figure is never under the real one
handlers[1]("MyZombieTweaks", "cartTooFull", { count = 8001, limit = 8000, bytes = 600075, budget = 600000, remove = 1 })
assertEq(texts[3].a, "601", "used KB rounds up")

handlers[1]("OtherModule", "cartTooFull", { count = 1, limit = 1 })
handlers[1]("MyZombieTweaks", "setParams", { count = 1, limit = 1 })
handlers[1]("MyZombieTweaks", "cartTooFull", "not a table")
assertEq(#halo, 3, "other commands are ignored")

-- no halo helper: the player says it
HaloTextHelper = nil
local said = {}
me.Say = function(_, text) said[#said + 1] = text end
handlers[1]("MyZombieTweaks", "cartTooFull", { count = 13000, limit = 12000 })
assertEq(#said, 1, "falls back to Say")

_G.next = origNext
print = realPrint
print("cart load guard tests passed")