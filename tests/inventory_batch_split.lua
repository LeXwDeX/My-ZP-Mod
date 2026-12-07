local root = arg[1] or "mods/MyZombieTweaks/common/media/lua"
local shared = root .. "/shared/MZTInventoryBatchSplit.lua"
local client = root .. "/client/MZTInventoryBatchFix.lua"

local split = dofile(shared)
local ids = {}
for i = 1, 3840 do
    ids[i] = tostring(1000000000 + i)
end
local raw = table.concat(ids, ",")
local chunks = split.splitItemIds(raw)
assert(chunks and #chunks > 1, "large payload must split")
local rebuilt = {}
for _, chunk in ipairs(chunks) do
    assert(#chunk <= split.MAX_BATCH_BYTES, "chunk too large")
    local count = 0
    for id in string.gmatch(chunk, "[^,]+") do
        count = count + 1
        rebuilt[#rebuilt + 1] = id
    end
    assert(count <= split.MAX_BATCH_IDS, "too many ids")
end
assert(table.concat(rebuilt, ",") == raw, "ids changed")
assert(split.splitItemIds("1,2,3") == nil, "small payload should pass through")
assert(split.splitItemIds("") == nil, "empty payload should pass through")

isClient = function()
    return true
end
local sent = {}
sendClientCommand = function(player, module, command, args)
    sent[#sent + 1] = { player = player, module = module, command = command, args = args }
end
package.path = root .. "/shared/?.lua;" .. package.path
dofile(client)

sendClientCommand(nil, "YAIITransfer", "batch", { itemIds = raw, src = "bag:1", dest = "bag:2" })
assert(#sent == #chunks, "client wrapper must send one command per chunk")
local forwarded = {}
for _, call in ipairs(sent) do
    assert(call.module == "YAIITransfer" and call.command == "batch")
    assert(call.args.src == "bag:1" and call.args.dest == "bag:2")
    forwarded[#forwarded + 1] = call.args.itemIds
end
assert(table.concat(forwarded, ",") == raw, "wrapper changed ids")

sent = {}
sendClientCommand(nil, "YAIITransfer", "batch", { itemIds = "1,2,3", src = "inv", dest = "bag:2" })
assert(#sent == 1 and sent[1].args.itemIds == "1,2,3", "small payload must pass through")

sent = {}
sendClientCommand(nil, "OtherMod", "cmd", { itemIds = raw })
assert(#sent == 1 and sent[1].args.itemIds == raw, "other commands must pass through")

print("INVENTORY_BATCH_TEST_OK chunks=" .. #chunks .. " ids=" .. #rebuilt)