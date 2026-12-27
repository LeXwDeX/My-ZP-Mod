--[[
MZTStrayNoiseMaker - removes one placed noise maker that its owner cannot see any more and asked
to have deleted (2026-12-27): item 186181930 on square 12216,11569,0. Nothing else is touched.
Delete this file in a later version, once the object is gone from the save.
]]--

if not isServer() then return end

local X, Y, Z, ITEM_ID = 12216, 11569, 0, 186181930

local function check()
    local sq = getCell():getGridSquare(X, Y, Z)
    if not sq then return end -- nobody near
    local objects = sq:getObjects()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        local item = instanceof(object, "IsoTrap") and object:getItem()
        if item and item:getID() == ITEM_ID then
            sq:transmitRemoveItemFromSquare(object)
            print("[MyZombieTweaks] stray noise maker removed")
            break
        end
    end
    Events.EveryOneMinute.Remove(check)
end
Events.EveryOneMinute.Add(check)
