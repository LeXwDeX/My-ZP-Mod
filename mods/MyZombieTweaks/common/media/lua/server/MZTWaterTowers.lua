--[[
MZTWaterTowers - the ladders painted on the big round water tanks can be climbed, up to the roof and down again.

On this tank (industry_02_86) the ladder is a part of the wall's picture, and its roof has no floor. Every tank of this kind
gets what is missing once it is loaded: a ladder, an invisible floor on the roof and low, nearly invisible rails where the
picture has its railing. The gap at the ladder stays open.
  - Nothing but the painted ladder (the game's own map): an invisible ladder in front of it, from the ground to the roof.
  - A real ladder leads up to the tank (the towers in Begonia Town and AnruisiTown): it is continued, with the metal panel
    behind it that the lower levels have too. The panel covers the painted ladder, which does not line up with the real one.
  - The way up is blocked: left alone. The places in COVER get the panel, so that no ladder is seen where none can be climbed.
Everything is saved with the map; what is there already is not added twice.
]]--

if isClient() then return end

local PAINTED, ROOF = "industry_02_86", "industry_02_121" -- the wall with the ladder, and the roof tile right above it
local LADDER, PANEL = "industry_railroad_05_20", "industry_trucks_01_4"
local FLOOR, RAIL_W, RAIL_N = "invisible_01_0", "walls_special_01_8", "walls_special_01_9"
local COVER = {
    ["631,9390"] = true, -- a catwalk runs across the top of the ladder
    ["15165,329"] = true, -- a single piece of wall without a tank
}

local function has(x, y, z, sprite)
    local square = getCell():getGridSquare(x, y, z)
    if not square then return false end
    local objects = square:getObjects()
    for i = 0, objects:size() - 1 do
        local s = objects:get(i):getSprite()
        if s and s:getName() == sprite then return true end
    end
    return false
end

-- 1 if the piece was missing
local function put(x, y, z, sprite, index)
    if has(x, y, z, sprite) then return 0 end
    local square = getCell():getGridSquare(x, y, z) or getCell():createNewGridSquare(x, y, z, true)
    if not square then return 0 end
    square:transmitAddObjectToSquare(IsoObject.new(getCell(), square, sprite), index)
    return 1
end

-- x, y: the squares in front of the ladder, from the ground (bottom) to below the roof (top)
local function addLadder(x, y, bottom, top)
    local cell, added = getCell(), 0
    if has(x, y, bottom - 1, LADDER) then
        for z = bottom, top do added = added + put(x, y, z, PANEL, 0) + put(x, y, z, LADDER, -1) end
        return added
    end
    local ground = cell:getGridSquare(x, y, bottom)
    if not ground or not ground:TreatAsSolidFloor() then return nil end
    for z = bottom + 1, top + 1 do
        local square = cell:getGridSquare(x, y, z)
        if square and square:TreatAsSolidFloor() then return nil end
    end
    for z = bottom, top do
        local square = cell:getGridSquare(x, y, z)
        if not square or not square:getLadder() then added = added + put(x, y, z, MZT_HIDDEN_LADDER, -1) end
    end
    return added
end

-- the round roof: five by five squares without the corners
local function onRoof(dx, dy)
    dx, dy = math.abs(dx), math.abs(dy)
    return dx <= 2 and dy <= 2 and dx + dy < 4
end

local function addRoof(cx, cy, z)
    local added = 0
    for dx = -2, 3 do
        for dy = -2, 3 do
            local here = onRoof(dx, dy)
            if here then added = added + put(cx + dx, cy + dy, z, FLOOR, 0) end
            if here ~= onRoof(dx - 1, dy) and not (dx == 3 and dy == 0) then added = added + put(cx + dx, cy + dy, z, RAIL_W, -1) end
            if here ~= onRoof(dx, dy - 1) then added = added + put(cx + dx, cy + dy, z, RAIL_N, -1) end
        end
    end
    return added
end

-- x, y, z: a wall piece with the painted ladder. First result: nothing is left to do for it; second: something was added
local function repair(x, y, z)
    local cell, cx = getCell(), x - 2
    if not has(x, y, z, PAINTED) then return true end -- unloaded (it reports again when it is back) or gone
    local added
    if COVER[x .. "," .. y] then
        if not cell:getGridSquare(x + 1, y, z) then return false end
        added = put(x + 1, y, z, PANEL, -1)
    else
        if not has(x, y, z + 1, ROOF) then return true end -- a lower piece, the topmost one does it all
        for _, dx in ipairs({ -3, 4 }) do
            for _, dy in ipairs({ -3, 3 }) do
                if not cell:getGridSquare(cx + dx, y + dy, 0) then return false end -- only a part of the tank is loaded
            end
        end
        local bottom = z
        while has(x, y, bottom - 1, PAINTED) do bottom = bottom - 1 end
        added = addLadder(x + 1, y, bottom, z)
        if not added then return true end
        added = added + addRoof(cx, y, z + 1)
        if not cell:getGridSquare(x + 1, y, z + 1) then cell:createNewGridSquare(x + 1, y, z + 1, true) end -- needed to climb down
    end
    if added > 0 then print("[MyZombieTweaks] water tank ladder at " .. (x + 1) .. "," .. y .. ": " .. added .. " pieces added") end
    return true, added > 0
end

local found = {}
MapObjects.OnLoadWithSprite(PAINTED, function(object)
    local square = object:getSquare()
    table.insert(found, { square:getX(), square:getY(), square:getZ() })
end, 5)

Events.EveryOneMinute.Add(function()
    for _ = 1, #found do
        local p = table.remove(found, 1)
        local done, added = repair(p[1], p[2], p[3])
        if not done then table.insert(found, p) end
        if added then return end -- one tank a minute, there are groups of twelve
    end
end)