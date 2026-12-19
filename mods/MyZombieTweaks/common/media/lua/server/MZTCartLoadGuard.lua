--[[
MZTCartLoadGuard - Unified Carts: refuse to pick up a cart whose contents are too big to send or save.

The engine writes an item, with everything inside it, into a fixed buffer when it sends the item to a
client (AddInventoryItemToContainer) and when it saves the character at logout (ServerPlayerDB: grows to
1 MiB, then gives up and stores NULL). A cart holding about 14,000 small items needed 1.08 MB. Taking it
off the floor then failed on the server only: the client never received it (it vanished from the ground
and from the inventory), and at logout the character row was written as NULL and deleted on the next login.

The guard counts what is in the cart (nested bags included) before it leaves the floor and refuses above
MZTCartLoadGuard.maxItems; nothing is lifted, the player is told to take items out first.
Covered: the timed take (ISUnifiedCartTake:complete, which runs on the server), the riding grab and the
direct hand take (UnifiedCarts.CartMove.toInventory / toHands, and their ISUnifiedCartTake aliases).
]]--

local M = _G.MZTCartLoadGuard or {}
_G.MZTCartLoadGuard = M

M.VERSION = "0.3.30"
M.MODULE = "MyZombieTweaks"
M.COMMAND = "cartTooFull"
M.maxItems = M.maxItems or 4000
M.warned = M.warned or {}

local MAX_DEPTH = 6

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

-- a failure inside the guard never blocks a take; it is logged once per kind, so a changed upstream shows up
local function warnOnce(what, err)
    if M.warned[what] then
        return
    end
    M.warned[what] = true
    print("[MZT] CartLoadGuard: " .. what .. ", guard skipped (" .. tostring(err) .. ")")
end

-- true, count when the cart holds more than the limit; an item that cannot be counted is let through
function M.isOverloaded(item)
    local ok, count = pcall(M.countContents, item)
    if not ok then
        warnOnce("counting a cart failed", count)
        return false, 0
    end
    return count > M.maxItems, count
end

local function notify(player, count)
    if isServer() then
        sendServerCommand(player, M.MODULE, M.COMMAND, { count = count, limit = M.maxItems })
    elseif MZTCartLoadGuardClient and MZTCartLoadGuardClient.show then
        MZTCartLoadGuardClient.show(player, count, M.maxItems)
    end
end

-- true when the cart on `world` (an IsoWorldInventoryObject) must stay where it is
local function refuses(player, world)
    local item = world and world.getItem and world:getItem()
    local over, count = M.isOverloaded(item)
    if not over then
        return false
    end
    print("[MZT] CartLoadGuard: refused " .. tostring(item and item:getFullType()) .. " with " .. tostring(count)
        .. " items (limit " .. tostring(M.maxItems) .. ")"
        .. (player and (" for " .. tostring(player:getUsername())) or ""))
    if player then
        local ok, err = pcall(notify, player, count)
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
    print("[MZT] CartLoadGuard installed (" .. M.VERSION .. "), limit " .. tostring(M.maxItems) .. " items")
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
