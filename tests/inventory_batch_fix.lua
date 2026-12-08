package.path = "/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/client/?.lua;/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/shared/?.lua;" .. package.path

local calls = {}
isClient = function() return true end
sendClientCommand = function(...)
    calls[#calls + 1] = { n = select("#", ...), ... }
end

dofile("/home/suntao/projects/My-ZP-Mod/mods/MyZombieTweaks/common/media/lua/client/MZTInventoryBatchFix.lua")
assert(type(sendClientCommand) == "function", "wrapper not installed")

-- The three-argument overload used by TimeScaleStats must stay three-argument.
sendClientCommand("MyZombieTweaks", "requestParams", {})
assert(#calls == 1, "three-argument call was not forwarded")
assert(calls[1].n == 3, "three-argument call changed arity: " .. tostring(calls[1].n))
assert(calls[1][1] == "MyZombieTweaks" and calls[1][2] == "requestParams", "three-argument payload changed")

-- A non-batch four-argument call must be forwarded untouched.
local player = {}
sendClientCommand(player, "OtherMod", "cmd", { x = 1 })
assert(#calls == 2 and calls[2].n == 4, "four-argument call changed arity")
assert(calls[2][1] == player and calls[2][2] == "OtherMod" and calls[2][4].x == 1, "four-argument payload changed")

-- A large YAII batch must be split, preserving the four-argument overload.
local ids = {}
for i = 1, 200 do ids[i] = "item" .. i end
local args = { itemIds = table.concat(ids, ","), marker = "keep" }
sendClientCommand(player, "YAIITransfer", "batch", args)
assert(#calls > 2, "large batch was not split")
for i = 3, #calls do
    assert(calls[i].n == 4, "split call changed arity")
    assert(calls[i][1] == player and calls[i][2] == "YAIITransfer" and calls[i][3] == "batch", "split routing changed")
    assert(calls[i][4].marker == "keep", "split metadata lost")
end

-- A three-argument YAII batch should also split without becoming four-argument.
calls = {}
sendClientCommand("YAIITransfer", "batch", args)
assert(#calls > 1, "three-argument batch was not split")
for i = 1, #calls do
    assert(calls[i].n == 3, "three-argument split changed arity")
    assert(calls[i][1] == "YAIITransfer" and calls[i][2] == "batch", "three-argument split routing changed")
end

print("INVENTORY_BATCH_FIX_TEST_OK calls=" .. #calls)