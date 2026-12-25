--[[
MZTVehicleItemTransferFix - vehicle menu actions move an item out of a bag only once.

Vanilla ISVehiclePartMenu.toPlayerInventory queues an ISInventoryTransferAction. The
next step, equipWeapon, calls transferIfNeeded, which YetAnotherInstantItemTransfer
(YAII) replaces with a server command that is sent at once. The server has then
already moved the item when the queued transaction reaches it, rejects that
transaction, and the whole choice is dropped (Queued Actions says "Skipped"). It
works only when the client hears of the move before the queued action starts.

Here toPlayerInventory takes YAII's way too: one command, then YAII_WaitItems. When
equipWeapon asks for the same item again in the same click, it only waits.
Items outside the player's own bags, and items that do not fit, stay vanilla.
]]

if isServer() then return end

MZTVehicleItemTransferFix = MZTVehicleItemTransferFix or {}
local M = MZTVehicleItemTransferFix

local SAME_CLICK_MS = 250
local requested = nil -- the last items asked for: { [item id] = { at = ms, weight = n } }

function M.install()
    if M.installed or not isClient() then return end
    if not YAII_WaitItems or not ISVehiclePartMenu or not ISVehiclePartMenu.toPlayerInventory then return end
    M.installed = true

    local vanillaToPlayerInventory = ISVehiclePartMenu.toPlayerInventory
    local transferIfNeeded = ISInventoryPaneContextMenu.transferIfNeeded

    function ISVehiclePartMenu.toPlayerInventory(playerObj, item)
        if not instanceof(item, "InventoryItem") then
            return vanillaToPlayerInventory(playerObj, item)
        end
        local inventory = playerObj:getInventory()
        local container = item:getContainer()
        if not container or container == inventory then return end
        local now = getTimestampMs()
        local id, weight = item:getID(), item:getUnequippedWeight()
        local kept, total = { [id] = { at = now, weight = weight } }, weight
        for otherId, other in pairs(requested or {}) do
            if otherId ~= id and now - other.at <= SAME_CLICK_MS then
                kept[otherId] = other
                -- still on its way, so the inventory does not count it yet
                if not inventory:containsID(otherId) then total = total + other.weight end
            end
        end
        if not container:isInCharacterInventory(playerObj)
            or not inventory:hasRoomFor(playerObj, item)
            or not inventory:hasRoomFor(playerObj, total) then
            return vanillaToPlayerInventory(playerObj, item)
        end
        requested = kept
        transferIfNeeded(playerObj, item)
    end

    function ISInventoryPaneContextMenu.transferIfNeeded(playerObj, item, ...)
        if requested and instanceof(item, "InventoryItem") then
            local request = requested[item:getID()]
            if request and getTimestampMs() - request.at <= SAME_CLICK_MS then
                local container = item:getContainer()
                if container and container ~= playerObj:getInventory() then
                    ISTimedActionQueue.add(YAII_WaitItems:new(playerObj, { item:getID() }))
                end
                return
            end
        end
        return transferIfNeeded(playerObj, item, ...)
    end

    print("[MyZombieTweaks:VehicleTransfer] vehicle menu moves bag items once")
end

-- YAII replaces transferIfNeeded while its file loads; wrap it after every file has run
Events.OnGameStart.Add(M.install)
