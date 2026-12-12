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
local WORLD_BAG_RADIUS = 2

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
    local okDirect, item = pcall(function() return container:getItemById(id) end)
    if okDirect and item then
        return item
    end
    local okItems, items = pcall(function() return container:getItems() end)
    if not okItems or not items then
        return nil
    end
    for i = 0, items:size() - 1 do
        local child = items:get(i)
        if child then
            local okCat, category = pcall(function() return child:getCategory() end)
            if okCat and category == "Container" then
                local okInv, inv = pcall(function() return child:getInventory() end)
                if okInv and inv then
                    local found = findItemById(inv, id, depth + 1)
                    if found then
                        return found
                    end
                end
            end
        end
    end
    return nil
end

local function addRoot(roots, seen, container)
    if container and not seen[container] then
        seen[container] = true
        roots[#roots + 1] = container
    end
end

local function addPageRoots(roots, seen, page)
    if not page then
        return
    end
    if page.inventoryPane and page.inventoryPane.inventory then
        addRoot(roots, seen, page.inventoryPane.inventory)
    end
    if type(page.backpacks) == "table" then
        for _, button in ipairs(page.backpacks) do
            if type(button) == "table" and button.inventory then
                addRoot(roots, seen, button.inventory)
            end
        end
    end
end

local function playerRoots(playerNum)
    local player = getSpecificPlayer(playerNum)
    if not player then
        return nil
    end
    local roots = {}
    local seen = {}
    addRoot(roots, seen, player:getInventory())
    if getPlayerInventory then
        addPageRoots(roots, seen, getPlayerInventory(playerNum))
    end
    if getPlayerLoot then
        addPageRoots(roots, seen, getPlayerLoot(playerNum))
    end
    return roots, player
end

local function containerMatchesBagId(container, bagId)
    if not container or not container.getContainingItem then
        return false
    end
    local ok, item = pcall(function() return container:getContainingItem() end)
    return ok and item ~= nil and item.getID ~= nil and item:getID() == bagId
end

local function findWorldBagContainer(player, bagId)
    if not player or not player.getCurrentSquare or not getCell then
        return nil
    end
    local square = player:getCurrentSquare()
    local cell = getCell()
    if not square or not cell then
        return nil
    end
    local px, py, pz = square:getX(), square:getY(), square:getZ()
    for dy = -WORLD_BAG_RADIUS, WORLD_BAG_RADIUS do
        for dx = -WORLD_BAG_RADIUS, WORLD_BAG_RADIUS do
            local sq = cell:getGridSquare(px + dx, py + dy, pz)
            if sq and sq.getWorldObjects then
                local okWorld, worldObjects = pcall(function() return sq:getWorldObjects() end)
                if okWorld and worldObjects then
                    for i = 0, worldObjects:size() - 1 do
                        local wo = worldObjects:get(i)
                        if wo and wo.getItem then
                            local okItem, item = pcall(function() return wo:getItem() end)
                            if okItem and item then
                                local okCat, category = pcall(function() return item:getCategory() end)
                                if okCat and category == "Container" and item.getInventory then
                                    local okInv, inv = pcall(function() return item:getInventory() end)
                                    if okInv and inv then
                                        if item:getID() == bagId then
                                            return inv
                                        end
                                        local nested = findItemById(inv, bagId, 1)
                                        if nested and nested.getInventory then
                                            local okNested, nestedInv = pcall(function() return nested:getInventory() end)
                                            if okNested and nestedInv then
                                                return nestedInv
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

-- Locate a bag's ItemContainer even when it sits on the floor and IS the
-- active loot pane container (a bag does not contain itself inside getItems()).
local function resolveBagContainer(playerNum, bagId)
    local roots, player = playerRoots(playerNum)
    if not roots then
        return nil
    end
    for _, root in ipairs(roots) do
        if containerMatchesBagId(root, bagId) then
            return root
        end
    end
    for _, root in ipairs(roots) do
        local bag = findItemById(root, bagId, 0)
        if bag and bag.getInventory then
            local okInv, inv = pcall(function() return bag:getInventory() end)
            if okInv and inv then
                return inv
            end
        end
    end
    return findWorldBagContainer(player, bagId)
end

-- A bag moved into a vehicle trunk keeps its old client-side container tree.
-- The vehicle AddItem packet only announces the bag itself, not the items
-- inside it. Request a fresh snapshot of the moved bag and redraw the pane.
local function requestBagSync(playerNum, bagIds)
    if type(bagIds) ~= "table" or #bagIds == 0 then
        return
    end
    for _, rawId in ipairs(bagIds) do
        local bagId = tonumber(rawId) or rawId
        local inv = resolveBagContainer(playerNum, bagId)
        if inv then
            if inv.requestSync then
                pcall(function() inv:requestSync() end)
            end
            if inv.setDrawDirty then
                pcall(function() inv:setDrawDirty(true) end)
            end
        end
    end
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

local function refreshVisibleBagPane(playerNum, inv, bagId, includePlayerInventory)
    local playerPage = getPlayerInventory and getPlayerInventory(playerNum) or nil
    local lootPage = getPlayerLoot and getPlayerLoot(playerNum) or nil
    local pages = {}
    if playerPage then pages[#pages + 1] = playerPage end
    if lootPage then pages[#pages + 1] = lootPage end
    local refreshed = 0
    local failed = false
    for _, page in ipairs(pages) do
        local pane = page and page.inventoryPane
        local showsBag = pane and pane.inventory == inv
        if not showsBag and pane and pane.inventory and bagId and containerMatchesBagId then
            local okMatch, matches = pcall(function()
                return containerMatchesBagId(pane.inventory, bagId)
            end)
            showsBag = okMatch and matches and true or false
        end
        local playerRowChanged = includePlayerInventory and page == playerPage
        if pane and (showsBag or playerRowChanged) then
            if pane.refreshContainer then
                local ok = pcall(function() pane:refreshContainer() end)
                if ok then
                    refreshed = refreshed + 1
                else
                    failed = true
                end
            else
                failed = true
            end
        end
    end
    return refreshed, failed
end

-- DoRemoveItem returns void and silently no-ops for an item that is not a
-- direct child (getItemById is recursive). Treat "no size decrease" as a
-- failed removal so the caller falls back to a full rebuild instead of
-- reporting a ghost row as healed.
local function removeDirectItem(container, item)
    if not container or not item then
        return false
    end
    local before = nil
    local okItems, items = pcall(function() return container:getItems() end)
    if okItems and items then
        before = items:size()
    end
    local okRemove = pcall(function() container:DoRemoveItem(item) end)
    if not okRemove then
        return false
    end
    if before then
        local okAfter, afterItems = pcall(function() return container:getItems() end)
        if okAfter and afterItems then
            return afterItems:size() < before
        end
    end
    if item.getContainer then
        local okContainer, actual = pcall(function() return item:getContainer() end)
        if okContainer and actual and actual ~= container then
            return false
        end
    end
    if container.contains then
        local okContains, contains = pcall(function() return container:contains(item) end)
        if okContains then
            return not contains
        end
    end
    return false
end

-- Server-side GameServer drops RemoveInventoryItemFromContainer packets when the
-- source is a bag with no parent/world object (vehicle trunk cooler, nested
-- bag, or ground bag in transition). The bag keeps a ghost item locally, so
-- every later drag uses a stale ID. Delete the moved IDs from the matching bag
-- on the client and refresh only the pane currently showing that bag.
local function applyRemovedBags(playerNum, removedBags)
    if type(removedBags) ~= "table" then
        return false, false
    end
    local removedAny = false
    local unresolved = false
    local resolved = {}
    for _, entry in ipairs(removedBags) do
        local bagId = tonumber(entry.bagId) or entry.bagId
        local inv = resolveBagContainer(playerNum, bagId)
        if not inv then
            unresolved = true
        else
            resolved[#resolved + 1] = { inv = inv, bagId = bagId }
            -- Build one direct-item index instead of a linear getItemById for
            -- every ID in the batch. DoRemoveItem itself remains per item.
            local index = {}
            local okItems, items = pcall(function() return inv:getItems() end)
            local indexed = okItems and items ~= nil
            if indexed then
                for i = 0, items:size() - 1 do
                    local item = items:get(i)
                    if item and item.getID then
                        local okId, id = pcall(function() return item:getID() end)
                        if okId and id and index[id] == nil then
                            index[id] = item
                        end
                    end
                end
            end
            for _, rawId in ipairs(entry.ids or {}) do
                local id = tonumber(rawId) or rawId
                local item = index[id]
                -- The index handles the common case in one pass. Fall back only
                -- for IDs missing from it: stale ghost IDs (and test doubles
                -- whose getItems is incomplete) still need the old lookup.
                if not item and inv.getItemById then
                    local okItem, found = pcall(function() return inv:getItemById(id) end)
                    if okItem then
                        item = found
                    else
                        unresolved = true
                    end
                end
                if item then
                    if removeDirectItem(inv, item) then
                        index[id] = nil
                        removedAny = true
                    else
                        unresolved = true
                    end
                end
            end
            if removedAny and inv.setDrawDirty then
                pcall(function() inv:setDrawDirty(true) end)
            end
        end
    end
    if removedAny then
        -- The selected pane re-enumerates from the container; marking the
        -- container dirty alone would leave an open bag drawing ghost rows.
        local refreshedAny = false
        for _, entry in ipairs(resolved) do
            local refreshed, refreshFailed = refreshVisibleBagPane(
                playerNum, entry.inv, entry.bagId, false)
            if refreshed > 0 then
                refreshedAny = true
            end
            if refreshFailed then
                unresolved = true
            end
        end
        if usesSyntheticPane(playerNum) and not refreshedAny then
            -- ProximityInventory/CleanUI merge panes do not expose the bag
            -- container directly; a zero refresh here means the synthetic
            -- pane still holds stale rows.
            unresolved = true
        end
    end
    return removedAny, unresolved
end

local function matchesPlayer(playerNum, refresh)
    local player = getSpecificPlayer(playerNum)
    return player and player:getOnlineID() == refresh.playerId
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
            local removedAny, unresolved = applyRemovedBags(playerNum, args.removedBags)
            if not args.force and not hasContainers and not unresolved then
                -- The ghost IDs were removed from the matching bag and the
                -- selected pane was refreshed in place. Do not rebuild every
                -- backpack row after each successful batch; that full rebuild
                -- was the frame-stutter source. If a bag could not be resolved,
                -- fall through to the normal settled resend instead of
                -- silently leaving the ghost behind.
                return
            end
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
