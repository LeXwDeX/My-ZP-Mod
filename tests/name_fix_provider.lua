-- Regression tests for TimeScaleNameFix after its display side moved to the MZTL10n layer
-- (0.3.19): existing English names are renamed through the provider, the creation hooks still
-- write Chinese at creation time, and the private pane wrapper / periodic scan are gone.
local LUA_ROOT = arg[1] or "mods/MyZombieTweaks/common/media/lua"
package.path = LUA_ROOT .. "/shared/?.lua;" .. LUA_ROOT .. "/client/?.lua;" .. package.path

local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end
local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end

local handlers = {}
Events = setmetatable({}, { __index = function(t, name)
    local entry = { Add = function(fn)
        handlers[name] = handlers[name] or {}
        table.insert(handlers[name], fn)
    end }
    rawset(t, name, entry)
    return entry
end })

local clientMode = true
isClient = function() return clientMode end
isServer = function() return not clientMode end

local function newItem(full, name)
    local item = { full = full, name = name, sets = 0 }
    function item:getFullType() return self.full end
    function item:getName() return self.name end
    function item:setName(n) self.name = n; self.sets = self.sets + 1 end
    return item
end

-- vanilla creation functions the file wraps
Fish = {}
function Fish:createFish(item) return item end
forageSystem = {}
function forageSystem.doWildFoodSpawn(character, inventory, itemDef, items) return true end
ItemCodeOnCreate = {
    onCreateIDCard = function(item) return item end,
    onCreateOldNewspaper = function(item) return item end,
}
ISInventoryPane = { refreshContainer = function() end }
local paneBefore = ISInventoryPane.refreshContainer

require "MZTL10n"
dofile(LUA_ROOT .. "/shared/TimeScaleNameFix.lua")

local function find(id)
    for _, p in ipairs(MZTL10n.providers) do if p.id == id then return p end end
end

assertTrue(find("name-fix") ~= nil, "provider registered on a client")
assertEq(ISInventoryPane.refreshContainer, paneBefore, "no private ISInventoryPane wrapper")
assertTrue(handlers.OnPlayerUpdate == nil, "no periodic inventory scan")

local function fix(full, name)
    local item = newItem(full, name)
    MZTL10n.fixItem(item, item:getName())
    return item
end

-- display side: English names baked by the server
assertEq(fix("Base.ChannelCatfish", "Big Channel Catfish - 26cm").name,
    "\229\164\167\230\178\159\230\184\160\233\178\182 - 26cm", "fish name")
assertEq(fix("HydeCoUnderGround.AlbinoWalleye", "Small Albino Walleye - 9cm").name,
    "\229\176\143\231\153\189\229\140\150\231\162\167\229\143\164\233\177\188 - 9cm", "variant fish name")
assertEq(fix("Base.Acorn", "Acorn (Wild)").name, "\230\169\161\229\174\158\239\188\136\233\135\142\231\148\159\239\188\137", "wild food")
assertEq(fix("Base.Newspaper", "Old Newspaper: Knox Knews").name,
    "\230\138\165\231\186\184\239\188\154\232\175\186\229\133\139\230\150\175\230\150\176\233\151\187", "newspaper")
assertEq(fix("Base.BrassNameplate", "Brass Nameplate: John Doe").name,
    "\233\187\132\233\147\156\233\147\173\231\137\140\239\188\154John Doe", "nameplate")
assertEq(fix("Base.CarKey", "Vehicle Key - Taxi").name, "\232\189\166\233\146\165\229\140\153 - \229\135\186\231\167\159\232\189\166", "vehicle key")
assertEq(fix("Base.CarKey", "Vehicle Key - IGUI_VehicleNameZamazonDrone").name, "\232\189\166\233\146\165\229\140\153 - Zamazon \233\133\141\233\128\129\230\151\160\228\186\186\230\156\186", "drone key")
assertEq(fix("Base.CarKey", "Vehicle Key - IGUI_VehicleNameModernCarSmashedRear").name, "\232\189\166\233\146\165\229\140\153 - \230\141\159\230\175\129\231\154\132\233\163\158\233\169\176\194\183\231\178\190\232\139\177", "wreck without a name")
assertEq(fix("Base.CarKey", "Vehicle Key - Wrecked Dash Elite").name, "\232\189\166\233\146\165\229\140\153 - \230\141\159\230\175\129\231\154\132\233\163\158\233\169\176\194\183\231\178\190\232\139\177", "wreck")
assertEq(fix("Base.CarKey", "Vehicle Key - IGUI_VehicleNameNewCar").name, "\232\189\166\233\146\165\229\140\153", "no internal name")
assertEq(fix("Base.CarKey", "Vehicle Key - Unknown Truck").name, "Vehicle Key - Unknown Truck", "unmapped key kept")
assertEq(fix("Base.LicoriceRed", "Licorice").name, "\231\186\162\231\148\152\232\141\137\231\179\150", "licorice")

