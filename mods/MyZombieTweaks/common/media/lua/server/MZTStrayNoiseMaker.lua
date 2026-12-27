--[[
MZTStrayNoiseMaker - removes one placed noise maker that its owner cannot find any more and asked
to have deleted (2026-12-27): item 1869180905, somewhere in the 8x8 squares from 12216,11568.
Nothing else is touched. (The first one, item 186181930, went with 0.3.75.)
Delete this file in a later version, once the object is gone from the save.
]]--

if not isServer() then return end

local X, Y, SIZE, TOP, ITEM_ID = 12216, 11568, 8, 7, 1869180905

local function removeFrom(sq)
    local objects = sq:getObjects()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        local item = instanceof(object, "IsoTrap") and object:getItem()
        if item and item:getID() == ITEM_ID then
            sq:transmitRemoveItemFromSquare(object)
            print("[MyZombieTweaks] stray noise maker removed at " .. sq:getX() .. "," .. sq:getY() .. "," .. sq:getZ())
            return true
        end
    end
end

local function check()
    local cell = getCell()
    if not cell:getGridSquare(X, Y, 0) then return end -- nobody near
    Events.EveryOneMinute.Remove(check)
    for z = 0, TOP do
        for x = X, X + SIZE - 1 do
            for y = Y, Y + SIZE - 1 do
                local sq = cell:getGridSquare(x, y, z)
                if sq and removeFrom(sq) then return end
            end
        end
    end
end
Events.EveryOneMinute.Add(check)
