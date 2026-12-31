--[[
Zamazon parcels must land where the player can walk. The shop's delivery code only looked for free squares near the
drop point, so a parcel could end up behind a wall. Called by server/Zamazon_SrvDelivery.lua (our own copy of the shop).
]]
MZTParcelReach = MZTParcelReach or {}

local STEPS = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
local WALK = 25     -- the shop looks up to 20 squares around the player for a drop point
local POCKET = 12   -- a closed space this small on another floor is no place for a parcel

-- Low fences can be climbed. The flag comes from the square: isHoppableTo() is also true for every window with glass, and
-- for a fence with a wall built on it. The edge between two squares belongs to the southern or eastern one.
local function canStep(a, b, doors)
    if b:isDoorTo(a) then return doors end
    if b:isWindowTo(a) then return false end
    local owner = (b:getX() > a:getX() or b:getY() > a:getY()) and b or a
    return owner:has(a:getX() == b:getX() and IsoFlagType.HoppableN or IsoFlagType.HoppableW) or not a:isWallTo(b)
end

-- Squares within `radius` of `from` that can be walked to, as a set and as a list, nearest first. Stops at `target`.
local function walk(from, radius, doors, target)
    local cell, set, list = getCell(), { [from] = true }, { from }
    local x0, y0, z = from:getX(), from:getY(), from:getZ()
    local i = 1
    while list[i] and not (target and set[target]) do
        local sq = list[i]
        i = i + 1
        for _, d in ipairs(STEPS) do
            local x, y = sq:getX() + d[1], sq:getY() + d[2]
            if math.abs(x - x0) <= radius and math.abs(y - y0) <= radius then
                local to = cell:getGridSquare(x, y, z)
                if to and not set[to] and to:TreatAsSolidFloor() and not to:isSolid() and not to:isSolidTrans() and canStep(sq, to, doors) then
                    set[to] = true
                    list[#list + 1] = to
                end
            end
        end
    end
    return set, list
end

function MZTParcelReach.around(center, radius)
    return (walk(center, radius, false))
end

-- The drop point, or a better one when the player cannot walk there: the nearest open-air square they can reach, else their own.
function MZTParcelReach.center(player, center)
    local own = player:getCurrentSquare()
    if not own or own == center then return center end
    if own:getZ() ~= center:getZ() then
        local _, list = walk(center, 5, true)
        return #list < POCKET and own or center
    end
    if math.abs(own:getX() - center:getX()) > WALK or math.abs(own:getY() - center:getY()) > WALK then return center end
    local set, list = walk(own, WALK, true, center)
    if set[center] then return center end
    for _, sq in ipairs(list) do
        if sq ~= own and sq:isOutside() and sq:isFree(false) and not sq:isVehicleIntersecting() then return sq end
    end
    return own
end
