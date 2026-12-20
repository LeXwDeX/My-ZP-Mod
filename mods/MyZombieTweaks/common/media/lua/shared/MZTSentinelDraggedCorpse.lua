--[[
MZTSentinelDraggedCorpse - Junkyard Sentinel (Workshop 3810406718, mod id
SentinelTurrets): turrets, mortars, springs, tesla towers and drones leave a
corpse alone while a player drags it.

Why: in Build 42 a corpse that is being dragged (picked up with the grapple
animation, also by the Area Tasks "move corpses" job) is an IsoZombie with
reanimatedForGrappleOnly = true. It is in the cell's zombie list, not dead and
upright, so the turret code takes it for a living zombie, aims at it and
shoots it. The shots break the drag and Area Tasks stops with "destination
unreachable while dragging".

How: SNT already spares "NPC" zombie bodies of other mods. Its server code asks
SNT.NPC.isNpc(zed) and, for an NPC, SNT.NPC.hostile(zed, player) (default
turret stance: spare every NPC that is not hostile); the mortar, spring, tesla
and drone code reuse the same Server._spared. This patch wraps those two
functions: a dragged corpse counts as an NPC that is not hostile.

Since 0.3.40 shared/MZTDraggedCorpse.lua takes dragged corpses out of
cell:getZombieList() for every Lua caller, which is where turrets, mortars, spikes,
springs, tesla towers, drones and sensors find their zombies; that also covers a
turret whose "NPC stance" is "shoot every NPC" (rec.npc == 1, decided before isNpc
is asked) and the spike barricade (no NPC check at all). This patch stays as the
second line: a zombie object reached some other way (a square's moving objects)
is still spared. Sensors keep their own answer to isNpc (SNS.isNpc is pointed at
the original SNT.NPC.isNpc).

Lives in shared/ because turret targeting runs on the server (and in single
player, where server and client are one).
]]--

local MARK_IS = "mztDraggedIsNpc"
local MARK_HOSTILE = "mztDraggedHostile"
local MARK_SNS = "mztDraggedSensor"

local function isDragged(zed)
    if zed == nil or zed == false then return false end
    local fn = zed.isReanimatedForGrappleOnly
    if type(fn) ~= "function" then return false end
    local ok, value = pcall(fn, zed)
    return ok and value == true
end

local function wrapIsNpc(npc)
    if type(npc.isNpc) ~= "function" then return false end
    if npc.isNpc == npc[MARK_IS] then return true end
    local original = npc.isNpc
    local function isNpc(zed)
        if isDragged(zed) then return true end
        return original(zed)
    end
    npc[MARK_IS] = isNpc
    npc.originalIsNpc = original
    npc.isNpc = isNpc
    return true
end

local function wrapHostile(npc)
    if type(npc.hostile) ~= "function" then return false end
    if npc.hostile == npc[MARK_HOSTILE] then return true end
    local original = npc.hostile
    local function hostile(zed, player)
        if isDragged(zed) then return false end
        return original(zed, player)
    end
    npc[MARK_HOSTILE] = hostile
    npc.hostile = hostile
    return true
end

-- Sensors ask SNT.NPC.isNpc too; give them the original answer back.
local function keepSensorsOriginal(npc)
    if type(SNS) ~= "table" or type(SNS.isNpc) ~= "function" then return end
    if SNS.isNpc == SNS[MARK_SNS] then return end
    local original = npc.originalIsNpc
    if type(original) ~= "function" then return end
    local function isNpc(zed)
        if not zed then return false end
        return original(zed)
    end
    SNS[MARK_SNS] = isNpc
    SNS.isNpc = isNpc
end

local logged = false
local warned = false

local function install()
    local npc = type(SNT) == "table" and SNT.NPC or nil
    if type(npc) ~= "table" then return false end
    local isOk = wrapIsNpc(npc)
    local hostileOk = wrapHostile(npc)
    if not (isOk and hostileOk) then return false end
    keepSensorsOriginal(npc)
    if not logged then
        logged = true
        print("[MyZombieTweaks] SentinelTurrets: dragged corpses are not turret targets (SNT.NPC.isNpc, hostile)")
    end
    return true
end

local function onBoot()
    install()
end

-- SentinelTurrets is loaded by now: an NPC table that is still not patchable
-- means the upstream layout changed, so say it once instead of failing silently.
local function onReady()
    if not install() and not warned and type(SNT) == "table" then
        warned = true
        print("[MyZombieTweaks] SentinelTurrets dragged-corpse guard NOT applied (SNT.NPC.isNpc / hostile missing)")
    end
end

-- registered even when installed already: SNS (sensors) may load after SNT.NPC, install() is idempotent
install()
if Events then
    if Events.OnGameBoot and Events.OnGameBoot.Add then Events.OnGameBoot.Add(onBoot) end
    if Events.OnGameStart and Events.OnGameStart.Add then Events.OnGameStart.Add(onReady) end
    if Events.OnServerStarted and Events.OnServerStarted.Add then Events.OnServerStarted.Add(onReady) end
end
