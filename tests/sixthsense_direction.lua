-- Regression tests for MZTSixthSenseDirection (Sixth Sense shows a rough direction, never a distance).
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).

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

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTSixthSenseDirection.lua"

-- ---- game stubs
getText = function(key) return "T:" .. key end
TRAIT = { name = "SixthSenseMoodle:SixthSense" } -- CharacterTrait.register(...) in 42.13 registries.lua
isServer = function() return false end

local function newPlayer(x, y, z)
    local p = { x = x, y = y, z = z, trait = true, num = 0 }
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return self.z end
    -- 42.23: only hasTrait(CharacterTrait); there is no HasTrait(string)
    function p:hasTrait(trait) return trait == TRAIT and self.trait end
    function p:getPlayerNum() return self.num end
    return p
end

-- MF.ISMoodle shape (MoodleFramework 42.13 MF_ISMoodle.lua): default thresholds 0.1..0.4 / 0.6..0.9,
-- class methods on a metatable (so an instance field can shadow setValue), wiggle on level change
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
function MoodleClass:setDescription(g, l, t) if g > 0 and l > 0 then self.desc[g][l] = t; self.setCalls = self.setCalls + 1 end end

local moodle
local function newMoodle()
    return setmetatable({ value = 0.5, title = { [1] = {}, [2] = {} }, desc = { [1] = {}, [2] = {} },
        setCalls = 0, valueSets = 0, chevronCount = 0, MoodleOscilationLevel = 0 }, MoodleClass)
end
MF = { getMoodle = function(_name, _num) return moodle end }

