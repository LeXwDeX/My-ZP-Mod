-- MyZombieTweaks: refresh vanilla container overlays after YAII MP batches.
-- YAII moves items through its own server batch path, which bypasses
-- ISInventoryTransferAction:perform and therefore leaves shelf overlays stale.

MZTContainerOverlayFix = MZTContainerOverlayFix or {}
MZTContainerOverlayFix.VERSION = "0.3.1"

local pending = {}
local scheduled = false
local installed = false

local function log(message)
    print("[MyZombieTweaks:Overlay] " .. tostring(message))
end

function MZTContainerOverlayFix.parseObjectCode(code)
    if type(code) ~= "string" then
        return nil
    end
    local x, y, z, index = code:match("^obj:(%-?%d+):(%-?%d+):(%-?%d+):(%-?%d+)")
    if not x then
        return nil
    end
    return tonumber(x), tonumber(y), tonumber(z), tonumber(index)
end

local function addObjectFromCode(code)
    local x, y, z, index = MZTContainerOverlayFix.parseObjectCode(code)
    if not x then
        return false
    end
    local cell = getCell and getCell()
    if not cell then
        return false
    end
    local square = cell:getGridSquare(x, y, z)
    if not square then
        return false
    end
    local objects = square:getObjects()
    if not objects or index < 0 or index >= objects:size() then
        return false
    end
    local object = objects:get(index)
    if object and object.getContainer then
        pending[object] = true
        return true
    end
    return false
end

local function flush()
    local objects = pending
    pending = {}
    if not ItemPicker or not ItemPicker.updateOverlaySprite then
        return
    end
    for object in pairs(objects) do
        local ok, err = pcall(function()
            ItemPicker.updateOverlaySprite(object)
        end)
        if not ok then
            log("overlay update failed: " .. tostring(err))
        end
    end
end

local function scheduleFlush()
    if scheduled then
        return
    end
    scheduled = true
    local ticks = 0
    local function onTick()
        ticks = ticks + 1
        if ticks < 2 then
            return
        end
        Events.OnTick.Remove(onTick)
        scheduled = false
        flush()
    end
    Events.OnTick.Add(onTick)
end

local function onClientCommand(module, command, player, args)
    if module ~= "YAIITransfer" or command ~= "batch" or not args then
        return
    end
    -- Keep this listener after YAII's listener by loading last; the delayed
    -- flush also makes it independent of listener order.
    local added = addObjectFromCode(args.src)
    added = addObjectFromCode(args.dest) or added
    if added then
        scheduleFlush()
    end
end

MZTContainerOverlayFix._addObjectFromCode = addObjectFromCode
MZTContainerOverlayFix._flush = flush
MZTContainerOverlayFix._onClientCommand = onClientCommand

if not installed then
    installed = true
    Events.OnClientCommand.Add(onClientCommand)
    log("YAII container-overlay refresh active (" .. MZTContainerOverlayFix.VERSION .. ")")
end
