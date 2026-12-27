-- A batch sale uses one daily scanner use per kind of item, and nothing else changes.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end

function isClient() return false end
Events = setmetatable({}, { __index = function() return { Add = function() end } end })

local used, sold, replies, fail = 0, 0, {}, false
local S
S = {
    handlers = { sellBatch = function(p, a)
        if fail then error("boom") end
        sold = sold + #a.items
        S.dailyCount(p, a.tier)
    end },
    dailyLeft = function(_, tier) if tier == "basic" then return 10 - used end end,
    dailyCount = function(_, tier) if tier == "basic" then used = used + 1 end end,
    reply = function(_, _, _, ok, code) table.insert(replies, { ok = ok, code = code }) end,
}
Zamazon = { Srv = S }
local count = S.dailyCount

local own = 0
MZTShop = { withPartials = function(fn, ...) own = own + 1 return fn(...) end, isPartial = function(i) return i.partial end }
assert(loadfile("mods/MyZombieTweaks/common/media/lua/server/MZTZamazonSellSlots.lua"))()
local stakes = {}
Zamazon.itemSellable = function() return true end
S.handlers.igBet = function() table.insert(stakes, Zamazon.itemSellable({ partial = true })); table.insert(stakes, Zamazon.itemSellable({})) end
MZTShop.limitSellSlots()
MZTShop.limitSellSlots()
S.handlers.igBet({}, {})
eq(stakes[1], false, "a container emptied after the bet started is refused")
eq(own, 1, "the draw uses the same item keys as the start of the bet")
eq(stakes[2], true, "other stakes pass")
eq(Zamazon.itemSellable({ partial = true }), true, "check restored after the bet")

local function items(n) local t = {} for i = 1, n do t[i] = { fullType = "T" .. i } end return t end
S.handlers.sellBatch({}, { tier = "basic", items = items(4) })
eq(used, 4, "one use per kind")
S.handlers.sellBatch({}, { tier = "basic", items = items(7) })
eq(used, 4, "refused sale costs nothing")
eq(sold, 4, "refused sale sells nothing")
eq(replies[1].code, "daily", "reason given")
S.handlers.sellBatch({}, { tier = "basic", items = items(6) })
eq(used, 10, "all slots used")
S.handlers.sellBatch({}, { tier = "prime", items = items(50) })
eq(sold, 60, "other scanners have no limit")
used = 0
S.handlers.sellBatch({}, { tier = "basic", items = { { fullType = "A1", card = "A1" }, { fullType = "A2", card = "A1" },
    { fullType = "A2", card = "A1", broken = true }, { fullType = "B" }, {} } })
eq(used, 4, "types on one card share a use, broken ones do not, nonsense counts")
used, fail = 0, true
eq(pcall(S.handlers.sellBatch, {}, { tier = "basic", items = items(1) }), false, "errors still surface")
eq(S.dailyCount, count, "counter restored after an error")

-- named pieces: only those of that type are offered to the shop, other types are untouched
fail = false
Zamazon.itemKey = function(i) return i.ft end
Zamazon.sameCatalogEntry = function(a, b) return a == b end
Zamazon.itemBroken = function() return false end
Zamazon.itemSellableShop = function() return true end
local plain = Zamazon.itemSellableShop
local function piece(id, ft) return { ft = ft, getID = function() return id end } end
local seen
S.dailyCount = function()
    seen = {}
    for _, i in ipairs({ piece(1, "Nails"), piece(2, "Nails"), piece(3, "Pen") }) do
        if Zamazon.itemSellableShop(i) then table.insert(seen, i:getID()) end
    end
end
S.handlers.sellBatch({}, { tier = "prime", items = { { fullType = "Nails", ids = { 2 } }, { fullType = "Pen", ids = { 3 } } } })
eq(table.concat(seen, ","), "2,3", "only the named pieces")
S.handlers.sellBatch({}, { tier = "prime", items = { { fullType = "Nails" }, { fullType = "Pen" } } })
eq(table.concat(seen, ","), "1,2,3", "no names: any piece")
eq(Zamazon.itemSellableShop, plain, "check restored")
fail = true
eq(pcall(S.handlers.sellBatch, {}, { tier = "prime", items = { { fullType = "Nails", ids = { 2 } } } }), false, "errors still surface")
eq(Zamazon.itemSellableShop, plain, "check restored after an error")

-- a new day tells every online player about the restored uses, once
local day, told = 1, 0
function getGameTime() return { getDay = function() return day end } end
function isServer() return true end
function getOnlinePlayers() return { size = function() return 2 end, get = function() return {} end } end
S.sendDaily = function() told = told + 1 end
MZTShop.newDay(); MZTShop.newDay()
eq(told, 2, "once per player")
day = 2; MZTShop.newDay()
eq(told, 4, "again on the next day")
print("OK zamazon_sell_slots")
