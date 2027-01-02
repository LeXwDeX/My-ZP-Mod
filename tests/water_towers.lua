-- Water tower ladders reach the roof, which gets a floor and rails with a gap at the ladder (server/MZTWaterTowers.lua).
local FILE = "mods/MyZombieTweaks/common/media/lua/server/MZTWaterTowers.lua"
local client, handlers, squares, sent, loaded = false, {}, {}, 0, nil
function isClient() return client end
Events = { EveryOneMinute = {
    Add = function(f) table.insert(handlers, f) end,
    Remove = function(f) for i = #handlers, 1, -1 do if handlers[i] == f then table.remove(handlers, i) end end end,
} }
local lines = {}
local realPrint = print
function print(s) table.insert(lines, s) end
local function key(x, y, z) return x .. "," .. y .. "," .. z end
local function object(sprite) return { sprite = sprite, getSprite = function() return { getName = function() return sprite end } end } end
local function square(x, y, z, ...)
    local s = { objects = {} }
    for _, sprite in ipairs({ ... }) do table.insert(s.objects, object(sprite)) end
    s.getObjects = function() return { size = function() return #s.objects end, get = function(_, i) return s.objects[i + 1] end } end
    s.transmitAddObjectToSquare = function(_, o, index)
        sent = sent + 1
        if index >= 0 then table.insert(s.objects, index + 1, o) else table.insert(s.objects, o) end
    end
    squares[key(x, y, z)] = s
    return s
end
local cell = {
    getGridSquare = function(_, x, y, z)
        if z == 0 then return loaded and loaded(x, y) and {} or nil end
        return squares[key(x, y, z)]
    end,
    createNewGridSquare = function(_, x, y, z) return square(x, y, z) end,
}
function getCell() return cell end
IsoObject = { new = function(_, _, sprite) return object(sprite) end }
local function minute() for _, f in ipairs({ unpack(handlers) }) do f() end end
local function sprites(x, y, z)
    local t = {}
    for _, o in ipairs((squares[key(x, y, z)] or { objects = {} }).objects) do table.insert(t, o.sprite) end
    return table.concat(t, " ")
end
local function has(x, y, z, name) return (" " .. sprites(x, y, z) .. " "):find(" " .. name .. " ", 1, true) ~= nil end

client = true; dofile(FILE); assert(#handlers == 0, "nothing on players' computers"); client = false
dofile(FILE)
minute(); assert(sent == 0 and #handlers == 1, "nothing loaded, nothing done")

local X, Y = 11712, 7718
local function near(x, y) return x >= X - 8 and x <= X + 8 and y >= Y - 8 and y <= Y + 8 end
square(X - 1, Y, 4, "industry_02_121"); square(X, Y, 3, "industry_trucks_01_7")
loaded = function(x, y) return near(x, y) and x < X end
minute(); assert(sent == 0, "a half loaded tower waits")
loaded = near
minute()
assert(sprites(X, Y, 3) == "industry_trucks_01_4 industry_trucks_01_7 industry_railroad_05_20", "panel over the painted ladder, then the ladder: " .. sprites(X, Y, 3))
assert(sprites(X - 1, Y, 4) == "invisible_01_0 industry_02_121", "floor below the tank tile, no rail at the ladder: " .. sprites(X - 1, Y, 4))
assert(squares[key(X, Y, 4)] and sprites(X, Y, 4) == "", "free square above the ladder")
-- walk over the roof: every way off it is railed, except at the ladder
local floor, open = 0, {}
for x = X - 6, X + 1 do for y = Y - 4, Y + 4 do if has(x, y, 4, "invisible_01_0") then
    floor = floor + 1
    for _, side in ipairs({ { -1, 0, x, y, "walls_special_01_8" }, { 1, 0, x + 1, y, "walls_special_01_8" }, { 0, -1, x, y, "walls_special_01_9" }, { 0, 1, x, y + 1, "walls_special_01_9" } }) do
        local inside, rail = has(x + side[1], y + side[2], 4, "invisible_01_0"), has(side[3], side[4], 4, side[5])
        assert(not (inside and rail), "no rail in the middle of the roof")
        if not inside and not rail then table.insert(open, key(x + side[1], y + side[2], 4)) end
    end
end end end
assert(floor == 21 and #open == 1 and open[1] == key(X, Y, 4), "only the ladder is open: " .. floor .. " " .. table.concat(open, " "))
assert(sent == 42 and #lines == 1 and lines[1]:find("42 pieces", 1, true), "one line, " .. sent)
minute(); assert(sent == 42, "done once")
handlers = {}; dofile(FILE); minute(); assert(sent == 42 and #lines == 1, "nothing twice after a restart")

-- a tower whose ladder is complete gets the roof only; a changed map is left alone
X, Y = 11762, 7602
square(X - 1, Y, 4, "industry_02_121"); square(X, Y, 3, "industry_trucks_01_4", "industry_railroad_05_20")
minute(); assert(sent == 82 and sprites(X, Y, 3) == "industry_trucks_01_4 industry_railroad_05_20", "ladder kept: " .. sent)
X, Y = 12494, 11581
minute(); assert(sent == 82 and lines[#lines]:find("WARN", 1, true), "no tank")
for _, t in ipairs({ { 11712, 7718 }, { 12494, 11589 }, { 12494, 11598 }, { 12494, 11606 }, { 12613, 11671 }, { 12613, 11682 }, { 12613, 11693 } }) do X, Y = t[1], t[2]; minute() end
assert(#handlers == 0, "stops when all towers are done")
realPrint("water_towers: OK")