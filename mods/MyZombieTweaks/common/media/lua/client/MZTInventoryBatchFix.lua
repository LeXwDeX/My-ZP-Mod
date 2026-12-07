if not isClient() then
    return
end

require "MZTInventoryBatchSplit"

if MZTInventoryBatchFixInstalled then
    return
end
MZTInventoryBatchFixInstalled = true

local originalSendClientCommand = sendClientCommand
if type(originalSendClientCommand) ~= "function" then
    return
end

-- YAII sends every selected item id in one comma-separated string. A full
-- legendary backpack can hold thousands of light items, which overflows the
-- signed UTF length used by the client-command serializer. Split only the
-- YAIITransfer batch payload and preserve every other command untouched.
sendClientCommand = function(player, module, command, args)
    if module == "YAIITransfer" and command == "batch"
        and type(args) == "table" and type(args.itemIds) == "string" then
        local chunks = MZTInventoryBatchSplit.splitItemIds(args.itemIds)
        if chunks then
            for _, chunk in ipairs(chunks) do
                local forwarded = {}
                for key, value in pairs(args) do
                    if key ~= "itemIds" then
                        forwarded[key] = value
                    end
                end
                forwarded.itemIds = chunk
                originalSendClientCommand(player, module, command, forwarded)
            end
            return
        end
    end
    return originalSendClientCommand(player, module, command, args)
end

print("[MyZombieTweaks:Inventory] YAII large-batch splitter active")