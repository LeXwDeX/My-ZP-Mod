-- Regression tests for MZTIronRoadsMenuFont (Iron Roads menu uses the vanilla font).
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

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTIronRoadsMenuFont.lua"

function isServer() return false end
function isClient() return true end

local function loadPatch(label)
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    chunk()
end

local function reset()
    package.loaded["IR_Core"] = nil
    Events = nil
end

-- 1. IronRoads not installed: no error, nothing created
reset()
loadPatch("no IronRoads")
assertTrue(package.loaded["IR_Core"] == nil, "IR_Core not created")

-- 2. IronRoads present: menu call (false) gets nil, other callers keep the face
reset()
local face = { name = "cab" }
local calls = {}
local R = {
    CabTypeface = function(forName, choice)
        calls[#calls + 1] = { forName, choice }
        return face
    end,
}
package.loaded["IR_Core"] = R
loadPatch("installed")
assertEq(R.CabTypeface(false, 1), nil, "menu call returns nil")
assertEq(R.CabTypeface(false), nil, "menu call without choice returns nil")
assertEq(#calls, 0, "menu call does not reach the original")
assertEq(R.CabTypeface(true), face, "name call keeps the private face")
assertEq(R.CabTypeface(), face, "seat UI call (no argument) keeps the private face")
assertEq(R.CabTypeface(nil, 2), face, "nil forName passes through with choice")
assertEq(#calls, 3, "other callers reach the original")
assertEq(calls[3][2], 2, "choice forwarded")

-- 3. loading twice does not wrap twice
local wrapped = R.CabTypeface
loadPatch("again")
assertEq(R.CabTypeface, wrapped, "second load keeps the same wrapper")

-- 4. IronRoads loads later: hooks fire and install once
reset()
local hooks = {}
Events = {
    OnGameBoot = { Add = function(fn) hooks[#hooks + 1] = fn end },
    OnGameStart = { Add = function(fn) hooks[#hooks + 1] = fn end },
}
loadPatch("late")
assertEq(#hooks, 2, "hooks registered when IR_Core is missing")
local R2 = { CabTypeface = function() return face end }
package.loaded["IR_Core"] = R2
hooks[1]()
hooks[2]()
assertEq(R2.CabTypeface(false), nil, "late install works")
assertEq(R2.CabTypeface(true), face, "late install keeps name face")

-- 5. IR_Core without CabTypeface: untouched, patched once the function appears
reset()
local hooks5 = {}
Events = {
    OnGameBoot = { Add = function(fn) hooks5[#hooks5 + 1] = fn end },
    OnGameStart = { Add = function(fn) hooks5[#hooks5 + 1] = fn end },
}
local R3 = {}
package.loaded["IR_Core"] = R3
loadPatch("no function")
assertEq(R3.CabTypeface, nil, "nothing added")
assertEq(#hooks5, 2, "hooks registered when CabTypeface is missing")
R3.CabTypeface = function() return face end
hooks5[1]()
hooks5[2]()
assertEq(R3.CabTypeface(false), nil, "patched once the function appears")
local w3 = R3.CabTypeface
hooks5[1]()
assertEq(R3.CabTypeface, w3, "second hook call does not wrap again")

-- 6. CabTypeface reassigned after patching: patched again, not lost
R3.CabTypeface = function() return face end
hooks5[2]()
assertEq(R3.CabTypeface(false), nil, "reassigned function is wrapped again")
assertEq(R3.CabTypeface(true), face, "reassigned function keeps name face")

_G.next = origNext
print("OK mzt_ironroads_menu_font")