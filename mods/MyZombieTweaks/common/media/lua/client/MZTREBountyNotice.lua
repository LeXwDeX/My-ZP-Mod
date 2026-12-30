-- "Bounty +$100" over the player's head when the server pays for a Resident Evil creature (server/MZTREBounty.lua).
if isServer() then return end

Events.OnServerCommand.Add(function(module, command, args)
    if module ~= "MyZombieTweaks" or command ~= "reBounty" or not args or not args.n then return end
    local player = getSpecificPlayer(0)
    if player then HaloTextHelper.addGoodText(player, getText("IGUI_MZT_REBounty", tostring(math.floor(args.n)))) end
end)