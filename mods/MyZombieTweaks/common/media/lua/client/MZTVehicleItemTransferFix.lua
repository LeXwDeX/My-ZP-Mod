--[[
MZTVehicleItemTransferFix - vehicle and world menu actions move an item out of a bag only once.

Vanilla ISVehiclePartMenu.toPlayerInventory queues an ISInventoryTransferAction. The
next step, equipWeapon, calls transferIfNeeded, which YetAnotherInstantItemTransfer
(YAII) replaces with a server command that is sent at once. When the queued action
starts before the client hears of that move, the server rejects its transaction (the
item is no longer in the bag) and the whole choice is dropped (Queued Actions says "Skipped").

Here toPlayerInventory takes YAII's way too: one command, then YAII_WaitItems. When
equipWeapon asks for the same item again in the same click, it only waits.
Items outside the player's own bags, and items that do not fit, keep the vanilla
transaction, and equipWeapon waits for that one.

ISWorldObjectContextMenu.transferIfNeeded has the same fault (filling cans at a gas
pump, prying with a crowbar, cleaning with bleach). There the vanilla transaction
stays and equipWeapon waits for it: "Fill All" takes one can out, fills it and puts it
back before the next, so the cans need not all fit in the main inventory at once.

A filled can may be too heavy for the bag it came from. The transaction back is then
refused, which shows as another "Skipped". With Void Storage (TFC_VoidStorageMod) bags have
no limit, but it picks its own unlimited move by the weight of the still empty can; here
every can goes back that way. Without it the can stays in the main inventory.
]]

if isServer() then return end

MZTVehicleItemTransferFix = MZTVehicleItemTransferFix or {}
local M = MZTVehicleItemTransferFix

local SAME_CLICK_MS = 250
local WAIT_LIMIT_TICKS = 900 -- YAII_WaitItems gives up after this many
local QUEUED_WAIT_TICKS = 60 -- enough after a transaction that has already ended
local requested = {} -- items asked for in this click: { [item id] = { at = ms, weight = n, queued = vanilla transaction } }

-- Notes that the item is on its way; returns the weight of everything that is.
local function remember(inventory, item)
    local now = getTimestampMs()
    local id, weight = item:getID(), item:getUnequippedWeight()
    local kept, total = { [id] = { at = now, weight = weight } }, weight
    for otherId, other in pairs(requested) do
        if otherId ~= id and now - other.at <= SAME_CLICK_MS then
            kept[otherId] = other
            -- still on its way, so the inventory does not count it yet
            if not inventory:containsID(otherId) then total = total + other.weight end
        end
    end
    requested = kept
    return total
end

-- The move of a filled can back into its bag: when it is due and the bag has no room, end it
-- as vanilla ends the move of an item that is gone (dontAdd: no transaction, no failure).
local function keepIfNoRoom(action, character, item, bag)
    local fluid = item:getFluidContainer()
    -- one litre weighs 1; the new weight may reach the client after the fill has ended
    local fullWeight = item:getUnequippedWeight() + (fluid and fluid:getFreeCapacity() or 0)
    local isValid = action.isValid
    function action:isValid()
        if not self.started and self.srcContainer:contains(item)
            and not (bag:hasRoomFor(character, item) and bag:hasRoomFor(character, fullWeight)) then
            self.dontAdd = true
            return true
        end
        return isValid(self)
    end
end

-- Void Storage answers "has room" for any weight
local function isUnlimited(bag, character)
    return TFC_InfiniteStorage_TransferAction ~= nil and bag:hasRoomFor(character, 1000000)
end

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
        local total = remember(inventory, item)
        if not container:isInCharacterInventory(playerObj)
            or not inventory:hasRoomFor(playerObj, item)
            or not inventory:hasRoomFor(playerObj, total) then
            requested[item:getID()].queued = true
            return vanillaToPlayerInventory(playerObj, item)
        end
        transferIfNeeded(playerObj, item)
    end

    function ISInventoryPaneContextMenu.transferIfNeeded(playerObj, item, ...)
        if instanceof(item, "InventoryItem") then
            local request = requested[item:getID()]
            if request and getTimestampMs() - request.at <= SAME_CLICK_MS then
                local container = item:getContainer()
                if container and container ~= playerObj:getInventory() then
                    local wait = YAII_WaitItems:new(playerObj, { item:getID() })
                    -- a refused transaction never brings the item: do not stand there for 900 ticks
                    if request.queued then wait.ticks = WAIT_LIMIT_TICKS - QUEUED_WAIT_TICKS end
                    ISTimedActionQueue.add(wait)
                end
                return
            end
        end
        return transferIfNeeded(playerObj, item, ...)
    end

    if ISWorldObjectContextMenu and ISWorldObjectContextMenu.transferIfNeeded then
        local worldTransferIfNeeded = ISWorldObjectContextMenu.transferIfNeeded
        function ISWorldObjectContextMenu.transferIfNeeded(playerObj, item, ...)
            if instanceof(item, "InventoryItem") then
                local inventory, container = playerObj:getInventory(), item:getContainer()
                if container and container ~= inventory then
                    remember(inventory, item)
                    requested[item:getID()].queued = true
                end
            end
            return worldTransferIfNeeded(playerObj, item, ...)
        end
    end

    if ISWorldObjectContextMenu and ISWorldObjectContextMenu.onTakeFuelNew then
        local onTakeFuelNew = ISWorldObjectContextMenu.onTakeFuelNew
        local newTransfer = ISInventoryTransferUtil.newInventoryTransferAction
        local filling = false

        function ISInventoryTransferUtil.newInventoryTransferAction(character, item, srcContainer, destContainer, ...)
            if not filling or srcContainer ~= character:getInventory() then
                return newTransfer(character, item, srcContainer, destContainer, ...)
            end
            if isUnlimited(destContainer, character) then
                return TFC_InfiniteStorage_TransferAction:new(character, item, srcContainer, destContainer)
            end
            local action = newTransfer(character, item, srcContainer, destContainer, ...)
            keepIfNoRoom(action, character, item, destContainer)
            return action
        end

        function ISWorldObjectContextMenu.onTakeFuelNew(...)
            filling = true
            local ok, err = pcall(onTakeFuelNew, ...)
            filling = false
            if not ok then error(err) end
        end
    end

    print("[MyZombieTweaks:VehicleTransfer] vehicle and world menus move bag items once")
end

-- YAII replaces transferIfNeeded while its file loads; wrap it after every file has run
Events.OnGameStart.Add(M.install)
