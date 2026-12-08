package.path = "/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/server/?.lua;" .. package.path

local tickCallbacks = {}
local commandCallbacks = {}
local updateCount = 0

Events = {
    OnClientCommand = {
        Add = function(callback) commandCallbacks[#commandCallbacks + 1] = callback end,
    },
    OnTick = {
        Add = function(callback) tickCallbacks[#tickCallbacks + 1] = callback end,
        Remove = function(callback)
            for i = #tickCallbacks, 1, -1 do
                if tickCallbacks[i] == callback then table.remove(tickCallbacks, i) end
            end
        end,
    },
}

local objects = {
    { getContainer = function() return {} end },
    { getContainer = function() return {} end },
    { getContainer = function() return {} end },
}
objects.size = function() return #objects end
objects.get = function(_, index) return objects[index + 1] end

local square = { getObjects = function() return objects end }
getCell = function()
    return { getGridSquare = function(_, x, y, z)
        if x == 10 and y == 20 and z == 0 then return square end
        return nil
    end }
end

ItemPicker = {
    updateOverlaySprite = function(object)
        assert(object == objects[3], "wrong object")
        updateCount = updateCount + 1
    end,
}

dofile("/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/server/MZTContainerOverlayFix.lua")

local x, y, z, index = MZTContainerOverlayFix.parseObjectCode("obj:10:20:0:2:0:shelf")
assert(x == 10 and y == 20 and z == 0 and index == 2, "parse failed")
assert(MZTContainerOverlayFix.parseObjectCode("inv") == nil, "invalid parse")
assert(MZTContainerOverlayFix.parseObjectCode("obj:bad") == nil, "bad parse")

assert(#commandCallbacks == 1, "command listener not installed")
commandCallbacks[1]("YAIITransfer", "batch", nil, { src = "obj:10:20:0:2:0:shelf", dest = "inv" })
assert(#tickCallbacks == 1, "flush not scheduled")

-- The hook waits two ticks so it runs after YAII's transfer path.
tickCallbacks[1]()
assert(updateCount == 0, "flushed too early")
tickCallbacks[1]()
assert(updateCount == 1, "overlay not refreshed")
assert(#tickCallbacks == 0, "tick callback not removed")

-- Non-YAII commands and malformed object codes must be ignored.
commandCallbacks[1]("Other", "batch", nil, { src = "obj:10:20:0:2:0:shelf" })
commandCallbacks[1]("YAIITransfer", "other", nil, { src = "obj:10:20:0:2:0:shelf" })
commandCallbacks[1]("YAIITransfer", "batch", nil, { src = "bad", dest = "inv" })
assert(#tickCallbacks == 0, "unexpected flush scheduled")

print("CONTAINER_OVERLAY_TEST_OK updates=" .. updateCount)
