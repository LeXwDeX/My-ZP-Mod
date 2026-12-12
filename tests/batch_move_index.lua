-- Regression: a bag-to-inventory batch must not use the Java O(n)
-- getItemById/contains once per requested item. A 4,300-item bag with a
-- 489-item batch is millions of comparisons; the server builds one direct
-- index and uses a size check after removal instead.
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

function getTimestampMs() return 1000 end
function isServer() return true end
function isClient() return false end
function instanceof() return false end
ArrayList = { new = function() return makeArrayList({}) end }

local function makeEvent()
    return { Add = function() end, Remove = function() end }
end
Events = { OnClientCommand = makeEvent(), OnServerStarted = makeEvent() }
local registered = {}
Events.OnClientCommand.Add = function(h) registered[#registered + 1] = h end

function sendServerCommand(_, module, command, args)
    _G.lastServerCommand = { module = module, command = command, args = args }
end
function sendRemoveItemFromContainer() end
function sendAddItemToContainer() end
function sendRemoveItemsFromContainer() end
function sendAddItemsToContainer() end

local function makeItem(id, category, inv)
    return {
        id = id,
        category = category or "Misc",
        inv = inv,
        getID = function(self) return self.id end,
        getCategory = function(self) return self.category end,
        getInventory = function(self) return self.inv end,
        getWorldItem = function() return nil end,
        isFavorite = function() return false end,
    }
end

local function makeContainer(kind, containingItem)
    local c = {
        kind = kind,
        items = {},
        itemList = {},
        itemIndex = {},
        containingItem = containingItem,
        getByIdCalls = 0,
        containsCalls = 0,
        comparisons = 0,
    }
    function c:getType() return self.kind end
    function c:getContainingItem() return self.containingItem end
    function c:getItemById(id)
        self.getByIdCalls = self.getByIdCalls + 1
        -- Deliberately linear, like ItemContainer.getItemById.
        for i = 1, #self.itemList do
            local item = self.itemList[i]
            self.comparisons = self.comparisons + 1
            if item:getID() == id then
                return item
            end
        end
        return nil
    end
    function c:contains(item)
        self.containsCalls = self.containsCalls + 1
        for i = 1, #self.itemList do
            self.comparisons = self.comparisons + 1
            if self.itemList[i] == item then
                return true
            end
        end
        return false
    end
    function c:getItems() return makeArrayList(self.itemList) end
    function c:hasRoomFor() return true end
    function c:isItemAllowed() return true end
    function c:AddItem(item)
        self.items[item:getID()] = item
        self.itemList[#self.itemList + 1] = item
        self.itemIndex[item:getID()] = item
        return item
    end
    function c:DoRemoveItem(item)
        self.items[item:getID()] = nil
        self.itemIndex[item:getID()] = nil
        for i = #self.itemList, 1, -1 do
            if self.itemList[i] == item then
                table.remove(self.itemList, i)
                return
            end
        end
    end
    return c
end

ItemContainer = { new = function(kind) return makeContainer(kind, nil) end }
ISTransferAction = {
    canDropOnFloor = function() return true end,
    removeItemOnCharacter = function() return true end,
    transferItem = function(_, _, item, src, dest)
        src:DoRemoveItem(item)
        dest:AddItem(item)
        return item
    end,
}

local playerInv = makeContainer("inventory", nil)
local bagInv = makeContainer("Bag", nil)
local bagItem = makeItem(500001, "Container", bagInv)
bagInv.containingItem = bagItem
playerInv:AddItem(bagItem)

for i = 1, 4300 do
    bagInv:AddItem(makeItem(600000 + i, "Misc", nil))
end

local square = { getX = function() return 10 end, getY = function() return 10 end, getZ = function() return 0 end }
local player = {
    getOnlineID = function() return 7 end,
    getUsername = function() return "test" end,
    getInventory = function() return playerInv end,
    getCurrentSquare = function() return square end,
}
function getCell() return { getGridSquare = function() return nil end } end
function getOnlinePlayers() return nil end

dofile(root .. "/shared/TimeScaleInventoryServer.lua")
function getFilenameOfClosure() return "YAIITransferServer.lua" end
Events.OnClientCommand.Add(function() end)
local dispatch = registered[1]
assert(dispatch, "server handler must register")

local ids = {}
for i = 1, 489 do
    ids[i] = 600000 + i
end
dispatch("YAIITransfer", "batch", player, {
    src = "bag:500001",
    dest = "inv",
    itemIds = table.concat(ids, ","),
})

assert(#bagInv.itemList == 3811, "requested 489 of 4300 source items must move")
assert(#playerInv.itemList == 490, "destination must receive requested items plus the bag")
assert(bagInv.getByIdCalls == 0, "direct batch must not call getItemById per item")
assert(bagInv.containsCalls == 0, "direct batch must not call contains per item")
assert(bagInv.comparisons == 0, "direct batch must not perform linear scans on source")
assert(lastServerCommand and lastServerCommand.command == "containerResync")
-- H1 regression: ItemContainer:AddItem can return nil instead of throwing when
-- the destination rejects the item. The source must be restored, not silently
-- deleted, and the batch must force a resync.
local beforeReject = #bagInv.itemList
local originalAddItem = playerInv.AddItem
playerInv.AddItem = function() return nil end
lastServerCommand = nil
dispatch("YAIITransfer", "batch", player, {
    src = "bag:500001",
    dest = "inv",
    itemIds = tostring(600490),
})
assert(#bagInv.itemList == beforeReject, "rejected destination must restore the source item")
assert(lastServerCommand and lastServerCommand.command == "containerResync",
    "rejected destination must force a resync")

-- H2 regression: a packet-send failure after a successful server move must not
-- be swallowed. With a non-bag source there is no removedBags entry, so only
-- the send-failure path can force the client resync.
playerInv.AddItem = originalAddItem
local testItem = makeItem(800001, "Misc", nil)
playerInv:AddItem(testItem)
local oldSendAddOne = sendAddItemToContainer
local oldSendAddMany = sendAddItemsToContainer
sendAddItemToContainer = function() error("forced add packet failure") end
sendAddItemsToContainer = function() error("forced add packet failure") end
lastServerCommand = nil
dispatch("YAIITransfer", "batch", player, {
    src = "inv",
    dest = "bag:500001",
    itemIds = "800001",
})
assert(bagInv:getItemById(800001) == testItem, "server move must still complete before packet failure")
assert(lastServerCommand and lastServerCommand.command == "containerResync",
    "failed add packet must force a resync")
assert(lastServerCommand.args.force == true, "packet failure must use force=true")
sendAddItemToContainer = oldSendAddOne
sendAddItemsToContainer = oldSendAddMany

print("BATCH_MOVE_INDEX_TEST_OK: indexed batch + rejected-add rollback + packet-failure resync")
