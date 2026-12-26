-- "Place Furniture": the clicked piece comes first, and pieces in bags or hands can be placed too.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end

local start, ticks, clock, opened, queue = {}, {}, 0, {}, {}
function isServer() return false end
function getTimestampMs() return clock end
function getText(k) return k end
function instanceof(o, c) return o.class == c or (o.class == "Radio" and c == "Moveable") end
Events = {
    OnGameStart = { Add = function(f) table.insert(start, f) end },
    OnTick = { Add = function(f) ticks[f] = true end, Remove = function(f) ticks[f] = nil end },
}
ISMoveableCursor = { tryInitialItem = function(self, item) self.first = item end }
local function container(carried) return { isInCharacterInventory = function() return carried end } end
local inventory, bag, floor = container(true), container(true), container(false)
local hand
local player = { getInventory = function() return inventory end, getPrimaryHandItem = function() return hand end,
    getSecondaryHandItem = function() end, getPlayerNum = function() return 0 end }
ISMoveableContextMenu = {
    createMenu = function(context, item)
        if item.at == inventory and hand ~= item then context:addOption("vanilla", item) end
    end,
    openMovableCursor = function(item) table.insert(opened, item) end,
}
ISInventoryPaneContextMenu = {
    unequipItem = function() table.insert(queue, "unequip") end,
    transferIfNeeded = function(_, item) if item.at ~= inventory then table.insert(queue, "move") end end,
}
assert(loadfile("mods/MyZombieTweaks/common/media/lua/client/MZTPlaceMoveable.lua"))()
for _, f in ipairs(start) do f(); f() end

local function piece(at, class, heavy) return { at = at, class = class or "Moveable", getContainer = function(s) return s.at end,
    isForceDropHeavyItem = function() return heavy == true end } end
local cursor = {}
ISMoveableCursor.tryInitialItem(cursor, piece(inventory))
assert(cursor.first, "game's own part still runs")
eq(cursor.zmzMode, "place", "shop tool in the same mode, so it keeps the choice")
assert(cursor.zmzSel > 1000, "past the shop's own items")
local other = {}
ISMoveableCursor.tryInitialItem(other, piece(inventory, "HandWeapon"))
eq(other.zmzSel, nil, "only for furniture")

local function options(item)
    local out = {}
    ISMoveableContextMenu.createMenu({ addOption = function(_, name, target, fn, arg)
        local o = { name = name, run = function() fn(target, arg) end }
        table.insert(out, o)
        return o
    end }, item, player)
    return out
end
eq(#options(piece(inventory)), 1, "loose piece: the game's option only")
eq(options(piece(inventory))[1].name, "vanilla", "unchanged")
eq(#options(piece(floor)), 0, "not carried: nothing")
eq(#options(piece(bag, "Radio")), 0, "radios left alone")
eq(#options(piece(bag, nil, true)), 0, "heaviest pieces left alone")

local turret = piece(bag)
options(turret)[1].run()
eq(table.concat(queue, ","), "move", "taken out of the bag")
M = MZTPlaceMoveable
M.tick()
eq(#opened, 0, "waits for the piece")
turret.at = inventory
M.tick()
eq(opened[1], turret, "then opens the cursor on it")
eq(ticks[M.tick], nil, "and stops checking")

hand, queue = turret, {}
options(turret)[1].run()
eq(table.concat(queue, ","), "unequip", "put out of the hands")
M.tick()
eq(#opened, 1, "still held")
clock = 60000
M.tick()
eq(ticks[M.tick], nil, "gives up when the move was cancelled")
hand = nil
M.tick()
eq(#opened, 1, "no late cursor")
print("OK place_moveable")
