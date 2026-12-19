-- Regression tests for MZTSentinelUnlimitedDefault (Junkyard Sentinel drones and mortars follow UnlimitedAmmo).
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

local path = "mods/MyZombieTweaks/common/media/lua/shared/MZTSentinelUnlimitedDefault.lua"

-- upstream shape (SNT_Drone.lua / SNT_Mortar.lua): SETTINGS, SET_BY, valid, get
local function makeModule()
    local M = {}
    M.SETTINGS = {
        { k = "r", vals = { 10, 20, 30 }, def = 30 },
        { k = "u", vals = { 0, 1 }, def = 0 },
    }
    M.SET_BY = {}
    for _, e in ipairs(M.SETTINGS) do M.SET_BY[e.k] = e end
    M.FIXED = { f = 45 }
    function M.valid(k, v)
        local e = M.SET_BY[k]
        v = tonumber(v)
        if not e or not v then return nil end
        for _, x in ipairs(e.vals) do if math.abs(x - v) < 1e-6 then return x end end
        return nil
    end
    function M.get(d, k)
        local e = M.SET_BY[k]
        if not e then return M.FIXED[k] end
        local s = d and type(d.s) == "table" and d.s or nil
        return (s and M.valid(k, s[k])) or e.def
    end
    return M
end

local sandbox
local optCalls
local function installSNT(drone, mortar)
    optCalls = 0
    SNT = {
        Drone = drone, Mortar = mortar,
        opt = function(name)
            optCalls = optCalls + 1
            local sv = sandbox and sandbox.SNT
            return sv and sv[name]
        end,
    }
end

local function loadPatch(label)
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    chunk()
end

local function reset()
    SNT = nil
    Events = nil
    sandbox = { SNT = { UnlimitedAmmo = false } }
end

-- 1. SentinelTurrets not installed: no error, nothing created
reset()
loadPatch("no SNT")
assertEq(SNT, nil, "SNT not created")

-- 2. sandbox off: behaviour identical to upstream
reset()
local DR, MO = makeModule(), makeModule()
installSNT(DR, MO)
loadPatch("installed")
assertEq(DR.get(nil, "u"), 0, "off: no data -> default 0")
assertEq(DR.get({}, "u"), 0, "off: no settings -> 0")
assertEq(DR.get({ s = { u = 1 } }, "u"), 1, "off: explicit 1 stays 1")
assertEq(MO.get({ s = { u = 0 } }, "u"), 0, "off: explicit 0 stays 0")

-- 3. sandbox on: unset follows the option, explicit choice wins
sandbox.SNT.UnlimitedAmmo = true
assertEq(DR.get(nil, "u"), 1, "on: no data -> 1")
assertEq(DR.get({}, "u"), 1, "on: no settings table -> 1")
assertEq(DR.get({ s = {} }, "u"), 1, "on: settings without u -> 1")
assertEq(DR.get({ s = { r = 50 } }, "u"), 1, "on: other settings only -> 1")
assertEq(DR.get({ s = { u = 7 } }, "u"), 1, "on: invalid stored u -> default follows option")
assertEq(DR.get({ s = { u = "x" } }, "u"), 1, "on: non-numeric stored u -> 1")
assertEq(DR.get({ s = { u = 0 } }, "u"), 0, "on: admin explicitly chose No -> stays 0")
assertEq(DR.get({ s = { u = 1 } }, "u"), 1, "on: admin explicitly chose Yes -> 1")
assertEq(MO.get({}, "u"), 1, "on: mortar unset -> 1")
assertEq(MO.get({ s = { u = 0 } }, "u"), 0, "on: mortar explicit No -> 0")
assertEq(MO.get({ s = "bad" }, "u"), 1, "on: non-table settings -> 1")

-- 4. other keys untouched
assertEq(DR.get({}, "r"), 30, "other key default")
assertEq(DR.get({ s = { r = 50 } }, "r"), 30, "invalid value falls back to default like upstream")
assertEq(DR.get({ s = { r = 20 } }, "r"), 20, "other key explicit")
assertEq(DR.get({}, "f"), 45, "fixed key")
assertEq(DR.get({}, "zz"), nil, "unknown key")

-- 5. option read live: switching off restores the default
sandbox.SNT.UnlimitedAmmo = false
assertEq(DR.get({}, "u"), 0, "off again: default 0")
sandbox.SNT.UnlimitedAmmo = nil
assertEq(DR.get({}, "u"), 0, "option missing: default 0")
sandbox.SNT.UnlimitedAmmo = "true"
assertEq(DR.get({}, "u"), 0, "only boolean true counts")
sandbox.SNT.UnlimitedAmmo = true

