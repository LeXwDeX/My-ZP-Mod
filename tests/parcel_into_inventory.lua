-- A shop parcel on the ground is picked up before the shop opens it; one stray noise maker is removed.
local root = arg[1] or "mods/MyZombieTweaks/common/media/lua"
local handlers = {}
Events = setmetatable({}, { __index = function(t, name)
    handlers[name] = {}
    local e = {
        Add = function(f) table.insert(handlers[name], f) end,
        Remove = function(f) for i = #handlers[name], 1, -1 do if handlers[name][i] == f then table.remove(handlers[name], i) end end end,
    }
    rawset(t, name, e)
    return e
end })
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function item(id, contents, opened)
    local md = { ZamazonOpened = opened }
    return { contents = contents, getID = function() return id end, getModData = function() return md end,
        setWorldItem = function(self, w) self.world = w end }
end
local function object(it, class)
    return { class = class, getItem = function() return it end, removeFromWorld = function(self) self.offWorld = true end,
        removeFromSquare = function(self) self.offSquare = true end }
end
local removed, square = {}, nil
local function newSquare(x, y, z, world, objects)
    removed = {}
    square = { getX = function() return x end, getY = function() return y end, getZ = function() return z end,
        getWorldObjects = function() return list(world or {}) end, getObjects = function() return list(objects or {}) end,
        transmitRemoveItemFromSquare = function(_, o) table.insert(removed, o) end }
end
function getCell() return { getGridSquare = function(_, x, y, z)
    if square and square:getX() == x and square:getY() == y and square:getZ() == z then return square end end } end
IsoUtils = { DistanceTo = function(a, b, c, d) return math.sqrt((a - c) ^ 2 + (b - d) ^ 2) end }
local sent = {}
function sendAddItemToContainer(_, it) table.insert(sent, it) end
function instanceof(o, class) return o.class == class end
function isServer() return true end
Zamazon = { isParcel = function(it) return it.contents ~= nil end, parcelContents = function(it) return it.contents end }

local bag = {}
local player = { getX = function() return 10 end, getY = function() return 10 end, getZ = function() return 0 end,
    getInventory = function() return {
        getItemById = function(_, id) for _, it in ipairs(bag) do if it:getID() == id then return it end end end,
        AddItem = function(_, it) table.insert(bag, it) end } end }

dofile(root .. "/server/MZTParcelIntoInventory.lua")
local function open(args) bag, sent = {}, {}; for _, f in ipairs(handlers.OnClientCommand) do f("Zamazon", "openParcel", player, args) end end

local parcel = item(7, { "Base.Axe" })
local lying = object(parcel)
newSquare(11, 10, 0, { object(item(6)), lying })
open({ itemId = 7, x = 11, y = 10, z = 0 })
assert(bag[1] == parcel and sent[1] == parcel and removed[1] == lying and lying.offWorld and lying.offSquare, "picked up")
newSquare(20, 10, 0, { object(parcel) }); open({ itemId = 7, x = 20, y = 10, z = 0 }); assert(#bag == 0 and #removed == 0, "too far")
newSquare(11, 10, 1, { object(parcel) }); open({ itemId = 7, x = 11, y = 10, z = 1 }); assert(#bag == 0, "other floor")
newSquare(11, 10, 0, { object(item(7)) }); open({ itemId = 7, x = 11, y = 10, z = 0 }); assert(#bag == 0, "not a parcel")
newSquare(11, 10, 0, { object(item(7, {})) }); open({ itemId = 7, x = 11, y = 10, z = 0 }); assert(#bag == 0, "empty parcel stays")
newSquare(11, 10, 0, { object(item(7, { "a" }, true)) }); open({ itemId = 7, x = 11, y = 10, z = 0 }); assert(#bag == 0, "opened already")
open({ itemId = 7 }); open(nil); open({ itemId = 7, x = "11", y = 10, z = 0 }); assert(#bag == 0, "bad arguments")

dofile(root .. "/server/MZTStrayNoiseMaker.lua")
local function minute() for _, f in ipairs({ unpack(handlers.EveryOneMinute) }) do f() end end
square = nil; minute(); assert(#handlers.EveryOneMinute == 1, "keeps waiting while the square is not loaded")
local stray, other = object(item(1869180905), "IsoTrap"), object(item(5), "IsoTrap")
newSquare(12220, 11570, 1, nil, { object(nil, "IsoObject"), other, stray })
minute()
assert(#removed == 0 and #handlers.EveryOneMinute == 1, "the area itself is not loaded yet")
local plain = getCell
function getCell() return { getGridSquare = function(_, x, y, z)
    if x == 12216 and y == 11568 and z == 0 then return { getObjects = function() return list({}) end } end
    return plain():getGridSquare(x, y, z) end } end
minute()
assert(#removed == 1 and removed[1] == stray, "only the stray one, on whatever floor")
assert(#handlers.EveryOneMinute == 0, "done after one look")
print("parcel into inventory tests passed")
