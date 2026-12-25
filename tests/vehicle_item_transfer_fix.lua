-- Regression: a vehicle menu action sends one move for an item in a bag, not a second one that the server rejects.
local FILE = "mods/MyZombieTweaks/common/media/lua/client/MZTVehicleItemTransferFix.lua"
local realPrint = print
print = function() end
local function eq(a, b, m) if a ~= b then error("ASSERTION FAILED: " .. m .. " expected " .. tostring(b) .. " got " .. tostring(a)) end end

local now, client, onStart = 1000, true, nil
local queue, batches = {}, {}
isServer = function() return false end
isClient = function() return client end
getTimestampMs = function() return now end
instanceof = function(v, class) return type(v) == "table" and v.class == class end
Events = { OnGameStart = { Add = function(f) onStart = f end } }
ISTimedActionQueue = { add = function(a) queue[#queue + 1] = a end }
YAII_WaitItems = { new = function(_, _, ids) return "wait:" .. table.concat(ids, ",") end }

local room = 100
local main = {
    hasRoomFor = function(_, _, v) return (type(v) == "number" and v or v:getUnequippedWeight()) <= room end,
    containsID = function() return false end,
}
local bag = { isInCharacterInventory = function() return true end }
local trunk = { isInCharacterInventory = function() return false end }
local player = { getInventory = function() return main end }
local function newItem(id, container)
    return { class = "InventoryItem", getID = function() return id end, getContainer = function() return container end, getUnequippedWeight = function() return 3 end }
end

-- vanilla and YAII, as they behave in multiplayer
local function vanilla(_, item)
    if item and item.getContainer and item:getContainer() and item:getContainer() ~= main then queue[#queue + 1] = "transaction:" .. item:getID() end
end
ISVehiclePartMenu = { toPlayerInventory = vanilla }
local function yaii(_, item)
    if item.getContainer and item:getContainer() == main then return end
    batches[#batches + 1] = item.getID and item:getID() or "list"
    queue[#queue + 1] = "wait:" .. tostring(batches[#batches])
end
ISInventoryPaneContextMenu = { transferIfNeeded = yaii }
local function equip(item)
    ISInventoryPaneContextMenu.transferIfNeeded(player, item)
    queue[#queue + 1] = "equip:" .. item:getID()
end
local function run(f) queue, batches = {}, {}; f(); return table.concat(queue, " "), table.concat(batches, " ") end

dofile(FILE)

-- the bug: without the fix the click makes both a transaction and a batch for the same item
local can, hose = newItem(1, bag), newItem(2, bag)
local function siphon()
    ISVehiclePartMenu.toPlayerInventory(player, can)
    equip(can)
    equip(hose)
end
local q, b = run(siphon)
eq(q, "transaction:1 wait:1 equip:1 wait:2 equip:2", "unpatched queue")
eq(b, "1 2", "unpatched batches")

client = false; onStart(); eq(ISVehiclePartMenu.toPlayerInventory, vanilla, "single player untouched")
client = true; onStart(); onStart()

q, b = run(siphon)
eq(q, "wait:1 wait:1 equip:1 wait:2 equip:2", "patched queue")
eq(b, "1 2", "one batch per item")

-- a later click sends the move again
now = now + 251
q, b = run(function() equip(can) end)
eq(b, "1", "later click")

-- several items asked for in one click (installing a part)
now = now + 1000
q, b = run(function()
    ISVehiclePartMenu.toPlayerInventory(player, can)
    ISVehiclePartMenu.toPlayerInventory(player, hose)
    equip(can); equip(hose)
end)
eq(b, "1 2", "two items, one batch each")

-- already in the main inventory, nothing given, out of the player's bags, no room
now = now + 1000
q, b = run(function() ISVehiclePartMenu.toPlayerInventory(player, newItem(3, main)); ISVehiclePartMenu.toPlayerInventory(player, nil) end)
eq(q .. b, "", "nothing to move")
q, b = run(function() ISVehiclePartMenu.toPlayerInventory(player, newItem(4, trunk)) end)
eq(q .. "|" .. b, "transaction:4|", "other containers stay vanilla")
-- each fits alone but not together: the second stays vanilla, which cancels at once
room = 5
q, b = run(function() ISVehiclePartMenu.toPlayerInventory(player, can); ISVehiclePartMenu.toPlayerInventory(player, hose) end)
eq(q .. "|" .. b, "wait:1 transaction:2|1", "room counts items on their way")
now = now + 1000
room = 0
q, b = run(function() ISVehiclePartMenu.toPlayerInventory(player, can) end)
eq(q .. "|" .. b, "transaction:1|", "no room stays vanilla")
-- lists go straight through
q, b = run(function() ISInventoryPaneContextMenu.transferIfNeeded(player, { class = "ArrayList" }) end)
eq(b, "list", "lists pass through")
print = realPrint
