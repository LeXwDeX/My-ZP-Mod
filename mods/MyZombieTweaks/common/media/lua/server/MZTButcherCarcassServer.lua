-- Meat Expansion's server code (MEH_Multiplayer.lua) calls carcass:transmitModData() after each portion. Items have no such
-- function, only world objects do, so every portion ended in an error and the player never got the result (butchering
-- experience, portions left). Give items one that does nothing: the result message carries the count
-- (client/MZTButcherCarcassFix.lua).
if not isServer() then return end

Events.OnServerStarted.Add(function()
    if not MeatExpansionHunting then return end
    for fullType in pairs(MeatExpansionHunting.Carcasses) do
        local item = instanceItem(fullType)
        if item and not item.transmitModData then
            for _, class in ipairs({ InventoryItem, ComboItem }) do
                local meta = __classmetatables[class.class]
                if meta and not meta.__index.transmitModData then meta.__index.transmitModData = function() end end
            end
            print("[MyZombieTweaks] butchering a carcass: " .. (item.transmitModData and "ready" or "FAILED, items take no new function"))
        end
        return
    end
end)
