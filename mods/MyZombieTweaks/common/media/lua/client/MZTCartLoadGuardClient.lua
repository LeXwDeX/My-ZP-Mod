-- MyZombieTweaks: shows the server's "cart too full to pick up" refusal (see server/MZTCartLoadGuard.lua).

local M = _G.MZTCartLoadGuardClient or {}
_G.MZTCartLoadGuardClient = M

function M.show(player, count, limit)
    local text = getText("IGUI_MZT_CartTooFull", string.format("%d", tonumber(count) or 0), string.format("%d", tonumber(limit) or 0))
    if HaloTextHelper and HaloTextHelper.addBadText and player then
        HaloTextHelper.addBadText(player, text)
    elseif player and player.Say then
        player:Say(text)
    end
end

local function onServerCommand(module, command, args)
    if module ~= "MyZombieTweaks" or command ~= "cartTooFull" or type(args) ~= "table" then
        return
    end
    M.show(getPlayer(), args.count, args.limit)
end

if Events and Events.OnServerCommand and not M.registered then
    M.registered = true
    Events.OnServerCommand.Add(onServerCommand)
end