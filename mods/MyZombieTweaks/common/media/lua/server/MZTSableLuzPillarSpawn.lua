-- Sable de Luz (mod id sableluz): the obelisk and the other pillars could not be seen in multiplayer. They are vehicles
-- and the mod puts them down on the player's own computer; there the game drops the vehicle without a word
-- (IsoChunk.doSpawnedVehiclesInInvalidPosition finds no square on a client). The server puts them down here when a
-- player who is near asks (client/MZTSableLuzPillars.lua); it saves them and shows them to everybody.
if not isServer() then return end

local SCRIPT = { guardian = "Base.SableLuz_Pilar_Guardian", roto = "Base.SableLuz_Pilar_Roto", obelisco = "Base.SableLuz_Pilar_Obelisco" }
local NEAR = 60         -- the mod puts a pillar down from 45 squares
local LOG = "[MyZombieTweaks] pillar "

local function standing(script, x, y)
    for dx = -3, 3 do
        for dy = -3, 3 do
            local sq = getCell():getGridSquare(x + dx, y + dy, 0)
            local v = sq and sq:getVehicleContainer()
            if v and v:getScriptName() == script then return true end
        end
    end
    return false
end

-- its front to the camera, as the mod does
local function face(v)
    local best, angle = -2, 0
    for g = 0, 345, 15 do
        v:setAngles(0, g, 0)
        local f = v:getForwardVector(Vector3f.new())
        local d = f:x() + f:z()
        if d > best then best, angle = d, g end
    end
    v:setAngles(0, angle, 0)
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= "MZTSableLuz" or command ~= "pillar" or not player or type(args) ~= "table" then return end
    local script, x, y = SCRIPT[args.key], tonumber(args.x), tonumber(args.y)
    if not script or not x or not y then return end
    x, y = math.floor(x), math.floor(y)
    if math.abs(player:getX() - x) > NEAR or math.abs(player:getY() - y) > NEAR then return end
    local sq = getCell():getGridSquare(x, y, 0)
    if not sq or standing(script, x, y) then return end
    local where = args.key .. " at " .. x .. "," .. y
    if sq:getVehicleContainer() or not sq:isOutside() then print(LOG .. where .. ": no room") return end
    local v = addVehicleDebug(script, IsoDirections.S, nil, sq)
    -- a vehicle comes back even when it was not put into the world; only then it has no square
    if not v or not v:getSquare() then print(LOG .. where .. ": the game refused it") return end
    v:setSkinIndex(0)
    face(v)
    print(LOG .. where .. " put down")
end)