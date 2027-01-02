--[[
MZTWaterTowers - the ladders of the water towers in Begonia Town and AnruisiTown lead onto the roof of the tank.

The maps stop the real ladder one level below the roof (the rest is only painted on the tank) and give the roof no floor, so
a climber hangs at the lower edge of the tank. Missing parts are added to the saved world once the tower is loaded: the last
piece of ladder, the metal panel behind it that the lower levels have too (it covers the painted ladder), an invisible floor
on the roof and low, nearly invisible rails where the picture has its railing. The gap at the ladder stays open. Everything is
saved with the map; what is there already is not added twice. The four towers at x 12494 are missing in the world saved in
2026 and only appear once that area is generated again.
]]--

if isClient() then return end

local PANEL = "industry_trucks_01_4"
local LADDER, FLOOR, RAIL_W, RAIL_N = "industry_railroad_05_20", "invisible_01_0", "walls_special_01_8", "walls_special_01_9"
local TANK, ROOF = "industry_02_121", 4 -- the tile of the tank behind the top of the ladder, and its level
-- x, y of the ladder; the middle of the tank is three squares to the west
local TOWERS = {
    { 11712, 7718 }, { 11762, 7602 }, -- Begonia Town
    { 12494, 11581 }, { 12494, 11589 }, { 12494, 11598 }, { 12494, 11606 }, { 12613, 11671 }, { 12613, 11682 }, { 12613, 11693 }, -- AnruisiTown
}

local function has(square, sprite)
    local objects = square:getObjects()
    for i = 0, objects:size() - 1 do
        local s = objects:get(i):getSprite()
        if s and s:getName() == sprite then return true end
    end
    return false
end

-- 1 if the piece was missing
local function put(x, y, z, sprite, index)
    local square = getCell():getGridSquare(x, y, z) or getCell():createNewGridSquare(x, y, z, true)
    if not square or has(square, sprite) then return 0 end
    square:transmitAddObjectToSquare(IsoObject.new(getCell(), square, sprite), index)
    return 1
end

-- the round roof: five by five squares without the corners
local function onRoof(dx, dy)
    dx, dy = math.abs(dx), math.abs(dy)
    return dx <= 2 and dy <= 2 and dx + dy < 4
end

-- true when nothing is left to do for this tower
local function repair(x, y)
    local cell, cx = getCell(), x - 3
    for _, dx in ipairs({ -3, 4 }) do
        for _, dy in ipairs({ -3, 3 }) do
            if not cell:getGridSquare(cx + dx, y + dy, 0) then return false end -- not loaded, or only a part of it
        end
    end
    local tank = cell:getGridSquare(x - 1, y, ROOF)
    if not tank or not has(tank, TANK) then
        print("[MyZombieTweaks] WARN water tower at " .. x .. "," .. y .. ": not there, the map changed; ladder left alone")
        return true
    end
    local added = put(x, y, ROOF - 1, PANEL, 0) + put(x, y, ROOF - 1, LADDER, -1)
    for dx = -2, 3 do
        for dy = -2, 3 do
            local here = onRoof(dx, dy)
            if here then added = added + put(cx + dx, y + dy, ROOF, FLOOR, 0) end
            if here ~= onRoof(dx - 1, dy) and not (dx == 3 and dy == 0) then added = added + put(cx + dx, y + dy, ROOF, RAIL_W, -1) end
            if here ~= onRoof(dx, dy - 1) then added = added + put(cx + dx, y + dy, ROOF, RAIL_N, -1) end
        end
    end
    if not cell:getGridSquare(x, y, ROOF) then cell:createNewGridSquare(x, y, ROOF, true) end -- needed to climb down
    if added > 0 then print("[MyZombieTweaks] water tower at " .. x .. "," .. y .. ": ladder leads to the roof (" .. added .. " pieces added)") end
    return true
end

local function check()
    for i = #TOWERS, 1, -1 do
        if repair(TOWERS[i][1], TOWERS[i][2]) then table.remove(TOWERS, i) end
    end
    if #TOWERS == 0 then Events.EveryOneMinute.Remove(check) end
end
Events.EveryOneMinute.Add(check)