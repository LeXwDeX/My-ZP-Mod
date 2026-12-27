-- Every trade is logged on both sides, a sale short of pieces says which and why, and the trade itself is never changed.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end

local out, realPrint = {}, print
print = function(line) table.insert(out, line) end
local function has(want, msg)
    for _, line in ipairs(out) do if line:find(want, 1, true) then return end end
    error("ASSERTION FAILED: " .. msg .. "\n  wanted: " .. want .. "\n" .. table.concat(out, "\n"))
end

function isClient() return false end
function getTimestampMs() return 1000 end
Events = setmetatable({}, { __index = function() return { Add = function() end } end })

local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function piece(id, ft, extra)
    extra = extra or {}
    return { getID = function() return id end, getFullType = function() return ft end, isFavorite = function() return extra.fav == true end, extra = extra }
end
local inventory = { piece(1, "Base.Nails"), piece(2, "Base.Nails", { fav = true }), piece(3, "Base.Newspaper_New"), piece(4, "Base.Nails", { broken = true }) }
local bag = piece(5, "Base.Bag", { fav = true })
bag.IsInventoryContainer = function() return true end
bag.getInventory = function() return { getItems = function() return list({ piece(6, "Base.Pen") }) end } end
table.insert(inventory, bag)
local player = { getUsername = function() return "bob" end, isEquipped = function() return false end,
    getInventory = function() return { getItems = function() return list(inventory) end } end }

local replies, boom, sent = {}, false, {}
local S
S = {
    reply = function(...) table.insert(replies, { ... }) end,
    dailyLeft = function() return 7 end, dailyCount = function() end,
    handlers = {
        sellBatch = function(p, a)
            if boom then error("boom") end
            S.reply(p, a.reqId, "sell", a.fine == true, a.fine and "ok" or "noItems", { total = 50, daily = 6 })
        end,
        buy = function(p, a) S.reply(p, a.reqId, "buy", true, "ok", { total = 9 }) end,
        hello = function() end,
    },
}
local request = function(op, args, cb) args.reqId = 12; table.insert(sent, { op = op, args = args, cb = cb }); return 12 end
Zamazon = { Srv = S, request = request, itemKey = function(i) return i:getFullType() end, itemBroken = function(i) return i.extra.broken == true end,
    sameCatalogEntry = function(a, b) return a == b end, itemSellableShop = function(i) return not i.extra.fav end }
MZTShop = nil
local root = "mods/MyZombieTweaks/common/media/lua/"
assert(loadfile(root .. "shared/MZTZamazonTradeLog.lua"))()
assert(loadfile(root .. "server/MZTZamazonTradeLogServer.lua"))()

-- client
MZTShop.logClientTrades(); MZTShop.logClientTrades()
local answer
eq(Zamazon.request("sellBatch", { tier = "basic", items = { { fullType = "Base.Nails", qty = 3 }, { fullType = "Base.Pen", qty = 1, broken = true, ids = { 6 } } } },
    function(r) answer = r end), 12, "the request number is passed on")
has("[MZT:ShopDiag] client #12 sellBatch tier=basic lines=2 pieces=4", "request logged")
has("client #12 items 1-2/2: Base.Nails x3, Base.Pen#broken x1 named=1", "with its items")
sent[1].cb({ reqId = 12, ok = false, code = "noItems" })
eq(answer.code, "noItems", "the window still gets the answer")
has("client #12 sellBatch -> REJECTED code=noItems after 0 ms", "answer logged")
Zamazon.request("buy", { tier = "prime", fullType = "Base.Pen", qty = 2 })
has("client #12 buy tier=prime Base.Pen x2", "purchase logged")
sent[2].cb({ reqId = 12, ok = true, code = "ok", total = 9 })
has("client #12 buy -> OK code=ok total=9", "a purchase without a callback works")
local n, plain = #out, function() end
Zamazon.request("offerGet", {}, plain)
eq(#out, n, "other requests are not logged")
eq(sent[3].cb, plain, "nor touched")

-- server
local hello = S.handlers.hello
MZTShop.logServerTrades(); MZTShop.logServerTrades()
eq(S.handlers.hello, hello, "other handlers untouched")
out = {}
S.handlers.sellBatch(player, { reqId = 5, tier = "basic", fine = true, items = { { fullType = "Base.Nails", qty = 1 } } })
has("server bob #5 sellBatch tier=basic lines=1 pieces=1", "arrival logged")
has("server #5 scanner uses left=7", "uses logged")
has("server #5 sellBatch -> OK code=ok total=50 daily=6", "result logged")
eq(#replies, 1, "one answer"); eq(replies[1][4], true, "unchanged"); eq(replies[1][6].total, 50, "with its details")

S.handlers.sellBatch(player, { reqId = 6, items = { { fullType = "Base.Pen", qty = 1 }, { fullType = "Base.Nails", qty = 3 } } })
has("server #6 short of Base.Nails: wanted 3 found 1 | #2=notSellable+favourite, #4=broken:true", "why nails are missing")
S.handlers.sellBatch(player, { reqId = 10, items = { { fullType = "Base.Nails", qty = 1 }, { fullType = "Base.Nails", qty = 1 } } })
has("server #10 short of Base.Nails: wanted 1 found 0 | #1=takenByAnotherLine", "one piece serves one line")
S.handlers.sellBatch(player, { reqId = 11, items = { { fullType = "Base.Pen", qty = 1 } } })
has("server #11 refused, yet no line looks short", "an unexplained refusal is said")
S.handlers.sellBatch(player, { reqId = 6, items = { { fullType = "Base.Newspaper", qty = 2, ids = { 3, 99 } } } })
has("server #6 short of Base.Newspaper: wanted 2 found 0 | #3=isType:Base.Newspaper_New, #99=notInInventory", "why newspapers are missing")
for _, line in ipairs(out) do assert(not line:find("short of Base.Pen"), "a pen inside a bag is found") end
has("server #6 inventory holds 6 pieces", "size of the inventory")

boom = true
eq(pcall(S.handlers.sellBatch, player, { reqId = 7, items = {} }), false, "errors still surface")
has("server #7 sellBatch failed:", "and are logged")
boom = false
n = #out
S.reply(player, 8, "sell", false, "error")
eq(#out, n, "answers outside a trade are not logged")
-- a broken log never stops a trade
player.getUsername = function() error("x") end
S.handlers.buy(player, { reqId = 9, fullType = "Base.Pen", qty = 1 })
eq(replies[#replies][2], 9, "still answered")

print = realPrint
print("OK zamazon_trade_log")