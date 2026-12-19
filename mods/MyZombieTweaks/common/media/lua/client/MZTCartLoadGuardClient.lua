-- MyZombieTweaks: shows the server's "cart too full to pick up" refusal (see server/MZTCartLoadGuard.lua).

local M = _G.MZTCartLoadGuardClient or {}
_G.MZTCartLoadGuardClient = M

local function whole(value)
    return string.format("%d", math.floor(tonumber(value) or 0))
end

local function kilobytes(value)
    return string.format("%d", math.ceil((tonumber(value) or 0) / 1000))
end

-- bytes / budget / remove are only sent when the cart is over the size budget; without them (too many items, or a
-- server that still sends the 0.3.31 message) the item-count text is shown
function M.show(player, count, limit, bytes, budget, remove)
    local text
    if tonumber(bytes) and tonumber(budget) then
        text = getText("IGUI_MZT_CartTooHeavy", kilobytes(bytes), kilobytes(budget), whole(remove), whole(count))
    else
        text = getText("IGUI_MZT_CartTooFull", whole(count), whole(limit))
    end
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
    M.show(getPlayer(), args.count, args.limit, args.bytes, args.budget, args.remove)
end

if Events and Events.OnServerCommand and not M.registered then
    M.registered = true
    Events.OnServerCommand.Add(onServerCommand)
end