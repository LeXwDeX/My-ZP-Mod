-- An item could not be taken in hand again once the player's own game had dropped it from the hands without telling the
-- server (the thrown lightsaber of Sable de Luz does): the server still sees it in the hand, ISEquipWeaponAction ends as
-- "already equipped", and nothing is sent back. Here the server then sends what the player holds.
if not isServer() then return end

require "TimedActions/ISEquipWeaponAction"

local complete = ISEquipWeaponAction.complete
function ISEquipWeaponAction:complete(...)
    if self.item and self:isAlreadyEquipped(self.item) then
        sendEquip(self.character)
        return true
    end
    return complete(self, ...)
end