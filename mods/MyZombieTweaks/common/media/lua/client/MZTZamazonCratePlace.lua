--[[
MZTZamazonCratePlace - Zamazon Trading: loot boxes and storage crates can be put down in multiplayer.

Why: "Place crate" shows the ghost through ZamazonCrateCursor, an ISBuildingObject. That
class does not set skipBuildAction, so ISBuildingObject:tryBuild queues an ISBuildAction.
In multiplayer that action builds on the server, and the server has no ZamazonCrateCursor
(the class is made in a client file), so ZamazonCrateCursor:create - the one that sends
"placeCrate" - never ran: the character went through the motion and nothing was put down.
The shop's own flare and decoy cursors do set skipBuildAction.

How: every cursor made by ZamazonCrateCursor:new gets skipBuildAction, so tryBuild calls
create at once. create walks to the square itself and queues the placing; skipWalk2 keeps
tryBuild from walking first, which would clear the queued transfer out of the bag.
The transfer out of a bag replaces the item object on the client (same id), and only queued
actions are told; the cursor therefore looks its crate up again by id when it is clicked.
The server still checks distance, free square, safehouse and ownership.
]]--

local M = _G.MZTZamazonCratePlace or {}
_G.MZTZamazonCratePlace = M

function M.install()
    local class = _G.ZamazonCrateCursor
    if type(class) ~= "table" or type(class.new) ~= "function" then return false end
    if class.new == M.wrapped then return true end
    local original = class.new
    M.wrapped = function(self, ...)
        local cursor = original(self, ...)
        if cursor then
            cursor.skipBuildAction = true
            cursor.skipWalk2 = true
        end
        return cursor
    end
    class.new = M.wrapped
    local create = class.create
    class.create = function(self, ...)
        local item = self.crateItem and self.character:getInventory():getItemWithIDRecursiv(self.crateItem:getID())
        if item then self.crateItem = item end
        return create(self, ...)
    end
    return true
end

-- The shop makes the class in its own OnGameStart handler, whose order against this one is not
-- fixed (and again for every game that is started): the first tick comes after all of them.
local function firstTick()
    Events.OnTick.Remove(firstTick)
    M.install()
end
Events.OnGameStart.Add(function()
    M.install()
    Events.OnTick.Add(firstTick)
end)