-- MZTButcherCarcassFix: butchering starts with a knife from a bag and with a carcass that was just dropped.
local function eq(a, b, what) if a ~= b then error((what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local start, command
Events = { OnGameStart = { Add = function(f) start = f end }, OnServerCommand = { Add = function(f) command = f end } }
function isServer() return false end
function instanceof(o, class) return class == "IsoWorldInventoryObject" and o.world == true end
local now, ground = 0, {}
function getTimestampMs() return now end
function getCell() return { getGridSquare = function(_, x, y, z) return { getWorldObjects = function()
    local list = ground[x .. "," .. y .. "," .. z] or {}
    return { size = function() return #list end, get = function(_, i) return list[i + 1] end }
end } end } end
local function newItem(id, lying)
    local item, data = { id = id }, { MeatExpansionHunting = { remainingMeat = 11 } }
    local object = { world = true, getItem = function() return item end, getSquare = function() return "square" end }
    function item:getID() return self.id end
    function item:getFullType() return "Elk" end
    function item:getModData() return data end
    function item:getWorldItem() return lying and object or nil end
    return item, object
end
MEH_ISButcherCarcass = {
    isValid = function(self) return self.carcass:getWorldItem() ~= nil end,
    waitToStart = function() return false end,
}
dofile("mods/MyZombieTweaks/common/media/lua/client/MZTButcherCarcassFix.lua")
start()
local player = { getX = function() return 10.5 end, getY = function() return 20.5 end, getZ = function() return 0 end }
local function newAction(carcass) return setmetatable({ carcass = carcass, character = player, isStarted = function(s) return s.started end },
    { __index = MEH_ISButcherCarcass }) end

-- lying there already: as before
local a = newAction((newItem(1, true)))
eq(a:isValid(), true) eq(a:waitToStart(), false)

-- just dropped: waits for the new object, then uses it
local old = newItem(7)
a = newAction(old)
eq(a:isValid(), true, "not skipped while the drop is on its way") eq(a:waitToStart(), true, "waits")
local other, otherObject = newItem(8, true)
local new, newObject = newItem(7, true)
ground["11,20,0"] = { otherObject, newObject }
now = 500
eq(a:isValid(), true) eq(a.carcass, new, "the one with the same id") eq(a:waitToStart(), false, "starts")
command("MeatExpansionHunting", "ButcherResult", { id = 7, x = 11, y = 20, z = 0, remaining = 10 })
eq(new:getModData().MeatExpansionHunting.remainingMeat, 10, "portions left") eq(other:getModData().MeatExpansionHunting.remainingMeat, 11)

-- taken away while cutting
ground = {} a = newAction((newItem(7))) a.started = true eq(a:isValid(), false, "gone")
-- never arrives: skipped after the wait
a = newAction((newItem(9))) eq(a:waitToStart(), true) now = now + 2900 a:waitToStart() eq(a:isValid(), true)
now = now + 200 a:waitToStart() eq(a:isValid(), false, "given up")

-- the menu option: walk there, take the knife out of the bag, then the mod's own steps
local steps, reachable = {}, true
function getSpecificPlayer() return player end
luautils = { walkAdj = function() table.insert(steps, "walk") return reachable end }
ISInventoryPaneContextMenu = { transferIfNeeded = function(_, item) table.insert(steps, item) end }
MeatExpansionHunting = { Carcasses = { Elk = {} }, findButcherKnife = function() return "knife" end }
local function select(objects)
    steps = {}
    local option = { onSelect = function() table.insert(steps, "butcher") end }
    MZTButcherCarcass.prepare(0, option, objects) option.onSelect()
    return table.concat(steps, " ")
end
eq(select(), "knife butcher", "inventory") eq(select({ {}, newObject }), "walk knife butcher", "world")
reachable = false eq(select({ newObject }), "walk", "out of reach")
local grey = {} MZTButcherCarcass.prepare(0, grey) eq(grey.onSelect, nil, "greyed out option untouched")
print("OK butcher_carcass_fix")
