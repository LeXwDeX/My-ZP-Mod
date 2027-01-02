-- Iron Roads (Workshop 3844124759, mod id IronRoads): trains that lost a vehicle.
-- The mod keeps its own list of cars per train. When a car's vehicle is deleted by
-- anything but the mod (the game's "Remove Vehicle"), the list keeps the car. The mod
-- then waits for that vehicle for ever: the train neither drives nor can be removed
-- ("Waiting for world / vehicles"). Here such a car is taken off the list.
-- A car that is only out of the loaded area is never touched. After a crash the saved list
-- can be older than the saved vehicles and place a train where it no longer stands, so only
-- a car that stood in its place since the server started is taken off by itself. Any other
-- missing car goes when an admin removes the whole train.
-- Also enforces who may remove trains, see MZTIronRoadsTrains.lua.

if isClient() then return end

local M = MZTIronRoads
if M.Trains and M.Trains.installed then return end
local Trains = {}
M.Trains = Trains

Trains.POLL_MS = 1000
Trains.MISSING_MS = 15000   -- missing this long, without a break, in a loaded area
Trains.MISSING_POLLS = 10   -- and seen missing this often (a stalled server skips polls)
Trains.LOADED_RADIUS = 24   -- the surroundings must be loaded too
Trains.PLACE_RADIUS = 6     -- a vehicle this close to where the list says is in its place

local R, G, V, S, Cargo, W, D
local missing = {}   -- key -> since when, and how often, it was not found
local known = {}     -- key -> true once found in its place in this server session
local lastPoll = 0

local function log(text) print("[MyZombieTweaks] IronRoads: " .. text) end

local function areaLoaded(p)
    local cell = getCell()
    if not cell or not p then return false end
    local r = Trains.LOADED_RADIUS
    for dx = -r, r, r do
        for dy = -r, r, r do
            if not cell:getGridSquare(math.floor(p.x + dx), math.floor(p.y + dy), p.z) then return false end
        end
    end
    return true
end

-- Drop the cars that `lost` names (by index) from a train on the rails. The others stay
-- where they stand, so a gap in the middle leaves separate trains, as uncoupling does.
-- Returns false, changing nothing, when the rails under a remaining car cannot be found.
function Trains.dropCars(t, lost)
    local tracks = S.data.tracks
    local offsets = G.offsets(t)
    local groups = {}
    local open
    for i, car in ipairs(t.cars) do
        if lost[i] then
            open = nil
        else
            if not open then
                local p = G.sample(t, tracks, offsets[i])
                if not p then return false end
                open = { cars = {}, index = p.index, s = p.s }
                groups[#groups + 1] = open
            end
            open.cars[#open.cars + 1] = car
        end
    end
    if #groups == 0 then
        S.data.trains[t.id] = nil
        S.controls[t.id] = nil
        return true
    end
    local power = R.powerCar(t)
    for n = 2, #groups do
        local group = groups[n]
        local route = {}
        for i, edge in ipairs(t.route) do route[i] = { id = edge.id, dir = edge.dir, branch = edge.branch } end
        local id = S.newId("train")
        S.data.trains[id] = { id = id, route = route, index = group.index, s = group.s, cars = group.cars,
            speed = 0, throttle = 0, brake = 1, direction = 1, engine = false, status = "Ready" }
    end
    t.cars, t.index, t.s = groups[1].cars, groups[1].index, groups[1].s
    t.speed = 0
    local kept = false
    for _, car in ipairs(t.cars) do kept = kept or car == power end
    if not kept then
        t.powerId, t.air, t.fuelExact, t.fuelNative = nil, nil, nil, nil
        t.engine, t.throttle, t.brake = false, 0, 1
        S.controls[t.id] = nil
    end
    return true
end

-- A vehicle that was carried by a flatbed that no longer exists becomes an ordinary one.
local function releaseCargo(car)
    for _, ref in ipairs(Cargo.refs(car)) do
        local v = Cargo.resolve(ref)
        if v then
            v:getModData().IronRoadsCarrier = nil
            v:getModData().IronRoadsCargoId = nil
            v:setPhysicsActive(true, true)
        end
    end
end

local function releaseAll(cars)
    for _, car in ipairs(cars) do
        local ok, err = pcall(releaseCargo, car)
        if not ok then log("could not release what " .. tostring(car.id) .. " carried: " .. tostring(err)) end
    end
end

local function longMissing(m, now)
    return m ~= nil and now - m.since >= Trains.MISSING_MS and m.polls >= Trains.MISSING_POLLS
end

local function found(key, v, pose)
    local r = Trains.PLACE_RADIUS
    known[key] = pose ~= nil and (v:getX() - pose.x) ^ 2 + (v:getY() - pose.y) ^ 2 <= r * r or nil
end

-- True once the thing behind `key` has been missing in a loaded area for long enough.
-- `from`: where a wreck started to slide; its vehicle may still be there.
local function expired(key, pose, from, now, seen)
    if not areaLoaded(pose) or from and not areaLoaded(from) then return false end
    local m = missing[key] or { since = now, polls = 0 }
    m.polls = m.polls + 1
    seen[key] = m
    return known[key] == true and longMissing(m, now)
end

local function refKey(ref) return "ref/" .. tostring(ref.uid or ref.sqlId or ref.vehicleId) end

-- The vehicles carried by a car that are really gone: returns the list without them.
local function keptCargo(car, pose, now, seen)
    local refs = Cargo.refs(car)
    local kept = {}
    for _, ref in ipairs(refs) do
        local v = Cargo.resolve(ref)
        if v then found(refKey(ref), v, pose) end
        if v or not expired(refKey(ref), pose, nil, now, seen) then kept[#kept + 1] = ref end
    end
    return kept, #refs - #kept
end

local function checkTrain(t, now, seen)
    local poses
    if t.derailed then
        if D.progress(t) < 1 then return false end
        poses = D.poses(t)
    else
        poses = G.poses(t, S.data.tracks)
    end
    if not poses then return false end
    local changed = false
    local lost, names = {}, {}
    for i, car in ipairs(t.cars) do
        local v = V.resolve(car)
        if v then found(car.id, v, poses[i]) end
        if not v then
            if expired(car.id, poses[i], t.derailed and car.wreck.start or nil, now, seen) then
                lost[i] = true
                names[#names + 1] = tostring(car.kind) .. " " .. tostring(car.id)
            end
        elseif not t.derailed then
            local kept, gone = keptCargo(car, poses[i], now, seen)
            if gone > 0 then
                Cargo.setRefs(car, kept)
                Cargo.layout(kept)
                log("train " .. t.id .. ": " .. gone .. " carried vehicle(s) gone from " .. car.id)
                changed = true
            end
        end
    end
    local scrap = t.derailed and t.scrapCars or {}
    for i = #scrap, 1, -1 do
        local ref = scrap[i]
        local v, pose = Cargo.resolve(ref), W.pose(ref, 1)
        if v then
            found(refKey(ref), v, pose)
        elseif expired(refKey(ref), pose, ref.wreck.start, now, seen) then
            table.remove(scrap, i)
            log("wreck " .. t.id .. ": a written-off vehicle is gone")
            changed = true
        end
    end
    if #names > 0 then
        local released = {}
        for i, car in ipairs(t.cars) do if lost[i] then released[#released + 1] = car end end
        if t.derailed then
            for i = #t.cars, 1, -1 do if lost[i] then table.remove(t.cars, i) end end
        elseif not Trains.dropCars(t, lost) then
            return changed
        end
        releaseAll(released)
        log("train " .. t.id .. ": vehicle gone, car taken off the list: " .. table.concat(names, ", "))
        changed = true
    end
    if t.derailed and #t.cars == 0 and #scrap == 0 then
        S.data.trains[t.id] = nil
        S.controls[t.id] = nil
        D.impacts[t.id] = nil
        changed = true
    end
    return changed
end

function Trains.check(now)
    local ids, seen = {}, {}
    for id in pairs(S.data.trains) do ids[#ids + 1] = id end
    local changed = false
    for _, id in ipairs(ids) do
        local t = S.data.trains[id]
        if t then
            local ok, result = pcall(checkTrain, t, now, seen)
            if not ok then
                if not Trains.errorShown then log("check failed for " .. tostring(id) .. ": " .. tostring(result)) end
                Trains.errorShown = true
            elseif result then
                changed = true
            end
        end
    end
    -- Found again, or its area unloaded: the wait starts over.
    missing = seen
    if changed then S.changed() end
end

-- An admin removes a whole train: cars whose vehicle is gone do not stand in the way.
-- `original` is the mod's own removal; it checks and removes the cars that are left.
function Trains.removeWhole(original, player, a)
    local t = S.data.trains[a.trainId]
    if not t or t.derailed or a.consistKey ~= R.consistKey(t) or S.crossingActive(t)
        or math.abs(t.speed or 0) > .05 then return original(player, a) end
    local poses = G.poses(t, S.data.tracks)
    if not poses then return original(player, a) end
    local rest, gone, names, first, near = {}, {}, {}, nil, false
    for i, car in ipairs(t.cars) do
        near = near or R.near(player, poses[i].x, poses[i].y, poses[i].z, 14)
        if V.resolve(car) then
            first = first or i
            rest[#rest + 1] = car
        elseif longMissing(missing[car.id], getTimestampMs()) then
            gone[#gone + 1] = car
            names[#names + 1] = tostring(car.kind) .. " " .. tostring(car.id)
        else
            return original(player, a)
        end
    end
    if #gone == 0 or not near then return original(player, a) end
    if first then
        local cars, index, s = t.cars, t.index, t.s
        local p = G.sample(t, S.data.tracks, G.offsets(t)[first])
        if not p then return false, "NeedRoom" end
        t.cars, t.index, t.s = rest, p.index, p.s
        local called, ok, reason = pcall(original, player, { trainId = a.trainId, consistKey = R.consistKey(t) })
        if not called or not ok then
            t.cars, t.index, t.s = cars, index, s
            return false, called and reason or "Failed"
        end
    else
        S.data.trains[t.id] = nil
        S.controls[t.id] = nil
        S.changed()
    end
    log(tostring(player:getUsername()) .. " removed train " .. t.id .. ", vehicle gone: " .. table.concat(names, ", "))
    releaseAll(gone)
    return true
end

-- A player who is not an admin: take the last car of a parked train apart.
function Trains.dismantle(player, a)
    local t = S.data.trains[a.trainId]
    if not t then return false, "Failed" end
    if t.derailed then return false, "Derailed" end
    local last = #t.cars
    local car = t.cars[last]
    if not car or car.id ~= a.carId or a.consistKey ~= R.consistKey(t) then return false, "SelectionChanged" end
    if S.crossingActive(t) then return false, "Crossing" end
    if math.abs(t.speed or 0) > .05 then return false, "StopFirst" end
    local poses = G.poses(t, S.data.tracks)
    if not poses then return false, "NeedRoom" end
    local near = false
    for _, p in ipairs(poses) do near = near or R.near(player, p.x, p.y, p.z, 14) end
    if not near then return false, "TooFar" end
    if #Cargo.refs(car) > 0 then return false, "UnloadCarFirst" end
    local v = V.resolve(car)
    local square = v and v:getSquare()
    if not square then return false, "Unloaded" end
    if SafeHouse.isSafeHouse(square, player:getUsername(), true) then return false, "Protected" end
    for seat = 0, v:getMaxPassengers() - 1 do
        if v:getCharacter(seat) then return false, "RemoveOccupied" end
    end
    if not W.empty(v) then return false, "RemoveCargo" end
    local inv = player:getInventory()
    if not inv:getFirstTagRecurse(ItemTag.HAMMER) or not inv:containsTypeRecurse("Wrench") then return false, "NeedTools" end
    if not Trains.dropCars(t, { [last] = true }) then return false, "NeedRoom" end
    v:permanentlyRemove()
    for kind, count in pairs(W.recovery(car.buildCost, R.settings().salvagePercent)) do
        for _ = 1, count do
            local item = inv:AddItem(kind)
            if item and isServer() then sendAddItemToContainer(inv, item) end
        end
    end
    inv:setDrawDirty(true)
    S.changed()
    log(tostring(player:getUsername()) .. " took " .. tostring(car.kind) .. " " .. tostring(car.id) .. " apart")
    return true
end

local function onTick()
    local now = getTimestampMs()
    if now - lastPoll < Trains.POLL_MS or not S.data then return end
    lastPoll = now
    Trains.check(now)
end

local function install()
    local ok, core = pcall(require, "IR_Core")
    if not ok or type(core) ~= "table" or not core.Stock then return end
    pcall(require, "IR_Server")
    local server, wrecks = core.Server, nil
    ok, wrecks = pcall(require, "IR_WreckRemove")
    if not ok or type(wrecks) ~= "table" or type(wrecks.selected) ~= "function"
        or not server or type(server.removeTrain) ~= "function" or type(server.newId) ~= "function"
        or type(server.changed) ~= "function" or type(server.crossingActive) ~= "function"
        or not core.Rail or not core.Vehicle or not core.Cargo or not core.Wreck or not core.WreckServer then
        log("train fix not installed, the mod changed")
        return
    end
    R, G, V, S, Cargo, W, D = core, core.Rail, core.Vehicle, server, core.Cargo, core.Wreck, core.WreckServer
    Trains.installed = true
    local removeTrain = S.removeTrain
    function S.removeTrain(player, a)
        if M.isDismantle(a) then return Trains.dismantle(player, a) end
        if not M.isAdmin(player) then return false, "MZTAdminOnly" end
        return Trains.removeWhole(removeTrain, player, a)
    end
    local removeWreck = wrecks.selected
    function wrecks.selected(player, a)
        if not M.isAdmin(player) then return false, "MZTAdminOnly" end
        return removeWreck(player, a)
    end
    Events.OnTick.Add(onTick)
    log("train fix installed")
end

install()
