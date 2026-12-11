-- Run with lua5.1 tests/world_container_sync.lua mods/MyZombieTweaks/common/media/lua
local root = assert(arg[1])
package.path = root .. "/shared/?.lua;" .. package.path
local clock = 1000
function getTimestampMs() return clock end
function isServer() return true end

local function event()
    return { Add = function() end, Remove = function() end }
end
Events = { OnClientCommand = event(), OnServerStarted = event() }
local commands = {}
Events.OnClientCommand.Add = function(handler) commands[#commands + 1] = handler end
local corrections = {}
function sendServerCommand(_, _, command, args)
    if command == "worldContainerPrune" then corrections[#corrections + 1] = args end
end
local removals, additions = 0, 0
function sendRemoveItemFromContainer() removals = removals + 1 end
function sendAddItemToContainer() additions = additions + 1 end

local function item(id)
    return { getID = function() return id end }
end
local function container(items)
    return {
        items = items, redraws = 0,
        getItemById = function(self, id) return self.items[id] end,
        getType = function() return "metal_shelves" end,
        DoRemoveItem = function(self, target) self.items[target:getID()] = nil end,
        setDrawDirty = function(self, dirty) assert(dirty); self.redraws = self.redraws + 1 end,
    }
end
local first = container({})
local second = container({})
local function obj(box)
    return {
        getContainerCount = function() return 1 end,
        getContainerByIndex = function(_, index) assert(index == 0); return box end,
    }
end
local objects = { obj(first), obj(second) }
local square = {
    getX = function() return 2606 end,
    getY = function() return 10892 end,
    getZ = function() return 0 end,
    getObjects = function()
        return { size = function() return #objects end, get = function(_, i) return objects[i + 1] end }
    end,
}
function getCell()
    return { getGridSquare = function(_, x, y, z)
        if x == 2606 and y == 10892 and z == 0 then return square end
    end }
end
local inventory = container({})
local player = {
    getCurrentSquare = function() return square end,
    getInventory = function() return inventory end,
    getOnlineID = function() return 7 end,
    getUsername = function() return "tester" end,
}

dofile(root .. "/shared/TimeScaleInventoryServer.lua")
function getFilenameOfClosure() return "YAIITransferServer.lua" end
local move
Events.OnClientCommand.Add(function()
    if move then
        local target = first:getItemById(move)
        assert(target)
        first:DoRemoveItem(target)
        sendRemoveItemFromContainer(first, target)
        inventory.items[move] = target
        sendAddItemToContainer(inventory, target)
    end
end)
assert(#commands == 1)
local source = "obj:2606:10892:0:0:0:metal_shelves"
local function batch(ids, from)
    commands[1]("YAIITransfer", "batch", player, { src = from or source, dest = "inv", itemIds = ids })
end
first.items[1], first.items[2] = item(1), item(2)
move = 1
batch("1,99")
assert(removals == 1 and additions == 1, "normal packets should still be sent")
assert(#corrections == 1 and #corrections[1].ids == 1 and corrections[1].ids[1] == 99)
assert(corrections[1].source == source and corrections[1].playerId == 7)
move = nil
batch("2")
assert(#corrections == 1, "existing item rejected by original handler must not be pruned")
batch("100", "obj:2620:10892:0:0:0:metal_shelves")
batch("100", "obj:2606:10892:0:1:0:crate")
assert(#corrections == 1, "out-of-range and mismatched containers must not be pruned")
batch("100", "obj:2606:10892:0:1:0:metal_shelves")
batch("101"); batch("102"); batch("103")
assert(#corrections == 4, "server rate limit")
clock = 2000
batch("103")
assert(#corrections == 5, "server rate limit expires")

function isClient() return true end
function getNumActivePlayers() return 1 end
function getSpecificPlayer(n) assert(n == 0); return player end
local redraws = 0
local loot = {
    getIsVisible = function() return true end,
    refreshBackpacks = function(self) self.inventoryPane:refreshContainer() end,
    inventoryPane = { refreshContainer = function() redraws = redraws + 1 end },
}
local receive
function getPlayerLoot(_) return loot end
Events.OnServerCommand = { Add = function(handler) receive = handler end }
Events.OnGameStart = event()
dofile(root .. "/client/TimeScaleInventoryFix.lua")
first.items[99], second.items[99] = item(99), item(99)
receive("MyZombieTweaks", "worldContainerPrune", { source = source, playerId = 8, ids = { 99 } })
assert(first.items[99] and second.items[99] and redraws == 0)
receive("MyZombieTweaks", "worldContainerPrune", corrections[1])
assert(not first.items[99] and first.items[2], "only confirmed stale entry should be removed")
assert(second.items[99] and inventory.items[1], "neighbor container and inventory must survive")
assert(first.redraws == 1 and redraws == 1)
receive("MyZombieTweaks", "worldContainerPrune", corrections[1])
assert(redraws == 1, "repeated notification must be harmless")
print("WORLD_CONTAINER_SYNC_PASS server fallback, mixed batch, rejection, exact identity, throttling, client redraw")
