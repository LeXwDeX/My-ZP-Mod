-- The voice of the Crimson Heads is halved; their other sounds, other monsters and the distances stay.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end
local FILE = "mods/MyZombieTweaks/common/media/lua/client/MZTCrimsonGrowl.lua"
local start, server = nil, false
Events = { OnGameStart = { Add = function(f) start = f end } }
function isServer() return server end

local function clip(volume) return "clip\r\n{\r\n file = a.wav,\r\n " .. (volume and "volume = " .. volume .. ",\r\n " or "") .. "distanceMin = 2,\r\n distanceMax = 30,\r\n}\r\n" end
local scripts, reloaded, broken = {}, 0, nil
local function add(name, ...)
    local bodies = {}
    for _, text in ipairs({ ... }) do
        bodies[#bodies + 1] = "mod"
        bodies[#bodies + 1] = "sound " .. name .. "\r\n{\r\n category = Zombie,\r\n maxInstancesPerEmitter = 1,\r\n" .. text .. "}"
    end
    local s = { text = bodies[#bodies] }
    s.original = s.text
    function s:getLoadedScriptBodies() return { size = function() return #bodies end, get = function(_, i) return bodies[i + 1] end } end
    function s:reset() self.text = nil end
    function s:Load(n, text)
        eq(n, name, "loaded under its own name"); eq(self.text, nil, "the old clips are gone first")
        if broken == name and text ~= self.original then error("cannot be read") end
        self.text = text
    end
    scripts[name] = s
end
function getScriptManager() return { getGameSound = function(_, name) return scripts[name] end } end
GameSounds = { OnReloadSound = function() reloaded = reloaded + 1 end }
local function volumes(name)
    local out = {}
    for v in string.gmatch(scripts[name].text, "volume = ([%d%.]+)") do out[#out + 1] = v end
    return table.concat(out, " ")
end
local function load() start = nil; assert(loadfile(FILE))() end

server = true; load(); eq(start, nil, "nothing on the server"); server = false
load(); start(); eq(reloaded, 0, "nothing without the mod")

local P = "REBows_Crimson_"
add(P .. "Moan", clip("0.85")); add(P .. "Growl", clip("0.3"), clip("0.85")); add(P .. "Scream", clip("1"))
add(P .. "Attack", clip("0.85") .. clip("0.5")); add(P .. "Hurt", clip()); add(P .. "Death", clip("0.85"))
local others = { P .. "Step", P .. "Swing", P .. "Bite", "REBows_Licker_Growl" }
for _, name in ipairs(others) do add(name, clip("0.85")) end
broken = P .. "Death"
local real = print; print = function() end
start(); start()
print = real
eq(volumes(P .. "Moan"), "0.425", "halved, and only once")
eq(volumes(P .. "Growl"), "0.425", "the last version of a sound counts")
eq(volumes(P .. "Scream"), "0.5", "a whole number")
eq(volumes(P .. "Attack"), "0.425 0.25", "each clip by itself")
eq(volumes(P .. "Hurt"), "0.5", "a clip without a volume has 1")
eq(volumes(P .. "Death"), "0.85", "one that cannot be changed stays")
eq(string.gsub(scripts[P .. "Moan"].text, "0%.425", "0.85"), scripts[P .. "Moan"].original, "nothing else is changed")
for _, name in ipairs(others) do eq(scripts[name].text, scripts[name].original, name .. " stays") end
print("OK crimson_growl")
