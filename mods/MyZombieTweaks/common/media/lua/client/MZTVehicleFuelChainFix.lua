--[[
MZTVehicleFuelChainFix - stop vehicle "Fill All" / "Add All" fuel chains once the
vehicle gas tank is empty/full or the player's inventory is full.

Vanilla B42 ISTakeGasolineFromVehicle:nextItem() pops the next bottle from
self.otherItems without checking whether the vehicle tank still has fuel or
whether the character still has free carry capacity. As a result, once the tank
runs dry (e.g. after 3 bottles), runAgain() still queues ISInventoryTransferAction
+ ISEquipWeaponAction + a 0-duration ISTakeGasolineFromVehicle for every remaining
bottle in the backpack, pulling them all out one by one.

ISAddGasolineToVehicle:nextItem() has the exact mirror bug when the vehicle tank
is already full.

In MP, part:getContainerContentAmount() on the client can lag behind server
transmitPartModData() at the instant perform() runs, so this client-only patch
also propagates the expected remaining tank level across runAgain() and uses the
stricter of the live part reading, self.tankTarget, and the chain estimate.
Server timed-action duration, update(), and complete() are untouched.
]]--

if isServer and isServer() and not (isClient and isClient()) then
    return
end

MZTVehicleFuelChainFix = MZTVehicleFuelChainFix or {}
MZTVehicleFuelChainFix.VERSION = "0.3.27"

local EPS = 0.0001
local installedSiphon = false
local installedAdd = false
local loggedInstalled = false

local function log(msg)
    print("[MyZombieTweaks:VehicleFuel] " .. msg)
end

local pendingSiphonEstTank = nil
local pendingAddEstTank = nil

local function getPartAmount(part)
    if not part or type(part.getContainerContentAmount) ~= "function" then
        return 0
    end
    return tonumber(part:getContainerContentAmount()) or 0
end

local function getPartCapacity(part)
    if not part or type(part.getContainerCapacity) ~= "function" then
        return 0
    end
    return tonumber(part:getContainerCapacity()) or 0
end

local function getFreeInventoryCapacity(character)
    if not character or type(character.getFreeInventoryCapacity) ~= "function" then
        return nil
    end
    local raw = tonumber(character:getFreeInventoryCapacity())
    if raw == nil then
        return nil
    end
    local mult = (ZomboidGlobals and tonumber(ZomboidGlobals.EquippedOrWornEncumbranceMultiplier)) or 1
    if mult <= 0 then
        mult = 1
    end
    return raw / mult
end

local function computeRemainingTankAfterSiphon(action)
    local partAmount = getPartAmount(action.part)
    local estBefore = partAmount
    if type(action._mztEstTankBefore) == "number" and action._mztEstTankBefore < estBefore then
        estBefore = action._mztEstTankBefore
    end

    local take = tonumber(action._mztTake)
    if take == nil then
        take = tonumber(action._mztItemFreeStart) or 0
    end
    if take < 0 then
        take = 0
    end

    local taken = math.min(take, math.max(0, estBefore))
    local remaining = math.max(0, estBefore - taken)
    if partAmount < remaining then
        remaining = partAmount
    end
    return remaining
end

local function canContinueSiphon(action)
    if not action or not action.part or not action.character then
        return false
    end
    if type(action.character.hasFullInventory) == "function" and action.character:hasFullInventory() then
        return false
    end
    local freeInv = getFreeInventoryCapacity(action.character)
    if freeInv ~= nil and freeInv <= EPS then
        return false
    end
    if getPartAmount(action.part) <= EPS then
        return false
    end
    if computeRemainingTankAfterSiphon(action) <= EPS then
        return false
    end
    return true
end

local function computeTankAfterAdd(action)
    local capacity = getPartCapacity(action.part)
    local partAmount = getPartAmount(action.part)
    local estBefore = partAmount
    if type(action._mztEstTankBefore) == "number" and action._mztEstTankBefore > estBefore then
        estBefore = action._mztEstTankBefore
    end

    local itemStart = tonumber(action._mztItemAmountStart) or tonumber(action.itemStart) or 0
    local space = math.max(0, capacity - estBefore)
    local added = math.min(space, math.max(0, itemStart))
    local after = math.min(capacity, estBefore + added)
    if partAmount > after then
        after = partAmount
    end
    if type(action.tankTarget) == "number" and action.tankTarget > after then
        after = action.tankTarget
    end
    return after, capacity
end

local function canContinueAdd(action)
    if not action or not action.part then
        return false
    end
    local capacity = getPartCapacity(action.part)
    if capacity <= EPS then
        return false
    end
    if capacity - getPartAmount(action.part) <= EPS then
        return false
    end
    local after = computeTankAfterAdd(action)
    if capacity - after <= EPS then
        return false
    end
    return true
end

