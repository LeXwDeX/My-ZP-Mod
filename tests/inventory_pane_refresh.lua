package.path = "/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/client/?.lua;/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/shared/?.lua;" .. package.path

isClient = function() return true end
MZTWorldContainerSync = { MAX_ITEMS = 100, find = function() return nil end }

local invalidations = 0
local rebuilds = {}
local function makePage(kind)
    local inv = { kind = kind }
    function inv:getType() return self.kind end
    function inv:setDrawDirty(dirty)
        assert(dirty, "draw dirty must be set")
        invalidations = invalidations + 1
    end
    local pane = { inventory = inv }
    local page = { inventoryPane = pane, visible = true, kind = kind }
    function page:getIsVisible() return self.visible end
    function page:refreshBackpacks() rebuilds[#rebuilds + 1] = self.kind end
    return page
end

local lootPage = makePage("proxInv")
local inventoryPage = makePage("inventory")
local player = {}
function player:getPlayerNum() return 0 end
function player:getOnlineID() return 42 end

getSpecificPlayer = function() return player end
getPlayerInventory = function() return inventoryPage end
getPlayerLoot = function() return lootPage end
getNumActivePlayers = function() return 1 end

local tickCallbacks = {}
Events = {
    OnTick = {
        Add = function(cb) tickCallbacks[#tickCallbacks + 1] = cb end,
        Remove = function(cb)
            for i = #tickCallbacks, 1, -1 do
                if tickCallbacks[i] == cb then table.remove(tickCallbacks, i) end
            end
        end,
    },
    OnGameStart = { Add = function(cb) cb() end },
    OnServerCommand = { Add = function() end },
}

ISInventoryTransferAction = {}
function ISInventoryTransferAction.perform() return "original" end

dofile("/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/client/TimeScaleInventoryFix.lua")
assert(type(ISInventoryTransferAction.perform) == "function", "transfer hook not installed")

local item = {}
function item:getCategory() return "Misc" end
function item:getID() return 9001 end
assert(ISInventoryTransferAction.perform({ item = item, character = player }) == "original")
assert(#tickCallbacks == 1, "synthetic pane transfer did not schedule a refresh")

for _ = 1, 13 do
    local callback = tickCallbacks[1]
    callback()
end
assert(invalidations == 2, "both panes must be invalidated on the first tick")
assert(#rebuilds == 2, "both panes must be rebuilt after settling, got " .. tostring(#rebuilds))
assert(rebuilds[1] == "inventory" and rebuilds[2] == "proxInv",
    "inventory must rebuild before the loot rail, got " .. tostring(rebuilds[1]) .. "/" .. tostring(rebuilds[2]))
assert(#tickCallbacks == 0, "tick listener must stop after the deferred loot rebuild")
print("INVENTORY_PANE_REFRESH_TEST_OK invalidations=2 rebuilds=" .. table.concat(rebuilds, ","))