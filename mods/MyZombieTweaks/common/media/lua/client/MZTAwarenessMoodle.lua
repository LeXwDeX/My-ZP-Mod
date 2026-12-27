--[[
MZTAwarenessMoodle - the fist of Senators Silent Arts (Workshop 3859486720) is shown as moodles instead of a button on
the left. Each one is only there while it applies, and several can be there at once:
  awareness  the fist, bad: level 1 to 3 with the exposure, level 4 and a shake when spotted, level 1 while zombies search
  concealed  the fist in green, good: hidden in a bush after diving in, and not seen
  listening  an ear, good: crouched and still; the text says where steps are heard
The hover texts are the ones of the mod.

Uses MoodleFramework (Workshop 3396446795). Without one of the two mods nothing is changed.
]]--

if isServer() then return end
local mods = getActivatedMods()
if not (mods:contains("SenatorsSilentArts") and mods:contains("MoodleFramework")) then return end

require "MF_ISMoodle"
require "SenatorsSilentArtsSidebar"
local Detection = require "SenatorsSilentArtsDetection"
local Encounter = require "SenatorsSilentArts/Encounter"
local Stealth = require "SenatorsSilentArts/Stealth"
local Whistle = require "SenatorsSilentArts/Whistle"
local function has(t, ...)
    if type(t) ~= "table" then return false end
    for _, name in ipairs({ ... }) do if not t[name] then return false end end
    return true
end
if not (has(MF, "createMoodle", "getMoodle") and has(SenatorsSilentArts, "getVisualDetection")
    and has(Detection, "search", "hint") and has(Encounter, "hidden") and has(Stealth, "listen")
    and has(Whistle, "available")) then return end

local GOOD, BAD, HIDDEN = 1, 2, 0.5
local VALUE = { [GOOD] = { 0.6 }, [BAD] = { 0.4, 0.3, 0.2, 0 } }    -- the framework's own limits
local CHECK_MS = 100
local TEXT = "UI_SenatorsSilentArts_"
local STEPS = { "Ahead", "Behind", "Left", "Right" }
local fist = getTexture("media/ui/SenatorsSilentArts/Awareness_On.png")
local greyFist = getTexture("media/ui/SenatorsSilentArts/Awareness_Off.png")
local ear = getTexture("media/ui/MZTListening.png")
local nextCheck = {}

MF.createMoodle("MZTAwareness")
MF.createMoodle("MZTConcealed")
MF.createMoodle("MZTListening")

-- the mod leaves the sidebar alone when it already has an icon
local initialise = ISEquippedItem.initialise
function ISEquippedItem:initialise()
    self.msAwarenessIcon = self.msAwarenessIcon or true
    return initialise(self)
end

-- the fist is wider than high, the framework draws a square; the grey one is dyed green
local function draw(self, texture, x, y, w, h, ...)
    if texture == fist then return self:drawTextureScaledAspect(texture, x, y, w, h, 1, 1, 1, 1) end
    if texture == greyFist then return self:drawTextureScaledAspect(texture, x, y, w, h, 1, 0.45, 1, 0.45) end
    return ISUIElement.drawTextureScaled(self, texture, x, y, w, h, ...)
end

local function show(name, playerNum, kind, level, picture, title, text)
    local moodle = MF.getMoodle(name, playerNum)
    if not moodle or moodle.disable then return end
    if level > 0 then
        moodle.drawTextureScaled = draw
        moodle:setPicture(kind, level, picture)
        moodle:setTitle(kind, level, getText(title))
        moodle:setDescription(kind, level, text)
    end
    if level == moodle:getLevel() then return end
    moodle:setValue(VALUE[kind][level] or HIDDEN)
    -- the framework shakes on every change; only being spotted is worth it
    if level < 4 then moodle.MoodleOscilationLevel, moodle.OscilatorXOffset, moodle.OscilatorStep = 0, 0, 0 end
end

local function awareness(amount, search)
    if amount >= 1 then return 4 end
    if amount > 0 then return math.min(3, math.floor(amount * 3) + 1) end
    return search > 0 and 1 or 0
end

-- the mod only tells where steps are at the end of its own text
local function listenText(player, amount)
    local hint = Detection.hint(player, 0)
    for _, side in ipairs(STEPS) do
        local at = string.find(hint, getText(TEXT .. side), 1, true)
        if at then return string.sub(hint, at) end
    end
    return getText(TEXT .. (amount == 0 and Whistle.available(player) and "Listening" or "ListenOnly"))
end

local function update(player)
    if not player:isLocalPlayer() then return end
    local n, now = player:getPlayerNum(), getTimestampMs()
    if now < (nextCheck[n] or 0) then return end
    nextCheck[n] = now + CHECK_MS

    local amount = SenatorsSilentArts.getVisualDetection(player)
    local level = awareness(amount, Detection.search(player))
    show("MZTAwareness", n, BAD, level, fist, "IGUI_MZT_Awareness_Title", level > 0 and Detection.hint(player, amount))
    -- as in the mod: neither applies to an admin nobody can notice
    local real = not player:isInvisible() and not player:isGhostMode()
    show("MZTConcealed", n, GOOD, real and Encounter.hidden(player, amount) and 1 or 0, greyFist,
        "IGUI_MZT_Concealed_Title", getText(TEXT .. "BushHidden"))
    local listening = real and Stealth.listen(player, now)
    show("MZTListening", n, GOOD, listening and 1 or 0, ear,
        "IGUI_MZT_Listening_Title", listening and listenText(player, amount))
end
Events.OnPlayerUpdate.Add(update)
