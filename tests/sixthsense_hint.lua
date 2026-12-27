-- Regression tests for MZTSixthSenseHint (Sixth Sense moodle: always red, fixed hover text).
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).
MZT_SIXTH_SENSE = true -- off in the game, the patches are kept

local origNext = _G.next
_G.next = nil

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTSixthSenseHint.lua"

getText = function(key, a) return "T:" .. key .. (a and (":" .. a) or "") end
isServer = function() return false end
TRAIT = { name = "SixthSenseMoodle:SixthSense" } -- CharacterTrait.register(...) in 42.13 registries.lua

local function newPlayer(num)
    local p = { trait = true, num = num or 0, dist = 1000 }
    -- 42.23: only hasTrait(CharacterTrait); there is no HasTrait(string)
    function p:hasTrait(trait) return trait == TRAIT and self.trait end
    function p:getPlayerNum() return self.num end
    return p
end

-- MF.ISMoodle shape (MoodleFramework 42.20 MF_ISMoodle.lua, the file loaded on 42.23; same logic as 42.13): default thresholds 0.1..0.4 / 0.6..0.9,
-- class methods on a metatable (an instance field can shadow setValue), wiggle on level change
local MoodleClass = {}
MoodleClass.__index = MoodleClass
function MoodleClass:getValue() return self.value end
function MoodleClass:getGoodBadNeutral()
    if self.value >= 0.6 then return 1 elseif self.value <= 0.4 then return 2 end
    return 0
end
function MoodleClass:getLevel()
    local v = self.value
    if v >= 0.9 or v <= 0.1 then return 4 elseif v >= 0.8 or v <= 0.2 then return 3
    elseif v >= 0.7 or v <= 0.3 then return 2 elseif v >= 0.6 or v <= 0.4 then return 1 end
    return 0
end
function MoodleClass:setValue(v)
    local pl, pg = self:getLevel(), self:getGoodBadNeutral()
    self.value = v
    self.valueSets = self.valueSets + 1
    if pl ~= self:getLevel() or pg ~= self:getGoodBadNeutral() then self.MoodleOscilationLevel = 1 end
end
function MoodleClass:setChevronCount(n) self.chevronCount = n end
function MoodleClass:setChevronIsUp(up) self.chevronIsUp = up end
function MoodleClass:setTitle(g, l, t) if g > 0 and l > 0 then self.title[g][l] = t end end
function MoodleClass:setDescription(g, l, t) if g > 0 and l > 0 then self.desc[g][l] = t end end
function MoodleClass:doWiggle() if self:getGoodBadNeutral() ~= 0 then self.MoodleOscilationLevel = 1 end end

local function newMoodle()
    return setmetatable({ value = 0.5, title = { [1] = {}, [2] = {} }, desc = { [1] = {}, [2] = {} },
        valueSets = 0, chevronCount = 0, MoodleOscilationLevel = 0 }, MoodleClass)
end

local moodles
MF = { getMoodle = function(_name, num) return moodles[num] end }

-- upstream shape (42.13 SixthSenseMoodle.lua): distance bands, numeric description, chevrons
local function installSixthSense()
    SixthSense = { Trait = TRAIT, inhibited = false }
    function SixthSense.hasSixthSense(p) return SixthSense.Trait and p:hasTrait(SixthSense.Trait) end
    function SixthSense.MoodleSixthSenseUpdate(p)
        if SixthSense.hasSixthSense(p) then
            local m = MF.getMoodle("SixthSense", p:getPlayerNum())
            if m then
                local d = p.dist
                local v = 0.5
                if d < 2 then v = 0.0 elseif d < 4 then v = 0.2 elseif d < 6 then v = 0.3 elseif d < 8 then v = 0.4
                elseif d < 10 then v = 0.6 elseif d < 12 then v = 0.7 elseif d < 14 then v = 0.8 elseif d < 16 then v = 0.9 end
                if SixthSense.inhibited then v = 0.5 end
                if v ~= m:getValue() then
                    m:setValue(v)
                    m:setDescription(m:getGoodBadNeutral(), m:getLevel(), getText("Moodles_SixthSense_Custom", string.format("%.1f", d)))
                end
                m:setChevronCount(2); m:setChevronIsUp(d > 5)
            end
        end
    end
