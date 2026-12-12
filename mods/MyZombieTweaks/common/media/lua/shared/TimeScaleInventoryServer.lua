-- Register during the shared Lua pass, before YAII registers its server handler.
if not isServer() then
    return
end

require "MZTWorldContainerSync"

local MODULE = "MyZombieTweaks"
local BATCH_SIZE = 16
-- Building an id index costs two Java calls per container item. For very small
-- batches a single getItemById scan is cheaper; use the index only when it
-- amortizes.
local ITEM_INDEX_THRESHOLD = 8
-- Search limits for the fallback resolver. A bag destination that YAII cannot
-- decode triggers a bounded scan only; the budget keeps a pathological or
-- ghost container from stalling the server tick.
local SEARCH_RADIUS = 12
local SHALLOW_RADIUS = 2
local MAX_CONTAINER_DEPTH = 4
local VISIT_BUDGET = 6000
local UNRESOLVED_TTL_MS = 5000
local LOG_INTERVAL_MS = 5000

local event = Events.OnClientCommand
local addHandler = event.Add
local interceptRegistration

local function restoreRegistration()
    if event.Add == interceptRegistration then
        event.Add = addHandler
    end
end

local function nowMs()
    if getTimestampMs then
        return getTimestampMs()
    end
    return 0
end

-- Rate-limited diagnostics: a client retrying the same broken drag must not
-- fill the console.
local lastLog = {}
local function logLimited(key, message)
    local now = nowMs()
    if now - (lastLog[key] or -LOG_INTERVAL_MS) >= LOG_INTERVAL_MS then
        lastLog[key] = now
        print("[MyZombieTweaks:Inventory] " .. message)
    end
end

-- Bags the server could not find are remembered briefly so repeated drags do
-- not repeat a full scan.
local unresolved = {}
local function isUnresolved(player, bagId)
    local perPlayer = unresolved[player:getOnlineID()]
    local expiry = perPlayer and perPlayer[bagId]
    if not expiry then
        return false
    end
    if expiry < nowMs() then
        perPlayer[bagId] = nil
        return false
    end
    return true
end

local function markUnresolved(player, bagId)
    local id = player:getOnlineID()
    local perPlayer = unresolved[id]
    if not perPlayer then
        perPlayer = {}
        unresolved[id] = perPlayer
    end
    perPlayer[bagId] = nowMs() + UNRESOLVED_TTL_MS
end

