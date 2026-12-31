-- Zamazon parcels land only where the player can walk (server/MZTParcelReach.lua).
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end
local grid, walls
local function key(x, y, z) return x .. "," .. y .. "," .. z end
local function edge(a, b)
    if a.x > b.x or a.y > b.y then a, b = b, a end
    return key(a.x, a.y, a.z) .. "|" .. key(b.x, b.y, b.z)
end
local Sq = {}
Sq.__index = Sq
function Sq:getX() return self.x end
function Sq:getY() return self.y end
function Sq:getZ() return self.z end
function Sq:TreatAsSolidFloor() return true end
function Sq:isSolid() return false end
function Sq:isSolidTrans() return self.solid == true end
function Sq:isOutside() return self.out == true end
function Sq:isFree() return not self.solid end
function Sq:isVehicleIntersecting() return false end
IsoFlagType = { HoppableN = "N", HoppableW = "W" }
for method, kinds in pairs({ isWallTo = "wall fence fenced", isDoorTo = "door", isWindowTo = "window" }) do
    Sq[method] = function(self, other) local k = walls[edge(self, other)]; return k ~= nil and kinds:find(k, 1, true) ~= nil end
end
function Sq:isHoppableTo() error("also true for windows in the game: not to be used") end
-- the game keeps the fence flag on the southern / eastern square of the edge, and drops it when a wall is built there
function Sq:has(flag)
    local other = flag == "N" and { x = self.x, y = self.y - 1, z = self.z } or { x = self.x - 1, y = self.y, z = self.z }
    return walls[edge(self, other)] == "fence"
end
function getCell() return { getGridSquare = function(_, x, y, z) return grid[key(x, y, z)] end } end
local function sq(x, y, z) return grid[key(x, y, z or 0)] end
-- a wall of `kind` around the rectangle x1..x2, y1..y2
local function box(x1, y1, x2, y2, kind)
    for x = x1, x2 do
        walls[edge({ x = x, y = y1 - 1, z = 0 }, { x = x, y = y1, z = 0 })] = kind
        walls[edge({ x = x, y = y2, z = 0 }, { x = x, y = y2 + 1, z = 0 })] = kind
    end
    for y = y1, y2 do
        walls[edge({ x = x1 - 1, y = y, z = 0 }, { x = x1, y = y, z = 0 })] = kind
        walls[edge({ x = x2, y = y, z = 0 }, { x = x2 + 1, y = y, z = 0 })] = kind
    end
end
local function world()
    grid, walls = {}, {}
    for z = 0, 1 do for x = 0, 40 do for y = 0, 40 do grid[key(x, y, z)] = setmetatable({ x = x, y = y, z = z, out = true }, Sq) end end end
end
local function player(at) return { getCurrentSquare = function() return at end } end

assert(loadfile("mods/MyZombieTweaks/common/media/lua/server/MZTParcelReach.lua"))()
local R = MZTParcelReach

-- the squares around a drop point stop at walls, windows and doors
world(); box(20, 20, 21, 25, "wall")
local near = R.around(sq(20, 20), 3)
eq(near[sq(21, 23)], true, "same side"); eq(near[sq(19, 20)], nil, "behind the west wall"); eq(near[sq(20, 19)], nil, "behind the north wall")
eq(near[sq(21, 24)], nil, "outside the radius")
for _, kind in ipairs({ "door", "window", "fenced" }) do   -- fenced: a wall built on a fence
    world(); box(20, 20, 21, 25, kind); eq(R.around(sq(20, 20), 3)[sq(19, 20)], nil, kind)
end
world(); box(20, 20, 21, 25, "fence"); eq(R.around(sq(20, 20), 3)[sq(19, 20)], true, "a low fence can be climbed")
eq(R.around(sq(20, 20), 3)[sq(20, 19)], true, "north fence"); eq(R.around(sq(21, 25), 3)[sq(22, 25)], true, "east fence"); eq(R.around(sq(20, 25), 3)[sq(20, 26)], true, "south fence")

-- the drop point: kept when it can be reached
world(); eq(R.center(player(sq(10, 10)), sq(12, 10)), sq(12, 10), "open ground")
box(10, 10, 12, 12, "wall"); walls[edge(sq(12, 11), sq(13, 11))] = "door"
for x = 10, 12 do for y = 10, 12 do sq(x, y).out = false end end
eq(R.center(player(sq(10, 10)), sq(9, 10)), sq(9, 10), "round the house through the door")
-- a closed gap in the wall: the nearest open-air square outside the door instead
box(9, 10, 9, 10, "wall")
eq(R.center(player(sq(10, 10)), sq(9, 10)), sq(13, 11), "never the gap")
box(9, 10, 9, 10, "wall"); walls[edge(sq(9, 10), sq(8, 10))] = "window"
eq(R.center(player(sq(10, 10)), sq(9, 10)), sq(13, 11), "a gap with a window is still closed")
-- no way out at all: at the player's feet
box(10, 10, 12, 12, "wall"); eq(R.center(player(sq(10, 10)), sq(20, 10)), sq(10, 10), "locked in")
-- furniture is no path
world(); for y = 0, 40 do sq(15, y).solid = true end
eq(R.center(player(sq(10, 10)), sq(16, 10)) ~= sq(16, 10), true, "behind furniture")
-- another floor: open ground is fine, a gap is not
world(); eq(R.center(player(sq(10, 10, 1)), sq(12, 10)), sq(12, 10), "upstairs, open ground")
box(12, 10, 12, 10, "wall"); eq(R.center(player(sq(10, 10, 1)), sq(12, 10)), sq(10, 10, 1), "upstairs, gap")
eq(R.center(player(nil), sq(12, 10)), sq(12, 10), "player not in the world")
eq(R.center(player(sq(1, 1)), sq(40, 40)), sq(40, 40), "far away: left alone")
print("parcel_reach: OK")
