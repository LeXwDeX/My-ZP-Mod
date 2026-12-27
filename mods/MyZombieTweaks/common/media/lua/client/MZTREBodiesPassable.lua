--[[
MZTREBodiesPassable - Resident Evil BOWs (Workshop 3860548217, ResidentEvilBOWs): a dead
creature no longer blocks the way.

Why: the mod keeps a dead creature in the world as the same moving object. When it dies it
switches collision off, but not IsoMovingObject.solid, and it never counts as lying on the
floor. The game's separate() - which keeps characters from standing inside each other -
asks exactly those two (isSolidForSeparate), so it kept pushing the player off the body,
and running into it could make the player stumble.

How: the squares around each local player are looked at a few times a second; a dead
creature found there is made not solid. That flag is only used to keep characters apart:
the body stays visible and "Remove body" still finds it. Living creatures are left alone.
]]--

local M = _G.MZTREBodiesPassable or {}
_G.MZTREBodiesPassable = M

M.NAME = "REZed"        -- what the mod's creatures answer to getObjectName()
M.REACH = 2             -- squares around the player
M.EVERY_MS = 150

local function free(o)
    if o:getObjectName() == M.NAME and o:isDead() and o:isSolid() then
        o:setSolid(false)
        return true
    end
    return false
end

function M.around(player)
    local cell = getCell()
    if not cell or not player then return 0 end
    local px, py, pz = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    local n = 0
    for x = px - M.REACH, px + M.REACH do
        for y = py - M.REACH, py + M.REACH do
            local sq = cell:getGridSquare(x, y, pz)
            local list = sq and sq:getMovingObjects()
            for i = 0, (list and list:size() or 0) - 1 do
                local o = list:get(i)
                if o and free(o) then n = n + 1 end
            end
        end
    end
    return n
end

local nextAt = 0
function M.tick()
    local now = getTimestampMs()
    if now < nextAt then return end
    nextAt = now + M.EVERY_MS
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and not player:isDead() then M.around(player) end
    end
end

Events.OnGameStart.Add(function()
    if not getActivatedMods():contains("ResidentEvilBOWs") and not _G.REBows_bodyAt then return end
    Events.OnTick.Remove(M.tick)
    Events.OnTick.Add(M.tick)
end)