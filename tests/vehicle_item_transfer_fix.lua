-- Regression: a vehicle menu action sends one move for an item in a bag, not a second one that the server rejects.
local FILE = "mods/MyZombieTweaks/common/media/lua/client/MZTVehicleItemTransferFix.lua"
local realPrint = print
print = function() end
local function eq(a, b, m) if a ~= b then error("ASSERTION FAILED: " .. m .. " expected " .. tostring(b) .. " got " .. tostring(a)) end end

local now, client, onStart = 1000, true, nil
local queue, batches = {}, {}
added = {}
isServer = function() return false end
isClient = function() return client end
getTimestampMs = function() return now end
instanceof = function(v, class) return type(v) == "table" and v.class == class end
Events = { OnGameStart = { Add = function(f) onStart = f end } }
ISTimedActionQueue = { add = function(a) queue[#queue + 1] = type(a) == "table" and a.name or a; if type(a) == "table" then added[#added + 1] = a end end }
YAII_WaitItems = { new = function(_, _, ids) return { name = "wait:" .. table.concat(ids, ",") } end }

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
ISWorldObjectContextMenu = { transferIfNeeded = vanilla }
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

-- the same bug at a gas pump: vanilla ISWorldObjectContextMenu.onTakeFuelNew with "Fill All" (about 20 ms per can)
local cans = {}
for i = 1, 5 do cans[i] = newItem(10 + i, bag) end
local function fillAll()
    for _, c in ipairs(cans) do
        ISWorldObjectContextMenu.transferIfNeeded(player, c)
        equip(c)
        queue[#queue + 1] = "fill:" .. c:getID()
        queue[#queue + 1] = "return:" .. c:getID()
        now = now + 20
    end
end
q, b = run(fillAll)
eq(b, "11 12 13 14 15", "unpatched pump: a batch for every can on top of its transaction")

-- vanilla: moves a can back, refused when the bag has no room
local pumpBag = { capacity = 22, load = 5 * 1.6 }
function pumpBag:hasRoomFor(_, v) return self.load + (type(v) == "number" and v or v:getUnequippedWeight()) <= self.capacity end
local function vanillaTransfer(_, item, src, dest)
    return { srcContainer = src, isValid = function(self) self.dontAdd = false; return dest:hasRoomFor(nil, item) end }
end
ISInventoryTransferUtil = { newInventoryTransferAction = vanillaTransfer }
local returns
ISWorldObjectContextMenu.onTakeFuelNew = function(items)
    returns = {}
    for _, c in ipairs(items) do
        if c == "broken" then error("vanilla failed") end
        returns[#returns + 1] = ISInventoryTransferUtil.newInventoryTransferAction(player, c, main, pumpBag)
    end
end

client = false; onStart(); eq(ISVehiclePartMenu.toPlayerInventory, vanilla, "single player untouched")
eq(ISWorldObjectContextMenu.transferIfNeeded, vanilla, "single player world menu untouched")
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
-- each fits alone but not together: the second keeps its transaction
now = now + 1000
room = 5
q, b = run(function() ISVehiclePartMenu.toPlayerInventory(player, can); ISVehiclePartMenu.toPlayerInventory(player, hose) end)
eq(q .. "|" .. b, "wait:1 transaction:2|1", "room counts items on their way")
now = now + 1000
room = 0
q, b = run(function() ISVehiclePartMenu.toPlayerInventory(player, can) end)
eq(q .. "|" .. b, "transaction:1|", "no room stays vanilla")
-- an item that keeps its transaction gets no batch from equipWeapon either (a can in the trunk)
now = now + 1000
room = 100
local trunkCan = newItem(5, trunk)
q, b = run(function() ISVehiclePartMenu.toPlayerInventory(player, trunkCan); equip(trunkCan) end)
eq(q .. "|" .. b, "transaction:5 wait:5 equip:5|", "trunk can: one transaction")

-- gas pump, Fill All: one can at a time, no batch, also when the main inventory has little room
for _, r in ipairs({ 100, 3 }) do
    now = now + 1000
    room = r
    q, b = run(fillAll)
    local want = {}
    for i = 11, 15 do want[#want + 1] = ("transaction:%d wait:%d equip:%d fill:%d return:%d"):format(i, i, i, i, i) end
    eq(q, table.concat(want, " "), "pump queue, room " .. r)
    eq(b, "", "pump batches, room " .. r)
end
-- the wait after a transaction is short, the wait for a batch keeps its full time
now = now + 1000
room, added = 100, {}
run(function() ISWorldObjectContextMenu.transferIfNeeded(player, cans[1]); equip(cans[1]) end)
eq(added[1].ticks, 840, "short wait after a transaction")
now, added = now + 1000, {}
run(siphon)
eq(added[1].ticks, nil, "full wait for a batch")

-- five 10-litre cans (1.6 empty, 11.6 full) from a bag that holds 22: the first goes back, the others stay out quietly
main.contains = function() return true end
local petrol = {}
for i = 1, 5 do
    local can = { weight = 1.6 }
    can.getUnequippedWeight = function() return can.weight end
    can.getFluidContainer = function() return { getFreeCapacity = function() return 11.6 - can.weight end } end
    petrol[i] = can
end
ISWorldObjectContextMenu.onTakeFuelNew(petrol)
local back = 0
for i, action in ipairs(returns) do
    pumpBag.load = pumpBag.load - 1.6
    if i % 2 == 1 then petrol[i].weight = 11.6 end -- the other cans' new weight has not arrived yet
    eq(action:isValid(), true, "return " .. i .. " is never refused")
    if not action.dontAdd then back = back + 1; pumpBag.load = pumpBag.load + 11.6 end
end
eq(back, 1, "cans back in the bag")
eq(pumpBag.load <= pumpBag.capacity, true, "bag not overfilled")
-- with Void Storage every can goes back by its unlimited move; a bag that is still limited keeps the rule above
TFC_InfiniteStorage_TransferAction = { new = function(_, _, item, src, dest) return { void = true, item = item, srcContainer = src, destContainer = dest } end }
local limited = returns
ISWorldObjectContextMenu.onTakeFuelNew({ petrol[1] })
eq(returns[1].void, nil, "limited bag: no unlimited move")
local boundedRoom = pumpBag.hasRoomFor
pumpBag.hasRoomFor = function() return true end
ISWorldObjectContextMenu.onTakeFuelNew(petrol)
eq(#returns, 5, "unlimited bag: one move per can")
for i, action in ipairs(returns) do
    eq(action.void and action.item == petrol[i] and action.srcContainer == main and action.destContainer == pumpBag, true, "unlimited move " .. i)
end
eq(ISInventoryTransferUtil.newInventoryTransferAction(player, petrol[1], main, pumpBag).void, nil, "unlimited move only from the pump menu")
pumpBag.hasRoomFor, returns, TFC_InfiniteStorage_TransferAction = boundedRoom, limited, nil
-- a running move, and moves made outside the pump menu, keep the vanilla check
returns[5].started = true
eq(returns[5]:isValid(), false, "started move stays vanilla")
eq(ISInventoryTransferUtil.newInventoryTransferAction(player, petrol[5], main, pumpBag):isValid(), false, "other moves stay vanilla")
eq(pcall(ISWorldObjectContextMenu.onTakeFuelNew, { "broken" }), false, "vanilla errors are passed on")
eq(ISInventoryTransferUtil.newInventoryTransferAction(player, petrol[5], main, pumpBag):isValid(), false, "error does not leave the flag on")
-- a can already in the main inventory needs no move and leaves nothing behind
now = now + 1000
local handCan = newItem(6, main)
q, b = run(function() ISWorldObjectContextMenu.transferIfNeeded(player, handCan); equip(handCan) end)
eq(q .. "|" .. b, "equip:6|", "can in the main inventory")
-- the next click, on another way of asking, is not held back
now = now + 1000
q, b = run(function() equip(cans[1]) end)
eq(b, "11", "later click after the pump")
-- lists go straight through
q, b = run(function() ISInventoryPaneContextMenu.transferIfNeeded(player, { class = "ArrayList" }) end)
eq(b, "list", "lists pass through")
print = realPrint
