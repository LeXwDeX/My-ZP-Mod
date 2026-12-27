--[[
MZTSixthSenseDraggedCorpse - Sixth Sense (workshop 2863908612, mod id SixthSenseMoodle)
does not sense the corpse the player is dragging.

Symptom: while dragging a zombie corpse the Sixth Sense moodle shows its strongest level
("someone is less than 0.2 m from me").

Cause: in Build 42 a dragged corpse is an IsoZombie with reanimatedForGrappleOnly = true
(see shared/MZTDraggedCorpse.lua). SixthSense.SquareUpdate walks the moving objects of the
squares around the player and asks SixthSense.getDistance for every IsoZombie it finds, so the
corpse at the player's feet is the nearest "zombie". It reads the squares through
IsoGridSquare.getMovingObjects, which MZTDraggedCorpse deliberately leaves alone.

Fix: SixthSense.getDistance answers 1000 (the mod's own "nothing found" distance) for a dragged
corpse; every other target keeps the upstream answer. SquareUpdate looks getDistance up in the
SixthSense table on every call, so wrapping the table entry is enough. No workshop file is
changed; without Sixth Sense nothing is done.
]]--

if not MZT_SIXTH_SENSE then return end -- shared/MZTSixthSenseSwitch.lua
if isServer and isServer() then
    return
end

if _G.MZTSixthSenseDraggedCorpse then
    return _G.MZTSixthSenseDraggedCorpse
end

local M = {}
_G.MZTSixthSenseDraggedCorpse = M
M.VERSION = (_G.MZTCombatTuning and _G.MZTCombatTuning.VERSION) or "unknown"
M.installed = false
M.FAR = 1000

local function isDragged(target)
    local shared = _G.MZTDraggedCorpse
    if type(shared) == "table" and type(shared.isDragged) == "function" then
        return shared.isDragged(target)
    end
    return false
end

local function install()
    local ss = _G.SixthSense
    if type(ss) ~= "table" or type(ss.getDistance) ~= "function" then return false end
    if ss.getDistance == M.wrapped then
        M.installed = true
        return true
    end
    local original = ss.getDistance
    local function getDistance(ownPlayer, target)
        if isDragged(target) then return M.FAR end
        return original(ownPlayer, target)
    end
    M.original = original
    M.wrapped = getDistance
    ss.getDistance = getDistance
    if not M.installed then
        print("[MyZombieTweaks] SixthSense: a dragged corpse is not sensed (SixthSense.getDistance)")
    end
    M.installed = true
    return true
end
M.install = install

install()
if Events and Events.OnGameStart and Events.OnGameStart.Add then
    Events.OnGameStart.Add(install)
end

return M
