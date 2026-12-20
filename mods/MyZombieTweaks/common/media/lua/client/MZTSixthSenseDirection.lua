--[[
MZTSixthSenseDirection - Sixth Sense (workshop 2863908612, mod id SixthSenseMoodle) tells only a
rough direction, never a distance.

Upstream: SixthSense.MoodleSixthSenseUpdate (OnPlayerUpdate) writes the moodle description
getText("Moodles_SixthSense_Custom", "%.1f" distance), e.g. "someone is within 8.7 m of me".
Requested: no distance on screen, only the approximate direction of the nearest target.

How:
- Direction of the nearest target. SixthSense.OwnUpdate scans the squares around the player and
  calls SixthSense.SquareUpdate(x, y, z, player, memo) for each one; SquareUpdate lowers
  memo.currentCycleTargetDistance when it finds something closer. The wrapper notes the square's
  offset from the player whenever that happens (memo.mztCur*). SixthSense.resetCycle(memo) moves
  the current cycle to the last one; the wrapper moves the offset along (memo.mztLast*). The
  direction shown follows SixthSense.getSixthSenseDistance: current cycle if closer, else last.
  OwnUpdate looks both functions up in the SixthSense table on every call, so wrapping the table
  entries is enough.
- Display. The moodle update was registered by reference (Events.OnPlayerUpdate.Add), so it is
  removed and re-added wrapped. Upstream encodes distance in the level (colour, good/bad, title
  such as "someone very close"), the chevrons (approaching/receding) and the wiggle on every level
  change. The wrapper pins every visible value to one level (hidden stays hidden, so range and
  inhibition still work), clears the chevrons and the wiggle each update, and makes the hover
  show only a direction as its title with an empty description (8 compass sectors, with
  the matching on-screen direction of the isometric view; "upstairs" / "downstairs" / "can't
  tell" when the target is on the player's own square). setTitle/setDescription are table writes.
- Installed at game start, after every mod's Lua is loaded (the upstream hook file must have
  registered its handler first). No workshop file is changed; without Sixth Sense nothing is done.
]]--

if isServer and isServer() then
    return
end

if _G.MZTSixthSenseDirection then
    return _G.MZTSixthSenseDirection
end

local M = {}
_G.MZTSixthSenseDirection = M
M.VERSION = (_G.MZTCombatTuning and _G.MZTCombatTuning.VERSION) or "unknown"
M.installed = false
M.TAN_22_5 = 0.41421356
M.KEY_PREFIX = "IGUI_MZT_SixthSense_"
M.texts = {}
M.HIDDEN_VALUE = 0.5 -- upstream "hide"
M.SHOWN_VALUE = 0.6  -- MF default thresholds: good level 1

-- (dx, dy, dz): target square minus player position, world axes (north = -y, east = +x)
local function directionKey(dx, dy, dz)
    if dx == nil or dy == nil then return "Unknown" end
    local ax, ay = math.abs(dx), math.abs(dy)
    if ax < 0.5 and ay < 0.5 then
        if dz and dz > 0.5 then return "Above" end
        if dz and dz < -0.5 then return "Below" end
        return "Here"
    end
    if ay <= M.TAN_22_5 * ax then
        return dx > 0 and "E" or "W"
    end
    if ax <= M.TAN_22_5 * ay then
        return dy < 0 and "N" or "S"
    end
    if dy < 0 then
        return dx > 0 and "NE" or "NW"
    end
    return dx > 0 and "SE" or "SW"
end
M.directionKey = directionKey

-- mirrors SixthSense.getSixthSenseDistance: the current cycle if it found something closer
local function memoDirectionKey(memo)
    if type(memo) ~= "table" then return "Unknown" end
    local cur, last = memo.currentCycleTargetDistance, memo.lastCycleTargetDistance
    if type(cur) == "number" and type(last) == "number" and cur < last then
        return directionKey(memo.mztCurDx, memo.mztCurDy, memo.mztCurDz)
    end
    return directionKey(memo.mztLastDx, memo.mztLastDy, memo.mztLastDz)
end
M.memoDirectionKey = memoDirectionKey

local function text(key)
    local t = M.texts[key]
    if t == nil then
        t = getText(M.KEY_PREFIX .. key)
        M.texts[key] = t
    end
    return t
