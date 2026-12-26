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
ISButton = class(Base, "ISButton")
function ISButton:new(x, y, w, h, title, target, onclick)
    local o = Base.new(self, x, y, w, h); o.target, o.onclick = target, onclick; return o
end
ISTextEntryBox = class(Base, "ISTextEntryBox")
function ISTextEntryBox:new(t, x, y, w, h) local o = Base.new(self, x, y, w, h); o.value = t; return o end
function ISTextEntryBox:getInternalText() return self.value end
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
function getText(k) return k end
function getTexture() return {} end
function getTextManager() return { getFontHeight = function() return 38 end, MeasureStringX = function(_, _, s) return #s * 10 end } end
function getCore() return { getScreenWidth = function() return 3840 end, getScreenHeight = function() return 2019 end } end
UIFont = { Small = 1, Medium = 2 }
Events = { OnGameStart = { Add = function() end } }

local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function item(id, ft, extra)
    return { getID = function() return id end, ft = ft, getDisplayName = function() return ft end,
        getTex = function() return {} end, keep = extra }
end
local nails1, nails2, fav = item(1, "Base.Nails"), item(2, "Base.Nails"), item(3, "Base.Nails", true)
local inventory = { nails1, nails2, fav }
local player = { getInventory = function() return { getItems = function() return list(inventory) end } end }
function getPlayer() return player end

local requests, toasts = {}, {}
local entry = { fullType = "Base.Nails", price = 8 }
Zamazon = {
    refined = true, CATEGORY_LIST = { { id = "tools" } }, CAT_VEHICLES = "cars",
    Catalog = { tools = { entry } }, CatalogByType = { ["Base.Nails"] = entry },
    getVehicles = function() return {} end, isHiddenType = function() return false end,
    originalHidden = function() return false end, isHiddenCar = function() return false end,
    shownUnit = function(c) return c.price end, maxQty = function() return 10 end, maxSellQty = function() return 200 end,
    playerMoney = function() return 500 end, getScannerUsesLeft = function() return nil end,
    itemSellableShop = function(i) return not i.keep end, itemKey = function(i) return i.ft end,
    itemBroken = function() return false end, clientSubbed = function() return false end,
    buyKey = function() return "k" end, ecoKey = function() return "e" end, silentSend = function() return false end,
    toast = function(t) table.insert(toasts, t) end,
    request = function(op, args, cb) table.insert(requests, { op = op, args = args, cb = cb }) end,
}
ZamazonUI = { CATEGORY_NAMES = { "Tools" }, cleanName = function(n) return n end, itemIcon = function() return {} end,
    getSellPrice = function(p) return p / 4 end, drawIcon = function() end }
local originalOpened
ZamazonWindow = { open = function(t) originalOpened = t end, cardFee = function() return 0 end,
    cardDanger = function() return 0 end }
ScriptManager = { instance = { getItem = function() return { getDisplayName = function() return "Nails" end } end } }
ISMouseDrag = {}
ISInventoryPane = { getActualItems = function(t) return t end }
local long = string.rep("ab ", 40)

assert(loadfile("mods/MyZombieTweaks/common/media/lua/client/MZTZamazonShop.lua"))()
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

w:select(w.buyList.cards[1])
w:addQuantity(10)
eq(w.quantity, 10, "quantity capped")
w:prerender()
w:onBuy()
eq(#requests, 0, "first click only asks")
w:onBuy()
eq(#requests, 0, "a double click does not confirm")
clock = clock + 500
w:onBuy()
eq(requests[1].op, "buy", "second click buys")
eq(requests[1].args.qty, 10, "bought quantity")

eq(w:tryDrop(), false, "no drag, no drop")
ISMouseDrag.dragging = { nails1, fav }
eq(w:tryDrop(), true, "drop accepted")
eq(w.tab, "sell", "drop opens the sell page")
eq(ISMouseDrag.dragging, nil, "drag consumed")
eq(w.sellPieces, 1, "favourite refused")
eq(#toasts, 1, "refusal is reported")
ISMouseDrag.dragging = { nails1 }
w:tryDrop()
eq(w.sellPieces, 1, "same item is not counted twice")
w:basketAdd(w.ownedList.cards[1])
eq(w.sellPieces, 2, "click adds one more")
eq(w.sellTotal, 4, "sell value")
w:basketRemove(w.basketList.cards[1])
eq(w.sellPieces, 1, "click removes one")
w:addAll()
eq(w.sellPieces, 2, "add all")
w:prerender(); w:render()
w:onSell()
eq(#requests, 1, "selling asks first")
clock = clock + 500
w:onSell()
w:onSell(); clock = clock + 500; w:onSell()
eq(#requests, 2, "one sale in flight")
eq(requests[2].op, "sellBatch", "sell request")
eq(requests[2].args.items[1].qty, 2, "sold quantity")
inventory = { fav }
requests[2].cb({ ok = true })
w:refreshSell()
eq(w.sellPieces, 0, "basket cleared after the sale")

w:openOriginal()
eq(originalOpened, "prime", "original interface still reachable")
eq(ZamazonWindow.instance, nil, "plain window released")
print("OK zamazon_shop")
