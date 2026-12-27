-- Regression tests for MZTSixthSenseDraggedCorpse (Sixth Sense does not sense the dragged corpse).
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

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTSixthSenseDraggedCorpse.lua"

local function zombie(dist, dragged)
    return { dist = dist, isReanimatedForGrappleOnly = function() return dragged == true end }
end

-- upstream shape (SixthSenseModel.lua): SquareUpdate looks SixthSense.getDistance up on every call
-- and keeps the smallest distance below memo.currentCycleTargetDistance (1000 = nothing found)
local function installSixthSense()
    SixthSense = {}
    function SixthSense.getDistance(_own, target) return target.dist end
    function SixthSense.SquareUpdate(objects, memo)
        for _, moving in ipairs(objects) do
            local distance = SixthSense.getDistance("me", moving)
            if distance < memo.currentCycleTargetDistance then
                memo.currentCycleTargetDistance = distance
                return
            end
        end
    end
end

local handlers
local function installEvents()
    handlers = {}
    Events = { OnGameStart = { Add = function(fn) handlers.start = fn end } }
end

local printed
local realPrint = print
local function capture() printed = {}; print = function(s) printed[#printed + 1] = tostring(s) end end
local function release() print = realPrint end

local function load(label)
    _G.MZTSixthSenseDraggedCorpse = nil
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    return chunk()
end

-- shared predicate as MZTDraggedCorpse exposes it
MZTDraggedCorpse = { isDragged = function(z) return z ~= nil and z.isReanimatedForGrappleOnly ~= nil and z.isReanimatedForGrappleOnly() == true end }
isServer = function() return false end

local corpseAtFeet = zombie(0.15, true)
local walker = zombie(6.5)

-- ---- model: without the patch the corpse at the player's feet is the nearest "zombie"
installSixthSense(); installEvents()
local memo = { currentCycleTargetDistance = 1000 }
SixthSense.SquareUpdate({ corpseAtFeet, walker }, memo)
assertEq(memo.currentCycleTargetDistance, 0.15, "model: the dragged corpse is sensed at 0.15")

-- ---- patched at load when Sixth Sense is already loaded
installSixthSense(); installEvents()
capture()
local M = load("load")
release()
assertTrue(M.installed, "installed")
assertEq(#printed, 1, "one log line")
memo = { currentCycleTargetDistance = 1000 }
SixthSense.SquareUpdate({ corpseAtFeet, walker }, memo)
assertEq(memo.currentCycleTargetDistance, 6.5, "dragged corpse ignored, the walker is sensed")
assertEq(SixthSense.getDistance("me", corpseAtFeet), 1000, "dragged corpse: nothing found distance")
assertEq(SixthSense.getDistance("me", walker), 6.5, "living zombie: upstream distance")
memo = { currentCycleTargetDistance = 1000 }
SixthSense.SquareUpdate({ corpseAtFeet }, memo)
assertEq(memo.currentCycleTargetDistance, 1000, "only the dragged corpse around: nothing sensed")

-- idempotent: the game-start retry does not wrap twice or log again
local wrapped = SixthSense.getDistance
capture()
handlers.start()
release()
assertTrue(SixthSense.getDistance == wrapped, "not wrapped twice")
assertEq(#printed, 0, "no second log line")

-- a second load returns the module
local again = loadfile(path)()
assertTrue(again == M, "second load returns the module")

-- ---- Sixth Sense loads later: patched at game start
SixthSense = nil
installEvents()
capture()
M = load("later")
assertEq(M.installed, false, "nothing to patch yet")
installSixthSense()
handlers.start()
release()
assertTrue(M.installed, "patched at game start")
assertEq(SixthSense.getDistance("me", corpseAtFeet), 1000, "late install works")

-- ---- without the shared predicate the upstream answer is kept
installSixthSense(); installEvents()
local saved = MZTDraggedCorpse
MZTDraggedCorpse = nil
capture()
M = load("nopredicate")
release()
assertEq(SixthSense.getDistance("me", corpseAtFeet), 0.15, "no predicate: upstream distance")
MZTDraggedCorpse = saved

-- ---- dedicated server: not loaded
installSixthSense(); installEvents()
isServer = function() return true end
local upstream = SixthSense.getDistance
local res = load("server")
assertEq(res, nil, "server returns early")
assertTrue(SixthSense.getDistance == upstream, "server leaves Sixth Sense alone")
isServer = function() return false end

-- ---- no Sixth Sense at all: silent, no error
SixthSense = nil
installEvents()
capture()
M = load("absent")
handlers.start()
release()
assertEq(M.installed, false, "absent")
assertEq(#printed, 0, "silent without Sixth Sense")

_G.next = origNext
io.write("sixthsense_dragged_corpse OK\n")
