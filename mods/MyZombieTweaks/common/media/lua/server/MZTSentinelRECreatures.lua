--[[
MZTSentinelRECreatures - Junkyard Sentinel (3810406718) turrets shoot at the creatures of
Resident Evil BOWs (3860548217): Hunters, Lickers, Tyrants and the rest.

Why: turrets look for targets in the cell's zombie list on the server. The creatures are no
zombies: in multiplayer they live in the game of one player each, and the server only keeps
a list of them (global mod data "REBowsCreatures"). Its Crimson Heads and Parasite Zombies
are real zombies and were shot at already.

How: while the turrets' tick runs, cell:getZombieList() is followed by one stand-in per
living creature, with the methods the turret code calls on a zombie. Aiming, line of sight,
hit chance, ammunition, noise and settings are therefore the turret's own. After the tick
the damage put on a stand-in is sent the way the mod sends a hit by a player whose game does
not run the creature (command "hit"), with no attacker: no kill or experience for anybody.
The mod turns weapon damage into its own health points with a factor of 35; armour,
toughness and stagger stay its own.

Limits: a turret's instant kill (5 % on normal strength, always on a watchtower) does its
highest normal damage instead, or bosses would fall to a few shots. Only the gun turrets:
Tesla towers, mortars, spring plates and drones get the plain zombie list. Spikes alone do
nothing to a creature; next to a turret that shoots at it their 0.02 or so adds to the hit. No laser line to a creature (the client draws it to a zombie).
Multiplayer only: in single player there is no such list.
]]--

if not isServer() then return end

local M = _G.MZTSentinelRECreatures or {}
_G.MZTSentinelRECreatures = M

M.LIST = "REBowsCreatures"
M.MODULE = "REBows"
M.HEALTH_FACTOR = 35            -- REZed.hitConsequences: weapon damage * 35
M.FULL = 1000000                -- health of a stand-in: more than any turret does, so the damage can be read off
M.REFRESH_MS = 250              -- as often as the turrets sort their targets
M.TURRETS_MS = 2000
M.KILL_MS = 10000               -- a creature dead this soon after a turret's hit counts for that turret
M.WEAPON = { [0] = "Base.AssaultRifle", [1] = "Base.Shotgun", [2] = "Base.HuntingRifle" }
M.SHOTGUN = 1
M.OTHERS = { "teslaTick", "mortarTick", "springTick", "droneTick", "powerTick" }
M.stats = { hits = 0, damage = 0 }

local LOG = "[MyZombieTweaks] "
local active = {}               -- array of { id, rec, body = stand-in, turret, at }
local byId = {}
local refreshAt = 0
local inject = false

-- RENet.encode: "dirX|dirY|clip|rate|flags|health|..."; flag 64 = on the floor
local function onFloor(rec)
    local s = rec.s
    if type(s) ~= "string" or s == "" then return false end
    local flags = tonumber(string.match(s, "^[^|]*|[^|]*|[^|]*|[^|]*|(%d+)|"))
    return flags ~= nil and math.floor(flags / 64) % 2 == 1
end

local Body = {}
Body.__index = Body
function Body:getX() return self.rec.x end
function Body:getY() return self.rec.y end
function Body:getZ() return self.rec.z end
function Body:isDead() return self.rec.d == true end
function Body:isOnFloor() return onFloor(self.rec) end
function Body:isCrawling() return false end
function Body:isReanimatedForGrappleOnly() return false end
function Body:getHealth() return M.FULL end
-- no id: the clients look ids up among their zombies and report the ones they miss as ghosts
function Body:getOnlineID() return nil end
function Body:getModData() return self.md end
function Body:setHitReaction() end
function Body:setHealth(h) self.direct = self.direct + (M.FULL - h) end     -- damage applied on the server
function Body:Kill() end

local function newBody(rec)
    return setmetatable({ rec = rec, md = {}, direct = 0 }, Body)
end

local function creatures()
    if not ModData.exists(M.LIST) then return nil end
    local data = ModData.get(M.LIST)
    return type(data) == "table" and type(data.list) == "table" and data.list or nil
end

local function countKill(turret, n)
    local Server = SNT.Server
    if Server._onOwnSquare and not Server._onOwnSquare(turret) then return end
    local d = SNT.data(turret.obj)
    d.kills = math.max(0, (d.kills or 0) + n)
    turret.killsDirty = true
end

