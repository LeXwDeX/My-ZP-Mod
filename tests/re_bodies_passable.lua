-- Regression test for MZTREBodiesPassable: dead Resident Evil creatures do not push the player off.
local origNext = _G.next
_G.next = nil
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (expected=" .. tostring(b) .. ", actual=" .. tostring(a) .. ")") end end

local start, tick, active = nil, nil, true
Events = { OnGameStart = { Add = function(f) start = f end },
           OnTick = { Add = function(f) tick = f end, Remove = function(f) if tick == f then tick = nil end end } }
function getActivatedMods() return { contains = function(_, id) return active and id == "ResidentEvilBOWs" end } end
local now = 1000
function getTimestampMs() return now end

local function mover(name, x, y, dead)
    local o = { x = x, y = y, z = 0, dead = dead, solid = true }
    function o:getObjectName() return name end
    function o:isDead() return self.dead end
    function o:isSolid() return self.solid end
    function o:setSolid(v) self.solid = v end
    function o:getX() return self.x end
    function o:getY() return self.y end
    function o:getZ() return self.z end
    return o
end
local player = mover("Player", 10.4, 20.6, false)
local body, alive = mover("REZed", 11.2, 20.1, true), mover("REZed", 9.5, 20.5, false)
local far, zombie = mover("REZed", 30, 20, true), mover("Zombie", 10.2, 20.2, true)
local all = { player, body, alive, far, zombie }
function getCell()
    return { getGridSquare = function(_, x, y, z)
        if x == 8 then return nil end                   -- not loaded
        local l = {}
        for _, o in ipairs(all) do
            if math.floor(o.x) == x and math.floor(o.y) == y and o.z == z then l[#l + 1] = o end
        end
        return { getMovingObjects = function() return { size = function() return #l end, get = function(_, i) return l[i + 1] end } end }
    end }
end
function getNumActivePlayers() return 2 end
function getSpecificPlayer(i) return i == 0 and player or nil end

assert(loadfile("mods/MyZombieTweaks/common/media/lua/client/MZTREBodiesPassable.lua"))()
active = false; start(); eq(tick, nil, "not without the mod")
active = true; start(); tick()
eq(body.solid, false, "a dead creature lets the player pass")
eq(alive.solid, true, "a living one still blocks")
eq(zombie.solid, true, "nothing else is touched")
eq(far.solid, true, "only around the player")
far.x = 10; tick(); eq(far.solid, true, "not every tick")
now = now + 200; tick(); eq(far.solid, false, "found when the player is near")

_G.next = origNext
print("re_bodies_passable: OK")