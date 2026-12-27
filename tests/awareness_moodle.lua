-- MZTAwarenessMoodle: the awareness fist becomes moodles, the sidebar stays short, nothing happens without the mods.
local function eq(a, b, what) if a ~= b then error((what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local FILE = "mods/MyZombieTweaks/common/media/lua/client/MZTAwarenessMoodle.lua"
local active, handlers, now, amount, search = {}, {}, 1000, 0, 0
local hidden, listening, soft, hint, ghost = false, false, false, "", false
local shapes = {}
function isServer() return false end
function getActivatedMods() return { contains = function(_, id) return active[id] == true end } end
function getTexture(p) return p end
function getText(k) return (string.gsub(k, "^UI_SenatorsSilentArts_", "")) end
function getTimestampMs() return now end
Events = { OnPlayerUpdate = { Add = function(f) table.insert(handlers, f) end } }
ISUIElement = { drawTextureScaled = function() table.insert(shapes, "square") end }
local FIST, GREY = "media/ui/SenatorsSilentArts/Awareness_On.png", "media/ui/SenatorsSilentArts/Awareness_Off.png"

local function sidebar()
    ISEquippedItem = { initialise = function(self) self.height = 100 end }
    local before = ISEquippedItem.initialise
    -- as in the mod
    ISEquippedItem.initialise = function(self)
        before(self)
        if self.msAwarenessIcon then return end
        self.msAwarenessIcon, self.height = {}, 150
    end
end
local moodles, count = {}, 0
MF = { createMoodle = function(name)
    local moodle = { value = 0.5, title = {}, texts = { {}, {} }, pics = { {}, {} }, OscilatorXOffset = 0 }
    moodles[name], count = moodle, count + 1
    -- limits and shake as in the framework
    function moodle:getLevel() local v = self.value
        if v >= 0.6 then return v >= 0.9 and 4 or v >= 0.8 and 3 or v >= 0.7 and 2 or 1 end
        return v <= 0.1 and 4 or v <= 0.2 and 3 or v <= 0.3 and 2 or v <= 0.4 and 1 or 0 end
    function moodle:side() return self.value >= 0.6 and "good" or self.value <= 0.4 and "bad" or "none" end
    function moodle:setValue(v) local l = self:getLevel() self.value = v if l ~= self:getLevel() then self.MoodleOscilationLevel = 1 end end
    function moodle:setPicture(g, l, t) self.pics[g][l] = t end
    function moodle:setTitle(g, l, t) self.title[g] = t end
    function moodle:setDescription(g, l, t) assert(type(t) == "string") self.texts[g][l] = t end
    function moodle:drawTextureScaledAspect(_, _, _, _, _, a, r, g, b) table.insert(shapes, r == 1 and "fist" or g == 1 and r < 1 and b < 1 and "green") end
end, getMoodle = function(name, n) return n == 0 and moodles[name] or nil end }
SenatorsSilentArts = { getVisualDetection = function() return amount end }
local modules = {
    SenatorsSilentArtsDetection = { search = function() return search end,
        hint = function(_, a) return a > 0 and "risk " .. a or hint end },
    ["SenatorsSilentArts/Encounter"] = { hidden = function(_, a) return hidden and a == 0 end },
    ["SenatorsSilentArts/Stealth"] = { listen = function() return listening end },
    ["SenatorsSilentArts/Whistle"] = { available = function() return soft end },
}
local realRequire = require
require = function(name) return modules[name] end

-- something is missing: the fist stays where it was
local function untouched(what)
    sidebar() dofile(FILE)
    local bar = {} ISEquippedItem.initialise(bar)
    eq(bar.height, 150, what .. ": fist kept") eq(#handlers, 0, what) eq(count, 0, what)
end
active = { SenatorsSilentArts = true } untouched("no framework")
active = { MoodleFramework = true } untouched("no Silent Arts")
active = { SenatorsSilentArts = true, MoodleFramework = true }
local stealth = modules["SenatorsSilentArts/Stealth"]
modules["SenatorsSilentArts/Stealth"] = {} untouched("the mod has changed")
modules["SenatorsSilentArts/Stealth"] = stealth

sidebar() dofile(FILE)
require = realRequire
local bar = {} ISEquippedItem.initialise(bar)
eq(bar.height, 100, "sidebar not made longer")
eq(#handlers, 1) eq(count, 3)
local fist, cover, ear = moodles.MZTAwareness, moodles.MZTConcealed, moodles.MZTListening

local player = { isLocalPlayer = function() return true end, getPlayerNum = function() return 0 end,
    isInvisible = function() return false end, isGhostMode = function() return ghost end }
local function step(a, s) amount, search, now = a, s, now + 100 handlers[1](player) return fist:getLevel() end
eq(step(0, 0), 0, "unseen") eq(next(fist.texts[2]), nil, "no text while hidden")
hint = "Search"
eq(step(0, 0.5), 1, "searching") eq(fist.texts[2][1], "Search")
eq(step(0.01, 0), 1, "little exposure") eq(step(0.5, 1), 2, "more") eq(step(0.99, 0), 3, "much")
eq(fist.texts[2][3], "risk 0.99") eq(fist.title[2], "IGUI_MZT_Awareness_Title") eq(fist:side(), "bad")
eq(fist.MoodleOscilationLevel, 0, "no shake while it only changes")
eq(step(1, 0), 4, "spotted") eq(fist.MoodleOscilationLevel, 1, "shakes") eq(fist.pics[2][4], FIST)
fist.MoodleOscilationLevel = 0.3 step(1, 0) eq(fist.MoodleOscilationLevel, 0.3, "once")
fist.OscilatorXOffset = 12 eq(step(0.9, 0), 3) eq(fist.OscilatorXOffset, 0, "not left off-centre by a cut shake")
eq(step(0, 0), 0, "gone")
eq(cover:getLevel(), 0) eq(ear:getLevel(), 0)

-- concealed and listening, on their own and together
hidden, hint = true, "BushHidden" step(0, 0)
eq(cover:getLevel(), 1) eq(cover:side(), "good") eq(cover.pics[1][1], GREY) eq(cover.texts[1][1], "BushHidden")
eq(cover.title[1], "IGUI_MZT_Concealed_Title") eq(ear:getLevel(), 0) eq(cover.MoodleOscilationLevel, 0)
listening = true step(0, 0.5)
eq(fist:getLevel(), 1, "all three") eq(cover:getLevel(), 1) eq(ear:getLevel(), 1) eq(ear:side(), "good")
eq(ear.pics[1][1], "media/ui/MZTListening.png")
assert(io.open("mods/MyZombieTweaks/common/" .. ear.pics[1][1], "rb"), "picture missing"):close() eq(ear.title[1], "IGUI_MZT_Listening_Title")
eq(ear.texts[1][1], "ListenOnly", "not the text of the bush")
soft = true step(0, 0) eq(ear.texts[1][1], "Listening", "soft whistle possible")
hint = "Left / Near" step(0, 0) eq(ear.texts[1][1], "Left / Near") eq(cover.texts[1][1], "BushHidden")
hint = "Search 3 / Behind / Muffled" step(0, 0.5) eq(ear.texts[1][1], "Behind / Muffled", "only the steps")
eq(fist.texts[2][1], hint)
hint = "" step(0.5, 0) eq(cover:getLevel(), 0, "seen in the bush") eq(ear.texts[1][1], "ListenOnly", "no soft whistle while seen")
step(0, 0) eq(cover:getLevel(), 1)
ghost = true step(0, 0) eq(cover:getLevel(), 0, "admin") eq(ear:getLevel(), 0) ghost = false
hidden, listening = false, false step(0, 0) eq(cover:getLevel(), 0) eq(ear:getLevel(), 0)

amount = 1 handlers[1](player) eq(fist:getLevel(), 0, "ten times a second is enough")
fist.disable = true eq(step(1, 0), 0, "dead") fist.disable = nil
now = now + 100 handlers[1]({ isLocalPlayer = function() return false end }) eq(fist:getLevel(), 0, "other players")
hidden, listening = true, true step(1, 0) hidden, amount = true, 0 step(0, 0) step(0, 1)
for _, t in ipairs({ FIST, GREY, "background" }) do fist:drawTextureScaled(t, 0, 0, 32, 32, 1) end
eq(table.concat(shapes, " "), "fist green square", "the fist keeps its shape")
print("awareness_moodle OK")
