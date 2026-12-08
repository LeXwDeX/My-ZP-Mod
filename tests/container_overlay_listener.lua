package.path = "/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/client/?.lua;" .. package.path

local containerCallbacks = {}
local refreshCallbacks = {}
local updateCount = 0
local itemCount = 3

local parent = { getOverlaySprite = function() return {} end }
local container = {
    getItems = function()
        return { size = function() return itemCount end }
    end,
    getParent = function() return parent end,
}

local page = {
    inventoryPane = { inventory = container },
    backpacks = {},
}

Events = {
    OnContainerUpdate = {
        Add = function(callback) containerCallbacks[#containerCallbacks + 1] = callback end,
    },
    OnRefreshInventoryWindowContainers = {
        Add = function(callback) refreshCallbacks[#refreshCallbacks + 1] = callback end,
    },
}

getSpecificPlayer = function(index)
    if index == 0 then return {} end
    return nil
end
getPlayerLoot = function(index)
    if index == 0 then return page end
    return nil
end
ItemPicker = {
    updateOverlaySprite = function(object)
        assert(object == parent, "wrong overlay parent")
        updateCount = updateCount + 1
    end,
}

dofile("/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/client/MZTContainerOverlayListener.lua")

assert(#containerCallbacks == 1, "container listener not installed")
assert(#refreshCallbacks == 1, "refresh listener not installed")

-- A refresh "begin" arms the transaction; "end" commits it once.
refreshCallbacks[1](page, "begin")
assert(updateCount == 0, "refresh happened before transaction commit")
refreshCallbacks[1](page, "end")
assert(updateCount == 1, "transaction commit did not refresh")

-- Unchanged container is quiet.
refreshCallbacks[1](page, "begin")
refreshCallbacks[1](page, "end")
assert(updateCount == 1, "unchanged container refreshed again")

-- An event outside a UI transaction is still handled immediately.
itemCount = 0
containerCallbacks[1]()
assert(updateCount == 2, "empty transition not refreshed")

-- Events inside a transaction are coalesced into one commit.
refreshCallbacks[1](page, "begin")
itemCount = 8
containerCallbacks[1]()
assert(updateCount == 2, "transaction refreshed too early")
refreshCallbacks[1](page, "end")
assert(updateCount == 3, "transaction end did not refresh once")

-- Non-end refresh stages must not commit.
refreshCallbacks[1](page, "buttonsAdded")
assert(updateCount == 3, "non-end stage committed")

print("CONTAINER_OVERLAY_LISTENER_TEST_OK updates=" .. updateCount)
