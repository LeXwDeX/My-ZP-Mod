-- Plain Zamazon shop window: opening, buying, drag-to-sell and the sell request.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end

local Base = {}
Base.__index = Base
local function class(parent, name)
    local c = setmetatable({ Type = name }, parent)
    c.__index = c
    c.derive = function(self, n) return class(self, n) end
    return c
end
Base.derive = function(self, n) return class(self, n) end
function Base:new(x, y, w, h) return setmetatable({ x = x, y = y, width = w, height = h, visible = true }, self) end
function Base:initialise() end
function Base:instantiate() if not self.made then self.made = true; self:createChildren() end end
function Base:createChildren() end
function Base:addChild(c) c:instantiate() end
function Base:removeChild() end
function Base:addToUIManager() self:instantiate() end
function Base:removeFromUIManager() end
function Base:setVisible(v) self.visible = v end
function Base:getIsVisible() return self.visible end
function Base:setHeight(h) self.height = h end
function Base:setWidth(w) self.width = w end
function Base:setX(x) self.x = x end
function Base:setY(y) self.y = y end
function Base:setAlwaysOnTop() end
function Base:getMouseY() return 0 end
function Base:setDisplayBackground() end
function Base:getMouseX() return 0 end
function Base:isMouseOver() return false end
function Base:getAbsoluteX() return 0 end
function Base:getAbsoluteY() return 0 end
function Base:bringToTop() end
function Base:update() end
function Base:onMouseUp() end
for _, n in ipairs({ "drawText", "drawTextCentre", "drawRect", "drawRectBorder" }) do Base[n] = function() end end

ISPanel = class(Base, "ISPanel")
ISToolTipInv = class(ISPanel, "ISToolTipInv")
ISButton = class(Base, "ISButton")
function ISButton:new(x, y, w, h, title, target, onclick)
    local o = Base.new(self, x, y, w, h); o.target, o.onclick = target, onclick; return o
end
ISTextEntryBox = class(Base, "ISTextEntryBox")
function ISTextEntryBox:new(t, x, y, w, h) local o = Base.new(self, x, y, w, h); o.value = t; return o end
function ISTextEntryBox:getInternalText() return self.value end
function ISTextEntryBox:getText() return self.value end
function ISTextEntryBox:unfocus() end
function ISTextEntryBox:focus() end
function ISTextEntryBox:setText(t) self.value = t end
function ISTextEntryBox:isFocused() return false end
NIVirtualScrollView = class(Base, "NIVirtualScrollView")
function NIVirtualScrollView:setConfig() end
function NIVirtualScrollView:setOnCreateItem() end
function NIVirtualScrollView:setOnUpdateItem() end
function NIVirtualScrollView:setDataSource(d) self.data = d end
NinePatchTexture = { getSharedTexture = function() return { render = function() end } end }

