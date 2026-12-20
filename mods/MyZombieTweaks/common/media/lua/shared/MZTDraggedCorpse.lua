--[[
MZTDraggedCorpse - one answer to "is this zombie a corpse that a player is dragging?",
and the cell's zombie list without such corpses for every Lua caller.

Why: in Build 42 a corpse that a player picks up with the grapple animation (by hand,
or by the Area Tasks "move corpses" jobs) becomes an IsoZombie with
reanimatedForGrappleOnly = true for as long as it is dragged; letting go turns it
back into a corpse (a new zombie object, and a "death", every time). That zombie sits
in IsoCell.getZombieList() and on the squares' moving objects, is not dead and stands
in the world, so Lua code that looks for zombies takes the dragged corpse for a living
one: Junkyard Sentinel turrets, mortars, spikes and drones shoot at it (the hits break
the drag and Area Tasks stops with "destination unreachable while dragging"), bullets,
collision, train and horde mods react to it, radar and minimap show it. 26 of the
server's workshop mods read the zombie list or the squares' moving objects.

How: IsoCell.getZombieList is replaced in the Lua method table of IsoCell
(__classmetatables[IsoCell.class].__index), the table every Lua call cell:getZombieList()
is looked up in. The engine's Java code does not use this table, so dragging,
rendering, collision and the server simulation are unchanged. When no player is
dragging a corpse the original live list is returned as it is (no copy, no garbage);
while someone drags one, the callers get a copy of the list without the dragged
corpses, built at most once per tick.

Who drags: every player (online players on a server or client, the local players in
single player) whose isGrappling() is true and whose getGrapplingTarget() is a
reanimatedForGrappleOnly zombie (not isDraggingCorpse(), which also depends on an
animation flag; see collect()). A side that has no grapple link for a player (the
server for a remote player, a client for someone else's drag) looks at the 3x3 squares around that player for a
zombie with isReanimatedForGrappleOnly() instead, since the corpse is held next to the
one who drags it. That is 9 squares per player at most once per tick, never a scan of
the zombie list.

Not changed: IsoGridSquare.getMovingObjects() keeps the dragged corpse. That list
answers "is anything standing here" (placing a campfire, a hutch, a rain barrel, fire
fighting), so a mod that looks for zombies through it is patched on its own
(MZTSixthSenseDraggedCorpse).

Lives in shared/ so that it is in place before any mod's client or server files load
(all shared files load first), on the client, the dedicated server and single player.
Another mod's shared file that copied __index.getZombieList while loading would keep
the original; none on this server does.
]]--

if _G.MZTDraggedCorpse and _G.MZTDraggedCorpse.loaded then
    return _G.MZTDraggedCorpse
end

if not _G.MZTCombatTuning and type(require) == "function" then pcall(require, "MZTCombatTuning") end

local M = {}
_G.MZTDraggedCorpse = M
M.loaded = true
M.VERSION = (_G.MZTCombatTuning and _G.MZTCombatTuning.VERSION) or "unknown"
M.installed = false
M.dispatchChecked = false
M.dispatchOk = nil
-- calls: getZombieList calls seen; copies: filtered copies built; hidden: corpses taken out of
-- those copies; probes: 3x3 square probes around players; errors: failed filters
M.stats = { calls = 0, copies = 0, hidden = 0, probes = 0, errors = 0 }

local LOG = "[MyZombieTweaks] "
local SEEN_LIMIT = 64

local function method(obj, name, ...)
    if obj == nil then return nil end
    local okFn, fn = pcall(function() return obj[name] end)
    if not okFn or fn == nil then return nil end
    local ok, value = pcall(fn, obj, ...)
    if ok then return value end
    return nil
end

function M.isDragged(zed)
    if zed == nil or zed == false then return false end
    return method(zed, "isReanimatedForGrappleOnly") == true
end

local function isZombie(obj)
    if type(instanceof) ~= "function" then return true end
    local ok, value = pcall(instanceof, obj, "IsoZombie")
    return ok and value == true
end

-- local players first (fn(p, true)): their grapple link is authoritative on this machine
local function eachPlayer(fn)
    if type(getNumActivePlayers) == "function" and type(getSpecificPlayer) == "function" then
        local ok, n = pcall(getNumActivePlayers)
        if ok and type(n) == "number" then
            for i = 0, n - 1 do
                local okP, p = pcall(getSpecificPlayer, i)
                if okP and p ~= nil then fn(p, true) end
            end
        end
    end
    if type(getOnlinePlayers) == "function" then
        local ok, list = pcall(getOnlinePlayers)
        if ok and list ~= nil then
            local n = method(list, "size") or 0
            for i = 0, n - 1 do
                local p = method(list, "get", i)
                if p ~= nil then fn(p, false) end
            end
        end
    end
end

local function addOnce(targets, obj)
    for i = 1, #targets do
        if targets[i] == obj then return end
    end
    targets[#targets + 1] = obj
end

-- The 3x3 squares around the player, for a dragged corpse this side has no grapple link to
-- (the server for a remote player, a client for another player's drag): the corpse is held
-- next to the one who drags it. One pcall around the whole probe; 9 squares per player.
local function probeAround(p, targets)
    if type(getCell) ~= "function" or type(instanceof) ~= "function" then return end
    M.stats.probes = M.stats.probes + 1
    pcall(function()
        local cell = getCell()
        if cell == nil then return end
        local px, py, pz = p:getX(), p:getY(), p:getZ()
        if type(px) ~= "number" or type(py) ~= "number" or type(pz) ~= "number" then return end
        px, py, pz = math.floor(px), math.floor(py), math.floor(pz)
        for dx = -1, 1 do
            for dy = -1, 1 do
                local sq = cell:getGridSquare(px + dx, py + dy, pz)
                local objs = sq and sq:getMovingObjects() or nil
                local n = objs and objs:size() or 0
                for i = 0, n - 1 do
                    local o = objs:get(i)
                    if o ~= nil and o ~= p and instanceof(o, "IsoZombie") and o:isReanimatedForGrappleOnly() == true then
                        addOnce(targets, o)
                    end
                end
            end
        end
    end)
end

-- dragged corpses that are in the world right now (normally 0, one per dragging player).
-- The grapple link answers where it exists: isGrappling() and a reanimatedForGrappleOnly
-- target. isDraggingCorpse() is not used: in 42.23 it also needs the animation flag
-- "isDraggingCorpse", which the drag walk animations set only when they carry the
-- FlagWhileAlive event (see media/AnimSets/player/draggingBody-*), so it can read false
-- while the player walks with the corpse. Elsewhere the squares around each remote player
-- are probed (a local player's link is authoritative).
function M.collect()
    local targets, visited = {}, {}
    eachPlayer(function(p, isLocal)
        for i = 1, #visited do
            if visited[i] == p then return end
        end
        visited[#visited + 1] = p
        if method(p, "isGrappling") == true then
            local t = method(p, "getGrapplingTarget")
            if t ~= nil and isZombie(t) and M.isDragged(t) then
                addOnce(targets, t)
                return
            end
        end
        if not isLocal then probeAround(p, targets) end
    end)
    return targets
end

local seen, seenCount = {}, 0
local function reportHidden(t)
    local key = tostring(method(t, "getOnlineID") or t)
    if seen[key] then return end
    if seenCount >= SEEN_LIMIT then seen, seenCount = {}, 0 end
    seen[key] = true
    seenCount = seenCount + 1
    print(string.format("%sdragged corpse hidden from getZombieList (id=%s at %s,%s,%s)", LOG, key,
        tostring(method(t, "getX")), tostring(method(t, "getY")), tostring(method(t, "getZ"))))
end

local tick = 0
local tickEvents = false
local cacheTick, cacheList = -1, nil

local function filtered(list)
    if tickEvents and cacheTick == tick and cacheList ~= nil then return cacheList end
    local out = list
    local targets = M.collect()
    if #targets > 0 then
        local copy = ArrayList.new()
        copy:addAll(list)
        local hidden = 0
        for i = 1, #targets do
            if copy:remove(targets[i]) == true then
                hidden = hidden + 1
                reportHidden(targets[i])
            end
        end
        if hidden > 0 then
            out = copy
            M.stats.copies = M.stats.copies + 1
            M.stats.hidden = M.stats.hidden + hidden
        end
    end
    cacheTick, cacheList = tick, out
    return out
end
M._filtered = filtered

local errorLogged = false
local function install()
    if M.installed then return true end
    if type(__classmetatables) ~= "table" or IsoCell == nil then return false end
    local okMt, mt = pcall(function() return __classmetatables[IsoCell.class] end)
    local index = okMt and type(mt) == "table" and mt.__index or nil
    if type(index) ~= "table" or index.getZombieList == nil then return false end
    local original = index.getZombieList
    M.originalGetZombieList = original
    local function getZombieList(cell, ...)
        local list = original(cell, ...)
        M.stats.calls = M.stats.calls + 1
        if list == nil then return list end
        local ok, out = pcall(filtered, list)
        if ok and out ~= nil then return out end
        M.stats.errors = M.stats.errors + 1
        if not errorLogged then
            errorLogged = true
            print(LOG .. "dragged-corpse filter failed, the original zombie list is used: " .. tostring(out))
        end
        return list
    end
    M.wrappedGetZombieList = getZombieList
    index.getZombieList = getZombieList
    M.installed = true
    print(LOG .. "dragged corpses hidden from IsoCell.getZombieList for Lua callers (" .. tostring(M.VERSION) .. ")")
    return true
end
M.install = install

-- Is cell:getZombieList() really dispatched through the Lua method table here? Checked once
-- a cell exists, so that a runtime which links Java calls some other way shows up in the log.
local function checkDispatch()
    if M.dispatchChecked or not M.installed or type(getCell) ~= "function" then return end
    local okCell, cell = pcall(getCell)
    if not okCell or cell == nil then return end
    M.dispatchChecked = true
    local before = M.stats.calls
    pcall(function() return cell:getZombieList() end)
    M.dispatchOk = M.stats.calls > before
    if M.dispatchOk then
        print(LOG .. "dragged-corpse filter active: cell:getZombieList() goes through the Lua method table")
    else
        print(LOG .. "dragged-corpse filter NOT reached: cell:getZombieList() bypasses the Lua method table")
    end
end
M.checkDispatch = checkDispatch

local function onTick()
    tick = tick + 1
end

install()
if Events then
    if Events.OnTick and Events.OnTick.Add then
        Events.OnTick.Add(onTick)
        tickEvents = true
    end
    if Events.OnGameStart and Events.OnGameStart.Add then Events.OnGameStart.Add(checkDispatch) end
    if Events.OnServerStarted and Events.OnServerStarted.Add then Events.OnServerStarted.Add(checkDispatch) end
end

return M
