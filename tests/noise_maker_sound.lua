-- Noise makers: the server tells players nearby, their game lets the object sound.
local function eq(a, b, what) if a ~= b then error((what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local explode, command
Events = { OnThrowableExplode = { Add = function(f) explode = f end }, OnServerCommand = { Add = function(f) command = f end } }
local server, now, sent = true, 0, {}
function isServer() return server end
function getTimestampMs() return now end
function instanceof(o, class) return o.class == class end
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function player(name, x, y) return { name = name, getX = function() return x end, getY = function() return y end } end
function getOnlinePlayers() return list({ player("near", 110, 100), player("far", 400, 100) }) end
function sendServerCommand(p, m, c, a) table.insert(sent, { p = p.name, m = m, c = c, a = a }) end
local played, loose = 0, nil
local function trap(range, instant)
    return { class = "IsoTrap", isInstantExplosion = function() return instant == true end, getNoiseRange = function() return range end,
        getNoiseDuration = function() return 30 end, getExplosionSound = function() return "NoiseMakerActivate" end,
        playExplosionSound = function() played = played + 1 end }
end
local at = { getX = function() return 100 end, getY = function() return 100 end, getZ = function() return 0 end }
dofile("mods/MyZombieTweaks/common/media/lua/server/MZTNoiseMakerSound.lua")
explode(trap(75), at)
eq(#sent, 1, "only the player nearby") eq(sent[1].p, "near")
explode(trap(75), at) eq(#sent, 1, "not again at once")
now = 3000 explode(trap(75), at) eq(#sent, 2, "again later")
now = 9000 explode(trap(0), at) explode(trap(75, true), at) eq(#sent, 2, "bombs and thrown ones are left alone")

server = false
local objects = {}
function getCell() return { getGridSquare = function(_, x) return x == 100 and { getObjects = function() return list(objects) end } or nil end } end
function getWorld() return { getFreeEmitter = function(_, x) return { playSound = function(_, s) loose = s .. "@" .. x end } end } end
dofile("mods/MyZombieTweaks/common/media/lua/client/MZTNoiseMakerSound.lua")
objects = { { class = "IsoObject" }, trap(75) }
command(sent[1].m, sent[1].c, sent[1].a) eq(played, 1, "the object sounds") eq(loose, nil)
command("Other", "noiseMaker", sent[1].a) eq(played, 1, "other mods' messages ignored")
objects = {} command(sent[1].m, sent[1].c, sent[1].a) eq(loose, "NoiseMakerActivate@100.5", "no object here: the sound alone")
command(sent[1].m, sent[1].c, { x = 5, y = 5, z = 0 })
print("OK noise_maker_sound")
