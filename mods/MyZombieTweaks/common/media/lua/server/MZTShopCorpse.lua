-- An animal corpse made from its item type has no animal yet: every computer picks a random one when it receives the
-- item, so the player's shop window and the server would price different animals. Pick it here, before it is sent.
if not isServer() then return end

local CORPSE = "Base.CorpseAnimal"
local original = instanceItem
function instanceItem(what, ...)
    local item = original(what, ...)
    if what == CORPSE and item and not item:getModData().AnimalType then
        local ok, err = pcall(function() item:createAndStoreDefaultDeadBody(nil) end)
        if not ok then print("[MyZombieTweaks] no animal for a corpse: " .. tostring(err)) end
    end
    return item
end
