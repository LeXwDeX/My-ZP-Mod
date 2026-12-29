-- Sable de Luz: keeps the server's copy of what the mod knows about a player up to date (client/MZTSableLuzForceData.lua),
-- so it is saved and the copies sent to the player are right.
Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= "MZTSableLuz" or command ~= "data" or not player or not args then return end
    local key, value = args.key, args.value
    if type(key) ~= "string" or not (string.find(key, "^SL_") or string.find(key, "^SableLuz")) then return end
    if key == "SableLuzFuerza" and (type(value) ~= "table" or type(value.nivel) ~= "number" or type(value.xp) ~= "number"
        or type(value.rangos) ~= "table") then return end
    player:getModData()[key] = value
end)
