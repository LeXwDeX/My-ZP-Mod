--[[
MZTCartLoadGuard - Unified Carts: refuse to pick up a cart whose contents are too big to send or save.

The engine writes an item, with everything inside it, into a fixed buffer when it sends the item to a
client (AddInventoryItemToContainer, 1,000,000 bytes) and when it saves the character at logout
(ServerPlayerDB: grows to 1 MiB, then gives up). The whole character, with the cart in it, also has to fit one
login packet (1,000,000 bytes). A cart holding about 18,600 small items needed 1.08 MB. Taking it off the floor
then failed on the server only: the client never received it (it vanished from the ground and from the
inventory), and at logout the character row was written as NULL.

The guard looks at the cart (nested bags included) before it leaves the floor and refuses it when
  1. it holds more than MZTCartLoadGuard.maxItems items (keeps the client's inventory list usable), or
  2. its estimated size in the engine's save format is above the byte budget (maxBytes, never above 700,000).
Nothing is lifted; the player is told how big the cart is and roughly how many items to take out first.
Covered: the timed take (ISUnifiedCartTake:complete, which runs on the server), the riding grab and the
direct hand take (UnifiedCarts.CartMove.toInventory / toHands, and their ISUnifiedCartTake aliases).
Not covered: filling a cart that is already carried or on the floor.

The byte estimate is an upper bound read off the save layout (InventoryItem.save / CompressIdenticalItems.save,
build 42.23.0) and calibrated on the incident chunk (1,077,407 bytes for 18,593 items, 14,049 of them carrying a
modData table with the key "customName", 61..112 bytes each, typically 66..73). Too high only refuses a cart
early; too low is the dangerous side, so every constant leans high. See the table below.
]]--

local M = _G.MZTCartLoadGuard or {}
_G.MZTCartLoadGuard = M

M.VERSION = "0.3.34"
M.MODULE = "MyZombieTweaks"
M.COMMAND = "cartTooFull"

M.maxItems = M.maxItems or 12000
-- the packet is 1,000,000 bytes and the carrier's own data (measured up to ~185,000) shares it: 600,000 leaves a
-- fifth of headroom; the budget can be raised in config but is clamped to HARD_MAX_BYTES
M.maxBytes = M.maxBytes or 600000
M.HARD_MAX_BYTES = 700000
M.DEFAULT_BYTES = 600000

-- Estimate constants (bytes in the engine's save format):
--   item record      int identical(4) + int size(4) + short type(2) + byte(1) + int id(4) + bit header(1) = 16,
--                    and a second 4-byte bit header as soon as any optional field exists; the second header is
--                    common even on plain items in the incident data, so every distinct item pays both: 20
--   same-type neighbour with nothing special: the engine writes only the 4-byte id when two neighbours are
--                    byte-identical; neighbours of the same type that differ in a field we cannot see from Lua
--                    pay the full 20. 8 is a hedge between the two, it is only granted to a plain item whose
--                    condition is untouched and whose type is not food/weapon/drainable; the error is at most
--                    12 bytes per such item and maxItems bounds it (12,000 x 12 = 144 KB, under half of the
--                    headroom that is left when the budget is 600,000)
--   modData table    8 + sum(key + value); string = utf8 length + 3; number 9; boolean 2; nested table recursive
--   modData / renamed item floor 75: measured 61..112, typical 66..73 (a one-key {customName=...} item is
--                    20 + 41 = 61 by the layout, +8 for optional fields we cannot see = 69..80 with the
--                    scrap names, so the floor 75 is the typical-case figure the budget was sized with)
--   renamed (isCustomName) adds the name string, so an item that is both counted twice (upper bound)
--   clothing visual  +130 (item about 150; not measured)    byte data (maps, photos) +2048 (not measured)
--   food +40, weapon +64, drainable +16                      (not measured, deliberately high)
--   nested bag       +30 (container id 4 + weight reduction 4 + container header) plus its contents
M.BASE = 16
M.FLAGS = 4
M.MERGED = 8
M.RICH_MIN = 75
M.RICH_MARGIN = 8
M.TABLE = 8
M.STRING = 3
M.NUMBER = 9
M.BOOL = 2
M.OTHER = 32
M.DEEP_TABLE = 512
M.TRUNCATED = 4096
M.VISUAL = 130
M.BYTE_DATA = 2048
M.CONTAINER = 30
M.MAX_KEYS = 2000
M.MAX_TABLE_DEPTH = 4
M.CATEGORY_EXTRA = { Food = 40, Weapon = 64, Drainable = 16 }
M.warned = M.warned or {}

local MAX_DEPTH = 6

-- the effective byte budget: configured value, never above the hard maximum
function M.budget()
    local value = tonumber(M.maxBytes)
    if not value or value < 1 then
        value = M.DEFAULT_BYTES
    end
    if value > M.HARD_MAX_BYTES then
        value = M.HARD_MAX_BYTES
    end
    return value
end

function M.countContents(item)
    if not item or not instanceof(item, "InventoryContainer") then
        return 0
    end
    local total = 0
    local function walk(container, depth)
        local items = container and container:getItems()
        if not items then
            return
        end
        for i = 0, items:size() - 1 do
            local entry = items:get(i)
            total = total + 1
            if depth < MAX_DEPTH and instanceof(entry, "InventoryContainer") then
                walk(entry:getInventory(), depth + 1)
            end
        end
    end
    walk(item:getInventory(), 1)
    return total
end

-- utf8 length of a string, capped: what the engine writes for text
local function textBytes(text)
    text = tostring(text or "")
    local length = #text
    local sample = length
    if sample > 256 then
        sample = 256
    end
    local bytes = 0
    for i = 1, sample do
        local code = string.byte(text, i)
        if code and code > 2047 then
            bytes = bytes + 3
        elseif code and code > 127 then
            bytes = bytes + 2
        else
            bytes = bytes + 1
        end
    end
    return bytes + (length - sample) * 3
end

local valueBytes

local function tableBytes(tbl, depth)
    local total = M.TABLE
    local seen = 0
    for k, v in pairs(tbl) do
        seen = seen + 1
        if seen > M.MAX_KEYS then
            return total + M.TRUNCATED
        end
        total = total + valueBytes(k, depth + 1) + valueBytes(v, depth + 1)
    end
    return total
end

valueBytes = function(value, depth)
    local kind = type(value)
    if kind == "string" then
        return textBytes(value) + M.STRING
    elseif kind == "number" then
        return M.NUMBER
    elseif kind == "boolean" then
        return M.BOOL
    elseif kind == "table" then
        if depth <= M.MAX_TABLE_DEPTH then
            return tableBytes(value, depth)
        end
        return M.DEEP_TABLE
    end
    return M.OTHER
end

-- bytes one item takes when it is written on its own, without what is inside it; second result is the item type
-- when it is plain enough to be merged with an identical neighbour, otherwise nil. Any call that fails raises:
-- an item API that changed must not turn into a silently low estimate (the caller lets the cart through and logs).
function M.itemBytes(item)
    local bytes = M.BASE + M.FLAGS
    local rich = false
    local special = false
    if item:hasModData() then
        bytes = bytes + valueBytes(item:getModData(), 1)
        rich = true
    end
    if item:isCustomName() then
        bytes = bytes + textBytes(item:getName()) + M.STRING
        rich = true
    end
    if rich then
        bytes = bytes + M.RICH_MARGIN
        if bytes < M.RICH_MIN then
            bytes = M.RICH_MIN
        end
    end
    if item:getVisual() ~= nil then
        bytes = bytes + M.VISUAL
        special = true
    end
    if item:getByteData() ~= nil then
        bytes = bytes + M.BYTE_DATA
        special = true
    end
    if item:getCondition() ~= item:getConditionMax() then
        bytes = bytes + 1
        special = true
    end
    local extra = M.CATEGORY_EXTRA[item:getCategory()]
    if extra then
        bytes = bytes + extra
        special = true
    end
    if rich or special or instanceof(item, "InventoryContainer") then
        return bytes, nil
    end
    return bytes, item:getFullType()
end

-- estimated bytes of everything inside a cart (nested bags included), and the number of items counted
function M.estimateBytes(item)
    if not item or not instanceof(item, "InventoryContainer") then
        return 0, 0
    end
    local total, count = 0, 0
    local function walk(container, depth)
        local items = container and container:getItems()
        if not items then
            return
        end
        local previous = nil
        for i = 0, items:size() - 1 do
            local entry = items:get(i)
            count = count + 1
            local bytes, plainType = M.itemBytes(entry)
            if plainType ~= nil and plainType == previous then
                bytes = M.MERGED
            end
            previous = plainType
            if instanceof(entry, "InventoryContainer") then
                bytes = bytes + M.CONTAINER
                local inner = entry:getInventory()
                if depth < MAX_DEPTH then
                    walk(inner, depth + 1)
                else
                    -- too deep to walk: charge what is in it at the cheapest rich-item price
                    local innerItems = inner and inner:getItems()
                    if innerItems then
                        bytes = bytes + innerItems:size() * M.RICH_MIN
                    end
                end
            end
            total = total + bytes
        end
    end
    walk(item:getInventory(), 1)
    return total, count
end

-- a failure inside the guard never blocks a take; it is logged once per kind, so a changed upstream shows up
local function warnOnce(what, err)
    if M.warned[what] then
        return
    end
    M.warned[what] = true
    print("[MZT] CartLoadGuard: " .. what .. ", guard skipped (" .. tostring(err) .. ")")
end

-- Result table for one cart: { over, reason, count, bytes, budget, limit, remove }.
--   reason "items": more than maxItems items (bytes is nil, not worth walking a cart that big)
--   reason "bytes": estimate above the budget; limit is the number of items that would fit at this cart's own
--                   average size, remove = count - limit (at least 1)
-- A cart that cannot be counted is let through (over = false); one that cannot be estimated is let through
-- unless it is already over the item limit.
function M.assess(item)
    local result = { over = false, count = 0, budget = M.budget() }
    local ok, count = pcall(M.countContents, item)
    if not ok then
        warnOnce("counting a cart failed", count)
        return result
    end
    result.count = count
    if count > M.maxItems then
        result.over = true
        result.reason = "items"
        result.limit = M.maxItems
        result.remove = count - M.maxItems
        return result
    end
    local estimated, bytes = pcall(M.estimateBytes, item)
    if not estimated then
        warnOnce("estimating a cart failed", bytes)
        return result
    end
    result.bytes = bytes
    result.percent = math.floor(bytes * 100 / result.budget)
    if bytes > result.budget then
        result.over = true
        result.reason = "bytes"
        local limit = math.floor(count * result.budget / bytes)
        if limit >= count then
            limit = count - 1
        end
        if limit < 0 then
            limit = 0
        end
        result.limit = limit
        result.remove = count - limit
    end
    return result
end

-- true, count when the cart is too big to take; an item that cannot be counted is let through
function M.isOverloaded(item)
    local result = M.assess(item)
    return result.over, result.count, result
end

local function notify(player, result)
    local args = {
        count = result.count,
        limit = result.limit,
        reason = result.reason,
        remove = result.remove,
    }
    if result.reason == "bytes" then
        args.bytes = result.bytes
        args.budget = result.budget
        args.percent = result.percent
    end
    if isServer() then
        sendServerCommand(player, M.MODULE, M.COMMAND, args)
    elseif MZTCartLoadGuardClient and MZTCartLoadGuardClient.show then
        MZTCartLoadGuardClient.show(player, args.count, args.limit, args.bytes, args.budget, args.remove)
    end
end

-- true when the cart on `world` (an IsoWorldInventoryObject) must stay where it is
local function refuses(player, world)
    local item = world and world.getItem and world:getItem()
    local over, count, result = M.isOverloaded(item)
    if not over then
        return false
    end
    print("[MZT] CartLoadGuard: refused " .. tostring(item and item:getFullType()) .. " with " .. tostring(count)
        .. " items (" .. tostring(result.reason) .. ": "
        .. (result.bytes and ("est " .. tostring(result.bytes) .. " bytes = " .. tostring(result.percent) .. "% of budget " .. tostring(result.budget) .. ", ") or "")
        .. "max items " .. tostring(M.maxItems) .. ")"
        .. (player and (" for " .. tostring(player:getUsername())) or ""))
    if player then
        local ok, err = pcall(notify, player, result)
        if not ok then
            warnOnce("telling the player failed", err)
        end
    end
    return true
end

function M.install()
    if M.installed then
        return true
    end
    if UnifiedCarts and UnifiedCarts.CartMove and not ISUnifiedCartTake then
        pcall(require, "TimedActions/ISUnifiedCartTake")
    end
    if not (UnifiedCarts and UnifiedCarts.CartMove and ISUnifiedCartTake) then
        return false
    end
    local move = UnifiedCarts.CartMove
    local origComplete = ISUnifiedCartTake.complete
    local origToHands = move.toHands
    local origToInventory = move.toInventory
    if type(origComplete) ~= "function" or type(origToHands) ~= "function" or type(origToInventory) ~= "function" then
        return false
    end

    function ISUnifiedCartTake:complete(...)
        local ok, world = pcall(self.findWorldObject, self)
        if not ok then
            warnOnce("finding the cart on the floor failed", world)
        end
        if ok and world and refuses(self.character, world) then
            return false
        end
        return origComplete(self, ...)
    end

    local function toHands(character, world, ...)
        if refuses(character, world) then
            return nil
        end
        return origToHands(character, world, ...)
    end
    local function toInventory(character, world, ...)
        if refuses(character, world) then
            return nil
        end
        return origToInventory(character, world, ...)
    end
    move.toHands = toHands
    move.toInventory = toInventory
    ISUnifiedCartTake.toHands = toHands
    ISUnifiedCartTake.toInventory = toInventory

    M.installed = true
    print("[MZT] CartLoadGuard installed (" .. M.VERSION .. "), limit " .. tostring(M.maxItems) .. " items / "
        .. tostring(M.budget()) .. " bytes")
    return true
end

if Events then
    if Events.OnServerStarted then
        Events.OnServerStarted.Add(M.install)
    end
    if Events.OnGameStart then
        Events.OnGameStart.Add(M.install)
    end
end
M.install()
