-- The equipped Force power and the experience survive a copy of the player's mod data sent by the server.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end
local D = "mods/MyZombieTweaks/common/media/lua/"
local start, tick, command, now = nil, nil, nil, 1000
Events = { OnGameStart = { Add = function(f) start = f end }, OnTick = { Add = function(f) tick = f end }, OnClientCommand = { Add = function(f) command = f end } }
function isServer() return false end
function isClient() return true end
function getTimestampMs() return now end
local function copy(t) if type(t) ~= "table" then return t end local r = {}; for k, v in pairs(t) do r[k] = copy(v) end return r end
local function newPlayer() local p = { md = {} }; p.getModData = function(s) return s.md end; p.isDead = function() return false end; return p end
local player, onServer, sends = newPlayer(), newPlayer(), 0
function getSpecificPlayer() return player end
function sendClientCommand(_, m, c, a) sends = sends + 1; command(m, c, onServer, copy(a)) end
SableLuz = { Poderes = { tieneFuerza = function() return true end }, Nivel = { datos = function(p)
    local md = p:getModData()
    md.SableLuzFuerza = md.SableLuzFuerza or { nivel = 6, xp = 0, poder = "empujon", rangos = { caos = 4 } }
    return md.SableLuzFuerza
end } }
local N = SableLuz.Nivel
dofile(D .. "server/MZTSableLuzForceData.lua"); dofile(D .. "client/MZTSableLuzForceData.lua")
player.md.SableLuzFuerza = { nivel = 7, xp = 5, poder = "caos", rangos = {} }
start(); eq(N.datos(player).nivel, 7, "starts from the saved data")
local function fromServer() player.md = copy(onServer.md) end
tick(); eq(sends, 1, "the server is told"); eq(onServer.md.SableLuzFuerza.poder, "caos", "and keeps it")
now = now + 2000; tick(); eq(sends, 1, "only when something changed")
N.datos(player).poder = "telequinesis"; N.datos(player).xp = 40; N.datos(player).rangos.caos = 5
fromServer(); eq(N.datos(player).poder, "telequinesis", "an old copy does not undo it"); eq(N.datos(player).xp, 40, "nor the experience")
player.md = {}; eq(N.datos(player).rangos.caos, 5, "nor a copy without it")
now = now + 2000; tick(); fromServer(); eq(player.md.SableLuzFuerza.poder, "telequinesis", "later copies are right"); eq(player.md.SableLuzFuerza.rangos.caos, 5, "ranks too")
local other = newPlayer(); eq(N.datos(other).poder, "empujon", "other players are not touched")
player = newPlayer(); eq(N.datos(player).nivel, 6, "a new character starts anew"); eq(N.datos(player).xp, 0, "without the old experience")
command("MZTSableLuz", "force", onServer, { data = "x" }); command("MZTSableLuz", "force", onServer, {}); eq(onServer.md.SableLuzFuerza.xp, 40, "bad data is ignored")
print("OK sableluz_force_data")