end
M.text = text

local function wrapSquareUpdate(original)
    return function(x, y, z, playerObj, memo)
        local before = memo and memo.currentCycleTargetDistance
        original(x, y, z, playerObj, memo)
        if memo and before and memo.currentCycleTargetDistance and memo.currentCycleTargetDistance < before then
            memo.mztCurDx = x - playerObj:getX()
            memo.mztCurDy = y - playerObj:getY()
            memo.mztCurDz = z - playerObj:getZ()
        end
    end
end

local function wrapResetCycle(original)
    return function(memo)
        if type(memo) == "table" then
            memo.mztLastDx, memo.mztLastDy, memo.mztLastDz = memo.mztCurDx, memo.mztCurDy, memo.mztCurDz
            memo.mztCurDx, memo.mztCurDy, memo.mztCurDz = nil, nil, nil
        end
        return original(memo)
    end
end

-- 42.13+ upstream: SixthSense.hasSixthSense(player) = SixthSense.Trait and player:hasTrait(SixthSense.Trait)
-- (the trait is the registered CharacterTrait "SixthSenseMoodle:SixthSense"; 42.23 has no HasTrait(string))
local function hasSixthSense(ss, player)
    if not player then return false end
    if type(ss.hasSixthSense) == "function" then return ss.hasSixthSense(player) and true or false end
    if ss.Trait ~= nil and player.hasTrait then return player:hasTrait(ss.Trait) and true or false end
    return false
end
M.hasSixthSense = hasSixthSense

local function memoOf(ss, player)
    if type(ss.getMemo) == "function" then return ss.getMemo(player) end
    return ss.memo and ss.memo[tostring(player)]
end

-- The moodle level (background colour, good/bad, title) is a distance band upstream. Every visible
-- value is pinned to one level (M.SHOWN_VALUE = good level 1); hidden (0.5) stays hidden. Done on the
-- moodle instance, so upstream's own setValue calls are mapped too and the level never changes while
-- something is sensed (MF's setValue wiggles only on a level change).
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
    if moodle:getValue() ~= M.HIDDEN_VALUE and moodle:getValue() ~= M.SHOWN_VALUE then
        moodle:setValue(M.SHOWN_VALUE)
    end
end
M.pinMoodle = pinMoodle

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
        -- no approach/recede chevrons, no wiggle
        moodle:setChevronCount(0)
        moodle.MoodleOscilationLevel = 0
        local gbn, level = moodle:getGoodBadNeutral(), moodle:getLevel()
        if not gbn or gbn <= 0 or not level or level <= 0 then return end
        -- hover: the direction is the only line (title); no level title, no description
        moodle:setTitle(gbn, level, text(memoDirectionKey(memoOf(ss, player))))
        moodle:setDescription(gbn, level, "")
    end
end

local function install()
    if M.installed then return true end
    local ss = _G.SixthSense
    if type(ss) ~= "table" or type(ss.SquareUpdate) ~= "function" or type(ss.resetCycle) ~= "function"
        or type(ss.MoodleSixthSenseUpdate) ~= "function" then
        return false
    end
    local ev = Events and Events.OnPlayerUpdate
    if not ev or type(ev.Remove) ~= "function" or type(ev.Add) ~= "function" then return false end

    M.originalSquareUpdate = ss.SquareUpdate
    M.originalResetCycle = ss.resetCycle
    M.originalMoodleUpdate = ss.MoodleSixthSenseUpdate
    ss.SquareUpdate = wrapSquareUpdate(M.originalSquareUpdate)
    ss.resetCycle = wrapResetCycle(M.originalResetCycle)
    M.wrappedMoodleUpdate = wrapMoodleUpdate(M.originalMoodleUpdate)
    ss.MoodleSixthSenseUpdate = M.wrappedMoodleUpdate
    ev.Remove(M.originalMoodleUpdate)
    ev.Add(M.wrappedMoodleUpdate)
    M.installed = true
    print("[MyZombieTweaks] SixthSense: moodle shows a rough direction instead of the distance")
    return true
end
M.install = install

if Events and Events.OnGameStart and Events.OnGameStart.Add then
    Events.OnGameStart.Add(install)
end

return M
