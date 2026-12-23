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

The byte estimate leans high: it is read off the save layout (InventoryItem.save and its subclasses,
CompressIdenticalItems.save, build 42.23.0), calibrated on the incident chunk (1,077,407 bytes for 18,593 items,
14,049 of them carrying a modData table with the key "customName", 61..112 bytes each, typically 66..73), and
tests/cartguard/CartGuardApiTest.java compares it with what the engine really writes for every vanilla item type.
Too high only refuses a cart early; too low is the dangerous side.

The engine hides some public methods from Lua (@HiddenFromLua): InventoryItem.getByteData and MapItem.getSymbols in
42.23.0 are nil here. So no single item method is trusted to exist: see `read`.
]]--

local M = _G.MZTCartLoadGuard or {}
_G.MZTCartLoadGuard = M

M.VERSION = "0.3.49"
M.MODULE = "MyZombieTweaks"
M.COMMAND = "cartTooFull"

M.maxItems = M.maxItems or 12000
-- the packet is 1,000,000 bytes and the carrier's own data (measured up to ~185,000) shares it: 600,000 leaves a
-- fifth of headroom; the budget can be raised in config but is clamped to HARD_MAX_BYTES
M.maxBytes = M.maxBytes or 600000
M.HARD_MAX_BYTES = 700000
M.DEFAULT_BYTES = 600000

