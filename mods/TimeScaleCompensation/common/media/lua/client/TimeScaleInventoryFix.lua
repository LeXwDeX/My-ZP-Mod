if not isClient() then
    return
end

local pending = {}
local tick = 0
local listening = false
local SETTLE_TICKS = 12
local MAX_WAIT_TICKS = 24

local function refreshPage(page)
    if not page or not page:getIsVisible() then
        return
    end
    page:refreshBackpacks()
    if page.inventoryPane then
        page.inventoryPane:refreshContainer()
    end
end

local function refreshPlayer(playerNum, playerId)
    local player = getSpecificPlayer(playerNum)
    if player and player:getOnlineID() == playerId then
        refreshPage(getPlayerInventory(playerNum))
        refreshPage(getPlayerLoot(playerNum))
    end
end

local function onTick()
    tick = tick + 1
    local hasPending = false
    for playerNum, refresh in pairs(pending) do
        if tick >= refresh.settleAt or tick >= refresh.deadline then
            pending[playerNum] = nil
            refreshPlayer(playerNum, refresh.playerId)
        else
            hasPending = true
            if refresh.first then
                refresh.first = false
                refreshPlayer(playerNum, refresh.playerId)
            end
        end
    end
    if not hasPending then
        Events.OnTick.Remove(onTick)
        listening = false
        tick = 0
    end
end

Events.OnServerCommand.Add(function(module, command, args)
    if module ~= "TimeScaleCompensation" or command ~= "containerResync" or not args then
        return
    end

    for playerNum = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(playerNum)
        if player and player:getOnlineID() == args.playerId then
            local refresh = pending[playerNum]
            if not refresh or refresh.playerId ~= args.playerId then
                refresh = { playerId = args.playerId, first = true, deadline = tick + MAX_WAIT_TICKS }
                pending[playerNum] = refresh
            end
            -- Packets may still be in flight when the Lua command arrives.
            -- Do a next-tick redraw and another once the batch has settled.
            refresh.settleAt = tick + SETTLE_TICKS
            if not listening then
                listening = true
                Events.OnTick.Add(onTick)
            end
            return
        end
    end
end)
