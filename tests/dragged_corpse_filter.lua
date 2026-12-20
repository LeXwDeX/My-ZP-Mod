-- Regression tests for MZTDraggedCorpse (dragged corpses hidden from IsoCell.getZombieList for Lua callers).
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

local path = "mods/MyZombieTweaks/common/media/lua/shared/MZTDraggedCorpse.lua"

-- ---- engine model ---------------------------------------------------------------------------
-- java.util.ArrayList as Kahlua exposes it: 0-based get, size, add, addAll, remove(Object) -> boolean
local ArrayListClass = {}
ArrayListClass.__index = ArrayListClass
function ArrayListClass:size() return #self.items end
function ArrayListClass:get(i) return self.items[i + 1] end
function ArrayListClass:add(v) self.items[#self.items + 1] = v; return true end
function ArrayListClass:addAll(other)
    self.addAllCalls = (self.addAllCalls or 0) + 1
    for i = 1, #other.items do self.items[#self.items + 1] = other.items[i] end
    return true
end
function ArrayListClass:remove(v)
    for i = 1, #self.items do
        if self.items[i] == v then table.remove(self.items, i); return true end
    end
    return false
end
local function newList(items)
    local l = setmetatable({ items = {} }, ArrayListClass)
    for i = 1, #(items or {}) do l.items[i] = items[i] end
    return l
end
local copiesMade = 0
local function installArrayList()
    ArrayList = { new = function() copiesMade = copiesMade + 1; return newList() end }
end

local function zombie(name, dragged)
    local z = { name = name, kind = "IsoZombie" }
    z.isReanimatedForGrappleOnly = function() return dragged == true end
    z.getOnlineID = function() return name end
    z.getX = function() return 10 end
    z.getY = function() return 20 end
    z.getZ = function() return 0 end
    return z
end
local function animal(name)
    return { name = name, kind = "IsoAnimal", isReanimatedForGrappleOnly = function() return false end }
end

instanceof = function(obj, class) return type(obj) == "table" and obj.kind == class end

local walkerA, walkerB = zombie("walkerA"), zombie("walkerB")
local corpse = zombie("corpse", true)
local zombieList
local liveCalls

local cellIndex
local cell
local function installEngine()
    zombieList = newList({ walkerA, corpse, walkerB })
    liveCalls = 0
    cellIndex = {}
    cellIndex.getZombieList = function(self) liveCalls = liveCalls + 1; return zombieList end
    IsoCell = { class = "IsoCell.class" }
    __classmetatables = { ["IsoCell.class"] = { __index = cellIndex } }
    cell = setmetatable({}, { __index = function(_, k) return __classmetatables["IsoCell.class"].__index[k] end })
    getCell = function() return cell end
end

local players
-- grappling: isGrappling(); animFlag: what isDraggingCorpse() answers (42.23 also needs the
-- animation flag, false while walking with DBFaster25's drag walk animations)
local function player(grappling, target, animFlag)
    if animFlag == nil then animFlag = grappling end
    return {
        isGrappling = function() return grappling end,
        isDraggingCorpse = function() return animFlag end,
        getGrapplingTarget = function() return target end,
    }
end
local function installPlayers(list)
    players = list
    getOnlinePlayers = function() return newList(players) end
    getNumActivePlayers = nil
    getSpecificPlayer = nil
end

local handlers
local function installEvents(withTick)
    handlers = {}
    local function ev(name) return { Add = function(fn) handlers[name] = fn end } end
    Events = { OnGameStart = ev("start"), OnServerStarted = ev("server") }
    if withTick then Events.OnTick = ev("tick") end
end

local printed
local realPrint = print
local function capture() printed = {}; print = function(s) printed[#printed + 1] = tostring(s) end end
local function release() print = realPrint end

local function load(label)
    _G.MZTDraggedCorpse = nil
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    return chunk()
end

local function contains(list, v)
    for i = 0, list:size() - 1 do if list:get(i) == v then return true end end
    return false
end

-- ---- model before the patch: the dragged corpse is in the list as a zombie
installEngine(); installArrayList(); installPlayers({}); installEvents(true)
assertTrue(contains(cell:getZombieList(), corpse), "model: the dragged corpse is in the zombie list")

-- ---- install
installEngine(); installArrayList(); installPlayers({ player(false, nil) }); installEvents(true)
capture()
local M = load("install")
release()
assertTrue(M and M.installed, "installed")
assertTrue(cellIndex.getZombieList == M.wrappedGetZombieList, "method table entry replaced")
assertEq(#printed, 1, "one install line")
assertTrue(printed[1]:find("hidden from IsoCell.getZombieList", 1, true) ~= nil, "install line text")
assertTrue(handlers.tick ~= nil and handlers.start ~= nil and handlers.server ~= nil, "events registered")

-- nobody drags: the original live list itself, no copy
copiesMade = 0
local got = cell:getZombieList()
assertTrue(got == zombieList, "no dragging player: the live list is returned")
assertEq(copiesMade, 0, "no copy without a dragged corpse")
assertEq(M.stats.calls, 1, "call counted")

-- a player drags the corpse: a copy without it, the live list untouched
installPlayers({ player(false, nil), player(true, corpse) })
handlers.tick()
capture()
got = cell:getZombieList()
release()
assertTrue(got ~= zombieList, "a copy while a corpse is dragged")
assertEq(got:size(), 2, "copy has the two living zombies")
assertTrue(not contains(got, corpse), "dragged corpse hidden")
assertTrue(contains(got, walkerA) and contains(got, walkerB), "living zombies kept")
assertEq(zombieList:size(), 3, "live list unchanged")
assertEq(M.stats.copies, 1, "one copy")
assertEq(M.stats.hidden, 1, "one hidden")
assertEq(#printed, 1, "hidden corpse reported once")
assertTrue(printed[1]:find("id=corpse", 1, true) ~= nil, "report names the corpse")

-- same tick: the same copy again, no second copy
copiesMade = 0
local again = cell:getZombieList()
assertTrue(again == got, "cached copy within the tick")
assertEq(copiesMade, 0, "no second copy in the same tick")

-- next tick: rebuilt; the same corpse is not reported twice
handlers.tick()
capture()
local nextTick = cell:getZombieList()
release()
assertTrue(nextTick ~= got and not contains(nextTick, corpse), "rebuilt next tick")
assertEq(#printed, 0, "same corpse not reported again")

-- walking with the corpse: isDraggingCorpse() reads false (animation flag), still hidden
installPlayers({ player(true, corpse, false) })
handlers.tick()
got = cell:getZombieList()
assertTrue(got ~= zombieList and not contains(got, corpse), "hidden while walking (animation flag false)")

-- the drag ends: back to the live list on the next tick
installPlayers({ player(false, nil) })
handlers.tick()
assertTrue(cell:getZombieList() == zombieList, "live list again after the drag")

-- two players report the same target: removed once, no error
installPlayers({ player(true, corpse), player(true, corpse) })
handlers.tick()
got = cell:getZombieList()
assertEq(got:size(), 2, "one corpse removed once")

-- no grapple link on this side (server for a remote player): the 3x3 squares around the player
local squares = {}
local function placeAt(x, y, objs) squares[x .. "," .. y] = { getMovingObjects = function() return newList(objs) end } end
cellIndex.getGridSquare = function(self, x, y, z) return squares[x .. "," .. y] end
local remote = player(false, nil)
remote.getX = function() return 12067.6 end
remote.getY = function() return 2208.3 end
remote.getZ = function() return 0 end
placeAt(12067, 2208, { remote })
placeAt(12066, 2209, { corpse, animal("rat") })
placeAt(12069, 2208, { zombie("farFlagged", true) })   -- two tiles away: not looked at
installPlayers({ remote })
handlers.tick()
local probes = M.stats.probes
got = cell:getZombieList()
assertEq(M.stats.probes, probes + 1, "squares probed for a player without a grapple link")
assertTrue(got ~= zombieList and not contains(got, corpse), "probe finds the corpse next to the player")
assertEq(got:size(), 2, "probe hides only the corpse")

-- nothing flagged around the player: live list, no copy
squares = {}
placeAt(12066, 2209, { walkerA })
handlers.tick()
copiesMade = 0
assertTrue(cell:getZombieList() == zombieList, "probe without a corpse: live list")
assertEq(copiesMade, 0, "probe without a corpse: no copy")

-- the same player listed twice (online and local): probed once
installPlayers({ remote, remote })
handlers.tick()
probes = M.stats.probes
cell:getZombieList()
assertEq(M.stats.probes, probes + 1, "a player is probed once per tick")

-- a local player (also in the online list) is not probed: its own link is authoritative
squares = {}
placeAt(12066, 2209, { corpse })
installPlayers({ remote })
getNumActivePlayers = function() return 1 end
getSpecificPlayer = function(i) if i == 0 then return remote end return nil end
handlers.tick()
probes = M.stats.probes
assertTrue(cell:getZombieList() == zombieList, "local player without a drag: live list")
assertEq(M.stats.probes, probes, "local player: no probe")
getNumActivePlayers, getSpecificPlayer = nil, nil

-- a linked drag is not probed again
installPlayers({ player(true, corpse) })
handlers.tick()
probes = M.stats.probes
cell:getZombieList()
assertEq(M.stats.probes, probes, "linked drag: no probe")

-- dragging an animal: live list
installPlayers({ player(true, animal("deer")) })
handlers.tick()
assertTrue(cell:getZombieList() == zombieList, "animal drag: live list")
cellIndex.getGridSquare = nil

-- a target that is not flagged (engine answers false) stays in the list
installPlayers({ player(true, walkerA) })
handlers.tick()
assertTrue(cell:getZombieList() == zombieList, "unflagged target: live list")

-- engine call throws: treated as not dragged
local broken = zombie("broken")
broken.isReanimatedForGrappleOnly = function() error("boom") end
assertEq(M.isDragged(broken), false, "error from isReanimatedForGrappleOnly")
assertEq(M.isDragged(nil), false, "nil")
assertEq(M.isDragged({}), false, "object without the method")
assertEq(M.isDragged(corpse), true, "flagged zombie")

-- the filter fails: the original list, one log line
installPlayers({ player(true, corpse) })
handlers.tick()
local savedArrayList = ArrayList
ArrayList = nil
capture()
got = cell:getZombieList()
handlers.tick()
local got2 = cell:getZombieList()
release()
ArrayList = savedArrayList
assertTrue(got == zombieList and got2 == zombieList, "filter failure: original list")
assertEq(#printed, 1, "filter failure logged once")
assertTrue(M.stats.errors >= 2, "errors counted")

-- nil list from the engine passes through
zombieList = nil
handlers.tick()
assertEq(cell:getZombieList(), nil, "nil list passes through")

-- ---- dispatch check: through the method table
installEngine(); installArrayList(); installPlayers({}); installEvents(true)
capture()
M = load("dispatch")
handlers.start()
release()
assertEq(M.dispatchOk, true, "dispatch through the method table")
assertTrue(printed[#printed]:find("filter active", 1, true) ~= nil, "active line")
capture()
handlers.server()
release()
assertEq(#printed, 0, "dispatch checked once")

-- a runtime that bypasses the method table is reported
installEngine(); installArrayList(); installPlayers({}); installEvents(true)
local bypassList = newList({ walkerA })
getCell = function() return { getZombieList = function() return bypassList end } end
capture()
M = load("bypass")
handlers.start()
release()
assertEq(M.dispatchOk, false, "bypass detected")
assertTrue(printed[#printed]:find("NOT reached", 1, true) ~= nil, "bypass line")

-- no cell yet at game start: checked later
installEngine(); installArrayList(); installPlayers({}); installEvents(true)
getCell = function() return nil end
capture()
M = load("nocell")
handlers.start()
assertEq(M.dispatchChecked, false, "not checked without a cell")
getCell = function() return cell end
handlers.server()
release()
assertEq(M.dispatchOk, true, "checked once a cell exists")

-- ---- loading twice does not wrap twice
installEngine(); installArrayList(); installPlayers({}); installEvents(true)
capture()
M = load("first")
local wrapped = cellIndex.getZombieList
local chunk = loadfile(path)
local M2 = chunk()
release()
assertTrue(M2 == M, "second load returns the module")
assertTrue(cellIndex.getZombieList == wrapped, "not wrapped twice")

-- ---- no Kahlua class tables: nothing installed, no error
installEngine(); installArrayList(); installPlayers({}); installEvents(true)
__classmetatables = nil
capture()
M = load("noclasses")
release()
assertEq(M.installed, false, "not installed without __classmetatables")
assertEq(#printed, 0, "silent without class tables")

-- ---- single player: local players are asked
installEngine(); installArrayList(); installEvents(true)
getOnlinePlayers = nil
getNumActivePlayers = function() return 1 end
getSpecificPlayer = function(i) if i == 0 then return player(true, corpse) end return nil end
capture()
M = load("sp")
got = cell:getZombieList()
release()
assertTrue(not contains(got, corpse), "single player: local player's corpse hidden")

-- ---- without OnTick: no cache, every call decides again
installEngine(); installArrayList(); installEvents(false); installPlayers({ player(true, corpse) })
capture()
M = load("notick")
local first = cell:getZombieList()
installPlayers({})
local second = cell:getZombieList()
release()
assertTrue(not contains(first, corpse), "no tick: filtered")
assertTrue(second == zombieList, "no tick: no stale cache")

_G.next = origNext
io.write("dragged_corpse_filter OK\n")
