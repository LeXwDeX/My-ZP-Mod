-- Register during the shared Lua pass, before YAII registers its server handler.
if not isServer() then
    return
end

local MODULE = "TimeScaleCompensation"
local BATCH_SIZE = 16
local event = Events.OnClientCommand
local addHandler = event.Add
local interceptRegistration

local function restoreRegistration()
    if event.Add == interceptRegistration then
        event.Add = addHandler
    end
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
                    print("[TimeScaleInventoryServer] grouped packet failed; retrying individual packets: " .. tostring(err))
                end
            end
            if not sent then
                for i = first, last do
                    local ok, err = pcall(sendOne, group.container, items[i])
                    if not ok then
                        print("[TimeScaleInventoryServer] item packet failed: " .. tostring(err))
                    end
                end
            end
        end
    end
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

local function itemByIdDeep(container, itemId, depth)
    if not container or depth > 3 then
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
    for i = 0, items:size() - 1 do
        local child = items:get(i)
        if child then
            local okCat, category = pcall(function() return child:getCategory() end)
            if okCat and category == "Container" then
                local okInv, inv = pcall(function() return child:getInventory() end)
                if okInv and inv then
                    local found = itemByIdDeep(inv, itemId, depth + 1)
                    if found then
                        return found
                    end
                end
            end
        end
    end
    return nil
end

-- Reach of YAII's own decoder: player inventory (two bag levels) or the
-- top-level items of containers within 8 squares.
local function findBagShallow(player, itemId)
    local inv = player:getInventory()
    local found = inv:getItemById(itemId)
    if found then return found end
    local items = inv:getItems()
    for i = 0, items:size() - 1 do
        local it = items:get(i)
        if it and it:getCategory() == "Container" and it:getInventory() then
            found = it:getInventory():getItemById(itemId)
            if found then return found end
            local nested = it:getInventory():getItems()
            for j = 0, nested:size() - 1 do
                local n = nested:get(j)
                if n and n:getCategory() == "Container" and n:getInventory() then
                    found = n:getInventory():getItemById(itemId)
                    if found then return found end
                end
            end
        end
    end

    local psq = player:getCurrentSquare()
    local cell = getCell()
    if not psq or not cell then return nil end
    for dy = -8, 8 do
        for dx = -8, 8 do
            local sq = cell:getGridSquare(psq:getX() + dx, psq:getY() + dy, psq:getZ())
            if sq then
                local objs = sq:getObjects()
                for i = 0, objs:size() - 1 do
                    local o = objs:get(i)
                    if o then
                        if o.getContainerCount and o:getContainerCount() > 0 then
                            for ci = 0, o:getContainerCount() - 1 do
                                local c = o:getContainerByIndex(ci)
                                if c then
                                    found = c:getItemById(itemId)
                                    if found then return found end
                                end
                            end
                        elseif o.getContainer and o:getContainer() then
                            found = o:getContainer():getItemById(itemId)
                            if found then return found end
                        end
                        if instanceof(o, "IsoWorldInventoryObject") and o.getItem then
                            local it = o:getItem()
                            if it and it:getID() == itemId then return it end
                        end
                    end
                end
                if sq.getFloorContainer then
                    local fc = sq:getFloorContainer()
                    if fc then
                        found = fc:getItemById(itemId)
                        if found then return found end
                    end
                end
            end
        end
    end
    return nil
end

-- Bags inside a placed object (freezer/fridge/cooler), nested bags, or world
-- items: YAII never looks there, so drags into them abort with dest=nil.
local function findBagDeep(player, itemId)
    local found = itemByIdDeep(player:getInventory(), itemId, 0)
    if found then return found end

    local psq = player:getCurrentSquare()
    local cell = getCell()
    if not psq or not cell then return nil end
    for dy = -12, 12 do
        for dx = -12, 12 do
            local sq = cell:getGridSquare(psq:getX() + dx, psq:getY() + dy, psq:getZ())
            if sq then
                local objs = sq:getObjects()
                for i = 0, objs:size() - 1 do
                    local o = objs:get(i)
                    if o then
                        if o.getContainerCount and o:getContainerCount() > 0 then
                            for ci = 0, o:getContainerCount() - 1 do
                                local c = o:getContainerByIndex(ci)
                                if c then
                                    found = itemByIdDeep(c, itemId, 0)
                                    if found then return found end
                                end
                            end
                        end
                        if o.getContainer and o:getContainer() then
                            found = itemByIdDeep(o:getContainer(), itemId, 0)
                            if found then return found end
                        end
                        if instanceof(o, "IsoWorldInventoryObject") and o.getItem then
                            local it = o:getItem()
                            if it then
                                if it:getID() == itemId then return it end
                                local okInv, inv = pcall(function() return it:getInventory() end)
                                if okInv and inv then
                                    found = itemByIdDeep(inv, itemId, 0)
                                    if found then return found end
                                end
                            end
                        end
                    end
                end
                if sq.getFloorContainer then
                    local fc = sq:getFloorContainer()
                    if fc then
                        found = itemByIdDeep(fc, itemId, 0)
                        if found then return found end
                    end
                end
                local moving = sq:getMovingObjects()
                for i = 0, moving:size() - 1 do
                    local o = moving:get(i)
                    if instanceof(o, "BaseVehicle") then
                        for pi = 0, o:getPartCount() - 1 do
                            local part = o:getPartByIndex(pi)
                            if part and part:getItemContainer() then
                                found = itemByIdDeep(part:getItemContainer(), itemId, 0)
                                if found then return found end
                            end
                        end
                    elseif o.getContainerCount then
                        for ci = 0, o:getContainerCount() - 1 do
                            local c = o:getContainerByIndex(ci)
                            if c then
                                found = itemByIdDeep(c, itemId, 0)
                                if found then return found end
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