-- Estimate constants (bytes in the engine's save format; "seen" = largest of all vanilla item types, freshly made):
--   item record      int identical(4) + int size(4) + short type(2) + byte(1) + int id(4) + bit header(1) = 16,
--                    the second 4-byte bit header that comes with any optional field, and 20 for the optional
--                    fields we do not look at (floor rotation 12, ammo, key id...): 40, and 4 when its uses are not 1
--   same-type neighbour with nothing special: the engine writes only a 4-byte id for byte-identical items; items
--                    of the same type that differ in a field we do not look at (floor rotation) pay the full
--                    price. 8 is a hedge between the two, 36 below the worst case (44). maxItems bounds the error:
--                    12,000 plain items take 528 KB at worst, and a cart that is just within the budget with 7,000
--                    renamed items and 5,000 plain ones about 745 KB, which still leaves room for the character
--   modData table    8 + sum(key + value); string = utf8 length + 3; number 9; boolean 2; nested table recursive
--   modData / renamed item floor 75: measured 61..112, typical 66..73
--   name             written when it differs from the script's name (or the item was renamed)
--   clothing visual  1 flag byte, 3 strings, up to 6 lists of 18 body parts, colours: 200
--   entity parts     fluid container, attributes, durability...: 130 (seen 97 above the plain record)
--   food             90, plus its spices and cook; a fertilized egg also carries every gene of the chick (seen 740
--                    with the 12 genes of a chicken)
--   furniture        its sprite name and, for a lamp, bulb and colours: 120 (a lamp with a
--                    45-character sprite: 90 above the plain record; the longest sprite name is 48)
--   WORLD_STATE      a corpse or a picked-up mannequin carries the saved world object with everything it wears;
--                    the size cannot be read from Lua (InventoryItem.getByteData is hidden)
--   MAP              drawn symbols cannot be counted from Lua either (MapItem.getSymbols is hidden)
--   nested bag       reduction 4 + weight 4 + container header with its type name: 60, plus its contents
--   UNREADABLE       charged when a method cannot be read: at least what the field usually adds when it is there
M.BASE = 16
M.FLAGS = 4
M.OPTIONAL = 20
M.MERGED = 8
M.RICH_MIN = 75
M.TABLE = 8
M.STRING = 3
M.NUMBER = 9
M.BOOL = 2
M.OTHER = 32
M.DEEP_TABLE = 512
M.TRUNCATED = 4096
M.VISUAL = 200
M.COMPONENTS = 130
M.WORLD_STATE = 16384
M.MAP = 1024
M.CONTAINER = 60
M.WEAPON_PART = 100
M.USES = 4
M.PATCH = 8
M.EGG = 1536
M.PAGE = 1024
M.UNREADABLE_ITEM = 1024
M.MAX_KEYS = 2000
M.MAX_TABLE_DEPTH = 4
M.CATEGORY_EXTRA = { Food = 90, Weapon = 80, Clothing = 64, Literature = 40, AlarmClock = 40, Key = 16 }
-- item classes that share the category "Item"; Radio is also a Moveable, so it comes first
M.CLASS_EXTRA = { { "Radio", 320 }, { "MapItem", M.MAP }, { "Moveable", 120 }, { "AnimalInventoryItem", 4096 } }
M.UNREADABLE = {
    getModData = 512,
    getName = 64,
    isCustomName = 64,
    getVisual = M.VISUAL,
    hasComponents = M.COMPONENTS,
    getCurrentUses = M.USES + 1,
    getMaxUses = 1,
    getCondition = 1,
    getConditionMax = 1,
    getCategory = 90,
    getWorldSprite = M.WORLD_STATE,
    getAllWeaponParts = 5 * M.WEAPON_PART,
    getPatchesNumber = 18 * M.PATCH,
    getCustomPages = 2 * M.PAGE,
    getLearnedRecipes = 256,
    seePage = M.PAGE,
    isFertilized = M.EGG,
    getSpices = 128,
    getChef = 32,
}
-- getters that may rightly answer nil; nil from any other one means that the Java method threw (see `read`)
M.NULLABLE = {
    getVisual = true,
    getWorldSprite = true,
    getScriptItem = true,
    getSpices = true,
    getChef = true,
    getLearnedRecipes = true,
}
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

-- a failure inside the guard never blocks a take; it is logged once per kind, so a changed upstream shows up
local function warnOnce(what, err, effect)
    if M.warned[what] then
        return
    end
    M.warned[what] = true
    print("[MZT] CartLoadGuard: " .. what .. ", " .. (effect or "guard skipped") .. " (" .. tostring(err) .. ")")
end

-- item[method](item, arg): value, true; or nil, false when Lua cannot see the method or the call fails. The caller
-- then charges M.UNREADABLE[method], what the field usually adds, so that a hidden method does not void the estimate.
-- A Java method that throws does not fail the pcall: the engine logs the error and the answer is nil. For a getter
-- in M.NULLABLE that looks like "nothing there" and is not charged.
local function read(item, method, arg)
    local fn = item[method]
    if fn == nil then
        warnOnce("item method " .. method .. " is unreadable", "not available in Lua", "a flat size is charged instead")
        return nil, false
    end
    local ok, value
    if arg == nil then
        ok, value = pcall(fn, item) -- Java methods reject a surplus argument, even a nil one
    else
        ok, value = pcall(fn, item, arg)
    end
    if not ok then
        warnOnce("item method " .. method .. " is unreadable", value, "a flat size is charged instead")
        return nil, false
    end
    if value == nil and not M.NULLABLE[method] then
        warnOnce("item method " .. method .. " is unreadable", "no answer", "a flat size is charged instead")
        return nil, false
    end
    return value, true
end

-- A corpse, or a mannequin that was picked up, carries a saved world object. Second result false: cannot be told.
local function hasWorldState(item, fullType)
    if string.find(fullType, "Corpse", 1, true) then
        return true, true
    end
    if not instanceof(item, "Moveable") then
        return false, true
    end
    local name, readable = read(item, "getWorldSprite")
    if not readable then
        return nil, false
    end
    if name == nil then
        return false, true
    end
    local ok, mannequin = pcall(function()
        local sprite = getSprite(name)
        return sprite ~= nil and IsoMannequin.isMannequinSprite(sprite)
    end)
    if not ok then
        warnOnce("mannequins cannot be told from other furniture", mannequin, "a flat size is charged instead")
    end
    return mannequin, ok
end

-- the name a new item of this type gets; one lookup per type
local scriptNames = {}
local function scriptName(item, fullType)
    local name = scriptNames[fullType]
    if name == nil then
        local script = read(item, "getScriptItem")
        name = script and read(script, "getDisplayName") or ""
        scriptNames[fullType] = name
    end
    return name
end

-- what a dish or an egg adds to the flat food price
local function foodBytes(item)
    local bytes = 0
    local fertilized, ok = read(item, "isFertilized")
    if not ok or fertilized then
        bytes = bytes + (ok and M.EGG or M.UNREADABLE.isFertilized)
    end
    local spices, spicesOk = read(item, "getSpices")
    if not spicesOk then
        bytes = bytes + M.UNREADABLE.getSpices
    elseif spices then
        for i = 0, spices:size() - 1 do
            bytes = bytes + textBytes(spices:get(i)) + M.STRING
        end
    end
    local chef, chefOk = read(item, "getChef")
    if not chefOk then
        bytes = bytes + M.UNREADABLE.getChef
    elseif chef then
        bytes = bytes + textBytes(chef) + M.STRING
    end
    return bytes
end

-- text written into a notebook, and the recipes a schematic was given when it was made (a magazine without its own
-- answers with the list of its script, which the engine does not write: too high, up to 800 bytes)
local function pageBytes(item)
    local bytes = 0
    local recipes, recipesOk = read(item, "getLearnedRecipes")
    if not recipesOk then
        bytes = M.UNREADABLE.getLearnedRecipes
    elseif recipes then
        for i = 0, recipes:size() - 1 do
            bytes = bytes + textBytes(recipes:get(i)) + M.STRING
        end
    end
    local pages, ok = read(item, "getCustomPages")
    if not ok then
        bytes = bytes + M.UNREADABLE.getCustomPages
    elseif pages then
        for i = 1, pages:size() do
            local text, textOk = read(item, "seePage", i)
            bytes = bytes + (textOk and textBytes(text) + M.STRING or M.UNREADABLE.seePage)
        end
    end
    return bytes
end

-- bytes one item takes when it is written on its own, without what is inside it; second result is the item type
-- when it is plain enough to be merged with an identical neighbour, otherwise nil.
function M.itemBytes(item)
    local bytes = M.BASE + M.FLAGS + M.OPTIONAL
    local rich = false
    local special = false
    local function add(n)
        bytes = bytes + n
        special = true
    end

    -- (hasModData spares the engine the empty table that getModData creates; without it getModData answers too)
    local value, ok = read(item, "hasModData")
    if not ok or value then
        value, ok = read(item, "getModData")
        if not ok then
            add(M.UNREADABLE.getModData)
        elseif value ~= nil then
            bytes = bytes + valueBytes(value, 1)
        end
        rich = true
    end

    local fullType = item:getFullType()
    local name, custom, customOk
    name, ok = read(item, "getName")
    custom, customOk = read(item, "isCustomName")
    if not ok then
        add(M.UNREADABLE.getName)
    elseif custom or name ~= scriptName(item, fullType) then
        add(textBytes(name) + M.STRING)
    end
    if not customOk then
        add(M.UNREADABLE.isCustomName)
    end
    if (rich or custom) and bytes < M.RICH_MIN then
        bytes = M.RICH_MIN
    end

    value, ok = read(item, "getVisual")
    if not ok then
        add(M.UNREADABLE.getVisual)
    elseif value ~= nil then
        add(M.VISUAL)
    end
    value, ok = read(item, "hasComponents")
    if not ok then
        add(M.UNREADABLE.hasComponents)
    elseif value then
        add(M.COMPONENTS)
    end

    -- worn or part-used items are not merged with their neighbours
    local full, fullOk = read(item, "getConditionMax")
    value, ok = read(item, "getCondition")
    if not (ok and fullOk) or value ~= full then
        add(1)
    end
    full, fullOk = read(item, "getMaxUses")
    value, ok = read(item, "getCurrentUses")
    if not ok then
        add(M.UNREADABLE.getCurrentUses)
    else
        if value ~= 1 then
            bytes = bytes + M.USES
        end
        if not fullOk or value ~= full then
            add(M.UNREADABLE.getMaxUses)
        end
    end

    value, ok = read(item, "getCategory")
    if not ok then
        add(M.UNREADABLE.getCategory)
    elseif M.CATEGORY_EXTRA[value] then
        add(M.CATEGORY_EXTRA[value])
    end
    for i = 1, #M.CLASS_EXTRA do
        if instanceof(item, M.CLASS_EXTRA[i][1]) then
            add(M.CLASS_EXTRA[i][2])
            break
        end
    end
    value, ok = hasWorldState(item, fullType)
    if not ok or value then
        add(M.WORLD_STATE)
    end

    if instanceof(item, "Food") then
        bytes = bytes + foodBytes(item)
    elseif instanceof(item, "Clothing") then
        value, ok = read(item, "getPatchesNumber")
        bytes = bytes + (ok and value * M.PATCH or M.UNREADABLE.getPatchesNumber)
    elseif instanceof(item, "HandWeapon") then
        value, ok = read(item, "getAllWeaponParts")
        if not ok then
            add(M.UNREADABLE.getAllWeaponParts)
        elseif value then
            bytes = bytes + value:size() * M.WEAPON_PART
        end
    elseif instanceof(item, "Literature") then
        bytes = bytes + pageBytes(item)
    end

    if rich or special or instanceof(item, "InventoryContainer") then
        return bytes, nil
    end
    return bytes, fullType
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
            local ok, bytes, plainType = pcall(M.itemBytes, entry)
            if not ok then
                warnOnce("estimating an item failed", bytes, "a flat size is charged instead")
                bytes, plainType = M.UNREADABLE_ITEM, nil
            end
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