local function installSiphonHook()
    if installedSiphon then
        return false
    end
    if pcall then
        pcall(require, "Vehicles/TimedActions/ISTakeGasolineFromVehicle")
    end
    if type(ISTakeGasolineFromVehicle) ~= "table"
        or type(ISTakeGasolineFromVehicle.new) ~= "function"
        or type(ISTakeGasolineFromVehicle.nextItem) ~= "function"
        or type(ISTakeGasolineFromVehicle.runAgain) ~= "function" then
        return false
    end

    local origNew = ISTakeGasolineFromVehicle.new
    local origNextItem = ISTakeGasolineFromVehicle.nextItem
    local origRunAgain = ISTakeGasolineFromVehicle.runAgain

    -- Parameter names and count must match vanilla: the game packs the action for the
    -- server from the parameter names of this function (NetTimedAction.set).
    function ISTakeGasolineFromVehicle:new(character, part, item, otherItems, unequipSecondary, unequipPrimary)
        local o = origNew(self, character, part, item, otherItems, unequipSecondary, unequipPrimary)
        if o then
            local est = getPartAmount(part)
            if pendingSiphonEstTank ~= nil and pendingSiphonEstTank < est then
                est = pendingSiphonEstTank
            end
            o._mztEstTankBefore = est
            local fc = item and type(item.getFluidContainer) == "function" and item:getFluidContainer() or nil
            local itemFree = fc and type(fc.getFreeCapacity) == "function" and (tonumber(fc:getFreeCapacity()) or 0) or 0
            o._mztItemFreeStart = itemFree
            local freeInv = getFreeInventoryCapacity(character)
            if freeInv ~= nil and freeInv < itemFree then
                itemFree = freeInv
            end
            o._mztTake = math.max(0, itemFree)
            log("siphon new: item=" .. tostring(item and item.getType and item:getType()) ..
                " others=" .. tostring(type(otherItems) == "table" and #otherItems or "nil") ..
                " tank=" .. tostring(getPartAmount(part)) .. " est=" .. tostring(est) ..
                " take=" .. tostring(o._mztTake) .. " maxTime=" .. tostring(o.maxTime))
        end
        return o
    end

    function ISTakeGasolineFromVehicle:nextItem()
        if not canContinueSiphon(self) then
            log("siphon chain stop: tank empty or inventory full")
            return nil
        end
        return origNextItem(self)
    end

    function ISTakeGasolineFromVehicle:runAgain(intoItem, ...)
        if not intoItem or not canContinueSiphon(self) then
            return
        end
        local prev = pendingSiphonEstTank
        pendingSiphonEstTank = computeRemainingTankAfterSiphon(self)
        local res = origRunAgain(self, intoItem, ...)
        pendingSiphonEstTank = prev
        return res
    end

    installedSiphon = true
    return true
end

local function installAddHook()
    if installedAdd then
        return false
    end
    if pcall then
        pcall(require, "Vehicles/TimedActions/ISAddGasolineToVehicle")
    end
    if type(ISAddGasolineToVehicle) ~= "table"
        or type(ISAddGasolineToVehicle.new) ~= "function"
        or type(ISAddGasolineToVehicle.nextItem) ~= "function"
        or type(ISAddGasolineToVehicle.runAgain) ~= "function" then
        return false
    end

    local origNew = ISAddGasolineToVehicle.new
    local origNextItem = ISAddGasolineToVehicle.nextItem
    local origRunAgain = ISAddGasolineToVehicle.runAgain

    function ISAddGasolineToVehicle:new(character, part, item, otherItems)
        local o = origNew(self, character, part, item, otherItems)
        if o then
            local est = getPartAmount(part)
            if pendingAddEstTank ~= nil and pendingAddEstTank > est then
                est = pendingAddEstTank
            end
            o._mztEstTankBefore = est
            local fc = item and type(item.getFluidContainer) == "function" and item:getFluidContainer() or nil
            o._mztItemAmountStart = fc and type(fc.getAmount) == "function" and (tonumber(fc:getAmount()) or 0) or 0
        end
        return o
    end

    function ISAddGasolineToVehicle:nextItem()
        if not canContinueAdd(self) then
            return nil
        end
        return origNextItem(self)
    end

    function ISAddGasolineToVehicle:runAgain(intoItem)
        if not intoItem or not canContinueAdd(self) then
            return
        end
        local prev = pendingAddEstTank
        pendingAddEstTank = computeTankAfterAdd(self)
        local res = origRunAgain(self, intoItem)
        pendingAddEstTank = prev
        return res
    end

    installedAdd = true
    return true
end

function MZTVehicleFuelChainFix.install()
    local a = installSiphonHook()
    local b = installAddHook()
    if (a or b) and not loggedInstalled then
        loggedInstalled = true
        print("[MyZombieTweaks:VehicleFuel] Vehicle Fill-All / Add-All chain stop guard active (" .. MZTVehicleFuelChainFix.VERSION .. ")")
    end
end

MZTVehicleFuelChainFix.install()

if Events then
    if Events.OnGameBoot and Events.OnGameBoot.Add then
        Events.OnGameBoot.Add(MZTVehicleFuelChainFix.install)
    end
    if Events.OnGameStart and Events.OnGameStart.Add then
        Events.OnGameStart.Add(MZTVehicleFuelChainFix.install)
    end
end
