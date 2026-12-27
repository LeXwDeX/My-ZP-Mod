--[[
MZTSixthSenseHint - the Sixth Sense moodle (workshop 2863908612, mod id SixthSenseMoodle) only says
"someone/something is near": one fixed look, one fixed hover text, no distance and no direction.

Upstream (SixthSense.MoodleSixthSenseUpdate, OnPlayerUpdate) encodes the distance of the nearest
target four ways: the moodle level (good/bad colour and background intensity, 8 bands up to 16
squares), the level title ("someone very close" ...), the description
getText("Moodles_SixthSense_Custom", "%.1f" distance) ("someone within 8.7 m"), and the
approach/recede chevrons; MoodleFramework also wiggles the icon on every level change.
Requested: the icon always red, the hover only "Sixth Sense" plus one fixed sentence.

How:
- The upstream update was registered by reference (Events.OnPlayerUpdate.Add), so at game start it
  is removed and re-added wrapped; the upstream code itself (scan, range, inhibition) runs unchanged.
- The moodle instance gets its own setValue that maps every visible value to M.SHOWN_VALUE
  (bad level 4 under MF's default thresholds: full red) and lets the hidden value 0.5 through. Upstream's
  own setValue calls go through it, so while something is sensed the level never changes; MF's
  setValue wiggles only on a level change.
- After each upstream update: chevrons cleared, wiggle cleared, and the title/description of the
  shown level set to IGUI_MZT_SixthSense_Title / IGUI_MZT_SixthSense_Hint (table writes).
- No workshop file is changed; without Sixth Sense or MoodleFramework nothing is done.
]]--

if not MZT_SIXTH_SENSE then return end -- shared/MZTSixthSenseSwitch.lua
if isServer and isServer() then
    return
end

if _G.MZTSixthSenseHint then
    return _G.MZTSixthSenseHint
end

local M = {}
_G.MZTSixthSenseHint = M
M.VERSION = (_G.MZTCombatTuning and _G.MZTCombatTuning.VERSION) or "unknown"
M.installed = false
M.HIDDEN_VALUE = 0.5 -- upstream "hide"
M.SHOWN_VALUE = 0.0  -- MF default thresholds (0.1..0.4 bad, 0.6..0.9 good): bad level 4, full red
-- (MF 42.20 getMoodleARGB blends level/4 of the bad colour into gray, which MF_Config sets to white:
-- only level 4 is fully red; level 1 is a faint pink tint. Upstream itself uses 0.0 for "very close".)
M.TITLE_KEY = "IGUI_MZT_SixthSense_Title"
M.HINT_KEY = "IGUI_MZT_SixthSense_Hint"
M.texts = {}

local function text(key)
    local t = M.texts[key]
    if t == nil then
        t = getText(key)
        M.texts[key] = t
    end
    return t
end
M.text = text

local function pinnedValue(v)
    if v == M.HIDDEN_VALUE then return v end
    return M.SHOWN_VALUE
end
M.pinnedValue = pinnedValue

local function pinMoodle(moodle)
    if moodle.mztPinned then return end
    local classSetValue = moodle.setValue
    moodle.setValue = function(self, v) return classSetValue(self, pinnedValue(v)) end
    moodle.mztPinned = true
    local v = moodle:getValue()
    if v ~= M.HIDDEN_VALUE and v ~= M.SHOWN_VALUE then
        moodle:setValue(M.SHOWN_VALUE)
    end
end
M.pinMoodle = pinMoodle

-- 42.13+ upstream: SixthSense.hasSixthSense(player) = SixthSense.Trait and player:hasTrait(SixthSense.Trait)
-- (the trait is the registered CharacterTrait "SixthSenseMoodle:SixthSense"; 42.23 has no HasTrait(string))
local function hasSixthSense(ss, player)
    if not player then return false end
    if type(ss.hasSixthSense) == "function" then return ss.hasSixthSense(player) and true or false end
    if ss.Trait ~= nil and player.hasTrait then return player:hasTrait(ss.Trait) and true or false end
    return false
end
M.hasSixthSense = hasSixthSense

local function getMoodle(player)
    local mf = _G.MF
    if type(mf) ~= "table" or type(mf.getMoodle) ~= "function" then return nil end
    return mf.getMoodle("SixthSense", player:getPlayerNum())
end

local function wrapMoodleUpdate(original)
    return function(player)
        local ss = _G.SixthSense
        if type(ss) ~= "table" or not hasSixthSense(ss, player) then
            return original(player)
        end
        local moodle = getMoodle(player)
        if moodle then pinMoodle(moodle) end
        original(player)
        if not moodle then return end
        moodle:setChevronCount(0)
        moodle.MoodleOscilationLevel = 0
        local gbn, level = moodle:getGoodBadNeutral(), moodle:getLevel()
        if not gbn or gbn <= 0 or not level or level <= 0 then return end
        moodle:setTitle(gbn, level, text(M.TITLE_KEY))
        moodle:setDescription(gbn, level, text(M.HINT_KEY))
    end
end

local function install()
    if M.installed then return true end
    local ss = _G.SixthSense
    if type(ss) ~= "table" or type(ss.MoodleSixthSenseUpdate) ~= "function" then return false end
    local ev = Events and Events.OnPlayerUpdate
    if not ev or type(ev.Remove) ~= "function" or type(ev.Add) ~= "function" then return false end

    M.originalMoodleUpdate = ss.MoodleSixthSenseUpdate
    M.wrappedMoodleUpdate = wrapMoodleUpdate(M.originalMoodleUpdate)
    ss.MoodleSixthSenseUpdate = M.wrappedMoodleUpdate
    ev.Remove(M.originalMoodleUpdate)
    ev.Add(M.wrappedMoodleUpdate)
    M.installed = true
    print("[MyZombieTweaks] SixthSense: moodle is always red with a fixed hint (no distance, no direction)")
    return true
end
M.install = install

if Events and Events.OnGameStart and Events.OnGameStart.Add then
    Events.OnGameStart.Add(install)
end

return M