local function decodeSimpleSource(player, enc)
    if type(enc) ~= "string" or enc == "" then return nil end
    if enc == "inv" then return player:getInventory() end
    local id = enc:match("^bag:(%d+)$")
    if id then
        local bag = findBagShallow(player, tonumber(id)) or findBagDeep(player, tonumber(id))
        if bag and bag.getInventory then
            return bag:getInventory()
        end
    end
    return nil
end

-- YAII's wire format flattens a bag to "bag:<id>" and drops its parent, so a
-- bag that lives inside a placed freezer/fridge can never be decoded there.
-- Move the items ourselves when the deep search finds it.
local function deepTransfer(player, args, destBag)
    local src = decodeSimpleSource(player, args.src)
    local okDest, destInv = pcall(function() return destBag:getInventory() end)
    if not src or not okDest or not destInv then return false end

    local ids = requestedItems(args.itemIds)
    if not ids then return false end

    local moved = 0
    for itemId in pairs(ids) do
        local item = src:getItemById(itemId)
        if item and item:getContainer() == src then
            local ok = pcall(function()
                src:DoRemoveItem(item)
                sendRemoveItemFromContainer(src, item)
                destInv:AddItem(item)
                sendAddItemToContainer(destInv, item)
                if player:getInventory() ~= destInv then
                    ISTransferAction:removeItemOnCharacter(player, item)
                end
            end)
            if ok then
                moved = moved + 1
            else
                return false
            end
        end
    end
    return moved > 0
end

local function resyncPlayers(player, removedBags)
    local players = getOnlinePlayers and getOnlinePlayers() or nil
    if not players then
        sendServerCommand(player, MODULE, "containerResync", { playerId = player:getOnlineID(), removedBags = removedBags })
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
                sendServerCommand(p, MODULE, "containerResync", { playerId = p:getOnlineID(), removedBags = removedBags })
            end
        end
    end
end

local function handleBatch(handler, module, command, player, args)
    if module ~= "YAIITransfer" or command ~= "batch" or not player or not args then
        return handler(module, command, player, args)
    end

    -- The installed YAII handler still resolves containers, checks access and
    -- performs the move. Capture only packets it actually sends for these IDs.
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

    local ok, err = pcall(function()
        -- Bags nested inside placed containers (freezer/fridge) are invisible
        -- to YAII's decoder: the client sends "bag:<id>" without the parent
        -- chain, so it aborts with dest=nil and the client keeps a ghost.
        local destStr = args.dest
        local bagId = type(destStr) == "string" and destStr:match("^bag:(%d+)$") or nil
        if bagId then
            bagId = tonumber(bagId)
            if not findBagShallow(player, bagId) then
                local bag = findBagDeep(player, bagId)
                if bag then
                    if deepTransfer(player, args, bag) then
                        return true
                    end
                else
                    print("[TimeScaleInventoryServer] unresolved bag " .. tostring(bagId) .. "; forcing resync")
                    return true
                end
            end
        end
        return handler(module, command, player, args)
    end)
    sendRemoveItemFromContainer = removeOne
    sendAddItemToContainer = addOne

    -- Forward packets for completed moves even if a later item in the batch
    -- failed. Remove from the old container before adding to the new one.
    sendPackets(removals, removeOne, sendRemoveItemsFromContainer)
    sendPackets(additions, addOne, sendAddItemsToContainer)

    -- Always resync: stack merges and skipped/no-op batches send no packets for
    -- the requested IDs, leaving every open loot pane with stale item IDs. The
    -- actor and nearby players must rebuild their containers even when moved=0.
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
            local ids = {}
            for _, item in ipairs(group.items) do
                ids[#ids + 1] = item:getID()
            end
            removedBags[#removedBags + 1] = { bagId = bagItem:getID(), ids = ids }
        end
    end
    resyncPlayers(player, removedBags)

    if not ok then
        error(err, 0)
    end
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
        print("[TimeScaleInventoryServer] YAII batch synchronization active (0.1.25)")
    else
        return addHandler(handler)
    end
end

event.Add = interceptRegistration
-- If YAII is absent or changes its entry point, let it and other mods run normally.
Events.OnServerStarted.Add(restoreRegistration)
