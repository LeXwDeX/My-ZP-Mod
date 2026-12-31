-- Traits marked as single player only are not offered in multiplayer.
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

print("OK sableluz_droid_guard")
