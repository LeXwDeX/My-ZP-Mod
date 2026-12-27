-- Traits marked as single player only are not offered in multiplayer, and the droid does not start there.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end

local start, multiplayer = nil, true
Events = { OnGameStart = { Add = function(f) start = f end } }
require = function() end
function isMultiplayer() return multiplayer end
function isClient() return multiplayer end
function getText(key) return key end
local function trait(only, name) return { isDisabledInMultiplayer = function() return only end, name = name } end
CharacterCreationProfession = { isTraitEnabled = function(_, t) return t.name ~= "sleepy" end }

local file = "mods/MyZombieTweaks/common/media/lua/client/MZTSableLuzDroidGuard.lua"
assert(loadfile(file))()
local wrapped = CharacterCreationProfession.isTraitEnabled
MZTDroidGuard.hideTraits()
eq(CharacterCreationProfession.isTraitEnabled, wrapped, "wrapped once")
eq(CharacterCreationProfession:isTraitEnabled(trait(true, "droid")), false, "not offered in multiplayer")
eq(CharacterCreationProfession:isTraitEnabled(trait(false, "brave")), true, "others are")
eq(CharacterCreationProfession:isTraitEnabled(trait(false, "sleepy")), false, "the game's own rule still counts")
multiplayer = false
eq(CharacterCreationProfession:isTraitEnabled(trait(true, "droid")), true, "offered in single player")

local activated, told = 0, {}
local function droid() return { activar = function() activated = activated + 1; return true end, halo = function(_, s) table.insert(told, s) end } end
SableLuz = { Droide = droid() }
start()
eq(SableLuz.Droide.activar({}, {}), true, "works in single player")
multiplayer = true
SableLuz = { Droide = droid() }
start(); start()
local data = { SL_DroideRasgo = "pendiente" }
eq(SableLuz.Droide.activar({ getModData = function() return data end }, {}), false, "does not start in multiplayer")
eq(data.SL_DroideRasgo, "item", "the trait stops trying")
eq(activated, 1, "no droid is made")
eq(table.concat(told, ","), "IGUI_MZT_DroidSinglePlayer", "the player is told why, once")
SableLuz = nil
start()     -- the mod is not installed
print("OK sableluz_droid_guard")