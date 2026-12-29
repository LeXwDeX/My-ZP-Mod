-- What the lightsaber mod knows about the player survives the copies of the player's mod data sent by the server.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end
local D = "mods/MyZombieTweaks/common/media/lua/"
local start, tick, frameEnd, command, now = nil, nil, nil, nil, 1000
Events = { OnGameStart = { Add = function(f) start = f end }, OnTickEvenPaused = { Add = function(f) tick = f end }, OnRenderTick = { Add = function(f) frameEnd = f end }, OnClientCommand = { Add = function(f) command = f end } }
function isServer() return false end
function isClient() return true end
function getTimestampMs() return now end
local function copy(t) if type(t) ~= "table" then return t end local r = {}; for k, v in pairs(t) do r[k] = copy(v) end return r end
local function newPlayer() local p = { md = {} }; p.getModData = function(s) return s.md end; p.isDead = function() return false end; return p end
local player, onServer, sends = newPlayer(), newPlayer(), 0
function getSpecificPlayer() return player end
function sendClientCommand(_, m, c, a) sends = sends + 1; command(m, c, onServer, copy(a)) end
SableLuz = { Nivel = {} }
dofile(D .. "server/MZTSableLuzForceData.lua"); dofile(D .. "client/MZTSableLuzForceData.lua")
-- the game empties the table and fills it again
local function fromServer() for k in pairs(player.md) do player.md[k] = nil end for k, v in pairs(copy(onServer.md)) do player.md[k] = v end end

player.md.SableLuzFuerza = { nivel = 7, xp = 5, poder = "caos", rangos = {} }
player.md.other = 1; onServer.md.other = 2
start(); tick(); eq(sends, 1, "the server is told"); eq(onServer.md.SableLuzFuerza.poder, "caos", "and keeps it"); eq(onServer.md.other, 2, "other mods are left alone")
now = now + 2000; tick(); eq(sends, 1, "only when something changed")
player.md.SableLuzFuerza.poder = "telequinesis"
player.md.SL_Diario = { empezado = 3, nuevo = {} }; player.md.SL_Misiones = { lista = { planeta = { paso = "a" } } }; player.md.SL_Reencuentro = true
tick(); player.md.SL_Misiones.lista.planeta.paso = "b"
fromServer(); eq(player.md.SL_Diario, nil, "a copy without the archive"); tick()
eq(player.md.SL_Diario.empezado, 3, "the archive does not start over"); eq(player.md.SL_Misiones.lista.planeta.paso, "b", "nor the quests"); eq(player.md.SL_Reencuentro, true, "nor single marks")
eq(player.md.SableLuzFuerza.poder, "telequinesis", "an old copy does not undo it"); eq(player.md.other, 2, "other mods get their copy")
now = now + 2000; tick(); fromServer(); tick(); eq(player.md.SL_Misiones.lista.planeta.paso, "b", "later copies are right"); eq(onServer.md.SL_Diario.empezado, 3, "the server saves it")
player.md.SL_Reencuentro = nil; tick(); fromServer(); tick(); eq(player.md.SL_Reencuentro, nil, "a removed mark does not come back")
now = now + 2000; tick(); eq(onServer.md.SL_Reencuentro, nil, "and goes from the server"); local before = sends
now = now + 2000; tick(); eq(sends, before, "and is told once")
player.md.SL_Reencuentro = true; tick(); fromServer(); tick(); eq(player.md.SL_Reencuentro, true, "it can be set again")
player.md.SL_Late, player.md.SL_Reencuentro = { a = 1 }, nil
frameEnd(); fromServer(); tick(); eq(player.md.SL_Late and player.md.SL_Late.a, 1, "what is set late in a frame survives a copy at the start of the next"); eq(player.md.SL_Reencuentro, nil, "and so does a late removal")
fromServer(); frameEnd(); tick(); eq(player.md.SL_Late.a, 1, "a copy is never taken for the player's own changes")
onServer.md.SL_JediKit = true; fromServer(); tick(); eq(player.md.SL_JediKit, true, "what only the server knows arrives")
local old = player; player = newPlayer(); now = now + 2000; tick(); eq(player.md.SL_Diario, nil, "a new character starts anew"); eq(old.md.SL_Diario.empezado, 3, "the old one is untouched")
command("MZTSableLuz", "data", onServer, { key = "SableLuzFuerza", value = "x" }); command("MZTSableLuz", "data", onServer, { key = "other", value = 9 }); command("MZTSableLuz", "data", onServer, {})
eq(onServer.md.SableLuzFuerza.poder, "telequinesis", "bad data is ignored"); eq(onServer.md.other, 2, "other entries cannot be changed")
print("OK sableluz_force_data")