-- upstream shape (SixthSenseModel.lua / SixthSenseMoodle.lua)
local targets -- list of {x, y, z}
local function installSixthSense()
    -- 42.13 shape: Trait, hasSixthSense, getMemo
    SixthSense = { memo = {}, Trait = TRAIT }
    function SixthSense.hasSixthSense(p) return SixthSense.Trait and p:hasTrait(SixthSense.Trait) end
    function SixthSense.getMemo(p)
        local key = tostring(p)
        if not SixthSense.memo[key] then
            SixthSense.memo[key] = { distanceMin = 0, distanceMax = 3, currentCycleTargetDistance = 1000, lastCycleTargetDistance = 1000 }
        end
        return SixthSense.memo[key]
    end
    function SixthSense.getSixthSenseDistance(p)
        local memo = SixthSense.getMemo(p)
        if memo.currentCycleTargetDistance < memo.lastCycleTargetDistance then return memo.currentCycleTargetDistance end
        return memo.lastCycleTargetDistance
    end
    function SixthSense.SquareUpdate(x, y, z, p, memo)
        for _, t in ipairs(targets) do
            if t.x == x and t.y == y and t.z == z then
                local d = math.sqrt((t.x - p:getX()) ^ 2 + (t.y - p:getY()) ^ 2)
                if d < memo.currentCycleTargetDistance then memo.currentCycleTargetDistance = d; return end
            end
        end
    end
    function SixthSense.resetCycle(memo)
        memo.lastCycleTargetDistance = memo.currentCycleTargetDistance
        memo.currentCycleTargetDistance = 1000
    end
    -- one full scan cycle over the 19x19 squares around the player, then reset (like OwnUpdate's end of cycle)
    function SixthSense.OwnUpdate(p)
        local memo = SixthSense.getMemo(p)
        for z = p:getZ() - 1, p:getZ() + 1 do
            for dx = -9, 9 do
                for dy = -9, 9 do
                    SixthSense.SquareUpdate(p:getX() + dx, p:getY() + dy, z, p, memo)
                end
            end
        end
        SixthSense.resetCycle(memo)
    end
    function SixthSense.MoodleSixthSenseUpdate(p)
        if SixthSense.hasSixthSense(p) then
            local m = MF.getMoodle("SixthSense", p:getPlayerNum())
            SixthSense.OwnUpdate(p)
            local d = SixthSense.getSixthSenseDistance(p)
            local v = 0.5
            if d < 2 then v = 0.0 elseif d < 4 then v = 0.2 elseif d < 6 then v = 0.3 elseif d < 8 then v = 0.4
            elseif d < 10 then v = 0.6 elseif d < 12 then v = 0.7 elseif d < 14 then v = 0.8 elseif d < 16 then v = 0.9 end
            if v ~= m:getValue() then m:setValue(v) end
            m:setChevronCount(2); m:setChevronIsUp(false)
            m:setDescription(m:getGoodBadNeutral(), m:getLevel(), getText("Moodles_SixthSense_Custom", string.format("%.1f", d)))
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
    _G.MZTSixthSenseDirection = nil
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    return chunk()
end

-- what the hover shows: title line + description line of the current level
local function shownText(m)
    return m.title[m:getGoodBadNeutral()][m:getLevel()]
end
local function shownDesc(m)
    return m.desc[m:getGoodBadNeutral()][m:getLevel()]
end

-- ---- pure direction sectors (north = -y, east = +x)
installEvents()
local M = load("sectors")
local dk = M.directionKey
assertEq(dk(0, -3, 0), "N", "north")
assertEq(dk(3, 0, 0), "E", "east")
assertEq(dk(0, 3, 0), "S", "south")
assertEq(dk(-3, 0, 0), "W", "west")
assertEq(dk(3, -3, 0), "NE", "north-east")
assertEq(dk(-3, -3, 0), "NW", "north-west")
assertEq(dk(3, 3, 0), "SE", "south-east")
assertEq(dk(-3, 3, 0), "SW", "south-west")
assertEq(dk(5, -2, 0), "E", "22.5 deg boundary side: east")
assertEq(dk(5, -3, 0), "NE", "past 22.5 deg: north-east")
assertEq(dk(0, 0, 0), "Here", "same square")
assertEq(dk(0, 0, 1), "Above", "upstairs")
assertEq(dk(0, 0, -1), "Below", "downstairs")
assertEq(dk(0.000001, -0.000002, 0), "Here", "float noise on the own square")
assertEq(dk(nil, nil, nil), "Unknown", "nothing recorded")
assertEq(M.memoDirectionKey(nil), "Unknown", "no memo")

-- ---- installed at game start; upstream handler replaced, not doubled
installSixthSense(); installEvents()
local upstreamUpdate = SixthSense.MoodleSixthSenseUpdate
handlers.update[1] = upstreamUpdate -- as SixthSenseHooks.lua registers it
capture()
M = load("install")
assertEq(M.installed, false, "not installed before game start")
handlers.start()
release()
assertTrue(M.installed, "installed at game start")
assertEq(#handlers.update, 1, "exactly one OnPlayerUpdate handler")
assertTrue(handlers.update[1] ~= upstreamUpdate, "upstream handler removed")
assertTrue(handlers.update[1] == SixthSense.MoodleSixthSenseUpdate, "wrapped handler registered")
assertEq(#printed, 1, "one log line")

-- ---- shows a direction, never the numeric distance
moodle = newMoodle()
local player = newPlayer(100.5, 200.5, 0)
targets = { { x = 100.5 + 3, y = 200.5 - 3, z = 0 } } -- 4.2 squares north-east
fire(player)
assertEq(shownText(moodle), "T:IGUI_MZT_SixthSense_NE", "north-east target")
assertEq(shownDesc(moodle), "", "no distance description")
assertEq(moodle:getValue(), 0.6, "pinned to good level 1 (upstream wanted 0.3)")
assertEq(moodle.chevronCount, 0, "no chevrons")
assertEq(moodle.MoodleOscilationLevel, 0, "no wiggle when it appears")

-- level, colour and title stay the same at every distance band; no wiggle, no chevrons
local bands = { 0, 1, 2, 3, 4, 5, 7, 8, 9 } -- upstream values 0.0 0.0 0.2 0.3 0.3 0.4 0.4 0.6 0.6
for _, d in ipairs(bands) do
    targets = { { x = 100.5 + d, y = 200.5, z = 0 } }
    do
        fire(player)
        assertEq(moodle:getValue(), 0.6, "pinned at distance " .. d)
        assertEq(moodle:getLevel(), 1, "level 1 at distance " .. d)
        assertEq(moodle:getGoodBadNeutral(), 1, "good at distance " .. d)
        assertEq(moodle.chevronCount, 0, "no chevrons at distance " .. d)
        assertEq(moodle.MoodleOscilationLevel, 0, "no wiggle at distance " .. d)
    end
end
for _, v in ipairs({ 0.0, 0.1, 0.2, 0.3, 0.4, 0.6, 0.7, 0.8, 0.9 }) do
    assertEq(M.pinnedValue(v), 0.6, "pinned " .. v)
end
assertEq(M.pinnedValue(0.5), 0.5, "hidden stays hidden")

-- nearest target wins
targets = { { x = 100.5 + 4, y = 200.5 + 4, z = 0 }, { x = 100.5 - 2, y = 200.5, z = 0 } }
fire(player)
assertEq(shownText(moodle), "T:IGUI_MZT_SixthSense_W", "nearest (west) wins over farther south-east")

-- same square, upstairs
targets = { { x = 100.5, y = 200.5, z = 1 } }
fire(player)
assertEq(shownText(moodle), "T:IGUI_MZT_SixthSense_Above", "upstairs")

-- direction follows the player moving
targets = { { x = 110.5, y = 200.5, z = 0 } }
player.x = 105.5
fire(player)
assertEq(shownText(moodle), "T:IGUI_MZT_SixthSense_E", "east after moving")

-- current cycle closer than last: current-cycle direction (mirrors getSixthSenseDistance)
local memo = SixthSense.memo[tostring(player)]
memo.currentCycleTargetDistance = 1000; memo.lastCycleTargetDistance = 1000
memo.mztCurDx, memo.mztCurDy, memo.mztCurDz = nil, nil, nil
SixthSense.SquareUpdate(105.5, 196.5, 0, player, memo) -- nothing there
assertEq(memo.mztCurDx, nil, "no target found: nothing recorded")
targets = { { x = 105.5, y = 196.5, z = 0 } }
SixthSense.SquareUpdate(105.5, 196.5, 0, player, memo)
assertEq(M.memoDirectionKey(memo), "N", "current cycle (closer) direction used")
SixthSense.resetCycle(memo)
assertEq(memo.mztCurDx, nil, "reset clears the current cycle")
assertEq(M.memoDirectionKey(memo), "N", "after reset: last cycle direction")

-- the player object has no HasTrait (42.23): must not be called
assertEq(player.HasTrait, nil, "stub mirrors 42.23: no HasTrait")
moodle = newMoodle()
fire(player)
assertTrue(moodle.setCalls >= 2, "upstream + wrapper wrote the description")
assertTrue(string.find(shownText(moodle), "IGUI_MZT_SixthSense_", 1, true), "direction shown with hasTrait-only player")

-- without hasSixthSense (older upstream shape) the registered Trait is used
local savedHas = SixthSense.hasSixthSense
SixthSense.hasSixthSense = nil
assertEq(M.hasSixthSense(SixthSense, player), true, "fallback: hasTrait(SixthSense.Trait)")
SixthSense.Trait = nil
assertEq(M.hasSixthSense(SixthSense, player), false, "no Trait registered: false, no error")
SixthSense.Trait = TRAIT
SixthSense.hasSixthSense = savedHas

-- no trait: description left alone
moodle = newMoodle()
player.trait = false
fire(player)
assertEq(moodle.setCalls, 0, "no trait: nothing written")
player.trait = true

-- nothing in range: hidden again (upstream 0.5 passes through)
moodle = newMoodle()
targets = { { x = 100.5 + 1, y = 200.5, z = 0 } }
fire(player)
assertEq(moodle:getValue(), 0.6, "shown")
targets = {}
fire(player); fire(player)
assertEq(moodle:getValue(), 0.5, "hidden when nothing is sensed")
assertEq(moodle.MoodleOscilationLevel, 0, "no wiggle when it hides")

-- a moodle already at an upstream band when first pinned is moved to the pinned level
moodle = newMoodle(); moodle.value = 0.2
M.pinMoodle(moodle)
assertEq(moodle:getValue(), 0.6, "existing band value pinned")
local before = moodle.valueSets
M.pinMoodle(moodle)
assertEq(moodle.valueSets, before, "pinning twice does nothing")

-- hidden moodle (neutral): nothing written by the wrapper
targets = {}
moodle = newMoodle()
local p2 = newPlayer(50, 50, 0)
fire(p2) -- first cycle, nothing around
assertEq(moodle.setCalls, 0, "hidden moodle: nothing written")

-- text cached: getText once per key
local calls = 0
local savedGetText = getText
getText = function(key) calls = calls + 1; return savedGetText(key) end
M.texts = {}
moodle = newMoodle()
targets = { { x = 105.5, y = 202.5, z = 0 } }
fire(player); fire(player); fire(player)
assertEq(shownText(moodle), "T:IGUI_MZT_SixthSense_S", "south")
local directionCalls = calls
fire(player)
assertEq(calls - directionCalls, 1, "only the upstream numeric getText per update; direction text cached")
getText = savedGetText

-- idempotent: second game start does nothing
capture()
handlers.start()
release()
assertEq(#handlers.update, 1, "still one handler")
assertEq(#printed, 0, "no second log line")
local again = loadfile(path)()
assertTrue(again == M, "second load returns the module")

-- ---- no Sixth Sense: silent, no handlers touched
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
local upstreamSq = SixthSense.SquareUpdate
assertEq(load("server"), nil, "server returns early")
assertTrue(SixthSense.SquareUpdate == upstreamSq, "server leaves Sixth Sense alone")
assertEq(handlers.start, nil, "server registers nothing")
isServer = function() return false end

-- ---- translations: every key in CN, CH and EN, no digits/distance in CN
local keys = { "N", "NE", "E", "SE", "S", "SW", "W", "NW", "Here", "Above", "Below", "Unknown" }
for _, lang in ipairs({ "CN", "CH", "EN" }) do
    local f = assert(io.open("mods/MyZombieTweaks/common/media/lua/shared/Translate/" .. lang .. "/IG_UI.json", "r"))
    local body = f:read("*a"); f:close()
    for _, k in ipairs(keys) do
        local v = string.match(body, '"IGUI_MZT_SixthSense_' .. k .. '"%s*:%s*"([^"]*)"')
        assertTrue(v and #v > 0, lang .. " has IGUI_MZT_SixthSense_" .. k)
        assertTrue(not string.find(v, "%d"), lang .. " " .. k .. " has no number")
    end
end

_G.next = origNext
io.write("sixthsense_direction OK\n")
