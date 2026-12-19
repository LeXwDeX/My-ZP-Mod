-- Regression tests for MZTCartLoadGuard (Unified Carts: refuse to lift a cart that is too big for the engine's
-- 1 MiB item-send / character-save buffer) and its client message.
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
local function plain()
    return { class = "InventoryItem" }
end
local function bag(items)
    local c = container(items)
    return { class = "InventoryContainer", getInventory = function() return c end, getFullType = function() return "UnifiedCarts.TrolleyRed" end }
end
local function fill(n)
    local list = {}
    for i = 1, n do list[i] = plain() end
    return list
end

function instanceof(obj, cls) return type(obj) == "table" and obj.class == cls end

local serverFlag = true
function isServer() return serverFlag end
local sent = {}
function sendServerCommand(player, module, command, args) sent[#sent + 1] = { player = player, module = module, command = command, args = args } end

local logs = {}
local realPrint = print
print = function(...) logs[#logs + 1] = table.concat({ ... }, " ") end

local registered = {}
local function eventsAdd(fn) registered[#registered + 1] = fn end
Events = { OnServerStarted = { Add = eventsAdd }, OnGameStart = { Add = eventsAdd } }

local player = { getUsername = function() return "rssss" end }

-- upstream missing: nothing happens, no error
dofile(serverPath)
local G = _G.MZTCartLoadGuard
assertEq(G.installed, nil, "not installed without Unified Carts")
assertEq(G.install(), false, "install reports missing upstream")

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
local function worldWith(item) return { getItem = function() return item end } end
local function action(item)
    local a = setmetatable({ character = player }, { __index = ISUnifiedCartTake })
    worldFor[a] = item and worldWith(item) or nil
    return a
end

assertEq(G.install(), true, "installs")
assertEq(G.install(), true, "second install is a no-op")
local completeOnce = ISUnifiedCartTake.complete
G.install()
assertEq(ISUnifiedCartTake.complete, completeOnce, "no double wrap")
assertEq(UnifiedCarts.CartMove.toHands, ISUnifiedCartTake.toHands, "toHands alias follows the wrapper")
assertEq(UnifiedCarts.CartMove.toInventory, ISUnifiedCartTake.toInventory, "toInventory alias follows the wrapper")

-- counting
assertEq(G.countContents(bag(fill(10))), 10, "flat contents")
assertEq(G.countContents(bag({ plain(), bag(fill(10)), plain() })), 13, "nested bag counts its items and itself")
-- only 6 levels deep are counted: the 7th level and what is inside it are not
local deep = bag(fill(100))
for _ = 1, 8 do deep = bag({ deep }) end
assertEq(G.countContents(deep), 6, "nesting depth is limited to 6 levels")
assertEq(G.countContents(plain()), 0, "not a container")
assertEq(G.countContents(nil), 0, "nil item")

-- small cart: the original runs, nothing is sent
local small = bag(fill(100))
assertEq(action(small):complete(), true, "small cart taken")
assertEq(calls.complete, 1, "original complete ran")
assertEq(UnifiedCarts.CartMove.toHands(player, worldWith(small), "push"), "cart", "toHands passes through")
assertEq(UnifiedCarts.CartMove.toInventory(player, worldWith(small)), "cart", "toInventory passes through")
assertEq(#sent, 0, "no message for a small cart")

-- exactly at the limit is allowed, one more is not
assertEq(action(bag(fill(G.maxItems))):complete(), true, "limit itself is allowed")
local before = calls.complete
local big = bag(fill(G.maxItems + 1))
assertEq(action(big):complete(), false, "one over the limit is refused")
assertEq(calls.complete, before, "original complete not called when refused")
assertEq(#sent, 1, "one message sent")
assertEq(sent[1].module, "MyZombieTweaks", "message module")
assertEq(sent[1].command, "cartTooFull", "message command")
assertEq(sent[1].args.count, G.maxItems + 1, "message count")
assertEq(sent[1].args.limit, G.maxItems, "message limit")
assertEq(sent[1].player, player, "message goes to the player")
assertTrue(logs[#logs]:find("refused UnifiedCarts.TrolleyRed with 4001 items", 1, true) ~= nil, "refusal is logged")

-- the cart from the incident: about 14,000 small items
local incident = bag(fill(14049))
assertEq(action(incident):complete(), false, "14049-item cart refused")
assertEq(UnifiedCarts.CartMove.toHands(player, worldWith(incident), "push"), nil, "toHands refuses")
assertEq(calls.hands, 1, "original toHands not called for the big cart")
assertEq(UnifiedCarts.CartMove.toInventory(player, worldWith(incident)), nil, "toInventory refuses")
assertEq(calls.inv, 1, "original toInventory not called for the big cart")
assertEq(#sent, 4, "every refusal tells the player")

-- a bag inside counts towards the limit
assertEq(action(bag({ bag(fill(G.maxItems)) })):complete(), false, "nested contents count")

-- the world object is missing: the upstream action decides
assertEq(action(nil):complete(), true, "no world object falls through")

-- counting error: let the cart through, log once
local broken = { class = "InventoryContainer", getInventory = function() error("boom") end }
local sentBefore = #sent
assertEq(action(broken):complete(), true, "broken cart is let through")
assertEq(action(broken):complete(), true, "again")
assertEq(#sent, sentBefore, "no message on a counting error")
local failLogs = 0
for _, l in ipairs(logs) do if l:find("counting a cart failed", 1, true) then failLogs = failLogs + 1 end end
assertEq(failLogs, 1, "counting error logged once")

-- the floor lookup fails (upstream changed): the original runs, logged once
local lost = setmetatable({ character = player, findWorldObject = function() error("gone") end }, { __index = ISUnifiedCartTake })
sentBefore = #sent
local completeBefore = calls.complete
assertEq(lost:complete(), true, "failed lookup falls through to the original")
assertEq(lost:complete(), true, "again")
assertEq(calls.complete, completeBefore + 2, "original ran both times")
local lookLogs = 0
for _, l in ipairs(logs) do if l:find("finding the cart on the floor failed", 1, true) then lookLogs = lookLogs + 1 end end
assertEq(lookLogs, 1, "lookup failure logged once")

-- telling the player fails: the cart is still refused and left where it is
local realSend = sendServerCommand
sendServerCommand = function() error("net down") end
completeBefore = calls.complete
assertEq(action(big):complete(), false, "still refused when the message cannot be sent")
assertEq(action(big):complete(), false, "again")
assertEq(calls.complete, completeBefore, "original not called")
sendServerCommand = realSend
local tellLogs = 0
for _, l in ipairs(logs) do if l:find("telling the player failed", 1, true) then tellLogs = tellLogs + 1 end end
assertEq(tellLogs, 1, "message failure logged once")

-- single player: no server, the client message is called directly
serverFlag = false
local shown = {}
_G.MZTCartLoadGuardClient = { show = function(p, count, limit) shown[#shown + 1] = { p = p, count = count, limit = limit } end }
sentBefore = #sent
assertEq(action(big):complete(), false, "refused in single player")
assertEq(#sent, sentBefore, "nothing sent in single player")
assertEq(#shown, 1, "client message shown directly")
assertEq(shown[1].count, G.maxItems + 1, "client count")
_G.MZTCartLoadGuardClient = nil
serverFlag = true

-- a configured limit applies
G.maxItems = 50
assertEq(action(bag(fill(51))):complete(), false, "lowered limit applies")
assertEq(action(bag(fill(50))):complete(), true, "lowered limit boundary")
G.maxItems = 4000

assertTrue(#registered >= 2, "install is registered for OnServerStarted and OnGameStart")

-- client: the server command becomes a halo note
local handlers = {}
Events = { OnServerCommand = { Add = function(fn) handlers[#handlers + 1] = fn end } }
local texts = {}
function getText(key, a, b) texts[#texts + 1] = { key = key, a = a, b = b }; return key .. ":" .. tostring(a) .. "/" .. tostring(b) end
local me = { id = "me" }
function getPlayer() return me end
local halo = {}
HaloTextHelper = { addBadText = function(p, text) halo[#halo + 1] = { p = p, text = text } end }

dofile(clientPath)
assertEq(#handlers, 1, "client handler registered")
dofile(clientPath)
assertEq(#handlers, 1, "client handler registered once")

handlers[1]("MyZombieTweaks", "cartTooFull", { count = 14049.0, limit = 4000.0 })
assertEq(#halo, 1, "halo note shown")
assertEq(halo[1].p, me, "halo note on the local player")
assertEq(texts[1].key, "IGUI_MZT_CartTooFull", "translation key")
assertEq(texts[1].a, "14049", "count is a whole-number string")
assertEq(texts[1].b, "4000", "limit is a whole-number string")
assertEq(halo[1].text, "IGUI_MZT_CartTooFull:14049/4000", "text goes to the halo note")

handlers[1]("OtherModule", "cartTooFull", { count = 1, limit = 1 })
handlers[1]("MyZombieTweaks", "setParams", { count = 1, limit = 1 })
handlers[1]("MyZombieTweaks", "cartTooFull", "not a table")
assertEq(#halo, 1, "other commands are ignored")

-- no halo helper: the player says it
HaloTextHelper = nil
local said = {}
me.Say = function(_, text) said[#said + 1] = text end
handlers[1]("MyZombieTweaks", "cartTooFull", { count = 5000, limit = 4000 })
assertEq(#said, 1, "falls back to Say")

_G.next = origNext
print = realPrint
print("cart load guard tests passed")