end

local handlers
local function installEvents()
    handlers = { update = {} }
    Events = {
        OnGameStart = { Add = function(fn) handlers.start = fn end },
        OnPlayerUpdate = {
            Add = function(fn) handlers.update[#handlers.update + 1] = fn end,
            Remove = function(fn)
                for i = #handlers.update, 1, -1 do
                    if handlers.update[i] == fn then table.remove(handlers.update, i) end
                end
            end,
        },
    }
end
local function fire(p)
    for _, fn in ipairs(handlers.update) do fn(p) end
end

local printed
local realPrint = print
local function capture() printed = {}; print = function(s) printed[#printed + 1] = tostring(s) end end
local function release() print = realPrint end

local function load(label)
    _G.MZTSixthSenseHint = nil
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    return chunk()
end

local function shown(m)
    local g, l = m:getGoodBadNeutral(), m:getLevel()
    return m.title[g][l], m.desc[g][l]
end

-- ---- install at game start: upstream handler replaced, not doubled
installSixthSense(); installEvents()
local upstream = SixthSense.MoodleSixthSenseUpdate
handlers.update[1] = upstream -- as SixthSenseHooks.lua registers it
capture()
local M = load("install")
assertEq(M.installed, false, "not installed before game start")
handlers.start()
release()
assertTrue(M.installed, "installed at game start")
assertEq(#handlers.update, 1, "exactly one OnPlayerUpdate handler")
assertTrue(handlers.update[1] ~= upstream, "upstream handler removed")
assertTrue(handlers.update[1] == SixthSense.MoodleSixthSenseUpdate, "wrapped handler registered")
assertEq(#printed, 1, "one log line")

-- ---- every distance band: red (bad), one level, fixed text, no chevrons, no wiggle
moodles = { [0] = newMoodle() }
local player = newPlayer(0)
local m = moodles[0]
for _, d in ipairs({ 0.2, 1, 3, 5, 7, 8.7, 9, 11, 13, 15, 3, 0.5, 14 }) do
    player.dist = d
    fire(player)
    assertEq(m:getValue(), 0.0, "pinned value at " .. d)
    assertEq(m:getGoodBadNeutral(), 2, "red (bad) at " .. d)
    assertEq(m:getLevel(), 4, "one level (bad 4) at " .. d)
    assertEq(m.chevronCount, 0, "no chevrons at " .. d)
    assertEq(m.MoodleOscilationLevel, 0, "no wiggle at " .. d)
    local t, desc = shown(m)
    assertEq(t, "T:IGUI_MZT_SixthSense_Title", "fixed title at " .. d)
    assertEq(desc, "T:IGUI_MZT_SixthSense_Hint", "fixed hint at " .. d)
end
for _, v in ipairs({ 0.0, 0.1, 0.2, 0.3, 0.4, 0.6, 0.7, 0.8, 0.9 }) do
    assertEq(M.pinnedValue(v), 0.0, "pinned " .. v)
end
assertEq(M.pinnedValue(0.5), 0.5, "hidden stays hidden")

-- ---- out of range and inhibition: hidden, no wiggle when hiding or reappearing
player.dist = 20
fire(player)
assertEq(m:getValue(), 0.5, "out of range: hidden")
assertEq(m.MoodleOscilationLevel, 0, "no wiggle when it hides")
player.dist = 3
fire(player)
assertEq(m:getValue(), 0.0, "back in range: shown red")
assertEq(m.MoodleOscilationLevel, 0, "no wiggle when it appears")
SixthSense.inhibited = true
fire(player)
assertEq(m:getValue(), 0.5, "inhibited: hidden")
SixthSense.inhibited = false

-- ---- a moodle already at an upstream band (e.g. good/green) when first pinned is moved to red
local fresh = newMoodle(); fresh.value = 0.7
M.pinMoodle(fresh)
assertEq(fresh:getValue(), 0.0, "existing band value pinned to red")
local sets = fresh.valueSets
M.pinMoodle(fresh)
assertEq(fresh.valueSets, sets, "pinning twice does nothing")

-- ---- respawn: a new moodle instance is pinned on the next update
moodles[0] = newMoodle(); moodles[0].value = 0.9
player.dist = 12
fire(player)
assertEq(moodles[0]:getValue(), 0.0, "new instance pinned red")
assertEq(moodles[0].MoodleOscilationLevel, 0, "new instance: no wiggle")

-- ---- split screen: each player's own moodle
moodles = { [0] = newMoodle(), [1] = newMoodle() }
local p0, p1 = newPlayer(0), newPlayer(1)
p0.dist, p1.dist = 1, 20
fire(p0); fire(p1)
assertEq(moodles[0]:getValue(), 0.0, "player 1 shown")
assertEq(moodles[1]:getValue(), 0.5, "player 2 hidden")

-- ---- no trait: upstream runs, nothing pinned or written
moodles = { [0] = newMoodle() }
player = newPlayer(0); player.trait = false; player.dist = 1
fire(player)
assertEq(moodles[0].mztPinned, nil, "no trait: not pinned")
assertEq(moodles[0].valueSets, 0, "no trait: untouched")

-- ---- hasSixthSense fallbacks
player.trait = true
local savedHas = SixthSense.hasSixthSense
SixthSense.hasSixthSense = nil
assertEq(M.hasSixthSense(SixthSense, player), true, "fallback: hasTrait(SixthSense.Trait)")
SixthSense.Trait = nil
assertEq(M.hasSixthSense(SixthSense, player), false, "no Trait registered: false, no error")
SixthSense.Trait = TRAIT
SixthSense.hasSixthSense = savedHas

-- ---- no moodle yet (before OnCreatePlayer): upstream runs, no error
moodles = {}
fire(player)

-- ---- text cached: one getText per key
local calls = 0
local savedGetText = getText
getText = function(key, a) if string.find(key, "IGUI_MZT_", 1, true) then calls = calls + 1 end; return savedGetText(key, a) end
M.texts = {}
moodles = { [0] = newMoodle() }
player.dist = 3
fire(player)
local first = calls
player.dist = 13
fire(player); fire(player)
assertEq(first, 2, "title and hint looked up once each")
assertEq(calls - first, 0, "fixed texts cached")
getText = savedGetText

-- ---- idempotent
capture()
handlers.start()
release()
assertEq(#handlers.update, 1, "still one handler")
assertEq(#printed, 0, "no second log line")
assertTrue(loadfile(path)() == M, "second load returns the module")

-- ---- no Sixth Sense: silent
SixthSense = nil
installEvents()
capture()
M = load("absent")
handlers.start()
release()
assertEq(M.installed, false, "absent")
assertEq(#printed, 0, "silent without Sixth Sense")
assertEq(#handlers.update, 0, "no handler added")

-- ---- dedicated server: not loaded
installSixthSense(); installEvents()
isServer = function() return true end
assertEq(load("server"), nil, "server returns early")
assertEq(handlers.start, nil, "server registers nothing")
isServer = function() return false end

-- ---- translations: title and hint in CN, CH and EN, no digits; old direction keys gone
for _, lang in ipairs({ "CN", "CH", "EN" }) do
    local f = assert(io.open("mods/MyZombieTweaks/common/media/lua/shared/Translate/" .. lang .. "/IG_UI.json", "r"))
    local body = f:read("*a"); f:close()
    for _, k in ipairs({ "Title", "Hint" }) do
        local v = string.match(body, '"IGUI_MZT_SixthSense_' .. k .. '"%s*:%s*"([^"]*)"')
        assertTrue(v and #v > 0, lang .. " has IGUI_MZT_SixthSense_" .. k)
        assertTrue(not string.find(v, "%d"), lang .. " " .. k .. " has no number")
    end
    assertTrue(not string.find(body, '"IGUI_MZT_SixthSense_NE"', 1, true), lang .. ": direction keys removed")
end

_G.next = origNext
io.write("sixthsense_hint OK\n")
