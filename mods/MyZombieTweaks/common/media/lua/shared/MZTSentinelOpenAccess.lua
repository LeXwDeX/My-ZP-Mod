--[[
MZTSentinelOpenAccess - Junkyard Sentinel (Workshop 3810406718, mod id
SentinelTurrets): every player may use every turret, gate, fence, tower and
sensor object, whoever owns it. For a server of friends.

Upstream decides "may this player do <right> on something of <owner>?" in one
place, SNT.Roles.may(player, owner, right) (shared/SNT/SNT_Roles.lua). Every
caller - SNT.mayOwner, SNT.canControl, F.mayUse, S.mayUse, W.mayUse, the
server handlers and the client menus - goes through it, so the rights
(gate, gateset, turret, turretset, ammo, repair, rename, build, dismantle, see,
netedit, netalarm) are all opened by wrapping that one function. The sandbox
option SNT.ControlAccess only reaches turret, turretset and ammo.

SNT.Roles.buildAllowed refuses to build inside another player's base square.
Only that refusal is lifted; the other rules (for example "build only inside
bases") stay as the sandbox sets them.

Not changed: inviting players and editing the group table (owner / admin only),
ownership of what a player builds, the per-player turret limit.

Lives in shared/ because the server decides and the client menus mirror it.
Set OPEN to false to give the upstream rules back.
]]--

local OPEN = true

local MARK_MAY = "mztOpenMay"
local MARK_BUILD = "mztOpenBuild"

local FOREIGN_BASE = {
    IGUI_SNT_BA_OtherBase = true,
    IGUI_SNT_BA_ForeignBase = true,
}

local function wrapMay(roles)
    if type(roles.may) ~= "function" then return false end
    if roles.may == roles[MARK_MAY] then return true end
    local original = roles.may
    local function may(player, owner, right)
        if OPEN and player ~= nil and player ~= false then return true end
        return original(player, owner, right)
    end
    roles.may = may
    roles[MARK_MAY] = may
    return true
end

local function wrapBuild(roles)
    if type(roles.buildAllowed) ~= "function" then return false end
    if roles.buildAllowed == roles[MARK_BUILD] then return true end
    local original = roles.buildAllowed
    local function buildAllowed(player, x, y)
        local allowed, key, who = original(player, x, y)
        if OPEN and allowed == false and FOREIGN_BASE[key] then return true end
        return allowed, key, who
    end
    roles.buildAllowed = buildAllowed
    roles[MARK_BUILD] = buildAllowed
    return true
end

local logged = false
local warned = false

local function install()
    local roles = type(SNT) == "table" and SNT.Roles or nil
    if type(roles) ~= "table" then return false end
    local mayOk = wrapMay(roles)
    local buildOk = wrapBuild(roles)
    if mayOk and buildOk then
        if not logged then
            logged = true
            print("[MyZombieTweaks] SentinelTurrets: open access for all players (SNT.Roles.may, buildAllowed)")
        end
        return true
    end
    return false
end

local function onBoot()
    install()
end

-- SentinelTurrets is loaded by now: a Roles table that is still not patchable
-- means the upstream layout changed, so say it once instead of failing silently.
local function onReady()
    if not install() and not warned and type(SNT) == "table" then
        warned = true
        print("[MyZombieTweaks] SentinelTurrets open access NOT applied (SNT.Roles.may / buildAllowed missing)")
    end
end

if not install() and Events then
    if Events.OnGameBoot and Events.OnGameBoot.Add then Events.OnGameBoot.Add(onBoot) end
    if Events.OnGameStart and Events.OnGameStart.Add then Events.OnGameStart.Add(onReady) end
    if Events.OnServerStarted and Events.OnServerStarted.Add then Events.OnServerStarted.Add(onReady) end
end
