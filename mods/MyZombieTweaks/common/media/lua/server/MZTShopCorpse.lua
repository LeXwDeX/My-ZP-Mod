-- An animal corpse made from its item type has no animal yet: every computer picks a random one when it receives the
-- item, so the player's shop window and the server would price different animals. Pick it here, before it is sent.
-- Railroader's train cars are "animals" to the game too; only one that can be butchered will do.
if not isServer() then return end

local CORPSE = "Base.CorpseAnimal"
local original = instanceItem
function instanceItem(what, ...)
    local item = original(what, ...)
    if what ~= CORPSE or not item or item:getModData().AnimalType then return item end
    for _ = 1, 50 do
        local ok, err = pcall(function() item:createAndStoreDefaultDeadBody(nil) end)
        if not ok then
            print("[MyZombieTweaks] no animal for a corpse: " .. tostring(err))
            return item
        end
        if item:getModData().parts then return item end
        item = original(what, ...)
    end
    return item
end
