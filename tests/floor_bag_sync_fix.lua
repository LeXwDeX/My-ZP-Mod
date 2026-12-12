-- Regression tests for 0.3.15 floor-drop deduplication, open floor-bag
-- resolution, 2-phase findBag around 4,300-item bags, and YAII no-op resync.
-- Simulate Kahlua where global next() does not exist.
local _orig_next = _G.next
_G.next = nil

local root = arg[1] or "mods/MyZombieTweaks/common/media/lua"
package.path = root .. "/shared/?.lua;" .. package.path

local function makeArrayList(tbl)
    local arr = tbl or {}
    return {
        _data = arr,
        size = function(self) return #self._data end,
        get = function(self, idx) return self._data[idx + 1] end,
        add = function(self, val) self._data[#self._data + 1] = val end,
    }
end

-- =========================================================================
-- Part 1: Server-side tests (TimeScaleInventoryServer.lua)
-- =========================================================================
local clock = 1000
function getTimestampMs() return clock end
function isServer() return true end
function isClient() return false end
function instanceof(obj, cls) return obj and obj._class == cls end
ArrayList = { new = function() return makeArrayList({}) end }

local function makeEvent()
    return { Add = function() end, Remove = function() end }
end
Events = { OnClientCommand = makeEvent(), OnServerStarted = makeEvent() }
local registeredHandlers = {}
Events.OnClientCommand.Add = function(h) registeredHandlers[#registeredHandlers + 1] = h end

local serverCommands = {}
function sendServerCommand(_, module, command, args)
    serverCommands[#serverCommands + 1] = { module = module, command = command, args = args }
end
local removedPackets = {}
local addedPackets = {}
function sendRemoveItemFromContainer(container, item)
    removedPackets[#removedPackets + 1] = { container = container, item = item }
end
function sendRemoveItemsFromContainer(container, list)
    for i = 0, list:size() - 1 do
        removedPackets[#removedPackets + 1] = { container = container, item = list:get(i) }
    end
end
function sendAddItemToContainer(container, item)
    addedPackets[#addedPackets + 1] = { container = container, item = item }
end
function sendAddItemsToContainer(container, list)
    for i = 0, list:size() - 1 do
        addedPackets[#addedPackets + 1] = { container = container, item = list:get(i) }
    end
end

local function makeItem(id, category, inv)
    return {
        id = id,
        category = category or "Misc",
        inv = inv,
        worldItem = nil,
        favorite = false,
        getID = function(self) return self.id end,
        getCategory = function(self) return self.category end,
        getInventory = function(self) return self.inv end,
        getWorldItem = function(self) return self.worldItem end,
        setWorldItem = function(self, w) self.worldItem = w end,
        isFavorite = function(self) return self.favorite end,
    }
end

local function makeContainer(kind, containingItem)
    local c = {
        kind = kind,
        items = {},
        itemList = {},
        containingItem = containingItem,
        dirtyCount = 0,
        syncCount = 0,
    }
    function c:getType() return self.kind end
    function c:getContainingItem() return self.containingItem end
    function c:getItemById(id) return self.items[id] end
    function c:contains(item) return item ~= nil and self.items[item:getID()] == item end
    function c:getItems() return makeArrayList(self.itemList) end
    function c:hasRoomFor() return true end
    function c:isItemAllowed() return true end
    function c:AddItem(item)
        self.items[item:getID()] = item
        self.itemList[#self.itemList + 1] = item
        return item
    end
    function c:DoAddItemBlind(item) self:AddItem(item) end
    function c:DoRemoveItem(item)
        for i = #self.itemList, 1, -1 do
            if self.itemList[i] == item then
                table.remove(self.itemList, i)
                self.items[item:getID()] = nil
                if self.itemIndex then
                    self.itemIndex[item:getID()] = nil
                end
                return
            end
        end
    end
    function c:setDrawDirty(dirty)
        assert(dirty == true)
        self.dirtyCount = self.dirtyCount + 1
    end
    function c:requestSync()
        self.syncCount = self.syncCount + 1
    end
    return c
end

ItemContainer = {
    new = function(kind)
        return makeContainer(kind, nil)
    end,
}

local floorDrops = {}
ISTransferAction = {
    canDropOnFloor = function() return true end,
    removeItemOnCharacter = function() return true end,
    transferItem = function(_, player, item, src, dest, dropSquare)
        src:DoRemoveItem(item)
        sendRemoveItemFromContainer(src, item)
        if dest:getType() == "floor" then
            local wi = {
                _class = "IsoWorldInventoryObject",
                item = item,
                square = dropSquare,
                getItem = function(self) return self.item end,
                getSquare = function(self) return self.square end,
            }
            item:setWorldItem(wi)
            dropSquare._worldObjects[#dropSquare._worldObjects + 1] = wi
            floorDrops[#floorDrops + 1] = { item = item, square = dropSquare }
        else
            dest:AddItem(item)
        end
        return item
    end,
}

local function makeSquare(x, y, z)
    local sq = {
        x = x, y = y, z = z,
        _worldObjects = {},
        _objects = {},
        _moving = {},
    }
    function sq:getX() return self.x end
    function sq:getY() return self.y end
    function sq:getZ() return self.z end
    function sq:getWorldObjects() return makeArrayList(self._worldObjects) end
    function sq:getObjects() return makeArrayList(self._objects) end
    function sq:getMovingObjects() return makeArrayList(self._moving) end
    return sq
end

local sqCenter = makeSquare(12026, 2212, 0)
local sqAdjacent = makeSquare(12027, 2212, 0)
local squares = {
    ["12026:2212:0"] = sqCenter,
    ["12027:2212:0"] = sqAdjacent,
}
function getCell()
    return {
        getGridSquare = function(_, x, y, z)
            return squares[tostring(x) .. ":" .. tostring(y) .. ":" .. tostring(z)]
        end,
    }
end

-- Build a 4,500-item carried backpack inside player inventory to verify that
-- VISIT_BUDGET (6000) is NOT exhausted before finding a nearby floor bag!
local playerInv = makeContainer("inventory", nil)
local giantBagInv = makeContainer("Bag_Giant", nil)
local giantBagItem = makeItem(500001, "Container", giantBagInv)
giantBagInv.containingItem = giantBagItem
for i = 1, 4500 do
    giantBagInv:AddItem(makeItem(600000 + i, "Misc", nil))
end
playerInv:AddItem(giantBagItem)
-- Second giant bag so deep scan of playerInv would exceed 6000 visits if run first!
local giantBagInv2 = makeContainer("Bag_Giant2", nil)
local giantBagItem2 = makeItem(500002, "Container", giantBagInv2)
giantBagInv2.containingItem = giantBagItem2
for i = 1, 2500 do
    giantBagInv2:AddItem(makeItem(700000 + i, "Misc", nil))
end
playerInv:AddItem(giantBagItem2)

-- Floor bag (id=1135969575) sitting on adjacent square with a PropaneTank (id=925956768)
local floorBagInv = makeContainer("Bag_Legendary", nil)
local floorBagItem = makeItem(1135969575, "Container", floorBagInv)
floorBagInv.containingItem = floorBagItem
local propaneTank = makeItem(925956768, "Misc", nil)
floorBagInv:AddItem(propaneTank)
local floorBagWO = {
    _class = "IsoWorldInventoryObject",
    item = floorBagItem,
    square = sqAdjacent,
    getItem = function(self) return self.item end,
    getSquare = function(self) return self.square end,
}
floorBagItem:setWorldItem(floorBagWO)
sqAdjacent._worldObjects[#sqAdjacent._worldObjects + 1] = floorBagWO

local player = {
    onlineId = 7,
    getOnlineID = function(self) return self.onlineId end,
    getUsername = function() return "LeX" end,
    getInventory = function() return playerInv end,
    getCurrentSquare = function() return sqCenter end,
    getPlayerNum = function() return 0 end,
}

dofile(root .. "/shared/TimeScaleInventoryServer.lua")
function getFilenameOfClosure() return "YAIITransferServer.lua" end
local yaiiCalls = 0
Events.OnClientCommand.Add(function()
    yaiiCalls = yaiiCalls + 1
    -- Simulate YAII skipping a stale floor->inv drag (moved=0)
end)
assert(#registeredHandlers == 1, "TimeScaleInventoryServer must wrap YAII handler")
local dispatch = registeredHandlers[1]

-- Test 1: Drop PropaneTank from floor bag (with 7,000 items in player's backpacks!)
-- Must find bag:1135969575 via Phase 1 shallow search, drop strictly once, and NOT call YAII.
dispatch("YAIITransfer", "batch", player, {
    src = "bag:1135969575",
    dest = "floor:12026:2212:0",
    itemIds = "925956768",
})
assert(yaiiCalls == 0, "bag -> floor must be handled by TimeScaleInventoryServer, not YAII")
assert(#floorDrops == 1, "item must be dropped on floor exactly once")
assert(floorBagInv:getItemById(925956768) == nil, "item must be removed from floor bag on server")
assert(#removedPackets == 1 and removedPackets[1].container == floorBagInv, "remove packet must target floor bag")
assert(#serverCommands == 1 and serverCommands[1].command == "containerResync")
local firstResync = serverCommands[1].args
assert(firstResync.removedBags and #firstResync.removedBags == 1)
assert(firstResync.removedBags[1].bagId == 1135969575 and firstResync.removedBags[1].ids[1] == 925956768)

-- Test 2: Repeated drag of the SAME already-dropped PropaneTank from stale UI!
-- Must NEVER duplicate on floor AND must emit removedBags + force=true to heal client ghost!
dispatch("YAIITransfer", "batch", player, {
    src = "bag:1135969575",
    dest = "floor:12026:2212:0",
    itemIds = "925956768",
})
assert(yaiiCalls == 0, "stale bag -> floor must stay in TimeScaleInventoryServer")
assert(#floorDrops == 1, "must NEVER duplicate an item already dropped on floor")
assert(#serverCommands == 2)
local healResync = serverCommands[2].args
assert(healResync.force == true, "partial/zero move must set force=true")
assert(healResync.removedBags and #healResync.removedBags == 1, "stale bag ID must be reported for client removal")
assert(healResync.removedBags[1].bagId == 1135969575 and healResync.removedBags[1].ids[1] == 925956768)

-- Test 2b: Unknown bag + floor destination must NOT reach YAII, which would
-- find the already-dropped item on the floor and duplicate it.
dispatch("YAIITransfer", "batch", player, {
    src = "bag:999999999",
    dest = "floor:12026:2212:0",
    itemIds = "925956768",
})
assert(yaiiCalls == 0, "unresolved bag -> floor must not delegate to YAII")
assert(#floorDrops == 1, "unresolved bag must not duplicate the floor item")
assert(#serverCommands == 3, "unresolved bag must force a client resync")
assert(serverCommands[3].args.force == true, "unresolved bag resync must set force=true")

-- Test 3: Favorite item must NOT be dropped to floor
local favItem = makeItem(925956769, "Misc", nil)
favItem.favorite = true
floorBagInv:AddItem(favItem)
dispatch("YAIITransfer", "batch", player, {
    src = "bag:1135969575",
    dest = "floor:12026:2212:0",
    itemIds = "925956769",
})
assert(#floorDrops == 1, "favorite item must not be dropped to floor")
assert(floorBagInv:getItemById(925956769) == favItem, "favorite item stays in bag")

-- Test 4: Delegated YAII no-op/skip (floor -> inv where YAII moves 0 items) must force client resync
dispatch("YAIITransfer", "batch", player, {
    src = "floor:12026:2212:0",
    dest = "inv",
    itemIds = "1135969575",
})
assert(yaiiCalls == 1, "floor -> inv must delegate to YAII")
local skipResync = serverCommands[#serverCommands].args
assert(skipResync.force == true, "YAII skipped/no-op batch must set force=true so client rebuilds panes")

-- =========================================================================
-- Part 2: Client-side tests (TimeScaleInventoryFix.lua)
-- =========================================================================
function isServer() return false end
function isClient() return true end
function getNumActivePlayers() return 1 end
function getSpecificPlayer(n) assert(n == 0); return player end

local tickCb
local clientRecv
Events = {
    OnTick = {
        Add = function(cb) tickCb = cb end,
        Remove = function() tickCb = nil end,
    },
    OnGameStart = makeEvent(),
    OnServerCommand = { Add = function(cb) clientRecv = cb end },
}

-- Simulate client state where floorBagInv (id=1135969575) still holds a ghost PropaneTank
-- AND floorBagInv IS currently selected as loot.inventoryPane.inventory!
floorBagInv:AddItem(propaneTank)
assert(floorBagInv:getItemById(925956768) == propaneTank)
local beforeDirty = floorBagInv.dirtyCount
local bagPaneRefreshes = 0

local lootPage = {
    visible = true,
    inventoryPane = {
        inventory = floorBagInv,
        refreshContainer = function() bagPaneRefreshes = bagPaneRefreshes + 1 end,
    },
    backpacks = { { inventory = floorBagInv } },
    getIsVisible = function(self) return self.visible end,
    refreshCount = 0,
    refreshBackpacks = function(self) self.refreshCount = self.refreshCount + 1 end,
}
local invPage = {
    visible = true,
    inventoryPane = { inventory = playerInv, refreshContainer = function() end },
    backpacks = {},
    getIsVisible = function(self) return self.visible end,
    refreshCount = 0,
    refreshBackpacks = function(self) self.refreshCount = self.refreshCount + 1 end,
}
function getPlayerLoot() return lootPage end
function getPlayerInventory() return invPage end

dofile(root .. "/client/TimeScaleInventoryFix.lua")
assert(clientRecv, "client OnServerCommand must register")

-- Deliver removedBags for bag:1135969575 while it IS loot.inventoryPane.inventory!
clientRecv("MyZombieTweaks", "containerResync", {
    playerId = 7,
    force = false,
    removedBags = { { bagId = 1135969575, ids = { 925956768 } } },
})
assert(floorBagInv:getItemById(925956768) == nil, "open floor bag must remove ghost item")
assert(bagPaneRefreshes == 1, "open bag pane must re-enumerate its item list")
assert(floorBagInv.dirtyCount == beforeDirty + 1, "applyRemovedBags must call setDrawDirty(true)")
assert(tickCb == nil, "bags-only resync must not schedule a full pane rebuild")
assert(lootPage.refreshCount == 0 and invPage.refreshCount == 0,
    "bags-only resync must not call refreshBackpacks")

-- H3 regression: if the in-place pane refresh throws, the ghost must still be
-- healed by falling back to the settled full rebuild instead of returning early.
floorBagInv:AddItem(propaneTank)
lootPage.inventoryPane.inventory = floorBagInv
lootPage.inventoryPane.refreshContainer = function() error("forced refresh failure") end
tickCb = nil
clientRecv("MyZombieTweaks", "containerResync", {
    playerId = 7,
    force = false,
    removedBags = { { bagId = 1135969575, ids = { 925956768 } } },
})
assert(floorBagInv:getItemById(925956768) == nil, "failed pane refresh must still remove ghost")
assert(tickCb ~= nil, "failed pane refresh must fall back to full rebuild")

-- Also verify world-object fallback when the floor bag is NOT even open in loot pane!
floorBagInv:AddItem(propaneTank)
lootPage.inventoryPane.inventory = makeContainer("floor", nil)
lootPage.backpacks = {}
local beforeDirty2 = floorBagInv.dirtyCount
clientRecv("MyZombieTweaks", "containerResync", {
    playerId = 7,
    force = false,
    removedBags = { { bagId = 1135969575, ids = { 925956768 } } },
    containers = { 1135969575 },
})
assert(floorBagInv:getItemById(925956768) == nil, "closed nearby floor bag must still be found via worldObjects")
assert(floorBagInv.dirtyCount == beforeDirty2 + 1, "closed nearby floor bag must be marked dirty")
assert(tickCb ~= nil, "resync must schedule tick")
local beforeSync = floorBagInv.syncCount
tickCb()
assert(floorBagInv.syncCount == beforeSync + 1, "requestBagSync must also find floor bag via worldObjects")

-- H3 nested-item regression: getItemById is recursive, but DoRemoveItem only
-- removes a direct child. A recursive hit must not be reported as removed.
local originalGetById = floorBagInv.getItemById
local nested = makeItem(925956771, "Misc", nil)
floorBagInv.nested = nested
floorBagInv.getItemById = function(self, id)
    if id == 925956771 then
        return nested
    end
    return originalGetById(self, id)
end
lootPage.inventoryPane.inventory = makeContainer("floor", nil)
local beforeNestedDirty = floorBagInv.dirtyCount
clientRecv("MyZombieTweaks", "containerResync", {
    playerId = 7,
    force = false,
    removedBags = { { bagId = 1135969575, ids = { 925956771 } } },
})
assert(floorBagInv.nested == nested, "nested item must not be falsely removed")
assert(floorBagInv.dirtyCount == beforeNestedDirty,
    "non-direct removal must not be reported as healed")

print("FLOOR_BAG_SYNC_FIX_TEST_OK: floor drop dedup, ghost heal, 2-phase findBag, open/world floor bag resolve, nested no-op guard, YAII noop force")

_G.next = _orig_next
