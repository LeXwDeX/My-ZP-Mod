-- Simulate Kahlua where global next() does not exist.
local _orig_next = _G.next
_G.next = nil

local root = "mods/MyZombieTweaks/common/media/lua/"
local currentTick = 0
local tickCallback
local serverCommand
local rebuilds = {}
local dirtyMarks = {}

local function makeContainer(kind)
    local container = { kind = kind, items = {}, syncs = 0 }
    function container:getType()
        return self.kind
    end
    function container:getItemById(id)
        return self.items[id]
    end
    function container:getItems()
        return { size = function() return 0 end }
    end
    function container:DoRemoveItem(item)
        self.items[item:getID()] = nil
    end
    function container:setDrawDirty(dirty)
        assert(dirty == true)
        dirtyMarks[self] = (dirtyMarks[self] or 0) + 1
    end
    function container:requestSync()
        self.syncs = self.syncs + 1
    end
    return container
end

local function makePage(kind)
    local pane = { inventory = makeContainer(kind), listRefreshes = 0 }
    function pane:refreshContainer()
        self.listRefreshes = self.listRefreshes + 1
    end
    local page = { inventoryPane = pane, visible = true, rebuilds = 0 }
    function page:getIsVisible()
        return self.visible
    end
    function page:refreshBackpacks()
        self.rebuilds = self.rebuilds + 1
        rebuilds[#rebuilds + 1] = { self, currentTick }
        self.inventoryPane:refreshContainer()
    end
    return page
end

local loot = makePage("proxInv")
local inventory = makePage("inventory")
local player = { onlineId = 42 }
function player:getPlayerNum()
    return 0
end
function player:getOnlineID()
    return self.onlineId
end
function player:getInventory()
    return inventory.inventoryPane.inventory
end

isClient = function() return true end
getSpecificPlayer = function() return player end
getPlayerInventory = function() return inventory end
getPlayerLoot = function() return loot end
getNumActivePlayers = function() return 1 end
local worldContainer = makeContainer("shelf")
MZTWorldContainerSync = {
    MAX_ITEMS = 32,
    find = function(_, source)
        assert(source == "shelf")
        return worldContainer
    end,
}
package.loaded.MZTWorldContainerSync = true

Events = {
    OnTick = {
        Add = function(cb)
            assert(not tickCallback, "tick callback registered twice")
            tickCallback = cb
        end,
        Remove = function(cb)
            assert(tickCallback == cb, "removed a different tick callback")
            tickCallback = nil
        end,
    },
    OnGameStart = { Add = function(cb) cb() end },
    OnServerCommand = { Add = function(cb) serverCommand = cb end },
}

ISInventoryTransferAction = { perform = function() return "original", 17, false end }
dofile(root .. "client/TimeScaleInventoryFix.lua")

local function makeItem(id, category)
    return {
        getID = function() return id end,
        getCategory = function() return category end,
    }
end

local function transfer(item)
    local first, second, third = ISInventoryTransferAction.perform({ item = item, character = player })
    assert(first == "original" and second == 17 and third == false)
end

local function advance(count)
    for _ = 1, count do
        assert(tickCallback, "refresh lost its tick callback")
        currentTick = currentTick + 1
        tickCallback()
    end
end

local ordinary = makeItem(9001, "Misc")
transfer(ordinary)
advance(1)
assert(#rebuilds == 0, "first tick should not rebuild the container rails")
assert(dirtyMarks[inventory.inventoryPane.inventory] == 1)
assert(dirtyMarks[loot.inventoryPane.inventory] == 1)

transfer(ordinary)
transfer(ordinary)
advance(11)
assert(#rebuilds == 0, "rebuild ran before the last transfer settled")
advance(1)
assert(#rebuilds == 1 and rebuilds[1][1] == inventory, "inventory rail must run first")
advance(1)
assert(#rebuilds == 2 and rebuilds[2][1] == loot, "synthetic loot rail must rebuild")
assert(rebuilds[2][2] == rebuilds[1][2] + 1, "the two rails must run on separate ticks")
assert(not tickCallback)
assert(inventory.inventoryPane.listRefreshes == 1 and loot.inventoryPane.listRefreshes == 1)

-- A continuous stream still reaches its original bounded settlement deadline.
local before = #rebuilds
for _ = 1, 24 do
    transfer(ordinary)
    advance(1)
end
assert(#rebuilds == before + 1 and rebuilds[#rebuilds][1] == inventory)
advance(1)
assert(#rebuilds == before + 2 and rebuilds[#rebuilds][1] == loot and not tickCallback)

local bag = makeItem(19, "Container")
local bagInventory = makeContainer("bag")
local stale = makeItem(21, "Misc")
local untouched = makeItem(22, "Misc")
function bag:getInventory() return bagInventory end
bagInventory.items[21] = stale
bagInventory.items[22] = untouched
inventory.inventoryPane.inventory.items[19] = bag

serverCommand("MyZombieTweaks", "containerResync", {
    playerId = 42,
    force = true,
    containers = { 19 },
    removedBags = { { bagId = 19, ids = { 21 } } },
})
assert(not bagInventory.items[21] and bagInventory.items[22] == untouched)
advance(1)
assert(bagInventory.syncs == 1 and inventory.inventoryPane.inventory.syncs == 1)
assert(loot.inventoryPane.inventory.syncs == 1)
advance(11)
assert(bagInventory.syncs == 2 and inventory.inventoryPane.inventory.syncs == 2)
assert(loot.inventoryPane.inventory.syncs == 1)
advance(1)
assert(loot.inventoryPane.inventory.syncs == 2 and not tickCallback)

-- A late bag can still be located on the settled pass.
inventory.inventoryPane.inventory.items[19] = nil
transfer(bag)
advance(1)
assert(bagInventory.syncs == 2)
loot.inventoryPane.inventory.items[19] = bag
advance(11)
assert(bagInventory.syncs == 3)
local lootRebuilds = loot.rebuilds
player.onlineId = 99
advance(1)
assert(loot.rebuilds == lootRebuilds and not tickCallback, "discard stale deferred work")

worldContainer.items[21] = stale
worldContainer.items[22] = untouched
local beforePrune = loot.inventoryPane.listRefreshes
serverCommand("MyZombieTweaks", "worldContainerPrune", {
    playerId = 99, source = "shelf", ids = { 21 },
})
assert(not worldContainer.items[21] and worldContainer.items[22] == untouched)
assert(loot.inventoryPane.listRefreshes == beforePrune + 1, "prune must refresh the list exactly once")

loot.visible = false
local hiddenRebuilds = loot.rebuilds
transfer(ordinary)
advance(13)
assert(loot.rebuilds == hiddenRebuilds and not tickCallback, "do not rebuild hidden panels")

print("INVENTORY_PANE_REFRESH_TEST_OK: coalesced, split, bounded; bag and prune recovery intact")

_G.next = _orig_next
