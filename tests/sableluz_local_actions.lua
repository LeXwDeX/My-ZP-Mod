-- The lightsaber mod's timed actions run locally in multiplayer instead of being rejected by the server.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")") end end

local hooks, client = {}, true
Events = { OnGameStart = { Add = function(f) hooks[#hooks + 1] = f end } }
function isServer() return false end
function isClient() return client end

local file = "mods/MyZombieTweaks/common/media/lua/client/MZTSableLuzLocalActions.lua"
assert(loadfile(file))()

local started = 0
local function class()
    local c = { start = function() started = started + 1 return "done" end }
    c.__index = c
    return c
end
for _, name in ipairs(MZTSableLuzLocalActions.ACTIONS) do _G[name] = class() end
local original = SLRepararDroide.start

client = false
hooks[1]()
eq(SLRepararDroide.start, original, "single player is left alone")

client = true
hooks[1]()
local wrapped = SLRepararDroide.start
hooks[1]()
eq(SLRepararDroide.start, wrapped, "wrapped once")

for _, name in ipairs(MZTSableLuzLocalActions.ACTIONS) do
    local flag
    local o = setmetatable({ action = { setCustomRemoteTimedActionSync = function(_, v) flag = v end } }, _G[name])
    eq(o:start(), "done", name .. " keeps its own start")
    eq(flag, true, name .. " does not ask the server")
end
eq(started, #MZTSableLuzLocalActions.ACTIONS, "each started once")

-- a class the mod no longer has is skipped
SLBancoAccion = nil
hooks[1]()

print("OK sableluz_local_actions")
