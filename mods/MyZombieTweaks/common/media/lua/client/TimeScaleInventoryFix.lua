if not isClient() then
    return
end

require "MZTWorldContainerSync"

local pending = {}
local deferredLoot = {}
local tick = 0
local listening = false
local SETTLE_TICKS = 12
local MAX_WAIT_TICKS = 24

local function refreshPage(page, force, rebuild)
    if not page or not page:getIsVisible() then
        return
    end
    -- Full server resend only when the server is unsure about the result;
    -- ordinary moves already carry explicit add/remove packets.
    local inv = page.inventoryPane and page.inventoryPane.inventory
    if force and inv and inv.requestSync then
        pcall(function() inv:requestSync() end)
    end
    if rebuild then
        -- Vanilla and CleanUI rebuild the item list inside refreshBackpacks.
        page:refreshBackpacks()
    elseif inv and inv.setDrawDirty then
        inv:setDrawDirty(true)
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

local function playerRoots(playerNum)
    local player = getSpecificPlayer(playerNum)
    if not player then
        return nil
    end
    local roots = { player:getInventory() }
    local loot = getPlayerLoot(playerNum)
    if loot and loot.inventoryPane and loot.inventoryPane.inventory then
        roots[#roots + 1] = loot.inventoryPane.inventory
    end
    return roots
end

-- A bag moved into a vehicle trunk keeps its old client-side container tree.
-- The vehicle AddItem packet only announces the bag itself, not the items
-- inside it. Request a fresh snapshot of the moved bag and redraw the pane.
local function requestBagSync(playerNum, bagIds)
    if type(bagIds) ~= "table" or #bagIds == 0 then
        return
    end
    local roots = playerRoots(playerNum)
    if not roots then
        return
    end
    for _, rawId in ipairs(bagIds) do
        local bagId = tonumber(rawId) or rawId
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
            local okInv, inv = pcall(function() return bag:getInventory() end)
            if okInv and inv then
                if inv.requestSync then
                    pcall(function() inv:requestSync() end)
                end
                if inv.setDrawDirty then
                    pcall(function() inv:setDrawDirty(true) end)
                end
            end
        end
    end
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
    local roots = playerRoots(playerNum)
    if not roots then
        return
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
            local okInv, inv = pcall(function() return bag:getInventory() end)
            if okInv and inv then
                for _, id in ipairs(entry.ids or {}) do
                    local item = inv:getItemById(tonumber(id) or id)
                    if item then
                        inv:DoRemoveItem(item)
                    end
                end
            end
        end
    end
end

local function matchesPlayer(playerNum, refresh)
    local player = getSpecificPlayer(playerNum)
    return player and player:getOnlineID() == refresh.playerId
end

-- ProximityInventory / CleanUI merge panes are synthetic containers. A normal
-- single-item drag can be accepted by the server while the merge pane keeps
-- the old row until the next full inventory rebuild. Refresh the panes after
-- the transaction has settled, without refreshing on every tick.
local function usesSyntheticPane(playerNum)
    local page = getPlayerLoot and getPlayerLoot(playerNum)
    local inv = page and page.inventoryPane and page.inventoryPane.inventory
    if not inv or not inv.getType then
        return false
    end
    local kind = inv:getType()
    return kind == "proxInv" or kind == "local"
end

local function isSyntheticContainer(container)
    if not container or not container.getType then
        return false
    end
    local kind = container:getType()
    return kind == "proxInv" or kind == "local"
end

local function isEmpty(tbl)
    for _ in pairs(tbl) do
        return false
    end
    return true
end

local function onTick()
    tick = tick + 1
    for playerNum, refresh in pairs(deferredLoot) do
        deferredLoot[playerNum] = nil
        if matchesPlayer(playerNum, refresh) then
            refreshPage(getPlayerLoot(playerNum), refresh.force, true)
        end
    end
    for playerNum, refresh in pairs(pending) do
        if not matchesPlayer(playerNum, refresh) then
            pending[playerNum] = nil
        elseif tick >= refresh.settleAt or tick >= refresh.deadline then
            pending[playerNum] = nil
            requestBagSync(playerNum, refresh.bagIds)
            refreshPage(getPlayerInventory(playerNum), refresh.force, true)
            -- The loot rail may enumerate many nearby tiles and nested bags.
            deferredLoot[playerNum] = refresh
        elseif refresh.first then
            refresh.first = false
            requestBagSync(playerNum, refresh.bagIds)
            refreshPage(getPlayerInventory(playerNum), refresh.force, false)
            refreshPage(getPlayerLoot(playerNum), refresh.force, false)
        end
    end
    if isEmpty(pending) and isEmpty(deferredLoot) then
        Events.OnTick.Remove(onTick)
        listening = false
        tick = 0
    end
end

local function schedulePaneRefresh(playerNum)
    local player = getSpecificPlayer(playerNum)
    if not player then
        return
    end
    local playerId = player:getOnlineID()
    local refresh = pending[playerNum]
    if not refresh or refresh.playerId ~= playerId then
        refresh = { playerId = playerId, force = false, first = true, deadline = tick + MAX_WAIT_TICKS }
        pending[playerNum] = refresh
    end
    refresh.first = true
    refresh.settleAt = tick + SETTLE_TICKS
    if not listening then
        listening = true
        Events.OnTick.Add(onTick)
    end
end

local function mergeBagIds(refresh, bagIds)
    if type(bagIds) ~= "table" or #bagIds == 0 then
        return
    end
    refresh.bagIds = refresh.bagIds or {}
    for _, id in ipairs(bagIds) do
        local seen = false
        for _, existing in ipairs(refresh.bagIds) do
            if existing == id then
                seen = true
                break
            end
        end
        if not seen then
            refresh.bagIds[#refresh.bagIds + 1] = id
        end
    end
end

local function pruneWorldItems(args)
    if type(args.ids) ~= "table" then
        return
    end
    for playerNum = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(playerNum)
        if player and player:getOnlineID() == args.playerId then
            local container = MZTWorldContainerSync.find(player, args.source)
            if not container then
                return
            end

            local removed = 0
            for index = 1, math.min(#args.ids, MZTWorldContainerSync.MAX_ITEMS) do
                local id = tonumber(args.ids[index])
                local item = id and container:getItemById(id)
                if item then
                    container:DoRemoveItem(item)
                    removed = removed + 1
                end
            end
            if removed > 0 then
                container:setDrawDirty(true)
                refreshPage(getPlayerLoot(playerNum), false, true)
                print("[MyZombieTweaks:Inventory] removed " .. tostring(removed)
                    .. " stale item ID(s) from " .. args.source)
            end
            return
        end
    end
end

Events.OnServerCommand.Add(function(module, command, args)
    if module ~= "MyZombieTweaks" or not args then
        return
    end
    if command == "worldContainerPrune" then
        pruneWorldItems(args)
        return
    end
    if command ~= "containerResync" then
        return
    end

    local hasBags = args.removedBags and #args.removedBags > 0
    local hasContainers = type(args.containers) == "table" and #args.containers > 0
    if not args.force and not hasBags and not hasContainers then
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
            elseif args.force then
                refresh.force = true
            end
            if hasContainers then
                mergeBagIds(refresh, args.containers)
            end
            -- Packets may still be in flight when the Lua command arrives.
            -- Invalidate the lists immediately; rebuild both rails after settling.
            refresh.settleAt = tick + SETTLE_TICKS
            if not listening then
                listening = true
                Events.OnTick.Add(onTick)
            end
            return
        end
    end
end)

-- Normal ISInventoryTransferAction is still used for single-item drags and
-- fallbacks. YAII batches use the server command above, but a bag moved by the
-- vanilla action also needs its nested inventory snapshot refreshed.
local function scheduleContainerRefresh(playerNum, bagId)
    local player = getSpecificPlayer(playerNum)
    if not player or not bagId then
        return
    end
    local playerId = player:getOnlineID()
    local refresh = pending[playerNum]
    if not refresh or refresh.playerId ~= playerId then
        refresh = { playerId = playerId, force = false, first = true, deadline = tick + MAX_WAIT_TICKS }
        pending[playerNum] = refresh
    end
    mergeBagIds(refresh, { bagId })
    refresh.first = true
    refresh.settleAt = tick + SETTLE_TICKS
    if not listening then
        listening = true
        Events.OnTick.Add(onTick)
    end
end

local function installTransferHook()
    if MZTContainerTransferHookInstalled then
        return
    end
    if type(ISInventoryTransferAction) ~= "table" or type(ISInventoryTransferAction.perform) ~= "function" then
        return
    end
    MZTContainerTransferHookInstalled = true
    local originalPerform = ISInventoryTransferAction.perform
    ISInventoryTransferAction.perform = function(self, ...)
        local item = self and self.item
        local a, b, c = originalPerform(self, ...)
        if item and item.getCategory then
            local character = self and self.character
            local playerNum = character and character.getPlayerNum and character:getPlayerNum()
            if playerNum then
                local okCat, category = pcall(function() return item:getCategory() end)
                if okCat and category == "Container" then
                    local okId, bagId = pcall(function() return item:getID() end)
                    if okId and bagId then
                        scheduleContainerRefresh(playerNum, bagId)
                    end
                elseif usesSyntheticPane(playerNum)
                    or isSyntheticContainer(self and self.srcContainer)
                    or isSyntheticContainer(self and self.destContainer) then
                    -- The item was moved server-side, but ProximityInventory's
                    -- merged pane still paints the old row; rebuild it after
                    -- the transaction settles.
                    schedulePaneRefresh(playerNum)
                end
            end
        end
        return a, b, c
    end
    print("[MyZombieTweaks] container transfer refresh installed")
end

Events.OnGameStart.Add(installTransferHook)