local function queuePacket(groups, container, item)
    for _, group in ipairs(groups) do
        if group.container == container then
            group.items[#group.items + 1] = item
            return
        end
    end
    groups[#groups + 1] = { container = container, items = { item } }
end

local function sendPackets(groups, sendOne, sendMany)
    local failed = 0
    for _, group in ipairs(groups) do
        local items = group.items
        for first = 1, #items, BATCH_SIZE do
            local last = math.min(first + BATCH_SIZE - 1, #items)
            local sent = false
            if last > first then
                local list = ArrayList.new()
                for i = first, last do
                    list:add(items[i])
                end
                local ok, err = pcall(sendMany, group.container, list)
                sent = ok
                if not ok then
                    print("[MyZombieTweaks:Inventory] grouped packet failed; retrying individual packets: " .. tostring(err))
                end
            end
            if not sent then
                for i = first, last do
                    local ok, err = pcall(sendOne, group.container, items[i])
                    if not ok then
                        failed = failed + 1
                        print("[MyZombieTweaks:Inventory] item packet failed: " .. tostring(err))
                    end
                end
            end
        end
    end
    return failed
end

local function requestedItems(raw)
    local ids
    if type(raw) == "string" then
        for value in string.gmatch(raw, "[^,]+") do
            local id = tonumber(value)
            if id then
                ids = ids or {}
                ids[id] = true
            end
        end
    elseif type(raw) == "table" then
        for _, value in ipairs(raw) do
            local id = tonumber(value)
            if id then
                ids = ids or {}
                ids[id] = true
            end
        end
    end
    return ids
end

local function isFloorDest(encoding)
    if encoding == "floor" then
        return true
    end
    return type(encoding) == "string" and encoding:sub(1, 6) == "floor:"
end

-- ---------------------------------------------------------------------------
-- Bounded container search
-- ---------------------------------------------------------------------------

local function newSearch(player)
    return { cell = getCell(), square = player:getCurrentSquare(), budget = VISIT_BUDGET }
end

local function spend(ctx, count)
    ctx.budget = ctx.budget - count
    return ctx.budget > 0
end

local function itemByIdDeep(ctx, container, itemId, depth)
    if not container or depth > MAX_CONTAINER_DEPTH or ctx.budget <= 0 then
        return nil
    end
    local ok, item = pcall(function() return container:getItemById(itemId) end)
    if ok and item then
        return item
    end
    local okItems, items = pcall(function() return container:getItems() end)
    if not okItems or not items then
        return nil
    end
    local count = items:size()
    if not spend(ctx, count) then
        return nil
    end
    for i = 0, count - 1 do
        local child = items:get(i)
        if child then
            local okCat, category = pcall(function() return child:getCategory() end)
            if okCat and category == "Container" then
                local okInv, inv = pcall(function() return child:getInventory() end)
                if okInv and inv then
                    local found = itemByIdDeep(ctx, inv, itemId, depth + 1)
                    if found then
                        return found
                    end
                end
            end
        end
    end
    return nil
end

-- Batch paths must not call the Java O(n) getItemById/contains once per
-- requested item: a 4,300-item bag times a 489-item batch is millions of
-- element comparisons. Index direct children once; IDs the index did not see
-- still use the existing getItemById lookup so nested/edge cases keep working.
local function buildItemIndex(container)
    local index = {}
    if not container or not container.getItems then
        return index
    end
    local okItems, items = pcall(function() return container:getItems() end)
    if not okItems or not items then
        return index
    end
    local count = items:size()
    for i = 0, count - 1 do
        local item = items:get(i)
        if item and item.getID then
            local okId, id = pcall(function() return item:getID() end)
            if okId and id and index[id] == nil then
                index[id] = item
            end
        end
    end
    return index
end

local function findDirectItem(src, index, itemId)
    local item = index and index[itemId] or nil
    if item then
        return item, true
    end
    local okItem, found = pcall(function() return src:getItemById(itemId) end)
    if okItem and found then
        return found, false
    end
    return nil, false
end

local function indexForBatch(container, ids)
    local count = 0
    for _ in pairs(ids) do
        count = count + 1
    end
    if count < ITEM_INDEX_THRESHOLD then
        return nil
    end
    return buildItemIndex(container)
end

-- DoRemoveItem returns void. Compare the item count instead of calling the
-- O(n) contains() after every removal; fall back to contains() only when the
-- container cannot report a size.
local function removeSourceItem(src, item)
    local before = nil
    local okItems, items = pcall(function() return src:getItems() end)
    if okItems and items then
        before = items:size()
    end
    src:DoRemoveItem(item)
    if before then
        local okAfter, afterItems = pcall(function() return src:getItems() end)
        if okAfter and afterItems then
            if afterItems:size() >= before then
                error("source did not release item")
            end
        elseif src:contains(item) then
            error("source did not release item")
        end
    elseif src:contains(item) then
        error("source did not release item")
    end
end

-- A vehicle part container (and some object containers) is itself the "bag":
-- its getContainingItem() is the item the client names as bag:<id>, but that
-- item is not stored inside any container. Match the container directly.
local function containerForItem(container, itemId)
    if not container or not container.getContainingItem then
        return nil
    end
    local ok, item = pcall(function() return container:getContainingItem() end)
    if ok and item and item:getID() == itemId then
        return container
    end
    return nil
end

local function searchContainerShallow(container, itemId)
    if not container then
        return nil
    end
    local direct = containerForItem(container, itemId)
    if direct then
        return direct
    end
    local ok, item = pcall(function() return container:getItemById(itemId) end)
    if ok and item then
        return item
    end
    return nil
end

local function searchObjectContainersShallow(object, itemId)
    if not object then
        return nil
    end
    local okCount, count = pcall(function() return object:getContainerCount() end)
    if okCount and count and count > 0 then
        for ci = 0, count - 1 do
            local okContainer, container = pcall(function() return object:getContainerByIndex(ci) end)
            if okContainer and container then
                local found = searchContainerShallow(container, itemId)
                if found then
                    return found
                end
            end
        end
    end
    local okSingle, single = pcall(function() return object:getContainer() end)
    if okSingle and single then
        return searchContainerShallow(single, itemId)
    end
    return nil
end

local function searchSquareShallow(square, itemId)
    if square.getWorldObjects then
        local okWorld, worldObjects = pcall(function() return square:getWorldObjects() end)
        if okWorld and worldObjects then
            for i = 0, worldObjects:size() - 1 do
                local wo = worldObjects:get(i)
                if wo and wo.getItem then
                    local okItem, worldItem = pcall(function() return wo:getItem() end)
                    if okItem and worldItem and worldItem:getID() == itemId then
                        return worldItem
                    end
                end
            end
        end
    end

    local okObjects, objects = pcall(function() return square:getObjects() end)
    if okObjects and objects then
        for i = 0, objects:size() - 1 do
            local object = objects:get(i)
            if object then
                local okFound, found = pcall(function() return searchObjectContainersShallow(object, itemId) end)
                if okFound and found then
                    return found
                end
                if instanceof and instanceof(object, "IsoWorldInventoryObject") and object.getItem then
                    local okItem, worldItem = pcall(function() return object:getItem() end)
                    if okItem and worldItem and worldItem:getID() == itemId then
                        return worldItem
                    end
                end
            end
        end
    end

    if square.getFloorContainer then
        local floor = square:getFloorContainer()
        if floor then
            local found = searchContainerShallow(floor, itemId)
            if found then
                return found
            end
        end
    end

    local moving = square.getMovingObjects and square:getMovingObjects() or nil
    if moving then
        for i = 0, moving:size() - 1 do
            local object = moving:get(i)
            if object then
                local okFound, found = pcall(function() return searchObjectContainersShallow(object, itemId) end)
                if okFound and found then
                    return found
                end
                if object.getPartCount then
                    local okParts, partCount = pcall(function() return object:getPartCount() end)
                    if okParts and partCount and partCount > 0 then
                        for pi = 0, partCount - 1 do
                            local okPart, part = pcall(function() return object:getPartByIndex(pi) end)
                            if okPart and part then
                                local okContainer, container = pcall(function() return part:getItemContainer() end)
                                if okContainer and container then
                                    local foundPart = searchContainerShallow(container, itemId)
                                    if foundPart then
                                        return foundPart
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if square.getStaticMovingObjects then
        local statics = square:getStaticMovingObjects()
        if statics then
            for i = 0, statics:size() - 1 do
                local okFound, found = pcall(function() return searchObjectContainersShallow(statics:get(i), itemId) end)
                if okFound and found then
                    return found
                end
            end
        end
    end
    return nil
end

local function searchObjectContainers(ctx, object, itemId)
    if not object then
        return nil
    end
    local okCount, count = pcall(function() return object:getContainerCount() end)
    if okCount and count and count > 0 then
        for ci = 0, count - 1 do
            local okContainer, container = pcall(function() return object:getContainerByIndex(ci) end)
            if okContainer and container then
                local direct = containerForItem(container, itemId)
                if direct then
                    return direct
                end
                local found = itemByIdDeep(ctx, container, itemId, 0)
                if found then
                    return found
                end
            end
            if ctx.budget <= 0 then
                return nil
            end
        end
    end
    local okSingle, single = pcall(function() return object:getContainer() end)
    if okSingle and single then
        local direct = containerForItem(single, itemId)
        if direct then
            return direct
        end
        return itemByIdDeep(ctx, single, itemId, 0)
    end
    return nil
end

local function searchSquare(ctx, square, itemId)
    if square.getWorldObjects then
        local okWorld, worldObjects = pcall(function() return square:getWorldObjects() end)
        if okWorld and worldObjects then
            for i = 0, worldObjects:size() - 1 do
                local wo = worldObjects:get(i)
                if wo and wo.getItem then
                    local okItem, worldItem = pcall(function() return wo:getItem() end)
                    if okItem and worldItem then
                        if worldItem:getID() == itemId then
                            return worldItem
                        end
                        local okCat, category = pcall(function() return worldItem:getCategory() end)
                        if okCat and category == "Container" then
                            local okInv, inv = pcall(function() return worldItem:getInventory() end)
                            if okInv and inv then
                                local found = itemByIdDeep(ctx, inv, itemId, 0)
                                if found then
                                    return found
                                end
                            end
                        end
                    end
                end
                if ctx.budget <= 0 then
                    return nil
                end
            end
        end
    end

    local okObjects, objects = pcall(function() return square:getObjects() end)
    if not okObjects or not objects then
        return nil
    end
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        if object then
            local okFound, found = pcall(function() return searchObjectContainers(ctx, object, itemId) end)
            if okFound and found then
                return found
            end
            if instanceof and instanceof(object, "IsoWorldInventoryObject") and object.getItem then
                local okItem, worldItem = pcall(function() return object:getItem() end)
                if okItem and worldItem then
                    if worldItem:getID() == itemId then
                        return worldItem
                    end
                    -- Only container items expose a usable inventory; calling
                    -- getInventory() on an ordinary world item throws a Java
                    -- exception that pcall does not catch.
                    local okCat, category = pcall(function() return worldItem:getCategory() end)
                    if okCat and category == "Container" then
                        local okInv, inv = pcall(function() return worldItem:getInventory() end)
                        if okInv and inv then
                            found = itemByIdDeep(ctx, inv, itemId, 0)
                            if found then
                                return found
                            end
                        end
                    end
                end
            end
        end
        if ctx.budget <= 0 then
            return nil
        end
    end

    if square.getFloorContainer then
        local floor = square:getFloorContainer()
        if floor then
            local found = itemByIdDeep(ctx, floor, itemId, 0)
            if found then
                return found
            end
        end
    end

    local moving = square.getMovingObjects and square:getMovingObjects() or nil
    if moving then
        for i = 0, moving:size() - 1 do
            local object = moving:get(i)
            if object then
                local okFound, found = pcall(function() return searchObjectContainers(ctx, object, itemId) end)
                if okFound and found then
                    return found
                end
                -- Duck-type the vehicle interface: modded carts/trailers are not
                -- always reported as BaseVehicle by instanceof, but they still
                -- expose getPartCount()/getPartByIndex(). Check the method first:
                -- calling it on ordinary moving objects throws a Java exception
                -- for every item even though pcall catches it, flooding the log.
                if object.getPartCount then
                    local okParts, partCount = pcall(function() return object:getPartCount() end)
                    if okParts and partCount and partCount > 0 then
                        for pi = 0, partCount - 1 do
                            local okPart, part = pcall(function() return object:getPartByIndex(pi) end)
                            if okPart and part then
                                local okContainer, container = pcall(function() return part:getItemContainer() end)
                                if okContainer and container then
                                    local direct = containerForItem(container, itemId)
                                    if direct then
                                        return direct
                                    end
                                    local foundPart = itemByIdDeep(ctx, container, itemId, 0)
                                    if foundPart then
                                        return foundPart
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if square.getStaticMovingObjects then
        local statics = square:getStaticMovingObjects()
        if statics then
            for i = 0, statics:size() - 1 do
                local okFound, found = pcall(function() return searchObjectContainers(ctx, statics:get(i), itemId) end)
                if okFound and found then
                    return found
                end
            end
        end
    end
    return nil
end

-- Find an item container by item id in the player inventory or in any
-- container within SEARCH_RADIUS squares, recursing into nested bags.
-- Phase 1 checks top-level player inventory and nearby squares (SHALLOW_RADIUS)
-- without recursing into huge bags, so a 4,000-item carried backpack cannot
-- exhaust the budget before a nearby floor/shelf bag is found.
local function findBag(player, bagId)
    local playerInv = player:getInventory()
    if playerInv then
        local okDirect, direct = pcall(function() return playerInv:getItemById(bagId) end)
        if okDirect and direct then
            return direct
        end
    end

    local square = player:getCurrentSquare()
    local cell = getCell()
    if square and cell then
        local px, py, pz = square:getX(), square:getY(), square:getZ()
        for radius = 0, SHALLOW_RADIUS do
            for dy = -radius, radius do
                for dx = -radius, radius do
                    if math.max(math.abs(dx), math.abs(dy)) == radius then
                        local sq = cell:getGridSquare(px + dx, py + dy, pz)
                        if sq then
                            local found = searchSquareShallow(sq, bagId)
                            if found then
                                return found
                            end
                        end
                    end
                end
            end
        end
    end

    -- Phase 2: separate budgets for player nested bags vs world containers so
    -- a huge carried bag cannot starve nearby world container lookups.
    local playerCtx = newSearch(player)
    local found = itemByIdDeep(playerCtx, playerInv, bagId, 0)
    if found then
        return found
    end
    if not square or not cell then
        return nil
    end
    local worldCtx = newSearch(player)
    local px, py, pz = square:getX(), square:getY(), square:getZ()
    for radius = 0, SEARCH_RADIUS do
        for dy = -radius, radius do
            for dx = -radius, radius do
                if math.max(math.abs(dx), math.abs(dy)) == radius then
                    local sq = cell:getGridSquare(px + dx, py + dy, pz)
                    if sq then
                        found = searchSquare(worldCtx, sq, bagId)
                        if found then
                            return found
                        end
                    end
                    if worldCtx.budget <= 0 then
                        return nil
                    end
                end
            end
        end
    end
    return nil
end

-- Locate a vehicle by id within the search radius (modded carts/trailers too).
local function findVehicleNear(player, vehicleId)
    local square = player:getCurrentSquare()
    local cell = getCell()
    if not square or not cell then
        return nil
    end
    local px, py, pz = square:getX(), square:getY(), square:getZ()
    for radius = 0, SEARCH_RADIUS do
        for dy = -radius, radius do
            for dx = -radius, radius do
                if math.max(math.abs(dx), math.abs(dy)) == radius then
                    local sq = cell:getGridSquare(px + dx, py + dy, pz)
                    if sq then
                        local moving = sq:getMovingObjects()
                        if moving then
                            for i = 0, moving:size() - 1 do
                                local object = moving:get(i)
                                if object and object.getId then
                                    local okId, id = pcall(function() return object:getId() end)
                                    if okId and tonumber(id) == vehicleId then
                                        return object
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

-- Returns container, handled:
--   container != nil, true  -> resolved, keep going
--   nil, true               -> encoding is ours but the container is missing
--   nil, false              -> not our encoding (floor/obj), pass to YAII
local function resolveContainer(player, encoding)
    if encoding == nil or encoding == "" or encoding == "inv" then
        return player:getInventory(), true
    end
    if type(encoding) ~= "string" then
        return nil, false
    end
    local vid, partId, pindex = encoding:match("^veh:(%d+):([^:]*):(%-?%d+)$")
    if vid then
        local vehicle = findVehicleNear(player, tonumber(vid))
        if vehicle then
            local index = tonumber(pindex)
            local part = nil
            if index and index >= 0 then
                local ok, value = pcall(function() return vehicle:getPartByIndex(index) end)
                if ok then
                    part = value
                end
            end
            if not part and partId and partId ~= "" then
                local ok, value = pcall(function() return vehicle:getPartById(partId) end)
                if ok then
                    part = value
                end
            end
            if part then
                local ok, container = pcall(function() return part:getItemContainer() end)
                if ok and container then
                    return container, true
                end
            end
        end
        return nil, true
    end
    local bagId = encoding:match("^bag:(%d+)$")
    if not bagId then
        return nil, false
    end
    bagId = tonumber(bagId)
    if isUnresolved(player, bagId) then
        return nil, true
    end
    local bag = findBag(player, bagId)
    if bag then
        -- findBag may return the container itself (vehicle part containers and
        -- other containers whose containing item is not stored in an inventory).
        if bag.getItems then
            return bag, true
        end
        local okInv, inv = pcall(function() return bag:getInventory() end)
        if okInv and inv then
            return inv, true
        end
    end
    markUnresolved(player, bagId)
    logLimited("bag:" .. tostring(bagId), "unresolved bag " .. tostring(bagId) .. "; forcing resync")
    return nil, true
end

local function resolveFloorDropSquare(player, encoding)
    local current = player:getCurrentSquare()
    if not current then
        return nil
    end
    if type(encoding) == "string" then
        local x, y, z = encoding:match("^floor:(%-?%d+):(%-?%d+):(%-?%d+)$")
        if x then
            x, y, z = tonumber(x), tonumber(y), tonumber(z)
            if z == current:getZ()
                and math.abs(x - current:getX()) <= 1
                and math.abs(y - current:getY()) <= 1 then
                local cell = getCell()
                local target = cell and cell:getGridSquare(x, y, z) or nil
                if target then
                    if not ISTransferAction or not ISTransferAction.canDropOnFloor then
                        return target
                    end
                    local okDrop, canDrop = pcall(function()
                        return ISTransferAction:canDropOnFloor(target, player)
                    end)
                    if okDrop and canDrop then
                        return target
                    end
                end
            end
        end
    end
    return current
end

-- Drop items strictly from src to floor. Unlike YAII's fallback, never look up
-- nearby world items when an ID is missing from src and never re-drop an item
-- that already has a world object (which duplicated floor items with identical IDs).
local function dropItemsToFloor(player, src, dropSquare, ids)
    local items = {}
    local missingIds = {}
    local movedItems = {}
    local index = indexForBatch(src, ids)
    for itemId in pairs(ids) do
        local item, direct = findDirectItem(src, index, itemId)
        local contained = true
        if item and not direct then
            local okContained, value = pcall(function() return src:contains(item) end)
            contained = (not okContained) or (value and true) or false
        end
        if item and contained then
            local hasWorld = false
            if item.getWorldItem then
                local okWorld, worldItem = pcall(function() return item:getWorldItem() end)
                hasWorld = okWorld and worldItem ~= nil
            end
            local isFav = false
            if item.isFavorite then
                local okFav, fav = pcall(function() return item:isFavorite() end)
                isFav = okFav and fav == true
            end
            if not hasWorld and not isFav then
                items[#items + 1] = item
            end
        else
            missingIds[#missingIds + 1] = itemId
        end
    end
    if #items == 0 then
        return 0, movedItems, missingIds
    end

    local floorContainer = ItemContainer.new("floor", dropSquare, nil)
    local moved = 0
    for _, item in ipairs(items) do
        local ok, err = pcall(function()
            ISTransferAction:transferItem(player, item, src, floorContainer, dropSquare)
        end)
        if not ok then
            logLimited("floor-drop-failed", "floor drop failed for item " .. tostring(item:getID()) .. ": " .. tostring(err))
            break
        end
        moved = moved + 1
        movedItems[#movedItems + 1] = item
    end
    return moved, movedItems, missingIds
end

-- Two phases: validate every item first, then move. A failure mid-way must not
-- leave the batch half applied.
local function moveItems(player, src, dest, ids)
    local items = {}
    local missingIds = {}
    local movedItems = {}
    local index = indexForBatch(src, ids)
    for itemId in pairs(ids) do
        local item, direct = findDirectItem(src, index, itemId)
        local contained = true
        if item and not direct then
            local okContained, value = pcall(function() return src:contains(item) end)
            contained = (not okContained) or (value and true) or false
        end
        if item and contained then
            items[#items + 1] = item
        else
            missingIds[#missingIds + 1] = itemId
        end
    end
    if #items == 0 then
        return 0, movedItems, missingIds, false
    end

    local valid = {}
    for _, item in ipairs(items) do
        local okRoom, room = pcall(function() return dest:hasRoomFor(player, item) end)
        local okAllowed, allowed = pcall(function() return dest:isItemAllowed(item) end)
        if (not okRoom or room ~= false) and (not okAllowed or allowed ~= false) then
            valid[#valid + 1] = item
        end
    end
    if #valid == 0 then
        return 0, movedItems, missingIds, false
    end

    local moved = 0
    local merged = false
    for _, item in ipairs(valid) do
        local removed = false
        local added = false
        local ok, err = pcall(function()
            removeSourceItem(src, item)
            removed = true
            sendRemoveItemFromContainer(src, item)
            local addOk, addResult = pcall(function() return dest:AddItem(item) end)
            if not addOk then
                error(addResult)
            end
            -- AddItem returns the item it accepted. A nil result means the
            -- destination rejected it (null/illegal); a different object means
            -- the destination already had this ID and did not accept this
            -- object. Both must roll back instead of reporting a successful
            -- move that deleted the source item.
            if addResult == nil or addResult ~= item then
                error("destination rejected item")
            end
            added = true
            if item.getContainer then
                local okContainer, actual = pcall(function() return item:getContainer() end)
                if okContainer and actual ~= dest then
                    -- Defensive: a custom container may report a different
                    -- parent after accepting the item. Resync the destination
                    -- pane rather than trusting the add packet.
                    merged = true
                end
            end
            sendAddItemToContainer(dest, item)
            if player:getInventory() ~= dest then
                ISTransferAction:removeItemOnCharacter(player, item)
            end
        end)
        if not ok then
            -- AddItem can throw after DoRemoveItem has succeeded (modded
            -- containers, full/forbidden destinations, stack edge cases).
            -- Put the item back before aborting so it cannot disappear.
            if removed and not added then
                local restoreOk, restoreResult = pcall(function()
                    if not src:contains(item) then
                        local back = src:AddItem(item)
                        if back ~= item then
                            return false
                        end
                        sendAddItemToContainer(src, item)
                    end
                    return true
                end)
                if not restoreOk or restoreResult ~= true then
                    logLimited("move-rollback-failed", "failed to restore item " .. tostring(item:getID()))
                end
            end
            logLimited("move-failed", "move failed for item " .. tostring(item:getID()) .. ": " .. tostring(err))
            break
        end
        moved = moved + 1
        movedItems[#movedItems + 1] = item
    end
    return moved, movedItems, missingIds, merged
end

local function resyncPlayers(player, removedBags, force, movedContainers)
    -- Explicit add/remove packets already keep every visible pane correct for a
    -- fully successful batch. Only resync when a bag needs a local ghost
    -- removal, a container moved, or the server is unsure about the result.
    if not force and #(removedBags or {}) == 0 and #(movedContainers or {}) == 0 then
        return
    end
    local players = getOnlinePlayers and getOnlinePlayers() or nil
    if not players then
        sendServerCommand(player, MODULE, "containerResync", { playerId = player:getOnlineID(), removedBags = removedBags, containers = movedContainers, force = force and true or false })
        return
    end

    local psq = player:getCurrentSquare()
    for i = 0, players:size() - 1 do
        local p = players:get(i)
        if p then
            local send = p == player
            if not send and psq and p:getCurrentSquare() then
                local dx = math.abs(p:getCurrentSquare():getX() - psq:getX())
                local dy = math.abs(p:getCurrentSquare():getY() - psq:getY())
                send = dx <= 15 and dy <= 15
            end
            if send then
                sendServerCommand(p, MODULE, "containerResync", { playerId = p:getOnlineID(), removedBags = removedBags, containers = movedContainers, force = force and true or false })
            end
        end
    end
end

-- Bound the work from repeated drags against stale entries.
local repairBudget = setmetatable({}, { __mode = "k" })
local function repairWorldSource(player, source, ids, removals)
    local now = nowMs()
    local budget = repairBudget[player]
    if budget and now < budget.untilAt and budget.sent >= 4 then
        return
    end

    local container = MZTWorldContainerSync.find(player, source)
    if not container then
        return
    end

    local moved = {}
    for _, group in ipairs(removals) do
        if group.container == container then
            for _, item in ipairs(group.items) do
                moved[item:getID()] = true
            end
            break
        end
    end

    local missing = {}
    local checked = 0
    for id in pairs(ids) do
        if not moved[id] then
            checked = checked + 1
            if not container:getItemById(id) then
                missing[#missing + 1] = id
            end
            if checked >= MZTWorldContainerSync.MAX_ITEMS then
                break
            end
        end
    end
    if #missing == 0 then
        return
    end

    if not budget or now >= budget.untilAt then
        budget = { untilAt = now + 1000, sent = 0 }
        repairBudget[player] = budget
    end
    budget.sent = budget.sent + 1
    sendServerCommand(player, MODULE, "worldContainerPrune", {
        playerId = player:getOnlineID(), source = source, ids = missing,
    })
    logLimited("world-source:" .. tostring(player:getOnlineID()),
        "sent corrections for " .. tostring(#missing) .. " stale item ID(s) to "
            .. tostring(player:getUsername()) .. " source=" .. source)
end

local function appendRemovedBagIds(removedBags, bagId, idsToAdd)
    if not bagId or not idsToAdd or #idsToAdd == 0 then
        return
    end
    local entry = nil
    for _, existing in ipairs(removedBags) do
        if existing.bagId == bagId then
            entry = existing
            break
        end
    end
    if not entry then
        entry = { bagId = bagId, ids = {} }
        removedBags[#removedBags + 1] = entry
    end
    local seen = {}
    for _, id in ipairs(entry.ids) do
        seen[id] = true
    end
    for _, id in ipairs(idsToAdd) do
        if not seen[id] then
            seen[id] = true
            entry.ids[#entry.ids + 1] = id
        end
    end
end

local function recordMovedContainers(movedItems, movedContainers)
    for _, item in ipairs(movedItems or {}) do
        local okCat, category = pcall(function() return item:getCategory() end)
        if okCat and category == "Container" then
            local id = item:getID()
            if id then
                movedContainers[#movedContainers + 1] = id
            end
        end
    end
    if #movedContainers > 0 then
        logLimited("moved-containers", "bag resync requested for " .. tostring(#movedContainers) .. " moved container(s)")
    end
end

local function handleBatch(handler, module, command, player, args)
    if module ~= "YAIITransfer" or command ~= "batch" or not player or not args then
        return handler(module, command, player, args)
    end

    local ids = requestedItems(args.itemIds)
    if not ids then
        return handler(module, command, player, args)
    end

    local removeOne = sendRemoveItemFromContainer
    local addOne = sendAddItemToContainer
    local removals, additions = {}, {}
    sendRemoveItemFromContainer = function(container, item)
        if container and item and ids[item:getID()] then
            queuePacket(removals, container, item)
        else
            return removeOne(container, item)
        end
    end
    sendAddItemToContainer = function(container, item)
        if container and item and ids[item:getID()] then
            queuePacket(additions, container, item)
        else
            return addOne(container, item)
        end
    end

    local uncertain = false
    local delegated = false
    local movedContainers = {}
    local srcBagId = type(args.src) == "string" and tonumber(args.src:match("^bag:(%d+)$")) or nil
    local srcResolved = nil
    local missingFromSrc = nil

    local ok, err = pcall(function()
        local requested = 0
        for _ in pairs(ids) do
            requested = requested + 1
        end

        if isFloorDest(args.dest)
            and ISTransferAction and ISTransferAction.transferItem
            and ItemContainer and ItemContainer.new then
            local src, srcOurs = resolveContainer(player, args.src)
            if not srcOurs then
                delegated = true
                return handler(module, command, player, args)
            end
            if not src then
                -- Never delegate an unresolved bag: YAII would fall back to
                -- finding the same item on the floor and drop it a second time.
                uncertain = true
                return true
            end
            srcResolved = src
            local dropSquare = resolveFloorDropSquare(player, args.dest)
            if not dropSquare then
                uncertain = true
                return true
            end
            local moved, movedItems, missing = dropItemsToFloor(player, src, dropSquare, ids)
            missingFromSrc = missing
            if moved < requested then
                uncertain = true
            elseif moved > 0 and not srcBagId then
                -- Non-bag sources have no removedBags entry; a floor stack
                -- merge can otherwise leave the destination pane stale.
                uncertain = true
            end
            recordMovedContainers(movedItems, movedContainers)
            return true
        end

        local dest, destOurs = resolveContainer(player, args.dest)
        if not destOurs then
            -- Other world-object destinations stay with YAII.
            delegated = true
            return handler(module, command, player, args)
        end
        if not dest then
            -- Our bounded search missed it; let YAII try its own resolution
            -- instead of dropping the batch.
            uncertain = true
            delegated = true
            return handler(module, command, player, args)
        end

        local src, srcOurs = resolveContainer(player, args.src)
        if not srcOurs then
            delegated = true
            return handler(module, command, player, args)
        end
        if not src then
            uncertain = true
            delegated = true
            return handler(module, command, player, args)
        end

        srcResolved = src
        local moved, movedItems, missing, merged = moveItems(player, src, dest, ids)
        missingFromSrc = missing
        if moved < requested or merged then
            uncertain = true
        end
        recordMovedContainers(movedItems, movedContainers)
        return true
    end)
    sendRemoveItemFromContainer = removeOne
    sendAddItemToContainer = addOne
    if not ok then
        uncertain = true
    elseif delegated and #removals == 0 and #additions == 0 then
        -- YAII skipped every requested item (stale floor item / same=true /
        -- not_found); force clients to rebuild their panes.
        uncertain = true
    end

    -- Forward packets for completed moves even if a later item in the batch
    -- failed. Remove from the old container before adding to the new one.
    local removeFailures = sendPackets(removals, removeOne, sendRemoveItemsFromContainer)
    local addFailures = sendPackets(additions, addOne, sendAddItemsToContainer)
    if removeFailures + addFailures > 0 then
        uncertain = true
    end

    -- A successful move that produced no packets (for example a stack merge
    -- consumed the requested item) still leaves the client list stale. Treat
    -- that as uncertain so the pane is rebuilt.
    if ok and not delegated and #removals == 0 and #additions == 0 then
        uncertain = true
    end

    -- Resync when the server is unsure, when a bag container lost items, or
    -- when a container moved. Fully successful batches with explicit packets
    -- and no bag/container bookkeeping do not need a pane rebuild.
    -- Also report which bag containers lost items: GameServer drops remove
    -- packets for bag containers with no parent/world object, so clients need
    -- to delete those IDs from the matching bag themselves.
    local removedBags = {}
    for _, group in ipairs(removals) do
        local bagItem = nil
        if group.container and group.container.getContainingItem then
            local okBag, value = pcall(function() return group.container:getContainingItem() end)
            if okBag then bagItem = value end
        end
        if bagItem then
            local bagIds = {}
            for _, item in ipairs(group.items) do
                bagIds[#bagIds + 1] = item:getID()
            end
            appendRemovedBagIds(removedBags, bagItem:getID(), bagIds)
        end
    end
    if srcBagId and srcResolved and missingFromSrc and #missingFromSrc > 0 then
        local okBag, bagItem = pcall(function()
            return srcResolved.getContainingItem and srcResolved:getContainingItem() or nil
        end)
        if okBag and bagItem and bagItem:getID() == srcBagId then
            local staleIds = {}
            local limit = math.min(#missingFromSrc, MZTWorldContainerSync.MAX_ITEMS)
            for i = 1, limit do
                staleIds[i] = missingFromSrc[i]
            end
            appendRemovedBagIds(removedBags, srcBagId, staleIds)
        end
    end
    resyncPlayers(player, removedBags, uncertain, movedContainers)
    if ok and type(args.src) == "string" and args.src:sub(1, 4) == "obj:" then
        local repaired, repairError = pcall(repairWorldSource, player, args.src, ids, removals)
        if not repaired then
            logLimited("world-source-error", "world container correction failed: " .. tostring(repairError))
        end
    end

    if not ok then
        error(err, 0)
    end
    return true
end

interceptRegistration = function(handler)
    local source
    if type(handler) == "function" then
        source = getFilenameOfClosure and getFilenameOfClosure(handler)
        if not source or source == "" then
            source = debugstacktrace(nil, 0, 5)
        end
    end
    if source and string.find(string.lower(source), "yaiitransferserver.lua", 1, true) then
        restoreRegistration()
        addHandler(function(module, command, player, args)
            return handleBatch(handler, module, command, player, args)
        end)
        print("[MyZombieTweaks:Inventory] YAII batch synchronization active (world container correction enabled)")
    else
        return addHandler(handler)
    end
end

event.Add = interceptRegistration
-- If YAII is absent or changes its entry point, let it and other mods run normally.
Events.OnServerStarted.Add(restoreRegistration)