-- 6. loading twice does not wrap twice
local wrapped = DR.get
optCalls = 0
loadPatch("again")
assertEq(DR.get, wrapped, "second load keeps the same wrapper")
DR.get({}, "u")
assertEq(optCalls, 1, "option read once per call")

-- 7. SNT.opt failing: upstream default is returned, no error
local savedOpt = SNT.opt
SNT.opt = function() error("boom") end
assertEq(DR.get({}, "u"), 0, "failing opt -> upstream default")
SNT.opt = savedOpt

-- 8. modules loaded later: hooks fire and install once
reset()
local hooks = {}
Events = {
    OnGameBoot = { Add = function(fn) hooks[#hooks + 1] = fn end },
    OnGameStart = { Add = function(fn) hooks[#hooks + 1] = fn end },
    OnServerStarted = { Add = function(fn) hooks[#hooks + 1] = fn end },
}
SNT = { opt = function(name) return sandbox.SNT[name] end }
loadPatch("late")
assertEq(#hooks, 3, "hooks registered when modules are missing")
sandbox.SNT.UnlimitedAmmo = true
local DR2, MO2 = makeModule(), makeModule()
SNT.Drone, SNT.Mortar = DR2, MO2
hooks[1]()
hooks[2]()
hooks[3]()
assertEq(DR2.get({}, "u"), 1, "late drone patched")
assertEq(MO2.get({}, "u"), 1, "late mortar patched")
local w2 = DR2.get
hooks[1]()
assertEq(DR2.get, w2, "repeated hook does not wrap again")

-- 9. only one module present: that one is patched, hooks stay for the other
reset()
local hooks9 = {}
Events = {
    OnGameBoot = { Add = function(fn) hooks9[#hooks9 + 1] = fn end },
    OnGameStart = { Add = function(fn) hooks9[#hooks9 + 1] = fn end },
    OnServerStarted = { Add = function(fn) hooks9[#hooks9 + 1] = fn end },
}
sandbox.SNT.UnlimitedAmmo = true
local DR3 = makeModule()
installSNT(DR3, nil)
loadPatch("partial")
assertEq(DR3.get({}, "u"), 1, "present module patched")
local MO3 = makeModule()
SNT.Mortar = MO3
hooks9[2]()
assertEq(MO3.get({}, "u"), 1, "mortar patched when it appears")

-- 10. module without get/valid: untouched, no error
reset()
local odd = { get = function() return "x" end }
installSNT(odd, { valid = function() end })
loadPatch("odd")
assertEq(odd.get(), "x", "module without valid untouched")

-- 11. SentinelTurrets loaded but its layout changed: one warning when the game is ready, none at boot
local realPrint = print
local lines = {}
print = function(s) lines[#lines + 1] = tostring(s) end
reset()
local hooks11 = {}
Events = {
    OnGameBoot = { Add = function(fn) hooks11[#hooks11 + 1] = fn end },
    OnGameStart = { Add = function(fn) hooks11[#hooks11 + 1] = fn end },
    OnServerStarted = { Add = function(fn) hooks11[#hooks11 + 1] = fn end },
}
local DR11 = makeModule()
installSNT(DR11, { get = function() return 0 end })   -- Mortar lost valid()
loadPatch("layout changed")
local function warnings()
    local n = 0
    for _, l in ipairs(lines) do if l:find("NOT applied", 1, true) then n = n + 1 end end
    return n
end
assertEq(warnings(), 0, "no warning at load")
hooks11[1]()
assertEq(warnings(), 0, "no warning at boot")
hooks11[2]()
assertEq(warnings(), 1, "warning once when the game is ready")
local warnLine
for _, l in ipairs(lines) do if l:find("NOT applied", 1, true) then warnLine = l end end
assertTrue(warnLine:find("Mortar", 1, true) and not warnLine:find("Drone", 1, true), "only the unpatched module is named")
hooks11[3]()
assertEq(warnings(), 1, "no second warning")

-- 12. SentinelTurrets not installed at all: hooks stay silent
lines = {}
reset()
local hooks12 = {}
Events = {
    OnGameBoot = { Add = function(fn) hooks12[#hooks12 + 1] = fn end },
    OnGameStart = { Add = function(fn) hooks12[#hooks12 + 1] = fn end },
    OnServerStarted = { Add = function(fn) hooks12[#hooks12 + 1] = fn end },
}
loadPatch("not installed")
hooks12[1](); hooks12[2](); hooks12[3]()
assertEq(#lines, 0, "nothing printed without SentinelTurrets")
print = realPrint

_G.next = origNext
print("OK mzt_sentinel_unlimited_default")
