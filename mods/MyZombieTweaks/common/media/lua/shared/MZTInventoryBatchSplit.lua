-- Split large YAII item-id payloads before they reach the network serializer.
-- Java's ByteBufferReader.getUTF reads the length as a signed short; a UTF
-- payload above 32767 bytes becomes a negative array size on the server.
MZTInventoryBatchSplit = MZTInventoryBatchSplit or {}

local M = MZTInventoryBatchSplit
M.MAX_BATCH_BYTES = 24000
M.MAX_BATCH_IDS = 128

-- Returns a list of comma-separated chunks, or nil when the payload is safe.
function M.splitItemIds(raw, maxBytes, maxIds)
    if type(raw) ~= "string" or raw == "" then
        return nil
    end
    maxBytes = tonumber(maxBytes) or M.MAX_BATCH_BYTES
    maxIds = tonumber(maxIds) or M.MAX_BATCH_IDS

    local ids = {}
    for id in string.gmatch(raw, "[^,]+") do
        ids[#ids + 1] = id
    end
    if #ids <= 1 or (#raw <= maxBytes and #ids <= maxIds) then
        return nil
    end

    local chunks = {}
    local current = {}
    local bytes = 0
    for _, id in ipairs(ids) do
        local addition = #id + (#current > 0 and 1 or 0)
        if #current >= maxIds or (bytes + addition > maxBytes and #current > 0) then
            chunks[#chunks + 1] = table.concat(current, ",")
            current = {}
            bytes = 0
            addition = #id
        end
        current[#current + 1] = id
        bytes = bytes + addition
    end
    if #current > 0 then
        chunks[#chunks + 1] = table.concat(current, ",")
    end
    return #chunks > 1 and chunks or nil
end

return M