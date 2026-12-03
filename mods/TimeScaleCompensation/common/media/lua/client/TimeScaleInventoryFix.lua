if not isClient() then
    return
end

local pending = {}
local tick = 0
local listening = false
local SETTLE_TICKS = 12
local MAX_WAIT_TICKS = 24

local function refreshPage(page, force)
    if not page or not page:getIsVisible() then
        return
    end
    -- Full server resend only when the server is unsure about the result;
    -- ordinary moves already carry explicit add/remove packets.
    local inv = page.inventoryPane and page.inventoryPane.inventory
    if force and inv and inv.requestSync then
        pcall(function() inv:requestSync() end)
    end
    page:refreshBackpacks()
    if page.inventoryPane then
        page.inventoryPane:refreshContainer()
    end
end

local function findItemById(container, id, depth)
    if not container or depth > 3 then
        return nil
    end
    local item = container:getItemById(id)
    if item then
        return item
    end
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local child = items:get(i)
        if child and child:getCategory() == "Container" and child:getInventory() then
            local found = findItemById(child:getInventory(), id, depth + 1)
            if found then
                return found
            end
        end
    end
    return nil
end

-- Server-side GameServer drops RemoveInventoryItemFromContainer packets when the
-- source is a bag with no parent/world object (vehicle trunk cooler, nested
-- bag). The bag keeps a ghost item locally, so every later drag uses a stale
-- ID and YAII answers not_found / src == dest. Delete the moved IDs from the
-- matching bag on the client before rebuilding the panes.
local function applyRemovedBags(playerNum, removedBags)
    if type(removedBags) ~= "table" then
        return
    end
    local player = getSpecificPlayer(playerNum)
    if not player then
        return
    end
    local roots = { player:getInventory() }
    local loot = getPlayerLoot(playerNum)
    if loot and loot.inventoryPane and loot.inventoryPane.inventory then
        roots[#roots + 1] = loot.inventoryPane.inventory
    end

    for _, entry in ipairs(removedBags) do
        local bagId = tonumber(entry.bagId) or entry.bagId
        local bag
        for _, root in ipairs(roots) do
            if root then
                bag = findItemById(root, bagId, 0)
                if bag then
                    break
                end
            end
        end
        if bag and bag.getInventory then
            local inv = bag:getInventory()
            for _, id in ipairs(entry.ids or {}) do
                local item = inv:getItemById(tonumber(id) or id)
                if item then
                    inv:DoRemoveItem(item)
                end
            end
        end
    end
end

local function refreshPlayer(playerNum, playerId, force)
    local player = getSpecificPlayer(playerNum)
    if player and player:getOnlineID() == playerId then
        refreshPage(getPlayerInventory(playerNum), force)
        refreshPage(getPlayerLoot(playerNum), force)
    end
end

local function onTick()
    tick = tick + 1
    local hasPending = false
    for playerNum, refresh in pairs(pending) do
        if tick >= refresh.settleAt or tick >= refresh.deadline then
            pending[playerNum] = nil
            refreshPlayer(playerNum, refresh.playerId, refresh.force)
        else
            hasPending = true
            if refresh.first then
                refresh.first = false
                refreshPlayer(playerNum, refresh.playerId, refresh.force)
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

    local hasBags = args.removedBags and #args.removedBags > 0
    if not args.force and not hasBags then
        -- Explicit add/remove packets already updated the panes; rebuilding the
        -- whole inventory after every drag was showing up as frame stutter.
        return
    end

    for playerNum = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(playerNum)
        if player and player:getOnlineID() == args.playerId then
            applyRemovedBags(playerNum, args.removedBags)
            local refresh = pending[playerNum]
            if not refresh or refresh.playerId ~= args.playerId then
                refresh = { playerId = args.playerId, force = args.force and true or false, first = true, deadline = tick + MAX_WAIT_TICKS }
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
