-- lua5.1 tests/zombie_hands.lua: a zombie answers isLocalPlayer with false, an existing method stays
local boot
Events = { OnGameBoot = { Add = function(f) boot = f end } }
local file = "mods/MyZombieTweaks/common/media/lua/client/MZTZombieHands.lua"
local here = arg and arg[0] and arg[0]:match("^(.*)/tests/") or "."
dofile(here .. "/" .. file)          -- classes not there yet: no error
IsoZombie = { class = "Z" }
local methods = {}
__classmetatables = { Z = { __index = methods } }
boot()
local zombie = setmetatable({}, { __index = methods })
assert(zombie:isLocalPlayer() == false)
local own = function() return true end
methods.isLocalPlayer = own
boot()
assert(methods.isLocalPlayer == own)
print("zombie_hands OK")
