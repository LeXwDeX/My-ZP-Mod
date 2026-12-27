-- Regression test for MZTZamazonCratePlace: in multiplayer the placing cursor must run its own create.
local origNext = _G.next
_G.next = nil
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (expected=" .. tostring(b) .. ", actual=" .. tostring(a) .. ")") end end

local starts, ticks = {}, {}
Events = {
    OnGameStart = { Add = function(f) starts[#starts + 1] = f end },
    OnTick = { Add = function(f) ticks[#ticks + 1] = f end,
               Remove = function(f) for i = #ticks, 1, -1 do if ticks[i] == f then table.remove(ticks, i) end end end },
}
local log
-- the crate: the transfer out of the bag puts a new object with the same id in its place
local function crate(box) return { box = box, getID = function() return 7 end } end
local held = crate(true)
local owned = held
local chr = { getInventory = function() return { getItemWithIDRecursiv = function(_, id) return id == 7 and owned or nil end } end }
-- ISBuildingObject:tryBuild of the game, multiplayer client: an ISBuildAction never calls create
local function tryBuild(cursor)
    if not cursor.skipWalk2 then log[#log + 1] = "walk clears the queue" end
    if cursor.skipBuildAction then cursor:create() else log[#log + 1] = "server action" end
end
local function defineCursor()
    ZamazonCrateCursor = {}
    ZamazonCrateCursor.__index = ZamazonCrateCursor
    function ZamazonCrateCursor:create() log[#log + 1] = "create " .. (self.crateItem.box and self.item or "gone") end
    function ZamazonCrateCursor:new(chr, item) return setmetatable({ character = chr, item = item, crateItem = held }, self) end
end

-- model: without the fix nothing is placed
defineCursor(); log = {}
tryBuild(ZamazonCrateCursor:new(chr, "VIP"))
eq(log[2], "server action", "model reproduces the bug")
ZamazonCrateCursor = nil

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTZamazonCratePlace.lua"
assert(loadfile(path))()

-- our handler runs before the shop's: the class appears later, the first tick catches it
starts[1]()
eq(#ticks, 1, "waits for the class")
defineCursor(); ticks[1]()
eq(#ticks, 0, "one tick is enough")
log = {}
local c = ZamazonCrateCursor:new(chr, "VIP")
eq(c.item, "VIP", "arguments are passed on")
tryBuild(c)
eq(#log, 1, "nothing but create"); eq(log[1], "create VIP", "create runs")

-- another game in the same session: a new class, and never two layers on one class
starts[1](); defineCursor(); ticks[1]()
eq(#ticks, 0, "second game: one tick again")
local once = ZamazonCrateCursor.new
starts[1]()
eq(ZamazonCrateCursor.new, once, "wrapped once")
log = {}; tryBuild(ZamazonCrateCursor:new(chr, "B")); eq(log[1], "create B", "second game works")

-- taken out of a bag between choosing "place" and the click
local late = ZamazonCrateCursor:new(chr, "C")
held.box, owned = false, crate(true)
log = {}; tryBuild(late); eq(log[1], "create C", "the crate is looked up again")
eq(late.crateItem, owned, "the object that is in the inventory now")

_G.next = origNext
print("zamazon_crate_place: OK")