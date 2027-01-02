-- MZTIronRoadsTrains*: trains whose vehicle was deleted, and who may remove trains.
-- verify.sh passes a directory with the real Iron Roads files; without them a model is used.
local origNext = _G.next
_G.next = nil
local dir = arg and arg[1]
local real = {}

local function check(cond, msg) if not cond then error("FAILED: " .. msg, 2) end end
local function eq(a, b, msg) if a ~= b then error("FAILED: " .. msg .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")", 2) end end
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function event() local e = { handlers = {} }; e.Add = function(f) e.handlers[#e.handlers + 1] = f end; return e end

-- ---- the game ----
local client, server, nowMs = false, true, 1000000
function isClient() return client end
function isServer() return server end
function getTimestampMs() return nowMs end
function getText(key, ...) return key .. "|" .. table.concat({ ... }, "|") end
function sendAddItemToContainer() end
SandboxVars = { IronRoads = { SalvagePercent = 40, FreeConstruction = false } }
ItemTag = { HAMMER = "hammer" }
SafeHouse = { isSafeHouse = function() return nil end }
Events = { OnTick = event(), OnFillWorldObjectContextMenu = event() }
local world, loadedFrom = {}, -math.huge      -- squares with y below loadedFrom are not loaded
local cell = {}
function cell:getGridSquare(x, y) return y >= loadedFrom and { x = x, y = y } or nil end
function cell:getVehicles()
    local i = 0
    return { iterator = function() return { hasNext = function() return i < #world end, next = function() i = i + 1; return world[i] end } end }
end
function getCell() return cell end
function getVehicleById(id) for _, v in ipairs(world) do if v.id == id then return v end end end
local vid = 0
local function vehicle(script, md)
    vid = vid + 1
    local v = { id = vid, md = md or {}, items = {}, seats = {} }
    function v:getId() return self.id end
    function v:getX() return self.x or 0 end
    function v:getY() return self.y or 0 end
    function v:getSqlId() return 500 + self.id end
    function v:getScriptName() return script end
    function v:getModData() return self.md end
    function v:getSquare() return {} end
    function v:getMaxPassengers() return 2 end
    function v:getCharacter(seat) return self.seats[seat] end
    function v:getPartCount() return 1 end
    function v:getPartByIndex() return { getItemContainer = function() return { getItems = function() return list(v.items) end } end } end
    function v:setPhysicsActive() end
    function v:getScript() return { getExtents = function() return { z = function() return 4 end } end } end
    function v:permanentlyRemove() for i, o in ipairs(world) do if o == self then table.remove(world, i) end end end
    world[#world + 1] = v
    return v
end

-- ---- Iron Roads ----
local function use(name, fallback)
    local f = dir and io.open(dir .. "/" .. name .. ".lua")
    if f then f:close(); package.loaded[name] = dofile(dir .. "/" .. name .. ".lua"); real[#real + 1] = name
    else package.loaded[name] = fallback() end
    return package.loaded[name]
end
use("IR_LanguageData", function() return { IG_UI = {} } end)
local L = use("IR_Language", function() return { text = function(k) return k end } end)
local R = use("IR_Core", function()
    local R = { Stock = {} }
    for kind, len in pairs({ locomotive = 14.8, coach = 18, flatbed = 14.8 }) do R.Stock[kind] = { script = "Base.IR" .. kind, length = len, wheelbase = 9, name = kind } end
    function R.settings() return { salvagePercent = 40 } end
    function R.near(p, x, y, _, d) return (p:getX() - x) ^ 2 + (p:getY() - y) ^ 2 <= d * d end
    function R.stockKind(v) for k, d in pairs(R.Stock) do if d.script == v:getScriptName() then return k end end end
    function R.consistKey(t) local o = {}; for _, c in ipairs(t.cars) do o[#o + 1] = c.id end; return table.concat(o, ":") end
    function R.powerCar(t) for i, c in ipairs(t.cars) do if c.kind == "locomotive" and (not t.powerId or t.powerId == c.id) then return c, i end end end
    return R
end)
use("IR_Curve", function() return {} end)
local G = use("IR_Rail", function()
    local G = { length = function() return 2 end }; R.Rail = G
    function G.offsets(t) local o = { 0 }; for i = 2, #t.cars do o[i] = o[i - 1] - (R.Stock[t.cars[i - 1].kind].length + R.Stock[t.cars[i].kind].length) / 2 - 1 end; return o end
    function G.sample(t, tracks, off)
        local at = (t.index - 1) * 2 + t.s + off
        local i = math.floor(at / 2) + 1
        local e = t.route[i]
        if not e then return nil end
        return { index = i, s = at - (i - 1) * 2, x = 100.5, y = tracks[e.id].y + at - (i - 1) * 2, z = 0 }
    end
    function G.poses(t, tracks) local o = {}; for i, off in ipairs(G.offsets(t)) do local p = G.sample(t, tracks, off); if not p then return nil end; o[i] = { x = p.x, y = p.y, z = 0, yaw = 0 } end; return o end
    return G
end)
local V = use("IR_VehicleResolve", function()
    local V = {}
    function V.resolve(car) for _, v in ipairs(world) do if v.md.IronRoadsId == car.id then return v end end end
    return V
end)
R.Vehicle = V
local Cargo = use("IR_Cargo", function()
    local C = {}; R.Cargo = C
    function C.refs(car) return car.cargos or {} end
    function C.setRefs(car, refs) car.cargos = refs end
    function C.layout() return true end
    function C.resolve(ref) for _, v in ipairs(world) do if v.md.IronRoadsCargoId == ref.uid then return v end end end
    return C
end)
use("IR_Wreck", function()
    local W = {}; R.Wreck = W
    function W.pose(c) return c.wreck.finish end
    function W.empty(v) return #v.items == 0 end
    function W.recovery(cost, pct) local o = {}; for k, n in pairs(cost or {}) do o[k] = math.floor(n * pct / 100) end; return o end
    return W
end)
R.Cargo = Cargo
local wreckProgress = 1
R.WreckServer = { impacts = {}, progress = function() return wreckProgress end,
    poses = function(t) local o = {}; for i, c in ipairs(t.cars) do o[i] = R.Wreck.pose(c, 1) end; return o end }
local removedWhole, removedWreck = 0, 0
local S = { controls = {}, data = {}, serial = 100 }
R.Server = S
function S.newId(p) S.serial = S.serial + 1; return p .. S.serial end
function S.changed() S.changes = (S.changes or 0) + 1 end
function S.crossingActive() return false end
function S.removeTrain() removedWhole = removedWhole + 1; return true end
package.loaded.IR_Server = S
package.loaded.IR_WreckRemove = { selected = function() removedWreck = removedWreck + 1; return true end }
IR_WorkAction = { getDuration = function() return 180 end }
function IR_WorkAction:new(player, op, kind, trackId, port, branch, x, y, z, rot, trainId, jp, jb, wx, wy, target, carId, key)
    return { character = player, op = op, trainId = trainId, carId = carId, consistKey = key, x = x, y = y }
end
package.loaded.IR_Actions = IR_WorkAction

local base = "mods/MyZombieTweaks/common/media/lua/"
dofile(base .. "shared/MZTIronRoadsTrains.lua")
dofile(base .. "server/MZTIronRoadsTrainsServer.lua")
local M, Trains = MZTIronRoads, MZTIronRoads.Trains
check(Trains.installed, "server part installed")
dofile(base .. "server/MZTIronRoadsTrainsServer.lua")
Trains = MZTIronRoads.Trains

-- ---- helpers ----
local function newWorld()
    for i = #world, 1, -1 do world[i] = nil end
    loadedFrom = -math.huge
    S.data.tracks, S.data.trains, S.controls, S.changes = {}, {}, {}, 0
end
-- a straight line along y; the first car of the train stands at its far end
local run
local function train(id, kinds, unseen)
    local route, y = {}, 1000.5
    for i = 1, 90 do
        local key = "r" .. i
        local seg = { id = key, kind = "straight", x = 100.5, y = y, z = 0, rot = 1 }
        S.data.tracks[key] = seg
        route[i] = { id = key, dir = 1, branch = 1 }
        y = y + G.length(seg, 1)
    end
    local t = { id = id, route = route, index = 80, s = 0.5, cars = {}, speed = 0, powerId = id .. "-1", engine = true, air = {} }
    for i, kind in ipairs(kinds) do
        local car = { id = id .. "-" .. i, kind = kind, buildCost = { ["Base.SheetMetal"] = 10 } }
        local v = vehicle(R.Stock[kind].script, { IronRoadsId = car.id })
        car.vehicleId = v.id
        t.cars[i] = car
    end
    S.data.trains[id] = t
    local poses = G.poses(t, S.data.tracks)
    for i, car in ipairs(t.cars) do local v = V.resolve(car); v.x, v.y = poses[i].x, poses[i].y end
    if not unseen then run(1) end
    return t
end
local function veh(t, i) return V.resolve(t.cars[i]) end
function run(seconds) for _ = 1, seconds do nowMs = nowMs + 1000; for _, f in ipairs(Events.OnTick.handlers) do f() end end end
local function ids(t) return R.consistKey(t) end
local function trains() local n = 0; for _ in pairs(S.data.trains) do n = n + 1 end; return n end
local function place(t) local o = {}; for i, p in ipairs(G.poses(t, S.data.tracks)) do o[t.cars[i].id] = p.y end; return o end
eq(#Events.OnTick.handlers, 1, "loading twice installs once")

-- 1. complete train: nothing changes
newWorld()
local t = train("a", { "locomotive", "coach", "locomotive" })
check(G.poses(t, S.data.tracks), "the test track carries the train")
run(40)
eq(ids(t), "a-1:a-2:a-3", "complete train untouched"); eq(S.changes, 0, "nothing sent")

-- 2. the reported case: last car deleted
local before = place(t)
veh(t, 3):permanentlyRemove()
run(14); eq(#t.cars, 3, "not before 15 s")
run(4); eq(ids(t), "a-1:a-2", "deleted last car taken off"); eq(trains(), 1, "one train")
eq(t.powerId, "a-1", "engine kept"); check(t.engine, "engine still on"); eq(S.changes, 1, "sent once")
eq(place(t)["a-2"], before["a-2"], "the rest did not move")

-- 3. first car deleted: the rest stays where it stands, without the lost engine's state
newWorld(); t = train("b", { "locomotive", "coach", "locomotive" }); before = place(t)
S.controls.b = {}
veh(t, 1):permanentlyRemove(); run(20)
eq(ids(t), "b-2:b-3", "first car taken off"); local after = place(t)
check(math.abs(after["b-2"] - before["b-2"]) < .01 and math.abs(after["b-3"] - before["b-3"]) < .01, "rest stays in place")
eq(t.powerId, nil, "lost engine forgotten"); eq(t.engine, false, "engine off"); eq(S.controls.b, nil, "no driver")
eq(R.powerCar(t).id, "b-3", "the other locomotive can drive")

-- 4. middle car deleted: two trains, neither moves
newWorld(); t = train("c", { "locomotive", "coach", "coach" }); before = place(t)
veh(t, 2):permanentlyRemove(); run(20)
eq(ids(t), "c-1", "front part"); eq(trains(), 2, "rear part is its own train")
local rear = S.data.trains.train101
eq(ids(rear), "c-3", "rear part"); check(math.abs(place(rear)["c-3"] - before["c-3"]) < .01, "rear part stays in place")
check(rear.route ~= t.route and rear.route[1] ~= t.route[1], "routes are not shared"); eq(t.powerId, "c-1", "engine kept")

-- 5. all deleted: the record goes
newWorld(); t = train("d", { "locomotive", "coach" })
veh(t, 2):permanentlyRemove(); veh(t, 1):permanentlyRemove(); run(20)
eq(trains(), 0, "no record left")

-- 6. only unloaded: never touched; the wait starts over after loading
newWorld(); t = train("e", { "locomotive", "coach" })
local gone = veh(t, 2); gone:permanentlyRemove()
loadedFrom = place(t)["e-2"] - 10
run(120); eq(#t.cars, 2, "edge of the loaded area: untouched")
loadedFrom = -math.huge; run(10); eq(#t.cars, 2, "waits again after loading")
world[#world + 1] = gone; run(30); eq(#t.cars, 2, "vehicle came back")
gone:permanentlyRemove(); run(14); eq(#t.cars, 2, "wait restarted"); run(4); eq(#t.cars, 1, "then taken off")

-- 7. a stalled server is not proof
newWorld(); t = train("f", { "locomotive", "coach" }); veh(t, 2):permanentlyRemove()
run(1); nowMs = nowMs + 60000; run(1); eq(#t.cars, 2, "one long gap does not count")

-- 8. flatbed cargo
newWorld(); t = train("g", { "locomotive", "flatbed" })
local carried = vehicle("Base.Van", { IronRoadsCargoId = "u1", IronRoadsCarrier = "g-2" })
local function ref() return { uid = "u1", script = "Base.Van", carrier = "g-2", vehicleId = carried.id } end
Cargo.setRefs(t.cars[2], { ref() })
veh(t, 2):permanentlyRemove(); run(20)
eq(#t.cars, 1, "flatbed gone"); eq(carried.md.IronRoadsCargoId, nil, "carried car released"); eq(carried.md.IronRoadsCarrier, nil, "carrier cleared")
newWorld(); t = train("h", { "locomotive", "flatbed" }); Cargo.setRefs(t.cars[2], { ref() })
carried = vehicle("Base.Van", { IronRoadsCargoId = "u1" }); carried.x, carried.y = veh(t, 2).x, veh(t, 2).y
run(20); eq(#Cargo.refs(t.cars[2]), 1, "cargo that is there stays")
carried:permanentlyRemove(); run(20)
eq(#t.cars, 2, "flatbed stays"); eq(#Cargo.refs(t.cars[2]), 0, "deleted cargo forgotten")

-- 9. wrecks
newWorld(); t = train("w", { "locomotive", "coach" }); t.derailed = true
for _, c in ipairs(t.cars) do local p = { x = 100.5, y = 1100.5, z = 0, yaw = 0 }; c.wreck = { start = p, finish = p, length = 10, width = 3, height = 3 }; V.resolve(c).x, V.resolve(c).y = p.x, p.y end
run(1)
veh(t, 1):permanentlyRemove(); wreckProgress = .5; run(30); eq(#t.cars, 2, "moving wreck untouched")
t.cars[1].wreck.start = { x = 100.5, y = 900.5, z = 0, yaw = 0 }; loadedFrom = 1000; wreckProgress = 1; run(30)
eq(#t.cars, 2, "wreck may still be where it started, not loaded"); loadedFrom = -math.huge
run(20); eq(ids(t), "w-2", "lost wreck taken off")
veh(t, 1):permanentlyRemove(); run(20); eq(trains(), 0, "empty wreck record goes")

-- 9b. after a crash the list may be older than the vehicles: never seen in place, never dropped
newWorld(); t = train("n", { "locomotive", "coach" }, true)
local away = { veh(t, 1), veh(t, 2) }
away[1]:permanentlyRemove(); away[2]:permanentlyRemove()
run(60); eq(#t.cars, 2, "not seen since the start: kept")
for _, v in ipairs(away) do v.y = v.y + 200; world[#world + 1] = v end
run(3); away[1]:permanentlyRemove(); away[2]:permanentlyRemove()
run(60); eq(#t.cars, 2, "seen only away from its place: kept")

-- 10. who may remove
local function player(level, tools)
    local p = { level = level, got = {} }
    function p:getAccessLevel() return self.level end
    function p:getUsername() return "u" end
    function p:isDead() return false end
    function p:getX() return 100.5 end
    function p:getY() return self.y end
    function p:getZ() return 0 end
    function p:isTimedActionInstant() return false end
    local inv = { getFirstTagRecurse = function() return tools end, containsTypeRecurse = function() return tools end, setDrawDirty = function() end }
    function inv:AddItem(k) p.got[k] = (p.got[k] or 0) + 1; return {} end
    function p:getInventory() return inv end
    return p
end
newWorld(); t = train("p", { "locomotive", "coach" })
local admin, user, bare = player("Admin", true), player("None", true), player("", false)
for _, p in ipairs({ admin, user, bare }) do p.y = place(t)["p-1"] end
local whole = { op = "removeTrain", trainId = "p", carId = "", consistKey = ids(t) }
check(S.removeTrain(admin, whole), "admin removes the train"); eq(removedWhole, 1, "the mod's own removal ran")
local ok, why = S.removeTrain(user, whole); eq(ok, false, "player refused"); eq(why, "MZTAdminOnly", "reason"); eq(removedWhole, 1, "not run")
local wr = package.loaded.IR_WreckRemove
check(wr.selected(admin, {}), "admin removes a wreck"); eq(wr.selected(user, {}), false, "player refused for wrecks"); eq(removedWreck, 1, "once")
local function one(id) return { op = "removeTrain", trainId = "p", carId = id, consistKey = ids(t) } end
local function refused(p, a, reason, msg) local o, r = S.removeTrain(p, a); eq(o, false, msg); eq(r, reason, msg .. " reason"); eq(#t.cars, 2, msg .. " keeps the train") end
refused(bare, one("p-2"), "NeedTools", "no tools")
refused(user, one("p-1"), "SelectionChanged", "not the last car")
t.speed = 1; refused(user, one("p-2"), "StopFirst", "moving"); t.speed = 0
veh(t, 2).items[1] = {}; refused(user, one("p-2"), "RemoveCargo", "items inside"); veh(t, 2).items[1] = nil
veh(t, 2).seats[1] = {}; refused(user, one("p-2"), "RemoveOccupied", "somebody inside"); veh(t, 2).seats[1] = nil
local y = user.y; user.y = y + 100; refused(user, one("p-2"), "TooFar", "far away"); user.y = y
check(S.removeTrain(user, one("p-2")), "player takes the last car apart")
eq(ids(t), "p-1", "car gone"); eq(#world, 1, "vehicle gone"); eq(user.got["Base.SheetMetal"], 4, "40 percent back")
check(S.removeTrain(user, one("p-1")), "and then the locomotive"); eq(trains(), 0, "train gone"); eq(#world, 0, "no vehicle left")

-- 10b. an admin can remove a train whose vehicles are gone, also when they were never seen
newWorld(); t = train("q", { "locomotive", "coach", "locomotive" }, true); veh(t, 1):permanentlyRemove()
admin.y = place(t)["q-2"]
local seenCars, answer
local stub = function(_, a) seenCars = { ids(t), a.consistKey, place(t)["q-2"] }; return answer, "RemoveCargo" end
local function whole2() return Trains.removeWhole(stub, admin, { op = "removeTrain", trainId = "q", consistKey = "q-1:q-2:q-3" }) end
local y2 = place(t)["q-2"]
answer = false; run(5); whole2(); eq(seenCars[1], "q-1:q-2:q-3", "missing too short: unchanged request")
run(15); local o2, r2 = whole2()
eq(seenCars[1], "q-2:q-3", "the cars that are left are removed"); eq(seenCars[2], "q-2:q-3", "with their key")
check(math.abs(seenCars[3] - y2) < .01, "in their place")
eq(o2, false, "refused"); eq(r2, "RemoveCargo", "reason passed on"); eq(ids(t), "q-1:q-2:q-3", "refusal changes nothing")
check(math.abs(place(t)["q-2"] - y2) < .01, "refusal moves nothing")
answer = true; eq(whole2(), true, "removed")
veh(t, 2):permanentlyRemove(); veh(t, 1):permanentlyRemove()
t.cars[1].id, t.cars[2].id = "q-8", "q-9"; run(20)   -- other ids: never seen in place
seenCars = nil; eq(Trains.removeWhole(stub, admin, { op = "removeTrain", trainId = "q", consistKey = "q-8:q-9" }), true, "nothing left: removed"); eq(seenCars, nil, "without the mod"); eq(trains(), 0, "record gone")
server = false; check(M.isAdmin(user), "single player: allowed"); server = true
local act = IR_WorkAction:new(user, "removeTrain", "", "", 2, 1, 0, 0, 0, 0, "p", 1, 1, 0, 0, nil, "p-2", "")
eq(IR_WorkAction.getDuration(act), 480, "taking apart takes as long as a wreck"); act.carId = ""; eq(IR_WorkAction.getDuration(act), 180, "others unchanged")

-- 11. menu
client, server = true, false
local bound, queued
package.loaded.IR_Selection = { bind = function(o, cars) bound = cars; return o end }
package.loaded.IR_World = {}
ISTimedActionQueue = { add = function(a) queued = a end }
R.WreckUI = { menu = function(_, menu, _, _, actions) actions.RemoveWreckDirect = menu:addOption("direct"); menu:addOption("apart") end }
package.loaded.IR_WreckUI = R.WreckUI
dofile(base .. "client/MZTIronRoadsTrainsMenu.lua")
local function newMenu()
    local m = { options = {}, subs = {} }
    function m:getSubMenu(n) return self.subs[n] end
    function m:addOption(n) local o = { name = n }; self.options[#self.options + 1] = o; return o end
    function m:removeOptionByName(n) for i, o in ipairs(self.options) do if o.name == n then table.remove(self.options, i); return end end end
    return m
end
local function trainMenu()
    local cars = { { id = "m-1", kind = "locomotive" }, { id = "m-2", kind = "coach" } }
    local function entry() return { name = "all", onSelect = "whole", param1 = { op = "removeTrain", trainId = "m", consistKey = "m-1:m-2", x = 1, y = 2, selected = cars } } end
    local top, sub = newMenu(), newMenu()
    top.subs[1] = sub
    top.options = { entry(), { name = "sub", subOption = 1 }, { name = "other", param1 = { op = "detach" } } }
    sub.options = { entry() }
    return top, sub
end
local current
function getSpecificPlayer() return current end
local function open(p, top) current = p; for _, f in ipairs(Events.OnFillWorldObjectContextMenu.handlers) do f(0, top, {}, false) end end
local top, sub = trainMenu(); open(admin, top); eq(sub.options[1].name, "all", "admin menu unchanged")
top, sub = trainMenu(); open(user, top)
for _, o in ipairs({ top.options[1], sub.options[1] }) do check(o.name:find("IGUI_MZT_IronRoads_Dismantle", 1, true) and o.name:find("m-2", 1, true), "player sees taking apart") end
eq(top.options[3].name, "other", "other entries unchanged"); eq(#bound, 1, "only the last car is highlighted")
sub.options[1].onSelect(user, sub.options[1].param1)
eq(queued.op, "removeTrain", "request"); eq(queued.carId, "m-2", "names the last car"); eq(queued.consistKey, "m-1:m-2", "consist key")
local wm = newMenu(); R.WreckUI.menu(user, wm, {}, {}, nil); eq(#wm.options, 1, "no direct wreck removal"); eq(wm.options[1].name, "apart", "taking apart stays")
wm = newMenu(); R.WreckUI.menu(admin, wm, {}, {}, {}); eq(#wm.options, 2, "admin keeps both")

_G.next = origNext
print("ironroads_trains: OK (" .. (#real > 0 and "real " .. table.concat(real, ", ") or "model") .. ")")