require = function() end
local clock = 100000
function getTimestampMs() return clock end
-- 18:00 on a server whose day lasts 30 real minutes
function getGameTime() return { getTimeOfDay = function() return 18 end, getMinutesPerDay = function() return 30 end } end
function getText(k) return k end
function getTexture() return {} end
function getTextManager() return { getFontHeight = function() return 38 end, MeasureStringX = function(_, _, s) return #s * 10 end } end
function getCore() return { getScreenWidth = function() return 3840 end, getScreenHeight = function() return 2019 end } end
UIFont = { Small = 1, Medium = 2 }
Events = setmetatable({}, { __index = function() return { Add = function() end } end })
local mouse = { x = 0, y = 0, down = false }
function getMouseX() return mouse.x end
function getMouseY() return mouse.y end
function isMouseButtonDown() return mouse.down end
local shift = false
function isShiftKeyDown() return shift end
function sendClientCommand() end

local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function item(id, ft, extra)
    return { getID = function() return id end, ft = ft, getDisplayName = function() return ft end,
        getTex = function() return {} end, keep = extra, getContainer = function() end,
        getConditionMax = function() return 10 end, getCondition = function(self) return self.condition or 10 end }
end
local nails1, nails2, fav = item(1, "Base.Nails"), item(2, "Base.Nails"), item(3, "Base.Nails", true)
local pens, forks = item(4, "Base.Pen"), item(5, "Base.Fork")
local inventory = { nails1, nails2, fav }
local player = { getInventory = function() return { getItems = function() return list(inventory) end } end }
function getPlayer() return player end

local requests, toasts = {}, {}
local usesLeft = nil
local entry = { fullType = "Base.Nails", price = 8 }
Zamazon = {
    refined = true, CATEGORY_LIST = { { id = "tools" } }, CAT_VEHICLES = "cars",
    Catalog = { tools = { entry } }, CatalogByType = { ["Base.Nails"] = entry, ["Base.Pen"] = { fullType = "Base.Pen", price = 40 },
        ["Base.Fork"] = { fullType = "Base.Fork", price = 20 } },
    getVehicles = function() return {} end, isHiddenType = function() return false end,
    originalHidden = function() return false end, isHiddenCar = function() return false end,
    shownUnit = function(c) return c.price end, maxQty = function() return 10 end, maxSellQty = function() return 200 end,
    playerMoney = function() return 500 end, getScannerUsesLeft = function() return usesLeft end, sb = function(_, d) return d end,
    bestScannerTier = function() return nil end,
    itemSellableShop = function(i) return not i.keep end, itemKey = function(i) return i.ft end,
    itemBroken = function() return false end, clientSubbed = function() return false end,
    buyKey = function() return "k" end, ecoKey = function() return "e" end, silentSend = function() return false end,
    toast = function(t) table.insert(toasts, t) end,
    request = function(op, args, cb) table.insert(requests, { op = op, args = args, cb = cb }) end,
}
ZamazonUI = { CATEGORY_NAMES = { "Tools" }, cleanName = function(n) return n end, itemIcon = function() return {} end,
    getSellPrice = function(p) return p / 4 end, drawIcon = function() end,
    cardForType = function(ft) return { name = "Nails", fullType = ft, price = 8, icon = {} } end }
local originalOpened
local giftLabels = {}
ISContextMenu = { addOption = function(_, name) table.insert(giftLabels, name) end }
local plainAdd = ISContextMenu.addOption
Zamazon.Client = { handlers = { subGiftList = { function(args)
    ISContextMenu.addOption({}, "Bob 4 $", nil)
    ISContextMenu.addOption({}, "Gold - 5.000 $", {})
    if args.bad then error("bad list") end
end } } }
ZamazonWindow = { open = function(t) originalOpened = t end, cardFee = function() return 0 end,
    cardDanger = function() return 0 end }
ScriptManager = { instance = { getItem = function() return { getDisplayName = function() return "Nails" end } end } }
ISMouseDrag = {}
ISInventoryPane = { getActualItems = function(t) return t end }
local long = string.rep("ab ", 40)

MZTShop = { itemKey = function(i) return i.ft end, serverType = function(ft) return ft == "Base.NailsDirty" and "Base.Nails" or ft end, withPartials = function(fn, ...) return fn(...) end }
local logged, realPrint = {}, print
print = function(line) table.insert(logged, line) end
assert(loadfile("mods/MyZombieTweaks/common/media/lua/shared/MZTZamazonTradeLog.lua"))()
assert(loadfile("mods/MyZombieTweaks/common/media/lua/client/MZTZamazonShop.lua"))()
assert(loadfile("mods/MyZombieTweaks/common/media/lua/client/MZTZamazonPages.lua"))()
assert(loadfile("mods/MyZombieTweaks/common/media/lua/client/MZTZamazonPopups.lua"))()
assert(loadfile("mods/MyZombieTweaks/common/media/lua/client/MZTZamazonMachines.lua"))()
MZTShop.installIcons = nil
assert(MZTShop.install(), "installs over the original window")

local w = Zamazon.openWindow("prime")
eq(ZamazonWindow.instance, w, "registered as the shop window")
eq(w.tier, "prime", "tier")
w:update()
eq(#w.buyList.cards, 1, "catalogue listed")
eq(w.buyList.cards[1].right, "$8", "buy price")
w.search.value = "zzz"; clock = clock + 100; w:update()
eq(#w.buyList.cards, 0, "search filters")
w.search.value = "nail"; w:update()
eq(#w.buyList.cards, 1, "search finds")

-- a search stays inside the chosen category and group
local function found(category, group, query)
    w:setCategory(category)
    w.group = group
    w.search.value = query; w:update()
    return #w.buyList.cards
end
eq(found(1, nil, "nail"), 1, "search in the category of the item")
eq(found(2, nil, "nail"), 0, "search in another category")
eq(found(1, "other", "nail"), 0, "search in another group")
eq(found(-1, nil, "nail"), 0, "search among the originals")
local rows = MZTShop.rows
local nail = rows[1]
nail.subGroup, nail.shopOriginal = "x", true
eq(found(1, "x", "nail"), 1, "search in the group of the item")
eq(found(-1, nil, "nail"), 1, "search finds an original")
nail.subGroup, nail.shopOriginal = nil, nil
table.insert(rows, { name = "Oak chair", fullType = "Chair", id = "Chair", category = -2, price = 5, search = "oak chair" })
eq(found(0, nil, ""), 1, "all leaves furniture out")
eq(found(0, nil, "chair"), 1, "a search under all finds furniture")
eq(found(-2, nil, "chair"), 1, "search among furniture")
eq(found(1, nil, "chair"), 0, "no furniture in another category")
table.remove(rows)
eq(found(0, nil, "nail"), 1, "search under all")

w:pick(w.buyList.cards[1])
w:addQuantity(10)
eq(w.quantity, 10, "quantity capped")
w:prerender()
w:act(1)
eq(#requests, 0, "first click only asks")
w:act(1)
eq(#requests, 1, "the second click buys, however quick")
w:act(1) w:act(1)
eq(#requests, 1, "a third and fourth quick click do nothing")
eq(w.arm, nil, "and do not ask about another purchase")
eq(requests[1].op, "buy", "second click buys")
eq(requests[1].args.qty, 10, "bought quantity")

eq(w:tryDrop(), false, "no drag, no drop")
ISMouseDrag.dragging = { nails1, fav }
eq(w:tryDrop(), true, "drop accepted")
eq(w.tab, "sell", "drop opens the sell page")
eq(ISMouseDrag.dragging, nil, "drag consumed")
eq(w.sellPieces, 1, "favourite refused")
eq(#toasts, 1, "refusal is reported")
assert(table.concat(logged, "\n"):find("drop of 2 pieces: added=1 .-refused=1"), "the drop is logged")
assert(table.concat(logged, "\n"):find("client refused 1%-1/1: Base.Nails#3="), "with the refused piece")
-- each reason is told once, with the items it is about
do
    local plain, kept = getText, inventory
    getText = function(k, ...) return table.concat({ (k:gsub("UI_MZT_Shop_", "")), ... }, ",") end
    local carried = player:getInventory()
    player.getInventory = function() return carried end
    player.isEquipped = function(_, i) return i.worn == true end
    player.isEquippedClothing = function() return false end
    Zamazon.fullTypeSellableShop = function(ft) return Zamazon.CatalogByType[ft] ~= nil end
    local function refusedItem(id, ft, name, extra)
        local i = item(id, ft, true)
        i.getDisplayName = function() return name end
        i.isFavorite = function(self) return self.star == true end
        i.IsInventoryContainer = function(self) return self.inside ~= nil end
        i.getInventory = function(self) return { getItems = function() return list(self.inside) end } end
        i.getOutermostContainer = function(self) return not self.elsewhere and carried or nil end
        for k, v in pairs(extra or {}) do i[k] = v end
        return i
    end
    local function told(...)
        toasts = {}
        ISMouseDrag.dragging = { ... }
        w:tryDrop()
        return table.concat(toasts, "|")
    end
    local bag = refusedItem(41, "Base.Pen", "Handbag", { inside = { pens } })
    eq(told(bag, refusedItem(42, "Base.Pen", "Trash Bag", { inside = { pens } }), refusedItem(43, "Mod.Odd", "Odd")),
        "Refused,Handbag / Trash Bag,RefusedNotEmpty|Refused,Odd,RefusedType", "one message per reason")
    assert(logged[#logged]:find("Base.Pen#41=notEmpty, Base.Pen#42=notEmpty, Mod.Odd#43=notInCatalogue", 1, true), "same reasons in the log")
    eq(told(refusedItem(44, "Base.Pen", "A", { star = true }), refusedItem(45, "Base.Pen", "B", { worn = true }),
        refusedItem(46, "Base.Pen", "C", { elsewhere = true }), refusedItem(47, "Moveables.sofa_1", "D"), refusedItem(48, "Base.Pen", "E")),
        "Refused,A,RefusedFavourite|Refused,B,RefusedEquipped|Refused,C,RefusedNotCarried|Refused,D,RefusedFurniture|Refused,E,RefusedOther",
        "every reason")
    eq(told(refusedItem(51, "Mod.O", "O"), refusedItem(52, "Mod.O", "O"), refusedItem(53, "Mod.P", "P"), refusedItem(54, "Mod.Q", "Q"),
        refusedItem(55, "Mod.R", "R")), "Refused,RefusedMore,O / P / Q,5,RefusedType", "long lists are cut")
    getText, inventory = plain, kept
end
ISMouseDrag.dragging = { nails1 }
w:tryDrop()
eq(w.sellPieces, 1, "same item is not counted twice")
w:basketAdd(w.ownedList.cards[1], 1)
eq(w.sellPieces, 2, "right click adds one more")
eq(w.sellTotal, 4, "sell value")
w:basketRemove(w.basketList.cards[1], true)
eq(w.sellPieces, 1, "right click removes one")
w:basketRemove(w.basketList.cards[1])
eq(w.sellPieces, 0, "click removes the stack")
w:basketAdd(w.ownedList.cards[1])
eq(w.sellPieces, 2, "click adds the stack")
w:basketRemove(w.basketList.cards[1])
w:basketAdd(w.ownedList.cards[1], 1)
eq(w.sellPieces, 1, "typed amount")
w:addAll()
eq(w.sellPieces, 2, "add all")
w:prerender(); w:render()
w:onSell()
eq(#requests, 2, "an unlimited scanner sells on the first click")
w:onSell(); clock = clock + 500; w:onSell()
eq(#requests, 2, "one sale in flight")
eq(requests[2].op, "sellBatch", "sell request")
eq(requests[2].args.items[1].qty, 2, "sold quantity")
inventory = { fav }
requests[2].cb({ ok = true })
w:refreshSell()
eq(w.sellPieces, 0, "basket cleared after the sale")

-- search on the sell page
inventory = { nails1, nails2, pens, forks }
w.sellSearch.value = "pen"; clock = clock + 10; w:update()
eq(#w.ownedList.cards, 1, "sell search filters")
w:addAll()
eq(w.slotsUsed, 1, "add all takes only what the search shows")
w.sellSearch.value = ""; w:update()
w.sellCategory = "food"; w:refreshSell()
eq(#w.ownedList.cards, 0, "category filter")
w.sellCategory = nil
w.sellSearch.value = ""; w:update()

-- the sort and category buttons fit their labels and stay clear of the search box
local sortB, groupB = w.sellSortButton, w.sellGroupButton
eq(sortB.width, #"UI_MZT_Shop_SortCheapest" * 10 + 38, "as wide as the longest order")
assert(groupB.width < sortB.width, "category button fits its own labels")
assert(sortB.x + sortB.width < groupB.x, "side by side")
assert(w.sellSearch.x + w.sellSearch.width < sortB.x, "search box ends before them")

-- a two-character label gets the same outline whichever side of a pixel its width falls
local pills = 0
NeatTool = { ThreePatch = { drawHorizontal = function() pills = pills + 1 return true end } }
local el = { drawRect = function() end, drawTextureScaled = function() end }
MZTShop.kit.face(el, 0, 0, 84, 53, 1, 1, 1)
MZTShop.kit.face(el, 0, 0, 86, 53, 1, 1, 1)
eq(pills, 2, "both are pills")
MZTShop.kit.face(el, 0, 0, 53, 53, 1, 1, 1)
eq(pills, 2, "square buttons keep the square outline")
-- a button higher than the 64 pixel art: whole pixels, no gap or overlap, never the three separate pictures
do
    local parts, plainTexture = {}, getTexture
    getTexture = function(name) return name end
    el.drawSubTexture = function(_, tex, sx, _, sw, _, x, y, width, height) table.insert(parts, { tex, sx, sw, x, y, width, height }) end
    for _, size in ipairs({ { 290.3, 219.5 }, { 393.7, 106.2 }, { 90, 90 }, { 71, 101 } }) do
        parts = {}
        MZTShop.kit.face(el, 10.6, 20.4, size[1], size[2], 1, 1, 1)
        local at, tex = 10, nil
        for _, p in ipairs(parts) do
            if p[1] ~= tex then
                if tex then eq(at, 10 + math.floor(size[1]), "reaches the right edge") end
                at, tex = 10, p[1]
            end
            eq(p[4], at, "joins the piece before it"); at = at + p[6]
            eq(p[5], 20, "whole pixels"); eq(p[7], math.floor(size[2]), "full height")
            assert(p[2] >= 0 and p[2] + p[3] <= 64, "inside the picture")
        end
        eq(at, 10 + math.floor(size[1]), "reaches the right edge")
        assert(#parts >= 4, "fill and outline")
    end
    eq(pills, 2, "not made of the three pictures")
    getTexture = plainTexture
end
NeatTool = nil

-- the mod's own gift menu: prices in the shop's format, player names untouched, the menu class restored
Zamazon.Client.handlers.subGiftList[1]({})
eq(table.concat(giftLabels, "|"), "Bob 4 $|Gold - $5,000", "gift menu")
assert(not pcall(Zamazon.Client.handlers.subGiftList[1], { bad = true }), "errors still surface")
eq(ISContextMenu.addOption, plainAdd, "menu class restored")

-- one way to write money
local tidy = MZTShop.kit.tidy
for raw, want in pairs({ ["2 $"] = "$2", ["$2.500"] = "$2,500", ["5.000 $"] = "$5,000", ["a 12396 $ b"] = "a $12,396 b",
    ["$150,000"] = "$150,000", ["$1.2M"] = "$1.2M", ["$150K"] = "$150K", ["x3 $500"] = "x3 $500", ["-1200 $"] = "-$1,200",
    ["$1234567."] = "$1,234,567.", ["plain 1.5"] = "plain 1.5", ["每 30 天 5.000 $"] = "每 30 天 $5,000" }) do
    eq(tidy(raw), want, "money " .. raw)
end

-- sorting the left column: nails x2 at $2, a pen at $10, a fork at $5
local function shown(sort)
    MZTShop.sellSort = sort
    w:refreshSell()
    local out = {}
    for i, c in ipairs(w.ownedList.cards) do out[i] = c.fullType:sub(6) end
    return table.concat(out, " ")
end
w.basket = {}
nails2.condition, forks.condition = 3, 0
eq(shown("Default"), "Nails Pen Fork", "inventory order")
eq(shown("Most"), "Nails Pen Fork", "most first")
eq(shown("Fewest"), "Pen Fork Nails", "fewest first")
eq(shown("Dearest"), "Pen Fork Nails", "highest price first")
eq(shown("Cheapest"), "Nails Fork Pen", "lowest price first")
eq(shown("Damaged"), "Fork Nails Pen", "damaged first")
eq(w.ownedList.cards[2].right:sub(1, 3), "30%", "worst condition shown")
w:basketAdd(w.ownedList.cards[2], 1)
assert(w.basket["Base.Nails"].ids[2], "one piece takes the most damaged")
w:onSell()
eq(table.concat(requests[3].args.items[1].ids, ","), "2", "the server is told which piece")
requests[3].cb({ ok = false })
table.remove(requests, 3)
eq(shown("Damaged"), "Fork Nails Pen", "ties keep the inventory order")
eq(w.ownedList.cards[2].right:sub(1, 1), "$", "only the sound nail is left")
w.basket = {}
nails2.condition, forks.condition = nil, nil
eq(shown("Default"), "Nails Pen Fork", "back to normal")
eq(MZTShop.minutesToReset(), 8, "real minutes until midnight")

-- an unlimited scanner sells every kind in the queue with one click
w:addAll()
eq(w.slotsUsed, 3, "whole queue")
w:onSell()
eq(#requests[3].args.items, 3, "all kinds in one request")
requests[3].cb({ ok = false })
eq(w.pending, nil, "ready again")
table.remove(requests, 3)
w.basket, w.seq = {}, 0
w:basketAdd({ group = w.groups["Base.Pen"] })

-- the same thing in the main inventory and in a bag: only the chosen pieces are sold
do
    local before, oldGet = #requests, player.getInventory
    local function box(items)
        local c = {}
        for _, i in ipairs(items) do i.getContainer = function() return c end end
        c.getItems = function() return list(items) end
        return c
    end
    local inside, outside = {}, {}
    for id = 41, 50 do table.insert(inside, item(id, "Base.Nails")) end
    for id = 31, 33 do table.insert(outside, item(id, "Base.Nails")) end
    local bag = item(40, "Base.Bag", true)
    local pack = box(inside)
    bag.IsInventoryContainer, bag.getInventory = function() return true end, function() return pack end
    table.insert(outside, 3, bag)               -- two nails, the bag, the third nail: the server meets the bag first
    local main = box(outside)
    player.getInventory = function() return main end
    local function sent()
        w:onSell()
        local line = requests[#requests].args.items[1]
        requests[#requests].cb({ ok = false })
        table.remove(requests)
        table.sort(line.ids)
        return line.qty .. ": " .. table.concat(line.ids, ",")
    end
    w.basket = {}
    w:refreshSell()
    for id = 31, 33 do w:put(w.groups["Base.Nails"], id) end
    eq(sent(), "3: 31,32,33", "the three pieces of the main inventory")
    w.basket = {}
    w:put(w.groups["Base.Nails"], 45)
    eq(sent(), "1: 45", "a piece out of the bag")
    w.basket = {}
    w:refreshSell()
    w:basketAdd(w.ownedList.cards[1], 3)
    eq(sent(), "3: 31,32,33", "a number takes the main inventory first")
    w:basketAdd(w.ownedList.cards[1], 1)
    eq(sent(), "4: 31,32,33,41", "then the bag")
    -- taking pieces back out again: the ones of the bag leave first
    w:basketRemove(w.basketList.cards[1], true)
    eq(sent(), "3: 31,32,33", "one less")
    w.basket = {}
    w:refreshSell()
    w:basketAdd(w.ownedList.cards[1])
    for _ = 1, 10 do w:basketRemove(w.basketList.cards[1], true) end
    eq(sent(), "3: 31,32,33", "the whole stack less ten")
    -- equally worn pieces, those in the bag with lower ids
    for _, i in ipairs(inside) do i.condition = 5; local low = i.getID() - 30; i.getID = function() return low end end
    for _, i in ipairs(outside) do i.condition = 5 end
    MZTShop.sellSort, w.basket = "Damaged", {}
    w:refreshSell()
    w:basketAdd(w.ownedList.cards[1], 3)
    eq(sent(), "3: 31,32,33", "same damage: the main inventory first")
    MZTShop.sellSort = "Default"
    eq(#requests, before, "no request left")
    player.getInventory = oldGet
    w.basket, w.seq = {}, 0
    w:refreshSell()
    w:basketAdd({ group = w.groups["Base.Pen"] })
end

-- dated newspapers: the window shows every type as one card, the server knows them apart and has to be told the real ones
do
    local function paper(id, ft, title)
        local p = item(id, ft)
        p.getDisplayName = function() return title end
        return p
    end
    local merged = { fullType = "Base.Newspaper", price = 18, name = "newspaper" }
    local kept, before = inventory, #requests
    for _, ft in ipairs({ "Base.Newspaper", "Base.Newspaper_Knews_New", "Base.Newspaper_Times_New" }) do Zamazon.CatalogByType[ft] = merged end
    inventory = { paper(21, "Base.Newspaper_Knews_New", "Knox News - July 1"), paper(22, "Base.Newspaper_Times_New", "Times - July 2"),
        paper(23, "Base.Newspaper_Knews_New", "Knox News - July 3"), pens }
    w.basket = {}
    w:refreshSell()
    eq(w.ownedList.cards[1].name, "newspaper x3", "one card named after the product")
    w.sellSearch.value = "july 3"; w:update()
    eq(#w.ownedList.cards, 1, "found by the title of any piece")
    w.sellSearch.value = ""; w:update()
    w:basketAdd(w.ownedList.cards[1])
    eq(w.slotsUsed, 1, "one slot")
    w:onSell()
    local lines = requests[before + 1].args.items
    eq(#lines, 2, "one line per real type")
    eq(lines[1].fullType .. " x" .. lines[1].qty, "Base.Newspaper_Knews_New x2", "first type")
    eq(lines[2].fullType .. " x" .. lines[2].qty, "Base.Newspaper_Times_New x1", "second type")
    eq(lines[1].card .. lines[2].card, "Base.NewspaperBase.Newspaper", "both from one slot")
    eq(table.concat(lines[1].ids, ",") .. " " .. table.concat(lines[2].ids, ","), "21,23 22", "a whole stack names its pieces too")
    Zamazon.itemSellable = function() return true end
    eq(MZTShop.stakeType(merged), "Base.Newspaper_Knews_New", "a bet names the type held")
    eq(MZTShop.stakeType({ fullType = "Base.Fork" }), "Base.Fork", "or the card's own when none is held")
    requests[before + 1].cb({ ok = false })
    w.basket = {}
    w:refreshSell()
    w:put(w.groups["Base.Newspaper"], 23)
    w:onSell()
    lines = requests[before + 2].args.items
    eq(#lines, 1, "only the chosen type")
    eq(table.concat(lines[1].ids, ","), "23", "the chosen title, not another one of the type")
    requests[before + 2].cb({ ok = true })
    eq(w.basket["Base.Newspaper"], nil, "sold stack leaves the basket")
    table.remove(requests); table.remove(requests)
    for _, ft in ipairs({ "Base.Newspaper", "Base.Newspaper_Knews_New", "Base.Newspaper_Times_New" }) do Zamazon.CatalogByType[ft] = nil end
    inventory = kept
    w.basket, w.seq = {}, 0
    w:refreshSell()
    w:basketAdd({ group = w.groups["Base.Pen"] })
end

-- a dirty version is its clean item in the server's catalogue: it is sold as that, at that price
do
    local kept, before = inventory, #requests
    Zamazon.CatalogByType["Base.NailsDirty"] = entry
    inventory = { nails1, item(31, "Base.NailsDirty") }
    w.basket = {}
    w:refreshSell()
    w:basketAdd({ group = w.groups["Base.Nails"] })
    w:onSell()
    local lines = requests[before + 1].args.items
    eq(#lines .. lines[1].fullType .. lines[1].qty, "1Base.Nails2", "one line")
    requests[before + 1].cb({ ok = false })
    table.remove(requests)
    Zamazon.CatalogByType["Base.NailsDirty"], inventory = nil, kept
    w.basket, w.seq = {}, 0
    w:refreshSell()
    w:basketAdd({ group = w.groups["Base.Pen"] })
end

-- a stack over the per-type limit goes in up to the limit, and the log says so
do
    local kept, limit = w.basket, Zamazon.maxSellQty
    Zamazon.maxSellQty = function() return 1 end
    w.basket = {}
    w:basketAdd({ group = w.groups["Base.Nails"] })
    eq(w.sellPieces, 1, "limited")
    assert(logged[#logged]:find("added=1 already=0 overTypeLimit=1", 1, true), "limit logged")
    Zamazon.maxSellQty, w.basket = limit, kept
    w:refreshSell()
end

-- slots: two uses left today, three kinds in the basket
usesLeft = 2
w:addAll()
eq(w.slotsUsed, 3, "three slots filled")
eq(w.slotsMax, 2, "two usable")
eq(w.slotsDaily, 10, "ten a day")
assert(w.basketList.cards[3].over and not w.basketList.cards[2].over, "third slot masked")
eq(w.basketList.cards[1].fullType, "Base.Pen", "first come, first served")
eq(w.basketList.cards[2].fullType, "Base.Fork", "then the most valuable")
eq(w.sellTotal, 15, "masked slot not counted")
clock = clock + 5000
w:prerender(); w:render()
w:onSell()
eq(#requests, 2, "limited uses ask first")
w:onSell()
eq(#requests[3].args.items, 2, "masked slot not sold")
inventory = { nails1, nails2 }
requests[3].cb({ ok = true })
w:refreshSell()
eq(w.slotsUsed, 1, "masked stack stays")
usesLeft = 0; w:refreshSell()
clock = clock + 5000; w:onSell(); clock = clock + 500; w:onSell()
eq(#requests, 3, "nothing to sell without uses")
usesLeft = nil

-- valuable things are only sold after a question that names them
do
    local kept, before = inventory, #requests
    local dearType = Zamazon.CatalogByType["Base.Pen"]
    dearType.price = 2000
    inventory = { nails1, nails2, pens }
    w.basket = {}
    w:addAll()
    clock = clock + 5000
    w:onSell(w.sellButton)
    eq(#requests, before, "asks first")
    local ask = MZTShop.valuableDialog.instance
    assert(ask, "dialog")
    ask:prerender()
    -- a second click only asks again, it never confirms
    w:onSell(w.sellButton)
    eq(#requests, before, "still asking"); assert(MZTShop.valuableDialog.instance ~= ask, "one dialog, renewed")
    ask = MZTShop.valuableDialog.instance
    -- take them out: the rest stays and sells without a question
    ask:press(ask.opts.buttons[2])
    eq(MZTShop.valuableDialog.instance, nil, "closed")
    eq(w.basket["Base.Pen"], nil, "taken out"); eq(w.sellPieces, 2, "the rest stays")
    eq(#requests, before, "nothing sold")
    w:onSell(w.sellButton)
    eq(#requests[before + 1].args.items, 1, "only the rest"); requests[before + 1].cb({ ok = false }); table.remove(requests)
    -- yes: everything, at once, also with limited uses
    usesLeft = 5; w:addAll(); w:onSell(w.sellButton)
    ask = MZTShop.valuableDialog.instance
    ask:press(ask.opts.buttons[1])
    eq(#requests[before + 1].args.items, 2, "all sold on yes"); requests[before + 1].cb({ ok = false }); table.remove(requests)
    -- another valuable piece came in while the question was open: asked again
    w:onSell(w.sellButton); ask = MZTShop.valuableDialog.instance
    inventory = { nails1, nails2, pens, item(41, "Base.Pen") }
    w:refreshSell(); w:put(w.groups["Base.Pen"], 41)
    ask:press(ask.opts.buttons[1])
    eq(#requests, before, "not what was agreed to"); assert(MZTShop.valuableDialog.instance, "asked again")
    MZTShop.valuableDialog.instance:close()
    dearType.price = 1999
    w:onSell(w.sellButton); w:onSell(w.sellButton)
    eq(#requests, before + 1, "below the price: no question"); requests[before + 1].cb({ ok = false }); table.remove(requests)
    dearType.price, usesLeft, inventory = 40, nil, kept
    w.basket = {}
    w:refreshSell()
    w:basketAdd({ group = w.groups["Base.Nails"] })
end

-- dragging a stack across, and back
w:basketRemove(w.basketList.cards[1])
eq(w.slotsUsed, 0, "empty again")
local function drag(card, from, to)
    mouse.x, mouse.y, mouse.down = from.x + 5, from.y + 5, true
    w.press = { card = card, grid = from.list, x = mouse.x, y = mouse.y }
    mouse.x, mouse.y = to.x + 20, to.y + 20
    w:trackDrag(); w:render()
    mouse.down = false
    w:trackDrag()
end
local left, right = w.ownedList.box, w.basketList.box
drag(w.ownedList.cards[1], { x = left.x, y = left.y, list = w.ownedList }, right)
eq(w.sellPieces, 2, "dragged into the slots")
drag(w.basketList.cards[1], { x = right.x, y = right.y, list = w.basketList }, left)
eq(w.sellPieces, 0, "dragged back out")

-- a new market event refreshes the prices on the cards
local moment = "a"
Zamazon.ecoMoment, Zamazon.saleMoment = function() return moment end, function() return "" end
w:setTab("buy"); clock = clock + 5000; w:update(); w:update()
entry.price, moment = 9, "b"; clock = clock + 5000; w:update(); w:update()
eq(w.buyList.cards[1].right, "$9", "event price shown")

-- the confirm label is redrawn four times a second: a click on it counts until it is gone
do
    local before = #requests
    w:pick(w.buyList.cards[1])
    w:act(1); clock = clock + 3200; w:act(1)
    eq(#requests, before + 1, "bought just after the three seconds")
    clock = clock + 1000; w:act(1); clock = clock + 3100; w:refreshDetail()
    eq(w.arm, nil, "label back to normal")
    w:act(1)
    eq(#requests, before + 1, "asks again later")
    eq(MZTShop.pages.gamble.detail(w, { key = "a", gambleKey = "a", title = "t", price = 5 }).buttons[1].once, true, "boxes too")
    local rung, sound, pay = 0, MZTShop.buySound, MZTShop.canPay
    MZTShop.buySound, MZTShop.canPay = function() rung = rung + 1 end, function() return false end
    local open = MZTShop.pages.gamble.detail(w, { key = "a", gambleKey = "a", title = "t", price = 5 }).buttons[1].fn
    before = #requests
    open(); eq(rung, 0, "no money, no sound"); eq(#requests, before, "nothing bought")
    MZTShop.canPay = function() return true end
    open(); eq(rung, 1, "a box sounds like any purchase"); eq(#requests, before + 1, "bought")
    table.remove(requests)
    MZTShop.buySound, MZTShop.canPay = sound, pay
end

-- weekly car: a paint chosen for the old car is dropped when the car changes
local paints = { { skinIndex = 1 }, { skinIndex = 2 }, { skinIndex = 3 } }
Zamazon.weeklyPct, Zamazon.offerNeedsSub = function() return 10 end, function() return false end
getGameTime = function() return { getWorldAgeHours = function() return 1 end,
    getTimeOfDay = function() return 18 end, getMinutesPerDay = function() return 30 end } end
Zamazon.getVehicle = function(v) return v end
local offered = "A"
ZamazonVehicleCards = { buildOne = function() return { fullType = offered, name = offered, price = 5, isVehicle = true,
    variants = offered == "A" and paints or { paints[1] } } end }
Zamazon.clientOffer = { car = { vehicle = "x" }, endsH = 100 }
w.offerSkin = nil
local function car() return MZTShop.pages.offer.cards(w, "")[1] end
car(); w.offerSkin = 3
eq(car().skinIndex, 3, "chosen paint")
offered = "B"
eq(car().skinIndex, 1, "new car, first paint")

-- a danger surcharge asks even with confirmations off
Zamazon.isConfirmOn = function() return false end
eq(MZTShop.buyDetail(w, w.buyList.cards[1]).buttons[1].confirm, nil, "no question")
ZamazonWindow.cardDanger = function() return 5 end
assert(MZTShop.buyDetail(w, w.buyList.cards[1]).buttons[1].confirm, "surcharge asks")

-- the game's item window over the right column
do
    local made, drawn, seen, over = 0, 0, nil, true
    ISToolTipInv.new = function(self, i)
        local t = ISPanel:new(0, 0, 0, 0)
        t.item, t.backgroundColor = i, { a = 0.5 }
        t.setItem = function(me, x) me.item = x end
        t.setOwner = function() end
        t.setCharacter = function() end
        t.bringToTop = function() end
        seen = t
        return t
    end
    ISToolTipInv.render = function(self) drawn = drawn + 1; if self.item == "Base.Bad" then error("no") end end
    instanceItem = function(ft) made = made + 1; return ft end
    local wx, wy, wo = w.getMouseX, w.getMouseY, w.isMouseOver
    w.getMouseX = function() return w.detailX + 5 end
    w.getMouseY = function() return w.bodyY + 5 end
    w.isMouseOver = function() return over end
    local tab, detail, bottom = w.tab, w.detail, w.detailBottom
    w.tab, w.detailBottom = "buy", w.bodyY + 300
    local function hint(card) w.detail = { icon = card }; MZTShop.itemHint(w); return seen ~= nil and seen.visible end
    eq(hint({ fullType = "Base.Pen" }), true, "shown"); eq(seen.item, "Base.Pen", "that item")
    hint({ fullType = "Base.Pen" }); eq(made, 1, "made once")
    hint({ fullType = "Base.Fork" }); eq(seen.item, "Base.Fork", "follows the selection")
    eq(hint({ fullType = "Base.Van", isVehicle = true }), false, "no item for a car")
    eq(hint({ fullType = "Base.CorpseAnimal" }), false, "nor for a carcass")
    eq(hint({ icon = {} }), false, "nor for a page without goods")
    eq(hint({ fullType = "Base.Bad" }), true, "tried"); seen:render(); eq(hint({ fullType = "Base.Bad" }), false, "a failing one only once")
    eq(hint({ fullType = "Base.Pen" }), true, "back")
    w.getMouseY = function() return w.bodyY + 301 end
    eq(hint({ fullType = "Base.Pen" }), false, "not over the buttons")
    w.getMouseY = function() return w.bodyY + 5 end; over = false
    eq(hint({ fullType = "Base.Pen" }), false, "not when something covers the shop"); over = true
    w.tab = "sell"; eq(hint({ fullType = "Base.Pen" }), false, "not on the sell page")
    w.tab, w.detail, w.detailBottom = tab, detail, bottom
    w.getMouseX, w.getMouseY, w.isMouseOver = wx, wy, wo
end

-- toasts: the mod's own stacking from the top, mirrored to sit above the hotbar
do
    local bar = { y = 1900, seen = true, getIsVisible = function(self) return self.seen end, getY = function(self) return self.y end }
    getPlayerHotbar = function() return bar end
    ZamazonToast = { new = function() return ISPanel:new(0, 80, 340, 40) end }
    MZTShop.installPopups()
    local a, b = ZamazonToast:new("bought", "ok"), ZamazonToast:new("sold", "ok")
    eq(a.y + a.height, 1900 - 19, "above the hotbar")
    b:setY(80 + a.height + 8)
    eq(b.y + b.height, a.y - 8, "the next one on top of it")
    bar.seen = false; a:setY(80)
    eq(a.y + a.height, 2019 - 19, "at the screen's edge without one")
    getPlayerHotbar, ZamazonToast = nil, nil
end

local dialog = MZTShop.dialog({ title = "t", lines = { { "a" } }, buttons = { { label = "ok" } } })
dialog:prerender()

MZTShop.dialog({ owner = MZTShop.valuableDialog, title = "t", buttons = {} })
w:close()
eq(MZTShop.valuableDialog.instance, nil, "the question goes with the window")
eq(ZamazonWindow.instance, nil, "window released")
eq(originalOpened, nil, "the original interface never opens")
print = realPrint
print("OK zamazon_shop")