local function refresh(now)
    if now < refreshAt then return end
    refreshAt = now + M.REFRESH_MS
    local list = creatures() or {}
    for i = #active, 1, -1 do
        local c = active[i]
        if list[c.id] ~= c.rec or c.rec.d then
            if c.rec.d and c.turret and now - c.at <= M.KILL_MS then countKill(c.turret, 1) end
            byId[c.id] = nil
            table.remove(active, i)
        end
    end
    for id, rec in pairs(list) do
        if not byId[id] and not rec.d and type(rec.x) == "number" and type(rec.y) == "number" and type(rec.z) == "number" then
            local c = { id = id, rec = rec, body = newBody(rec), at = 0 }
            byId[id] = c
            active[#active + 1] = c
        end
    end
end

-- the zombie list followed by the stand-ins; the turret code only asks size() and get()
local function extended(list)
    local n = list:size()
    return {
        size = function() return n + #active end,
        get = function(_, i)
            if i < n then return list:get(i) end
            local c = active[i - n + 1]
            return c and c.body or nil
        end,
    }
end

local turrets, turretsAt = {}, 0
local function loadedTurrets(now)
    if now < turretsAt then return turrets end
    turretsAt = now + M.TURRETS_MS
    turrets = {}
    for _, obj in ipairs(SNT.Server.loadedObjects()) do
        local sq = SNT.isTurret(obj) and obj:getSquare()
        local rec = sq and SNT.Server.getRec(sq:getX(), sq:getY(), sq:getZ())
        if rec and rec.obj == obj then turrets[#turrets + 1] = rec end
    end
    return turrets
end

local function classOf(turret) return turret.base or turret.kind end

-- the turret that shot: the one aiming at it, else a shotgun turret whose spread reaches it
local function shooter(c, now)
    local spread
    for _, t in ipairs(loadedTurrets(now)) do
        if t.target == c.body then return t end
        if not spread and t.target and classOf(t) == M.SHOTGUN then
            local dx, dy = c.rec.x - t.cx, c.rec.y - t.cy
            if dx * dx + dy * dy <= t.r2 then spread = t end
        end
    end
    return spread
end

local function weaponOf(turret)
    if turret.kind == SNT.KIND_UNIVERSAL then
        local ok, full = pcall(function()
            local item = SNT.U.findWeapon(turret.obj:getContainer())
            return item and item:getFullType()
        end)
        if ok and full then return full end
    end
    return M.WEAPON[classOf(turret)]
end

local function deliver(c, damage, now)
    local turret = shooter(c, now)
    -- an instant kill is "health + 1"; a burst or several turrets can do more than one in a tick
    local instant = damage >= M.FULL
    if instant then c.body = newBody(c.rec) end
    if not turret then return end                       -- spikes
    if instant then
        countKill(turret, -1)                           -- the turret counted the first one, but it still lives
        local n = math.floor((damage + 0.5) / (M.FULL + 1))
        damage = math.max(0, damage - n * (M.FULL + 1)) + (turret.kc and turret.kc.dmgMax or 1)
    end
    local player = SNT.Server._nearestPlayer(c.rec.x, c.rec.y)
    if not player then return end
    c.turret, c.at = turret, now
    M.stats.hits = M.stats.hits + 1
    M.stats.damage = M.stats.damage + damage
    triggerEvent("OnClientCommand", M.MODULE, "hit", player,
        { i = c.id, a = -1, d = damage * M.HEALTH_FACTOR, p = -1, w = weaponOf(turret) })
end

local function collect(now)
    local Server = SNT.Server
    for i = 1, #active do
        local c = active[i]
        local hp = Server._pendingHp(c.body, now)
        local damage = c.before - hp
        if damage < 0 then damage = hp < M.FULL and M.FULL - hp or 0 end     -- the turrets' 3 s count began anew
        damage = damage + c.body.direct
        c.body.direct = 0
        if damage > 0 then deliver(c, damage, now) end
    end
end

local warned = false
local function guarded(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not warned then
        warned = true
        print(LOG .. "turrets and Resident Evil creatures: " .. tostring(err))
    end
    return ok
end

local function wrapList()
    local index = __classmetatables[IsoCell.class].__index
    if index.getZombieList == M.wrappedList then return end
    local original = index.getZombieList
    M.wrappedList = function(cell, ...)
        local list = original(cell, ...)
        if inject and list then return extended(list) end
        return list
    end
    index.getZombieList = M.wrappedList
end

-- the other devices of the mod run inside the same tick: they keep the plain list
local function wrapOthers(Server)
    M.others = M.others or {}
    for _, name in ipairs(M.OTHERS) do
        local original = Server[name]
        if type(original) == "function" and M.others[name] ~= original then
            M.others[name] = function(...)
                inject = false
                return original(...)
            end
            Server[name] = M.others[name]
        end
    end
end

function M.install()
    local SNT = _G.SNT
    local Server = type(SNT) == "table" and SNT.Server
    local entry = Server and SNT.Tick and SNT.Tick.byName and SNT.Tick.byName["turrets"]
    if not entry or type(entry.fn) ~= "function" then return false end
    if entry.fn == M.tick then return true end
    if type(Server._pendingHp) ~= "function" or type(Server._nearestPlayer) ~= "function"
        or type(Server.loadedObjects) ~= "function" or type(Server.getRec) ~= "function" then return false end
    local original = entry.fn
    wrapList()
    wrapOthers(Server)
    M.tick = function(now, ...)
        local t = getTimestampMs()
        if not guarded(refresh, t) or #active == 0 then return original(now, ...) end
        for i = 1, #active do active[i].before = Server._pendingHp(active[i].body, t) end
        inject = true
        local ok, err = pcall(original, now, ...)
        inject = false
        guarded(collect, t)
        if not ok then error(err, 0) end
    end
    entry.fn = M.tick
    return true
end

Events.OnServerStarted.Add(function()
    local mods = getActivatedMods()
    if not mods:contains("SentinelTurrets") or not mods:contains("ResidentEvilBOWs") then return end
    if M.install() then
        print(LOG .. "turrets shoot at Resident Evil creatures")
    else
        print(LOG .. "turrets and Resident Evil creatures NOT applied (SentinelTurrets changed)")
    end
end)