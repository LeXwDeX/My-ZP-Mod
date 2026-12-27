-- Noise makers: the server tells players nearby, their game lets the object sound.
local function eq(a, b, what) if a ~= b then error((what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local explode, command, frame
Events = { OnThrowableExplode = { Add = function(f) explode = f end }, OnServerCommand = { Add = function(f) command = f end }, OnPreUIDraw = { Add = function(f) frame = f end } }
local server, now, sent = true, 0, {}
function isServer() return server end
function getTimestampMs() return now end
function instanceof(o, class) return o.class == class end
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function player(name, x, y) return { name = name, getX = function() return x end, getY = function() return y end } end
function getOnlinePlayers() return list({ player("near", 110, 100), player("far", 400, 100) }) end
function sendServerCommand(p, m, c, a) table.insert(sent, { p = p.name, m = m, c = c, a = a }) end
local played, loose, index = 0, nil, 3
local function trap(range, instant)
    return { class = "IsoTrap", isInstantExplosion = function() return instant == true end, getNoiseRange = function() return range end,
        getNoiseDuration = function() return 30 end, getExplosionSound = function() return "NoiseMakerActivate" end,
        getObjectIndex = function() return index end,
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
local muted, update = false, nil
local moodle = { value = 0.5, getLevel = function(self) return self.value >= 0.6 and 1 or 0 end, setValue = function(self, v) self.value = v end,
    setPicture = function(self, g, l, t) self.pic = t end, setTitle = function() end, setDescription = function(self, g, l, t) self.text = t end }
PZAPI = { ModOptions = { create = function() return { addTickBox = function(_, _, _, value)
    eq(value, false, "sound is on by default") return { getValue = function() return muted end } end } end } }
function getActivatedMods() return { contains = function(_, id) return id == "MoodleFramework" end } end
function getTexture(t) return t end
function getText(k, a) return k .. (a and ":" .. a or "") end
MF = { createMoodle = function() end, getMoodle = function() return moodle end }
Events.OnPlayerUpdate = { Add = function(f) update = f end }
local realRequire = require
require = function() end
dofile("mods/MyZombieTweaks/common/media/lua/client/MZTNoiseMakerSound.lua")
require = realRequire
local hour, drawn = 100, {}
UIFont = { Medium = "M" }
function getGameTime() return { getWorldAgeHours = function() return hour end } end
function getSandboxOptions() return { getDayLengthMinutes = function() return 60 end } end
local px = 110
local me = { getX = function() return px end, getY = function() return 100.5 end }
function getSpecificPlayer() return me end
function isoToScreenX(_, x) return x * 10 end
function isoToScreenY(_, _, y) return y * 10 end
function getTextManager() return { DrawStringCentre = function(_, _, x, y, text, r, _, _, a)
    if r == 1 then table.insert(drawn, { x = x, y = y, text = text, a = a }) end end } end
local function render(ms) now, drawn = ms, {} frame() return #drawn end
eq(render(9000), 0, "nothing to show")
objects = { { class = "IsoObject" }, trap(75) }
command(sent[1].m, sent[1].c, sent[1].a) eq(played, 1, "the object sounds") eq(loose, nil)
command("Other", "noiseMaker", sent[1].a) eq(played, 1, "other mods' messages ignored")
objects = {} command(sent[1].m, sent[1].c, sent[1].a) eq(loose, "NoiseMakerActivate@100.5", "no object here: the sound alone")
command(sent[1].m, sent[1].c, { x = 5, y = 5, z = 0 })
eq(render(20000), 0, "all gone")
-- the text above the object: rises, fades, ends with the sound (30 / 60 game hours here) or the object
objects = { trap(75) } command(sent[1].m, sent[1].c, sent[1].a)
eq(render(20000), 1) eq(drawn[1].text, "zz") local y0 = drawn[1].y
eq(render(20400), 1, "not one per frame") eq(drawn[1].y < y0, true, "rises")
eq(render(20500), 2) eq(render(21700), 3) eq(drawn[1].a < 1, true, "fades")
hour = 100.4 eq(render(30000), 1, "still sounding")
command(sent[1].m, sent[1].c, sent[1].a) hour = 100.8 eq(render(30600), 2, "set off again: longer")
hour = 101 eq(render(31200), 2, "over: no new text, the old ones finish") eq(render(33000), 0)
command(sent[1].m, sent[1].c, sent[1].a) eq(render(40000), 1) index = -1 eq(render(41900), 0, "picked up")
objects = {} index = 3 command(sent[1].m, sent[1].c, sent[1].a) eq(render(42000), 1, "shown even without the object") eq(render(48000), 0)
-- the moodle: while it sounds, within its range; with the sound turned off too
local function level(ms) now = ms update(me) return moodle:getLevel() end
eq(level(50000), 0, "quiet")
objects, muted, played, loose = { trap(75) }, true, 0, nil
command(sent[1].m, sent[1].c, sent[1].a) eq(played, 0, "muted")
eq(level(50300), 1, "heard") eq(moodle.text, "IGUI_MZT_NoiseMaker_Text:10") eq(moodle.pic, "Item_NoiseMaker")
eq(render(50400), 1, "text stays")
px = 200 eq(level(50600), 0, "too far") px = 120 eq(level(50900), 1) eq(moodle.text, "IGUI_MZT_NoiseMaker_Text:20")
hour = hour + 1 eq(level(51200), 0, "over")
objects = {} command(sent[1].m, sent[1].c, sent[1].a) eq(loose, nil, "muted without the object too") eq(level(51500), 1)
muted = false command(sent[1].m, sent[1].c, sent[1].a) eq(loose, "NoiseMakerActivate@100.5", "on again")
print("OK noise_maker_sound")
