-- Sable de Luz: keeps the server's copy of a player's Force data up to date (client/MZTSableLuzForceData.lua), so it is
-- saved and the copies sent to the player are right.
Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= "MZTSableLuz" or command ~= "force" or not player or not args then return end
    local d = args.data
    if type(d) ~= "table" or type(d.nivel) ~= "number" or type(d.xp) ~= "number" or type(d.rangos) ~= "table" then return end
    player:getModData().SableLuzFuerza = d
end)
