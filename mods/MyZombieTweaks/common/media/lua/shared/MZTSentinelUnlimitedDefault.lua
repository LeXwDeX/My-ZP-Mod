--[[
MZTSentinelUnlimitedDefault - Junkyard Sentinel (Workshop 3810406718, mod id
SentinelTurrets): drone towers and mortars follow the "UnlimitedAmmo" sandbox
option by default.

Turrets read SNT.opt("UnlimitedAmmo") themselves (SNT_Server.lua: rec.unlimited
= cfg.unlimited or ...), so the sandbox option already covers them. Drone
towers and mortars do not: each one has an admin setting "u"
(DR.SETTINGS / MO.SETTINGS, vals {0, 1}, def = 0), and the server code only
checks DR.get(d, "u") == 1 / MO.get(d, "u") == 1 to skip the ammunition
(drone: bullets, pipe bombs, planks and nails; mortar: shells).

DR.get / MO.get return `valid(d.s.u) or def`. This patch wraps both so that a
tower whose "u" was never set (d.s missing, d.s.u missing or invalid, also
after the admin "reset") reads 1 while the sandbox option is true. An explicit
admin choice (0 or 1) is still returned as stored. Nothing else changes: other
keys, the stored data, the admin menu and the sandbox file stay as they are.
The option is read on every call, so it also applies to towers built earlier
and follows the option when it is switched off again.

Lives in shared/ because the server decides about the ammunition and the
mortar client shows "unlimited" through MO.get as well.
]]--

local MARK = "mztUnlimitedDefault"

local function sandboxUnlimited()
    if type(SNT) ~= "table" or type(SNT.opt) ~= "function" then return false end
    local ok, value = pcall(SNT.opt, "UnlimitedAmmo")
    return ok and value == true
end

local function wrap(mod)
    if type(mod) ~= "table" or type(mod.get) ~= "function" or type(mod.valid) ~= "function" then
        return false
    end
    if mod.get == mod[MARK] then return true end
    local original = mod.get
    local function get(d, k)
        if k == "u" and sandboxUnlimited() then
            local s = type(d) == "table" and type(d.s) == "table" and d.s or nil
            if s == nil or mod.valid("u", s.u) == nil then return 1 end
        end
        return original(d, k)
    end
    mod.get = get
    mod[MARK] = get
    return true
end

local logged = {}
local warned = false

local function install()
    if type(SNT) ~= "table" then return false end
    local missing = nil
    for _, name in ipairs({ "Drone", "Mortar" }) do
        if wrap(SNT[name]) then
            if not logged[name] then
                logged[name] = true
                print("[MyZombieTweaks] SentinelTurrets " .. name .. ": ammo-free default follows UnlimitedAmmo")
            end
        else
            missing = missing and (missing .. ", " .. name) or name
        end
    end
    return missing == nil, missing
end

local function onBoot()
    install()
end

-- SentinelTurrets is loaded by now: a module that is still not patchable means
-- the upstream layout changed, so say it once instead of failing silently.
local function onReady()
    local ok, missing = install()
    if not ok and not warned and type(SNT) == "table" then
        warned = true
        print("[MyZombieTweaks] SentinelTurrets ammo-free default NOT applied to: " .. missing)
    end
end

if not install() and Events then
    if Events.OnGameBoot and Events.OnGameBoot.Add then Events.OnGameBoot.Add(onBoot) end
    if Events.OnGameStart and Events.OnGameStart.Add then Events.OnGameStart.Add(onReady) end
    if Events.OnServerStarted and Events.OnServerStarted.Add then Events.OnServerStarted.Add(onReady) end
end
