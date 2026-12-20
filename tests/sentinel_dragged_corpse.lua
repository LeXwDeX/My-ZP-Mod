-- Regression tests for MZTSentinelDraggedCorpse (Junkyard Sentinel: dragged corpses are not turret targets).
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

local path = "mods/MyZombieTweaks/common/media/lua/shared/MZTSentinelDraggedCorpse.lua"

-- upstream shape (SNT_NPC.lua): isNpc reads NPC markers, hostile asks the NPC mods
local function installSNT(withSensors)
    local N = {}
    function N.isNpc(z) return z ~= nil and z.marked == true end
    function N.hostile(z, player) if z and z.marked then return z.hostileToPlayers == true end return nil end
    SNT = { NPC = N }
    SNS = nil
    if withSensors then
        SNS = { isNpc = function(zed) if not zed then return false end return SNT.NPC.isNpc(zed) end }
    end
    return N
end

local function loadPatch(label)
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    chunk()
end

local function zombie(opts)
    opts = opts or {}
    local z = { marked = opts.marked, hostileToPlayers = opts.hostile }
    if not opts.plain then
        z.isReanimatedForGrappleOnly = function() return opts.dragged == true end
    end
    return z
end

local dragged = zombie({ dragged = true })
local walker = zombie()
local bandit = zombie({ marked = true, hostile = true })
local friendly = zombie({ marked = true, hostile = false })
local banditDragged = zombie({ marked = true, hostile = true, dragged = true })

-- ---- model before the patch
local N = installSNT(true)
assertEq(N.isNpc(dragged), false, "model: a dragged corpse is no NPC upstream")
assertEq(SNS.isNpc(dragged), false, "model: sensors see a zombie")

-- ---- installed straight away when SentinelTurrets is already loaded
local printed = {}
local realPrint = print
print = function(s) printed[#printed + 1] = s end
loadPatch("load")
print = realPrint
assertEq(#printed, 1, "one log line")

assertEq(N.isNpc(dragged), true, "dragged corpse counts as an NPC")
assertEq(N.hostile(dragged, {}), false, "dragged corpse is not hostile (spared by the default stance)")
assertEq(N.hostile(banditDragged, {}), false, "dragged wins over a hostile marker")
assertEq(N.isNpc(walker), false, "a living zombie is still a target")
assertEq(N.hostile(walker, {}), nil, "a living zombie: upstream answer")
assertEq(N.isNpc(bandit), true, "real NPC unchanged")
assertEq(N.hostile(bandit, {}), true, "hostile NPC unchanged")
assertEq(N.hostile(friendly, {}), false, "friendly NPC unchanged")
assertEq(N.isNpc(nil), false, "nil zombie")
assertEq(N.isNpc(zombie({ plain = true })), false, "object without the method")
assertEq(N.hostile(nil, {}), nil, "nil zombie: upstream answer")

-- an error from the engine call must not break targeting
local broken = { isReanimatedForGrappleOnly = function() error("boom") end }
assertEq(N.isNpc(broken), false, "error from the engine call: upstream answer")

-- ---- sensors keep the original answer
assertEq(SNS.isNpc(dragged), false, "sensors: dragged corpse stays a zombie")
assertEq(SNS.isNpc(bandit), true, "sensors: NPC stays an NPC")
assertEq(SNS.isNpc(nil), false, "sensors: nil")

-- ---- loading twice wraps once (no stacking)
local isNpc1, hostile1, sns1 = N.isNpc, N.hostile, SNS.isNpc
printed = {}
print = function(s) printed[#printed + 1] = s end
loadPatch("reload")
print = realPrint
assertEq(N.isNpc, isNpc1, "isNpc not wrapped twice")
assertEq(N.hostile, hostile1, "hostile not wrapped twice")
assertEq(SNS.isNpc, sns1, "SNS.isNpc not wrapped twice")

-- ---- SentinelTurrets loads after this mod: installed on the boot / ready events
local handlers = {}
local function ev(name)
    return { Add = function(f) handlers[name] = f end }
end
Events = { OnGameBoot = ev("boot"), OnGameStart = ev("start"), OnServerStarted = ev("server") }
SNT, SNS = nil, nil
printed = {}
print = function(s) printed[#printed + 1] = s end
loadPatch("late")
assertTrue(handlers.boot and handlers.start and handlers.server, "hooks registered while SNT is missing")
assertEq(#printed, 0, "nothing logged while SNT is missing")
handlers.server()
assertEq(#printed, 0, "no warning when SentinelTurrets is simply not installed")
N = installSNT(true)
handlers.boot()
assertEq(N.isNpc(dragged), true, "late install on boot")
assertEq(SNS.isNpc(dragged), false, "late install keeps sensors original")
handlers.start(); handlers.server()
assertEq(#printed, 1, "logged once")

-- ---- sensors load after SNT.NPC: the boot event restores their original answer
Events = { OnGameBoot = ev("boot"), OnGameStart = ev("start"), OnServerStarted = ev("server") }
N = installSNT(false)
loadPatch("sensors later")
assertEq(N.isNpc(dragged), true, "NPC table patched before sensors exist")
SNS = { isNpc = function(zed) if not zed then return false end return SNT.NPC.isNpc(zed) end }
assertEq(SNS.isNpc(dragged), true, "model: sensors see the wrapped answer until the retry")
handlers.boot()
assertEq(SNS.isNpc(dragged), false, "retry on boot gives sensors the original answer")

-- ---- without the sensor module only the NPC table is patched
Events = { OnGameBoot = ev("boot"), OnGameStart = ev("start"), OnServerStarted = ev("server") }
N = installSNT(false)
printed = {}
loadPatch("nosensors")
assertEq(N.isNpc(dragged), true, "patched without sensors")

-- ---- upstream layout changed: one warning, nothing broken
installSNT(true)
SNT.NPC.isNpc = nil
printed = {}
Events = { OnGameBoot = ev("boot"), OnGameStart = ev("start"), OnServerStarted = ev("server") }
loadPatch("layout")
handlers.start(); handlers.server()
print = realPrint
assertEq(#printed, 1, "one warning only")
assertTrue(printed[1]:find("NOT applied", 1, true) ~= nil, "warning text")

_G.next = origNext
io.write("sentinel_dragged_corpse OK\n")