-- negatives: other items, unknown types and non-matching names stay untouched
assertEq(fix("Base.Apple", "Apple (Wild)").name, "\232\139\185\230\158\156\239\188\136\233\135\142\231\148\159\239\188\137", "wild apple")
assertEq(fix("Base.Hammer", "Hammer 10cm").name, "Hammer 10cm", "unrelated cm name")
assertEq(fix("Base.Hammer", "Licorice").name, "Licorice", "licorice name on other type")
assertEq(fix("Base.Pistol", "Pistol (Wild)").name, "Pistol (Wild)", "unknown wild type")
assertEq(fix("Base.Newspaper", "Mystery Paper").name, "Mystery Paper", "plain newspaper name")

-- unmapped newspaper title keeps the English title behind the Chinese prefix
assertEq(fix("Base.Newspaper", "Old Newspaper: Some Gazette").name,
    "\230\138\165\231\186\184\239\188\154Some Gazette", "unmapped newspaper title")

-- memoised: the same baked name is not translated twice
local p = find("name-fix")
local before = p.stats.miss
fix("Base.ChannelCatfish", "Big Channel Catfish - 26cm")
assertEq(p.stats.miss, before, "second identical name is a cache hit")
assertTrue(p.stats.hit > 0, "hit counted")

-- already Chinese names are never touched by the core
local cn = newItem("Base.Newspaper", "\230\138\165\231\186\184\239\188\154X")
assertEq(MZTL10n.fixItem(cn, cn.name), 0, "CJK name skipped")
assertEq(cn.sets, 0, "no setName on CJK name")

-- creation hooks (server side and singleplayer) still write Chinese at creation time
local fish = newItem("Base.BlueCatfish", "Medium Blue Catfish - 40cm")
Fish:createFish(fish)
assertEq(fish.name, "\228\184\173\232\147\157\233\178\182 - 40cm", "fish creation hook")

local wild = newItem("Base.Lime", "Lime (Wild)")
forageSystem.doWildFoodSpawn(nil, nil, nil, { size = function() return 1 end, get = function() return wild end })
assertEq(wild.name, "\233\157\146\230\159\160\239\188\136\233\135\142\231\148\159\239\188\137", "wild creation hook")

local plate = newItem("Base.BrassNameplate", "Brass Nameplate: Jane")
ItemCodeOnCreate.onCreateIDCard(plate)
assertEq(plate.name, "\233\187\132\233\147\156\233\147\173\231\137\140\239\188\154Jane", "nameplate creation hook")

local paper = newItem("Base.Newspaper", "Old Newspaper: Muldraugh Messenger")
ItemCodeOnCreate.onCreateOldNewspaper(paper)
assertEq(paper.name, "\230\138\165\231\186\184\239\188\154\233\169\172\229\176\148\229\190\183\229\138\179\230\182\136\230\129\175\230\138\165", "newspaper creation hook")

local unknownWild = newItem("Base.Strange", "Strange Fruit (Rare)")
forageSystem.doWildFoodSpawn(nil, nil, nil, { size = function() return 1 end, get = function() return unknownWild end })
assertEq(unknownWild.name, "Strange Fruit\239\188\136\233\135\142\231\148\159\239\188\137", "wild creation hook drops unknown suffix")

-- a dedicated server must not register the display provider
package.loaded["MZTL10n"] = nil
MZTL10n = nil
clientMode = false
dofile(LUA_ROOT .. "/shared/MZTL10n.lua")
dofile(LUA_ROOT .. "/shared/TimeScaleNameFix.lua")
local serverProvider
for _, prov in ipairs(MZTL10n.providers) do if prov.id == "name-fix" then serverProvider = prov end end
assertTrue(serverProvider == nil, "no display provider on a dedicated server")

print("name_fix_provider: ok")
