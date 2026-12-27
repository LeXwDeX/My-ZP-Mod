-- MZTPlayersBeforeStart: an empty list until the server has started, then the game's own answer.
local FILE = "mods/MyZombieTweaks/common/media/lua/server/MZTPlayersBeforeStart.lua"
local server, start, engine = true, nil, nil
function isServer() return server end
ArrayList = { new = function() return { size = function() return 0 end } end }
Events = { OnServerStarted = { Add = function(f) start = f end } }
local function java() return assert(engine, "udpEngine is null") end

getOnlinePlayers = java
dofile(FILE)
local cached = getOnlinePlayers
assert(getOnlinePlayers():size() == 0, "nobody before the start")
engine = { size = function() return 2 end }
start()
assert(getOnlinePlayers == java, "the game's function is back")
assert(cached():size() == 2, "a copy taken earlier works too")

getOnlinePlayers = java
dofile(FILE)
local inner = getOnlinePlayers
local function wrapper() return inner() end
getOnlinePlayers = wrapper
start()
assert(getOnlinePlayers == wrapper and getOnlinePlayers():size() == 2, "another mod's wrapper stays")

server, getOnlinePlayers = false, java
dofile(FILE)
assert(getOnlinePlayers == java, "clients untouched")
print("OK players_before_start")
