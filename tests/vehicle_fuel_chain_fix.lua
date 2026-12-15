-- Simulate Kahlua where global next() does not exist.
local _orig_next = _G.next
_G.next = nil

local root = "mods/MyZombieTweaks/common/media/lua/"
local bootCallbacks = {}
local startCallbacks = {}

_G.isServer = function() return false end
_G.isClient = function() return true end
_G.ZomboidGlobals = { EquippedOrWornEncumbranceMultiplier = 0.3 }
_G.Events = {
    OnGameBoot = { Add = function(fn) bootCallbacks[#bootCallbacks + 1] = fn end },
    OnGameStart = { Add = function(fn) startCallbacks[#startCallbacks + 1] = fn end },
}

local queuedActions = {}
_G.ISTimedActionQueue = {
    addAfter = function(prev, action)
        table.insert(queuedActions, 1, action)
    end,
}
_G.ISBaseTimedAction = {
    new = function(cls, character)
        return setmetatable({ character = character }, { __index = cls })
    end,
    perform = function() end,
}
_G.ISEquipWeaponAction = {
    new = function(_, character, item)
        return { kind = "equip", character = character, item = item }
    end,
}
_G.ISInventoryTransferAction = {
    new = function(_, character, item, src, dst)
        return { kind = "transfer", character = character, item = item, src = src, dst = dst }
    end,
}

local function makeBottle(id, cap, amt, container)
    local fc = {
        capacity = cap,
        amount = amt,
        getFreeCapacity = function(self) return self.capacity - self.amount end,
        getAmount = function(self) return self.amount end,
    }
    return {
        id = id,
        container = container,
        getFluidContainer = function() return fc end,
        getContainer = function(self) return self.container end,
        setJobDelta = function() end,
    }
end

local function makePart(amount, capacity)
    return {
        amount = amount,
        capacity = capacity,
        getVehicle = function() return { id = "veh1" } end,
        getContainerContentAmount = function(self) return self.amount end,
        getContainerCapacity = function(self) return self.capacity end,
    }
end

local function makeChar(freeCap, full)
    local inv = {
        id = "mainInv",
        contains = function(_, item) return item ~= nil end,
    }
    return {
        inv = inv,
        freeCap = freeCap,
        full = full or false,
        getInventory = function(self) return self.inv end,
        hasFullInventory = function(self) return self.full end,
        getFreeInventoryCapacity = function(self) return self.freeCap end,
        stopOrTriggerSound = function() end,
    }
end

-- Minimal vanilla ISTakeGasolineFromVehicle & ISAddGasolineToVehicle
_G.ISTakeGasolineFromVehicle = {}
ISTakeGasolineFromVehicle.__index = ISTakeGasolineFromVehicle
function ISTakeGasolineFromVehicle:getDuration()
    self.itemStart = self.fluidCont:getAmount()
    self.tankStart = self.part:getContainerContentAmount()
    local freeInv = self.character:getFreeInventoryCapacity() / ZomboidGlobals.EquippedOrWornEncumbranceMultiplier
    local add = math.min(self.fluidCont:getFreeCapacity(), freeInv)
    local take = math.min(add, self.tankStart)
    self.tankTarget = self.tankStart - take
    self.itemTarget = self.itemStart + take
    return take * 50
end
function ISTakeGasolineFromVehicle:new(character, part, item, otherItems, unequipSecondary, unequipPrimary)
    local o = ISBaseTimedAction.new(self, character)
    o.part = part
    o.item = item
    o.otherItems = otherItems
    o.fluidCont = item:getFluidContainer()
    o.maxTime = o:getDuration()
    o.unequipSecondary = unequipSecondary
    o.unequipPrimary = unequipPrimary
    return o
end
function ISTakeGasolineFromVehicle:nextItem()
    if not self.otherItems then return nil end
    while #self.otherItems > 0 do
        local item = table.remove(self.otherItems, 1)
        if item and item:getFluidContainer():getFreeCapacity() > 0 and self.character:getInventory():contains(item, true) then
            return item
        end
    end
    return nil
end
function ISTakeGasolineFromVehicle:runAgain(intoItem)
    if not intoItem then return end
    ISTimedActionQueue.addAfter(self, ISTakeGasolineFromVehicle:new(self.character, self.part, intoItem, self.otherItems, self.unequipSecondary, self.unequipPrimary))
    ISTimedActionQueue.addAfter(self, ISEquipWeaponAction:new(self.character, intoItem))
    if intoItem:getContainer() ~= self.character:getInventory() then
        ISTimedActionQueue.addAfter(self, ISInventoryTransferAction:new(self.character, intoItem, intoItem:getContainer(), self.character:getInventory()))
    end
end
function ISTakeGasolineFromVehicle:perform()
    local item = self:nextItem()
    if item then
        self:runAgain(item)
    end
end

_G.ISAddGasolineToVehicle = {}
ISAddGasolineToVehicle.__index = ISAddGasolineToVehicle
function ISAddGasolineToVehicle:getDuration()
    self.tankStart = self.part:getContainerContentAmount()
    self.itemStart = self.fluidCont:getAmount()
    local add = self.part:getContainerCapacity() - self.tankStart
    local take = math.min(add, self.itemStart)
    self.tankTarget = self.tankStart + take
    self.itemTarget = self.itemStart - take
    return take * 25
end
function ISAddGasolineToVehicle:new(character, part, item, otherItems)
    local o = ISBaseTimedAction.new(self, character)
    o.part = part
    o.item = item
    o.otherItems = otherItems
    o.fluidCont = item:getFluidContainer()
    o.maxTime = o:getDuration()
    return o
end
function ISAddGasolineToVehicle:nextItem()
    if not self.otherItems then return nil end
    while #self.otherItems > 0 do
        local item = table.remove(self.otherItems, 1)
        if item and item:getFluidContainer():getAmount() > 0 and self.character:getInventory():contains(item, true) then
            return item
        end
    end
    return nil
end
function ISAddGasolineToVehicle:runAgain(intoItem)
    if not intoItem then return end
    ISTimedActionQueue.addAfter(self, ISAddGasolineToVehicle:new(self.character, self.part, intoItem, self.otherItems))
    ISTimedActionQueue.addAfter(self, ISEquipWeaponAction:new(self.character, intoItem))
    if intoItem:getContainer() ~= self.character:getInventory() then
        ISTimedActionQueue.addAfter(self, ISInventoryTransferAction:new(self.character, intoItem, intoItem:getContainer(), self.character:getInventory()))
    end
end
function ISAddGasolineToVehicle:perform()
    local item = self:nextItem()
    if item then
        self:runAgain(item)
    end
end

assert(loadfile(root .. "client/MZTVehicleFuelChainFix.lua"))()
bootCallbacks[1]()
startCallbacks[1]()

-- Scenario 1: Exact user bug — 3.0 L in wrecked car, 6 x 1.0 L bottles in backpack.
-- Even if MP server transmitPartModData lags (part.amount stays stale until late),
-- only bottles 1..3 run; bottle 4..6 are NEVER transferred out of backpack!
do
    local backpack = { id = "backpack" }
    local char = makeChar(20, false)
    local part = makePart(3.0, 40.0)
    local bottles = {}
    for i = 1, 6 do
        bottles[i] = makeBottle("b" .. i, 1.0, 0.0, backpack)
    end
    local first = table.remove(bottles, 1)
    first.container = char.inv

    local transferred = {}
    local siphoned = {}
    queuedActions = { ISTakeGasolineFromVehicle:new(char, part, first, bottles) }

    while #queuedActions > 0 do
        local act = table.remove(queuedActions, 1)
        if act.kind == "transfer" then
            transferred[#transferred + 1] = act.item.id
            act.item.container = act.dst
        elseif act.kind == "equip" then
            -- no-op
        else
            siphoned[#siphoned + 1] = act.item.id
            -- Intentionally keep part.amount STALE (MP packet delay) during perform()!
            act:perform()
        end
    end

    assert(#siphoned == 3, "expected exactly 3 bottles siphoned, got " .. tostring(#siphoned))
    assert(siphoned[1] == "b1" and siphoned[2] == "b2" and siphoned[3] == "b3")
    assert(#transferred == 2, "expected only b2 and b3 taken from backpack, got " .. tostring(#transferred))
    assert(transferred[1] == "b2" and transferred[2] == "b3")
    assert(#bottles == 3, "expected b4..b6 to remain untouched in otherItems")
end

-- Scenario 2: Partial last bottle (2.3 L in car, 1.0 L bottles) — fills b1, b2, partial b3, stops before b4.
do
    local backpack = { id = "backpack" }
    local char = makeChar(20, false)
    local part = makePart(2.3, 40.0)
    local bottles = {}
    for i = 1, 5 do
        bottles[i] = makeBottle("p" .. i, 1.0, 0.0, backpack)
    end
    local first = table.remove(bottles, 1)
    first.container = char.inv

    local siphoned = {}
    queuedActions = { ISTakeGasolineFromVehicle:new(char, part, first, bottles) }
    while #queuedActions > 0 do
        local act = table.remove(queuedActions, 1)
        if not act.kind then
            siphoned[#siphoned + 1] = act.item.id
            act:perform()
            part.amount = math.max(0, part.amount - 1.0)
        end
    end
    assert(#siphoned == 3, "expected 3 bottles for 2.3L tank, got " .. tostring(#siphoned))
end

-- Scenario 3: Player inventory becomes full after bottle 2 (car still has 30 L).
do
    local backpack = { id = "backpack" }
    local char = makeChar(20, false)
    local part = makePart(30.0, 40.0)
    local bottles = {}
    for i = 1, 5 do
        bottles[i] = makeBottle("f" .. i, 1.0, 0.0, backpack)
    end
    local first = table.remove(bottles, 1)
    first.container = char.inv

    local siphoned = {}
    queuedActions = { ISTakeGasolineFromVehicle:new(char, part, first, bottles) }
    while #queuedActions > 0 do
        local act = table.remove(queuedActions, 1)
        if not act.kind then
            siphoned[#siphoned + 1] = act.item.id
            if #siphoned == 2 then
                char.full = true
            end
            act:perform()
        end
    end
    assert(#siphoned == 2, "expected chain to stop when inventory full, got " .. tostring(#siphoned))
end

-- Scenario 4: Mirror bug — Add All gasoline to vehicle tank (37.5 / 40.0 L, 5 x 1.0 L cans in backpack).
-- Should use c1, c2, partial c3 and NEVER pull c4 or c5 from backpack even with stale MP tank amount.
do
    local backpack = { id = "backpack" }
    local char = makeChar(20, false)
    local part = makePart(37.5, 40.0)
    local cans = {}
    for i = 1, 5 do
        cans[i] = makeBottle("c" .. i, 1.0, 1.0, backpack)
    end
    local first = table.remove(cans, 1)
    first.container = char.inv

    local transferred = {}
    local added = {}
    queuedActions = { ISAddGasolineToVehicle:new(char, part, first, cans) }
    while #queuedActions > 0 do
        local act = table.remove(queuedActions, 1)
        if act.kind == "transfer" then
            transferred[#transferred + 1] = act.item.id
        elseif not act.kind then
            added[#added + 1] = act.item.id
            -- Keep part.amount stale to simulate MP delay!
            act:perform()
        end
    end
    assert(#added == 3, "expected exactly 3 cans added for 2.5L remaining tank space, got " .. tostring(#added))
    assert(#transferred == 2 and transferred[1] == "c2" and transferred[2] == "c3")
    assert(#cans == 2, "expected c4..c5 untouched")
end

-- Scenario 6: B42.23 signature. The game packs the action for the server from the
-- parameter NAMES of new(), and the menu passes unequipSecondary/unequipPrimary.
do
    -- debug.getlocal cannot read parameter names of a function in Lua 5.1: check the source.
    local fh = assert(io.open(root .. "client/MZTVehicleFuelChainFix.lua", "rb"))
    local src = fh:read("*a")
    fh:close()
    assert(src:find("function ISTakeGasolineFromVehicle:new%(character, part, item, otherItems, unequipSecondary, unequipPrimary%)"),
        "siphon new wrapper must keep the vanilla B42.23 parameter list")
    assert(src:find("function ISAddGasolineToVehicle:new%(character, part, item, otherItems%)"),
        "add new wrapper must keep the vanilla parameter list")
    local backpack = { id = "backpack" }
    local char = makeChar(20, false)
    local part = makePart(30.0, 40.0)
    local bottles = {}
    for i = 1, 4 do
        bottles[i] = makeBottle("u" .. i, 1.0, 0.0, backpack)
    end
    local first = table.remove(bottles, 1)
    first.container = char.inv

    local seen = {}
    queuedActions = { ISTakeGasolineFromVehicle:new(char, part, first, bottles, true, false) }
    while #queuedActions > 0 do
        local act = table.remove(queuedActions, 1)
        if not act.kind then
            seen[#seen + 1] = act
            act:perform()
            part.amount = part.amount - 1.0
        end
    end
    assert(#seen == 4, "expected 4 bottles in chain, got " .. #seen)
    for i = 1, #seen do
        assert(seen[i].unequipSecondary == true and seen[i].unequipPrimary == false,
            "unequip flags lost at chain step " .. i)
    end
end

-- Scenario 7: carry capacity shrinks as bottles fill; chain must stop when it is gone.
do
    local backpack = { id = "backpack" }
    local char = makeChar(0.9, false)
    local part = makePart(30.0, 40.0)
    local bottles = {}
    for i = 1, 5 do
        bottles[i] = makeBottle("w" .. i, 1.0, 0.0, backpack)
    end
    local first = table.remove(bottles, 1)
    first.container = char.inv

    local siphoned = 0
    queuedActions = { ISTakeGasolineFromVehicle:new(char, part, first, bottles) }
    while #queuedActions > 0 do
        local act = table.remove(queuedActions, 1)
        if not act.kind then
            siphoned = siphoned + 1
            local taken = math.min(1.0, char.freeCap / 0.3)
            char.freeCap = math.max(0, char.freeCap - taken * 0.3)
            part.amount = part.amount - taken
            act:perform()
        end
    end
    assert(siphoned == 3, "expected 3 bottles until carry capacity ran out, got " .. siphoned)
    assert(#bottles == 2, "expected w4..w5 untouched")
end
-- Scenario 5: Dedicated server environment must no-op.
_G.isServer = function() return true end
_G.isClient = function() return false end
local prevBoot = #bootCallbacks
assert(loadfile(root .. "client/MZTVehicleFuelChainFix.lua"))()
assert(#bootCallbacks == prevBoot, "expected dedicated server load to no-op")

_G.next = _orig_next
print("vehicle_fuel_chain_fix: all assertions passed")
