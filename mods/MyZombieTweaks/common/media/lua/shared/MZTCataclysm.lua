--[[
MZTCataclysm - stronger zombies during a Dynamic Horde Events cataclysm (shared part).

The server (server/MZTCataclysmWaves.lua) splits a cataclysm into waves and marks
every zombie spawned while the cataclysm is active by its persistent outfit ID,
together with the world hour of the spawn. The set is kept in the global ModData
table KEY and transmitted to all clients.

In B42 multiplayer a zombie is simulated by the client that owns it: that client
sends its health, walk type and speed to the server (NetworkZombiePacker.parseZombie),
the server relays them to the others (NetworkZombieSimulator.parseZombie). A stat
set only on the server would be overwritten by the owner, so this file runs on the
server and on every client and applies the same change to the same zombies:

  - toughness: health is multiplied by HealthPercent. Only right after the spawn
    (FRESH_HOURS after the marked spawn hour) and only while the health is still in
    the undamaged range of the server's Toughness setting, at most once per zombie
    per machine. A wounded zombie that another client sees for the first time later
    is therefore never healed, and a value that already arrived doubled from the
    network is never doubled again.
  - speed: a zombie becomes a sprinter when (persistent outfit ID mod 100) is below
    SprinterPercent; the choice depends only on the ID, so every machine agrees.

Strength is not changed: IsoZombie.DoZombieStats only sets strength while it is
still -1, which is only the case inside the constructor and resetForReuse (42.23
bytecode), and there is no setter, so Lua cannot change it on a spawned zombie.

Each zombie object is checked again every RECHECK_TICKS ticks (objects are pooled
and reused; the set reaches clients a moment after the spawn).
]]

if MZTCataclysm and MZTCataclysm.installed then return MZTCataclysm end

MZTCataclysm = MZTCataclysm or {}
local M = MZTCataclysm

M.KEY = "MyZombieTweaks_Cataclysm"
M.RECHECK_TICKS = 120
-- Health is only raised this long after the spawn (game hours; 0.5 h = 37 s on a
-- 30-minute day). Cataclysm zombies spawn 35+ tiles away, so they are not hit yet.
M.FRESH_HOURS = 0.5

-- Fresh health ranges per ZombieLore.Toughness (IsoZombie.resetForReuse, 42.23):
-- 1 tough 3.5 + [0, 0.3], 2 normal 1.8 + [0, 0.3], 3 fragile 0.5 + [0, 0.3].
-- 4 (random) has no fresh range that tells damaged from undamaged: health is left alone.
M.FRESH_HEALTH = {
    [1] = { 3.49, 3.81 },
    [2] = { 1.79, 2.11 },
    [3] = { 0.49, 0.81 },
}

local DEFAULTS = {
    waveCount = 4,
    waveIntervalHours = 2,
    firstWavePercent = 40,
    strongZombies = true,
    healthPercent = 200,
    sprinterPercent = 30,
}

