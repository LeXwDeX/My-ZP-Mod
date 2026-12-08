package.path = "/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/client/?.lua;/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/shared/?.lua;" .. package.path

isClient = function() return true end
MZTWorldContainerSync = { MAX_ITEMS = 100, find = function() return nil end }

local refreshed = 0
local function makePage(kind)
    local inv = { kind = kind }
    function inv:getType() return self.kind end
    local pane = { inventory = inv }
    function pane:refreshContainer() refreshed = refreshed + 1 end
    local page = { inventoryPane = pane, visible = true }
    function page:getIsVisible() return self.visible end
    function page:refreshBackpacks() refreshed = refreshed + 1 end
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

for _ = 1, 12 do
    local callback = tickCallbacks[1]
    callback()
end
assert(refreshed >= 2, "synthetic pane was not refreshed")
print("INVENTORY_PANE_REFRESH_TEST_OK refreshes=" .. tostring(refreshed))