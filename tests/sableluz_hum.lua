-- The hum of a lightsaber stays on this computer and ends when no lit blade is held.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end
local start, tick, now, client = nil, nil, 1000, true
Events = { OnGameStart = { Add = function(f) start = f end }, OnTick = { Add = function(f) tick = f end } }
function isServer() return false end
function isClient() return client end
function getTimestampMs() return now end
local sent, playing = {}, {}
local index = {
    playSound = function(_, n) sent[#sent + 1] = n; playing[n] = true; return 1 end,
    playSoundImpl = function(_, n) playing[n] = true; return 2 end,
    isPlaying = function(_, n) return playing[n] == true end,
    stopSoundByName = function(_, n) playing[n] = nil end,
}
local free = { playSound = index.playSound, playSoundImpl = function(_, n, ...)
    if select("#", ...) < 2 then error("ambiguous: the real one throws") end
    return 3
end }
CharacterSoundEmitter, FMODSoundEmitter = { class = "C" }, { class = "F" }
__classmetatables = { C = { __index = index }, F = { __index = free } }
local emitter = setmetatable({}, { __index = index })
local lit = { 1, 0, 0 }
local function load() start, tick = nil, nil; assert(loadfile("mods/MyZombieTweaks/common/media/lua/client/MZTSableLuzHum.lua"))() end

load(); start(); eq(tick, nil, "nothing without the mod")
SableLuz = { PERFILES = { "Clasico", "Rudo" }, players = function() return { { getEmitter = function() return emitter end } } end, heldColor = function() return lit end }
client = false; load(); start(); eq(tick, nil, "nothing in single player"); client = true
load(); start()
eq(emitter:playSound("SableLuzHum_Rudo"), 2, "played here"); eq(#sent, 0, "the hum is not sent")
eq(setmetatable({}, { __index = free }):playSound("SableLuzHum"), 3, "a thrown saber hums"); eq(#sent, 0, "and is not sent")
eq(emitter:playSound("SableLuzOn"), 1, "other sounds are as before"); eq(#sent, 1, "and sent")
tick(); eq(playing.SableLuzHum_Rudo, true, "goes on while the blade is lit")
lit = nil; tick(); eq(playing.SableLuzHum_Rudo, true, "looks twice a second")
now = now + 500; tick(); eq(playing.SableLuzHum_Rudo, nil, "ends with the blade off")
playing.SableLuzHum = true; now = now + 500; tick(); eq(playing.SableLuzHum, nil, "a late one from another computer too")
eq(playing.SableLuzOn, true, "nothing else is stopped")
print("OK sableluz_hum")
