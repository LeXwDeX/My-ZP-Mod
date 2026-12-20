-- Regression tests for MZTSentinelOpenAccess (Junkyard Sentinel: every player may use everything).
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

local path = "mods/MyZombieTweaks/common/media/lua/shared/MZTSentinelOpenAccess.lua"
local RIGHTS = { "gate", "gateset", "turret", "turretset", "ammo", "repair", "rename", "build", "dismantle", "see",
    "netedit", "netalarm", "invite" }

-- upstream shape (SNT_Roles.lua): may = owner / admin / group matrix; buildAllowed refuses foreign bases
local function installSNT()
    local R = {}
    function R.may(player, owner, right)
        if not player then return false end
        if owner == nil or owner == false then return true end
        return player.name == owner
    end
    function R.buildAllowed(player, x, y)
        if not player then return true end
        if x == 1 then return false, "IGUI_SNT_BA_OtherBase" end
        if x == 2 then return false, "IGUI_SNT_BA_ForeignBase", "owner" end
        if x == 3 then return false, "IGUI_SNT_BA_OnlyInside" end
        return true
    end
    SNT = { Roles = R }
    -- callers keep going through SNT.mayOwner like upstream does
    function SNT.mayOwner(player, owner, right)
        return SNT.Roles.may(player, owner, right)
    end
    return R
end

local function loadPatch(label)
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    chunk()
end

local stranger = { name = "stranger" }

-- ---- upstream behaviour before the patch (the test model is sane)
local R = installSNT()
assertEq(R.may(stranger, "owner", "dismantle"), false, "model: stranger is refused")

-- ---- installed straight away when SentinelTurrets is already loaded
local printed = {}
local realPrint = print
print = function(s) printed[#printed + 1] = s end
loadPatch("load")
print = realPrint
assertEq(#printed, 1, "one log line")

for _, right in ipairs(RIGHTS) do
    assertEq(SNT.mayOwner(stranger, "owner", right), true, "stranger may " .. right)
    assertEq(R.may(stranger, "owner", right), true, "R.may " .. right)
end
assertEq(R.may(nil, "owner", "turret"), false, "no player: upstream answer (false)")
assertEq(R.may(false, "owner", "turret"), false, "player=false: upstream answer (false)")
assertEq(R.may(stranger, nil, "turret"), true, "unowned stays open")

-- ---- building in a foreign base square is lifted, other refusals stay
assertEq(R.buildAllowed(stranger, 1, 1), true, "other base: allowed")
local ok2, key2 = R.buildAllowed(stranger, 2, 2)
assertEq(ok2, true, "foreign base: allowed")
assertEq(key2, nil, "foreign base: no refusal key")
local ok3, key3 = R.buildAllowed(stranger, 3, 3)
assertEq(ok3, false, "build only inside bases: still refused")
assertEq(key3, "IGUI_SNT_BA_OnlyInside", "refusal key kept")
assertEq(R.buildAllowed(stranger, 0, 0), true, "free ground: allowed")

-- ---- loading twice wraps once (no stacking)
local may1, build1 = R.may, R.buildAllowed
printed = {}
print = function(s) printed[#printed + 1] = s end
loadPatch("reload")
print = realPrint
assertEq(R.may, may1, "may not wrapped twice")
assertEq(R.buildAllowed, build1, "buildAllowed not wrapped twice")

-- ---- SentinelTurrets loads after this mod: installed on the boot / ready events
local handlers = {}
local function ev(name)
    return { Add = function(f) handlers[name] = f end }
end
Events = { OnGameBoot = ev("boot"), OnGameStart = ev("start"), OnServerStarted = ev("server") }
SNT = nil
printed = {}
print = function(s) printed[#printed + 1] = s end
loadPatch("late")
assertTrue(handlers.boot and handlers.start and handlers.server, "hooks registered while SNT is missing")
assertEq(#printed, 0, "nothing logged while SNT is missing")
handlers.server()
assertEq(#printed, 0, "no warning when SentinelTurrets is simply not installed")
R = installSNT()
handlers.boot()
assertEq(R.may(stranger, "owner", "dismantle"), true, "late install on boot")
handlers.start(); handlers.server()
assertEq(#printed, 1, "logged once")

-- ---- upstream layout changed: one warning, nothing broken
installSNT()
SNT.Roles.may = nil
printed = {}
Events = { OnGameBoot = ev("boot"), OnGameStart = ev("start"), OnServerStarted = ev("server") }
loadPatch("layout")
handlers.start(); handlers.server()
print = realPrint
assertEq(#printed, 1, "one warning only")
assertTrue(printed[1]:find("NOT applied", 1, true) ~= nil, "warning text")

_G.next = origNext
io.write("sentinel_open_access OK\n")