local function numberOr(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback end
    return value
end

local function clamp(value, lo, hi)
    if value < lo then return lo end
    if value > hi then return hi end
    return value
end

function M.getConfig()
    local vars = SandboxVars and SandboxVars.MyZombieTweaks
    local strong = DEFAULTS.strongZombies
    if vars and type(vars.CataclysmStrongZombies) == "boolean" then strong = vars.CataclysmStrongZombies end
    return {
        waveCount = math.floor(clamp(numberOr(vars and vars.CataclysmWaveCount, DEFAULTS.waveCount), 1, 10)),
        waveIntervalHours = clamp(numberOr(vars and vars.CataclysmWaveIntervalHours, DEFAULTS.waveIntervalHours), 1, 12),
        firstWavePercent = clamp(numberOr(vars and vars.CataclysmFirstWavePercent, DEFAULTS.firstWavePercent), 10, 100),
        strongZombies = strong,
        healthPercent = clamp(numberOr(vars and vars.CataclysmHealthPercent, DEFAULTS.healthPercent), 100, 500),
        sprinterPercent = clamp(numberOr(vars and vars.CataclysmSprinterPercent, DEFAULTS.sprinterPercent), 0, 100),
    }
end

-- Share of the configured cataclysm size for wave `index` of `total`:
-- firstWavePercent for the first wave, rising evenly to 100% for the last one.
function M.wavePercent(index, total, firstPercent)
    total = math.max(1, math.floor(tonumber(total) or 1))
    index = clamp(math.floor(tonumber(index) or 1), 1, total)
    if total == 1 then return 100 end
    return firstPercent + (100 - firstPercent) * (index - 1) / (total - 1)
end

function M.worldHour()
    local hour = 0
    pcall(function() hour = getGameTime():getWorldAgeHours() end)
    return tonumber(hour) or 0
end

-- State: on the server the live ModData table, on a client the last received copy.
-- pids[persistentOutfitID] = world hour of the spawn.
M.state = M.state or nil

function M.getState()
    return M.state
end

function M.isActive()
    local st = M.state
    return type(st) == "table" and st.active == true and type(st.pids) == "table"
end

local function sandboxOption(name)
    local opts = getSandboxOptions and getSandboxOptions()
    if not opts or not opts.getOptionByName then return nil end
    return opts:getOptionByName(name)
end

-- Health raised at most once per persistent outfit ID on this machine.
local healthDone = {}

function M.applyHealth(zombie, pid, spawnHour, healthPercent)
    if healthPercent <= 100 then return false end
    if healthDone[pid] then return false end
    spawnHour = tonumber(spawnHour)
    if not spawnHour or M.worldHour() - spawnHour > M.FRESH_HOURS then return false end
    local toughness = sandboxOption("ZombieLore.Toughness")
    local range = toughness and M.FRESH_HEALTH[toughness:getValue()]
    if not range then return false end
    local h = zombie:getHealth()
    if type(h) ~= "number" or h < range[1] or h > range[2] then return false end
    healthDone[pid] = true
    zombie:setHealth(h * healthPercent / 100)
    return true
end

function M.sprinterChosen(pid, sprinterPercent)
    return (math.abs(math.floor(pid)) % 100) < sprinterPercent
end

function M.applySpeed(zombie, pid, sprinterPercent)
    if not M.sprinterChosen(pid, sprinterPercent) then return false end
    if zombie.getSpeedType and zombie:getSpeedType() == 1 then return false end
    if not zombie.doZombieSpeed then return false end
    pcall(zombie.doZombieSpeed, zombie, 1)
    return true
end

function M.buff(zombie, pid, spawnHour, config)
    config = config or M.getConfig()
    if not config.strongZombies then return false end
    M.applySpeed(zombie, pid, config.sprinterPercent)
    M.applyHealth(zombie, pid, spawnHour, config.healthPercent)
    return true
end

-- Per-object recheck schedule; reset when the cataclysm ends.
local tick = 0
local nextCheck = {}
local checkedPid = {}

function M.resetSeen()
    nextCheck = {}
    checkedPid = {}
    healthDone = {}
end

function M.onTick()
    tick = tick + 1
end

function M.onZombieUpdate(zombie)
    if not M.isActive() then return end
    local due = nextCheck[zombie]
    if due and due > tick then return end
    nextCheck[zombie] = tick + M.RECHECK_TICKS

    local ok, pid = pcall(zombie.getPersistentOutfitID, zombie)
    if not ok or type(pid) ~= "number" or pid == 0 then return end
    -- Already handled under this identity. A zombie that is not in the set yet is
    -- checked again later (the set reaches clients a moment after the spawn).
    if checkedPid[zombie] == pid then return end
    local spawnHour = M.state.pids[pid]
    if spawnHour then
        checkedPid[zombie] = pid
        M.buff(zombie, pid, spawnHour)
    end
end

-- Client: receive the state from the server.
function M.onReceiveGlobalModData(key, data)
    if key ~= M.KEY then return end
    local wasActive = M.isActive()
    if type(data) == "table" then
        M.state = data
    else
        M.state = nil
    end
    if wasActive and not M.isActive() then M.resetSeen() end
end

function M.onClientGameStart()
    if ModData and ModData.request then ModData.request(M.KEY) end
end

M.installed = true

if Events then
    if Events.OnTick then Events.OnTick.Add(M.onTick) end
    if Events.OnZombieUpdate then Events.OnZombieUpdate.Add(M.onZombieUpdate) end
    local client = isClient and isClient()
    if client then
        if Events.OnReceiveGlobalModData then Events.OnReceiveGlobalModData.Add(M.onReceiveGlobalModData) end
        if Events.OnGameStart then Events.OnGameStart.Add(M.onClientGameStart) end
    end
end

return M
