-- Ladders painted on water tanks can be climbed up to the roof, which gets a floor and rails with a gap at the ladder
-- (server/MZTWaterTowers.lua, shared/MZTHiddenLadder.lua).
local LUA = "mods/MyZombieTweaks/common/media/lua/"
local client, minutes, sent, squares, loaded, onLoad, onTiles = false, {}, 0, {}, nil, nil, nil
function isClient() return client end
Events = {
    EveryOneMinute = { Add = function(f) table.insert(minutes, f) end },
    OnLoadedTileDefinitions = { Add = function(f) onTiles = f end },
}
MapObjects = { OnLoadWithSprite = function(sprite, f) assert(sprite == "industry_02_86"); onLoad = f end }
local lines, realPrint = {}, print
function print(s) table.insert(lines, s) end

-- the invisible ladder gets its property, on players' computers too
client = true
dofile(LUA .. "shared/MZTHiddenLadder.lua")
local properties, keys = {}, false
onTiles({ getSprite = function(_, name)
    assert(name == "invisible_01_37")
    return { getProperties = function() return { set = function(_, k, v) properties[k] = v end, CreateKeySet = function() keys = true end } end }
end })
assert(properties.ladderW == "" and keys, "ladder property")
dofile(LUA .. "server/MZTWaterTowers.lua"); assert(#minutes == 0 and not onLoad, "nothing else on players' computers")
client = false

local FLOORS = { ground = true, catwalk = true, invisible_01_0 = true }
local LADDERS = { invisible_01_37 = true, industry_railroad_05_20 = true, portable = true }
local function key(x, y, z) return x .. "," .. y .. "," .. z end
local function object(sprite) return { sprite = sprite, getSprite = function() return { getName = function() return sprite end } end } end
local function any(s, set) for _, o in ipairs(s.objects) do if set[o.sprite] then return o end end end
local function square(x, y, z, ...)
    local s = { objects = {} }
    for _, sprite in ipairs({ ... }) do table.insert(s.objects, object(sprite)) end
    s.getX, s.getY, s.getZ = function() return x end, function() return y end, function() return z end
    s.getObjects = function() return { size = function() return #s.objects end, get = function(_, i) return s.objects[i + 1] end } end
    s.TreatAsSolidFloor = function() return any(s, FLOORS) ~= nil end
    s.getLadder = function() return any(s, LADDERS) end
    s.transmitAddObjectToSquare = function(_, o, index)
        sent = sent + 1
        if index >= 0 then table.insert(s.objects, index + 1, o) else table.insert(s.objects, o) end
    end
    squares[key(x, y, z)] = s
    return s
end
local cell = {
    getGridSquare = function(_, x, y, z)
        if loaded and not loaded(x, y) then return nil end
        return squares[key(x, y, z)] or (z == 0 and square(x, y, 0, "ground")) or nil
    end,
    createNewGridSquare = function(_, x, y, z) return square(x, y, z) end,
}
function getCell() return cell end
IsoObject = { new = function(_, _, sprite) return object(sprite) end }
local function minute() assert(#minutes == 1); minutes[1]() end
local function sprites(x, y, z)
    local t = {}
    for _, o in ipairs((squares[key(x, y, z)] or { objects = {} }).objects) do table.insert(t, o.sprite) end
    return table.concat(t, " ")
end
local function has(x, y, z, name) return (" " .. sprites(x, y, z) .. " "):find(" " .. name .. " ", 1, true) ~= nil end
-- a tank whose painted ladder is on x, y from bottom to top
local function load(x, y, z) onLoad({ getSquare = function() return squares[key(x, y, z)] end }) end
local function tank(x, y, bottom, top)
    for z = bottom, top do if z == 0 then square(x, y, z, "ground", "industry_02_86") else square(x, y, z, "industry_02_86") end end
    square(x, y, top + 1, "industry_02_121")
    for z = bottom, top do load(x, y, z) end
end
-- every way off the roof is railed, except at the ladder
local function checkRoof(px, py, z)
    local floor, open = 0, {}
    for x = px - 6, px + 3 do for y = py - 4, py + 4 do if has(x, y, z, "invisible_01_0") then
        floor = floor + 1
        for _, side in ipairs({ { -1, 0, x, y, "walls_special_01_8" }, { 1, 0, x + 1, y, "walls_special_01_8" }, { 0, -1, x, y, "walls_special_01_9" }, { 0, 1, x, y + 1, "walls_special_01_9" } }) do
            local inside, rail = has(x + side[1], y + side[2], z, "invisible_01_0"), has(side[3], side[4], z, side[5])
            assert(not (inside and rail), "no rail in the middle of the roof")
            if not inside and not rail then table.insert(open, key(x + side[1], y + side[2], z)) end
        end
    end end end
    assert(floor == 21 and #open == 1 and open[1] == key(px + 1, py, z), "only the ladder is open: " .. floor .. " " .. table.concat(open, " "))
    assert(squares[key(px + 1, py, z)] and sprites(px + 1, py, z) == "", "free square above the ladder")
end

dofile(LUA .. "server/MZTWaterTowers.lua")
minute(); assert(sent == 0, "nothing loaded, nothing done")

-- the game's own tanks: from the ground to the roof, one and three levels high
for _, t in ipairs({ { 528, 9357, 0, 0 }, { 12031, 1449, 0, 2 }, { 2614, 14284, 4, 4 } }) do
    local x, y, bottom, top = t[1], t[2], t[3], t[4]
    sent, lines = 0, {}
    if bottom > 0 then square(x + 1, y, bottom, "ground") end
    tank(x, y, bottom, top)
    loaded = function(sx) return sx <= x end
    minute(); assert(sent == 0, "a half loaded tank waits")
    loaded = nil
    minute()
    for z = bottom, top do assert(sprites(x + 1, y, z) == (z == bottom and "ground " or "") .. "invisible_01_37", "invisible ladder on level " .. z .. ": " .. sprites(x + 1, y, z)) end
    checkRoof(x, y, top + 1)
    local n = 21 + 19 + top - bottom + 1
    assert(sent == n and #lines == 1 and lines[1]:find((x + 1) .. "," .. y .. ": " .. n .. " pieces", 1, true), "one line, " .. sent)
    load(x, y, top); minute(); assert(sent == n and #lines == 1, "nothing twice after it is loaded again")
end

-- the towers of the town maps: the real ladder goes on, the panel covers the painted one
sent, lines = 0, {}
square(11712, 7718, 2, "industry_trucks_01_4", "industry_railroad_05_20"); square(11712, 7718, 3, "industry_trucks_01_7")
tank(11711, 7718, 3, 3); minute()
assert(sprites(11712, 7718, 3) == "industry_trucks_01_4 industry_trucks_01_7 industry_railroad_05_20", "panel, post, ladder: " .. sprites(11712, 7718, 3))
checkRoof(11711, 7718, 4); assert(sent == 42, "pieces " .. sent)
sent = 0
square(11762, 7602, 2, "industry_01_39"); square(11762, 7602, 3, "catwalk", "industry_trucks_01_4", "industry_railroad_05_20")
tank(11761, 7602, 3, 3); minute()
assert(sent == 40 and sprites(11762, 7602, 3) == "catwalk industry_trucks_01_4 industry_railroad_05_20", "ladder kept: " .. sent)
checkRoof(11761, 7602, 4)

-- blocked ways are left alone, the listed ones lose sight of the ladder
sent, lines = 0, {}
square(101, 100, 2, "catwalk"); tank(100, 100, 0, 2); minute(); assert(sent == 0, "a floor across the ladder")
tank(200, 100, 3, 3); minute(); assert(sent == 0 and not squares["201,100,3"], "no ground below the ladder")
square(632, 9390, 1, "catwalk"); tank(631, 9390, 0, 0); minute()
assert(sent == 1 and sprites(632, 9390, 0) == "ground industry_trucks_01_4", "covered: " .. sprites(632, 9390, 0))
square(15165, 329, 0, "ground", "industry_02_86"); load(15165, 329, 0); minute()
assert(sent == 2 and has(15166, 329, 0, "industry_trucks_01_4"), "single piece covered")

-- a ladder that somebody put there stays the only one on its level
sent = 0
square(301, 100, 0, "ground", "portable"); tank(300, 100, 0, 1); minute()
assert(sprites(301, 100, 0) == "ground portable" and sprites(301, 100, 1) == "invisible_01_37" and sent == 41, "own ladder kept")
-- unloaded before its turn: forgotten, and done when it comes back
sent = 0
tank(400, 100, 0, 0); loaded = function() return false end; minute(); loaded = nil; minute(); assert(sent == 0, "forgotten")
load(400, 100, 0); minute(); assert(sent == 41, "done when loaded again")
-- a group: one tank a minute, and an error in one of them does not stop the others
sent = 0
tank(500, 100, 0, 0); tank(500, 110, 0, 0); tank(500, 120, 0, 0)
squares["501,110,0"] = square(501, 110, 0, "ground"); squares["501,110,0"].TreatAsSolidFloor = function() error("broken") end
minute(); assert(sent == 41, "first tank " .. sent)
assert(not pcall(minute)); minute(); assert(sent == 82 and has(501, 120, 0, "invisible_01_37"), "last tank " .. sent)
minute(); assert(sent == 82, "the broken one is not tried again")
realPrint("water_towers: OK")