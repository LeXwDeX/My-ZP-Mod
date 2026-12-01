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

    local ok, err = pcall(handler, module, command, player, args)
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
        print("[TimeScaleInventoryServer] YAII batch synchronization active (0.1.21)")
    else
        return addHandler(handler)
    end
end

event.Add = interceptRegistration
-- If YAII is absent or changes its entry point, let it and other mods run normally.
Events.OnServerStarted.Add(restoreRegistration)
