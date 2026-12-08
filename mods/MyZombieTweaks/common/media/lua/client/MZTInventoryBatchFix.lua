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

local function splitArgs(args)
    if type(args) ~= "table" or type(args.itemIds) ~= "string" then
        return nil
    end
    local chunks = MZTInventoryBatchSplit.splitItemIds(args.itemIds)
    if not chunks then
        return nil
    end
    local result = {}
    for _, chunk in ipairs(chunks) do
        local forwarded = {}
        for key, value in pairs(args) do
            if key ~= "itemIds" then
                forwarded[key] = value
            end
        end
        forwarded.itemIds = chunk
        result[#result + 1] = forwarded
    end
    return result
end

-- Keep both native overloads intact:
--   sendClientCommand(player, module, command, args)
--   sendClientCommand(module, command, args)
-- The previous wrapper always called the four-argument overload, which made
-- TimeScaleStats.requestParams's three-argument call fail at runtime.
sendClientCommand = function(...)
    local count = select("#", ...)
    if count == 4 then
        local player, module, command, args = ...
        if module == "YAIITransfer" and command == "batch" then
            local chunks = splitArgs(args)
            if chunks then
                for _, forwarded in ipairs(chunks) do
                    originalSendClientCommand(player, module, command, forwarded)
                end
                return
            end
        end
        return originalSendClientCommand(player, module, command, args)
    elseif count == 3 then
        local module, command, args = ...
        if module == "YAIITransfer" and command == "batch" then
            local chunks = splitArgs(args)
            if chunks then
                for _, forwarded in ipairs(chunks) do
                    originalSendClientCommand(module, command, forwarded)
                end
                return
            end
        end
        return originalSendClientCommand(module, command, args)
    end
    return originalSendClientCommand(...)
end

print("[MyZombieTweaks:Inventory] YAII large-batch splitter active")