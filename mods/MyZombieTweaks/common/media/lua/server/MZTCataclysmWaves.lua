--[[
MZTCataclysmWaves - Dynamic Horde Events (3716405632) cataclysm in waves.

DHE spawns one cataclysm horde, then DynamicHordeEvents.Server.Update calls
Scheduler.MarkSuccess("cataclysm"), which stores the next deadline in the global
ModData table Scheduler.ModDataKey (events.cataclysm.nextHour / nextAttemptHour).
This file wraps three shared entry points, nothing inside DHE is replaced:

  Scheduler.MarkSuccess  after wave 1 it keeps the deadline that just fired (anchor)
                         and the regular next deadline DHE computed from it (resume),
                         and schedules the next wave WaveIntervalHours later; after the
                         last wave it restores resume. Whenever DHE has to compute the
                         regular deadline itself (resume already passed, or a sequence
                         that was interrupted), the anchor is put back first, so DHE's
                         fixed-hour arithmetic stays on the original hour of day.
                         With WaveCount = 1 DHE is unchanged.
  DynamicHordeEvents.GetNumber
                         "CataclysmMinZombies" / "CataclysmMaxZombies" are scaled for
                         the wave about to spawn: FirstWavePercent for wave 1, rising
                         evenly to 100% for the last wave. The first of these reads
                         (spawnCataclysmHorde, right before it spawns) also opens the
                         active window.
  addZombiesInOutfit     (global, the only spawn call DHE makes on an MP server)
                         while the window is open, every zombie it returns, or that is
                         new on the spawn square when it returns none, is marked by
                         persistent outfit ID with the spawn hour for shared/MZTCataclysm.lua.

The active window lasts until the last wave plus CataclysmPursuitHours plus one
hour, then the marked set is cleared. Every zombie spawned through
addZombiesInOutfit inside the window is marked, also other DHE hordes and other mods.
State lives in global ModData
MZTCataclysm.KEY and is transmitted to clients (at most every TRANSMIT_MS while it
changes). The DHE debug command ForceCataclysm also opens the window and is sized
as the next wave, without advancing the wave counter.
]]

if isClient and isClient() then return end
if MZTCataclysmWavesInstalled then return end
MZTCataclysmWavesInstalled = true

require "MZTCataclysm"

local M = MZTCataclysm
local W = {}
MZTCataclysmWaves = W

W.TRANSMIT_MS = 5000
W.EXPIRY_CHECK_TICKS = 300

local LOG = "[MyZombieTweaks:Cataclysm] "

local worldHour = M.worldHour

local function nowMs()
    local ms = 0
    pcall(function() ms = getTimestampMs() end)
    return tonumber(ms) or 0
end

local function state()
    local st = nil
    if ModData and ModData.getOrCreate then
        pcall(function() st = ModData.getOrCreate(M.KEY) end)
    end
    if type(st) ~= "table" then
        st = W.memoryState or {}
        W.memoryState = st
    end
    if type(st.pids) ~= "table" then st.pids = {} end
    st.wave = tonumber(st.wave) or 0
    M.state = st
    return st
end
W.state = state

local dirty = false
local lastTransmitMs = -W.TRANSMIT_MS

local function transmit(force)
    if not force and not dirty then return end
    local ms = nowMs()
    if not force and ms - lastTransmitMs < W.TRANSMIT_MS then return end
    dirty = false
    lastTransmitMs = ms
    if ModData and ModData.transmit then pcall(ModData.transmit, M.KEY) end
end
W.transmit = transmit

local function pursuitHours()
    local h = 4
    if DynamicHordeEvents and DynamicHordeEvents.GetNumber then
        local ok, v = pcall(DynamicHordeEvents.GetNumber, "CataclysmPursuitHours")
        if ok and tonumber(v) then h = tonumber(v) end
    end
    return math.max(0.25, h)
end

-- A wave counter older than this belongs to an interrupted sequence (waves kept
-- failing, or nobody was online); the next cataclysm closes it.
local function sequenceExpired(st, hour, config)
    if (st.wave or 0) <= 0 then return false end
    local last = tonumber(st.lastWaveHour)
    if not last then return true end
    return hour - last > config.waveIntervalHours * 3 + 2
end

local function upcomingWave(st, hour, config)
    if sequenceExpired(st, hour, config) then return 1 end
    return (st.wave or 0) + 1
end

local function clearSequence(st)
    st.wave = 0
    st.lastWaveHour = nil
    st.resumeHour = nil
    st.anchorHour = nil
end

local function openWindow(st, hour, config, wave)
    local remaining = math.max(0, config.waveCount - wave)
    local untilHour = hour + remaining * config.waveIntervalHours + pursuitHours() + 1
    if not st.active then
        st.active = true
        st.pids = {}
        M.resetSeen()
        dirty = true
        print(LOG .. "window opened at hour " .. string.format("%.2f", hour))
    end
    if not tonumber(st.activeUntil) or untilHour > st.activeUntil then
        st.activeUntil = untilHour
        dirty = true
    end
end

local function closeWindow(st, reason)
    if not st.active then return end
    local count = 0
    for _ in pairs(st.pids) do count = count + 1 end
    st.active = false
    st.activeUntil = nil
    st.pids = {}
    M.resetSeen()
    dirty = true
    transmit(true)
    print(LOG .. "window closed (" .. tostring(reason) .. "), marked zombies " .. tostring(count))
end
W.closeWindow = closeWindow

local function schedulerEvent(scheduler)
    if not (ModData and ModData.getOrCreate and scheduler.ModDataKey) then return nil end
    local root = nil
    pcall(function() root = ModData.getOrCreate(scheduler.ModDataKey) end)
    if type(root) ~= "table" or type(root.events) ~= "table" then return nil end
    local ev = root.events.cataclysm
    if type(ev) ~= "table" then return nil end
    return ev
end

local function setNextHour(scheduler, hour, reason)
    local ev = schedulerEvent(scheduler)
    if not ev then return false end
    ev.nextHour = hour
    ev.nextAttemptHour = hour
    ev.lastScheduleReason = reason
    return true
end

-- Let DHE compute the regular deadline from the original one (fixed hour of day kept).
local function regularFromAnchor(scheduler, original, st, eventType, hour, ...)
    local anchor = tonumber(st.anchorHour)
    if anchor then
        local ev = schedulerEvent(scheduler)
        if ev then ev.nextHour = anchor end
    end
    return original(eventType, hour, ...)
end

-- Count one more marked zombie.
local function mark(zombie, st, config, hour)
    if not zombie then return false end
    local ok, pid = pcall(zombie.getPersistentOutfitID, zombie)
    if not ok or type(pid) ~= "number" or pid == 0 then return false end
    if not st.pids[pid] then
        st.pids[pid] = hour
        dirty = true
    end
    M.buff(zombie, pid, st.pids[pid], config)
    return true
end

local function isZombie(obj)
    if obj == nil then return false end
    if instanceof then return instanceof(obj, "IsoZombie") end
    return type(obj) == "table" and obj.isZombie == true
end

local function zombiesOnSquare(x, y, z)
    local out = {}
    if not getCell then return out end
    local square = nil
    pcall(function() square = getCell():getGridSquare(x, y, z) end)
    local list = square and square.getMovingObjects and square:getMovingObjects()
    if not list then return out end
    for i = 0, list:size() - 1 do
        local obj = list:get(i)
        if isZombie(obj) then out[#out + 1] = obj end
    end
    return out
end
W.zombiesOnSquare = zombiesOnSquare

-- `before`: zombies that stood on the spawn square before the call (not marked).
local function markSpawn(result, x, y, z, before)
    local st = state()
    if not st.active then return 0 end
    local config = M.getConfig()
    if not config.strongZombies then return 0 end
    local hour = worldHour()
    local marked = 0
    if result and result.size and result.get then
        for i = 0, result:size() - 1 do
            if mark(result:get(i), st, config, hour) then marked = marked + 1 end
        end
    end
    if marked == 0 then
        local old = {}
        for _, zb in ipairs(before or {}) do old[zb] = true end
        for _, zb in ipairs(zombiesOnSquare(x, y, z)) do
            if not old[zb] and mark(zb, st, config, hour) then marked = marked + 1 end
        end
    end
    return marked
end
W.markSpawn = markSpawn

function W.install()
    local dhe = DynamicHordeEvents
    local scheduler = type(dhe) == "table" and dhe.Scheduler
    if type(scheduler) ~= "table" or type(scheduler.MarkSuccess) ~= "function"
        or type(dhe.GetNumber) ~= "function" then
        return false
    end
    if scheduler.mztWavesWrapped then return true end
    scheduler.mztWavesWrapped = true

    local originalMarkSuccess = scheduler.MarkSuccess
    scheduler.MarkSuccess = function(eventType, hour, ...)
        if eventType ~= "cataclysm" then
            return originalMarkSuccess(eventType, hour, ...)
        end
        local config = M.getConfig()
        local st = state()
        hour = tonumber(hour) or worldHour()
        local total = config.waveCount

        -- An interrupted sequence: this cataclysm closes it and the regular schedule returns.
        if sequenceExpired(st, hour, config) then
            local resume = tonumber(st.resumeHour)
            local result
            if resume and resume > hour then
                setNextHour(scheduler, resume, "mzt-waves-expired")
                result = resume
            else
                result = regularFromAnchor(scheduler, originalMarkSuccess, st, eventType, hour, ...)
            end
            print(LOG .. "interrupted wave sequence closed; next cataclysm at hour " .. tostring(result))
            clearSequence(st)
            dirty = true
            return result
        end

        local wave = (st.wave or 0) + 1
        if total <= 1 and wave <= 1 then
            clearSequence(st)
            return originalMarkSuccess(eventType, hour, ...)
        end
        local first = wave <= 1
        -- WaveCount lowered during a sequence: this wave is the last one.
        if wave > total then wave = total end

        if first then
            local ev = schedulerEvent(scheduler)
            st.anchorHour = ev and tonumber(ev.nextHour) or nil
            -- DHE computes the regular next cataclysm from the deadline that just fired.
            st.resumeHour = originalMarkSuccess(eventType, hour, ...)
        end

        if wave >= total then
            local resume = tonumber(st.resumeHour)
            local result
            if resume and resume > hour then
                setNextHour(scheduler, resume, "mzt-waves-done")
                result = resume
            else
                -- The waves outlasted the regular interval: DHE rolls on from the anchor.
                result = regularFromAnchor(scheduler, originalMarkSuccess, st, eventType, hour, ...)
            end
            clearSequence(st)
            dirty = true
            print(LOG .. string.format("wave %d/%d done; next cataclysm at hour %s", wave, total, tostring(result)))
            return result
        end

        st.wave = wave
        st.lastWaveHour = hour
        local nextHour = hour + config.waveIntervalHours
        setNextHour(scheduler, nextHour, "mzt-wave")
        dirty = true
        print(LOG .. string.format("wave %d/%d done; wave %d at hour %.2f", wave, total, wave + 1, nextHour))
        return nextHour
    end

    local originalGetNumber = dhe.GetNumber
    dhe.GetNumber = function(key, ...)
        local value = originalGetNumber(key, ...)
        if key ~= "CataclysmMinZombies" and key ~= "CataclysmMaxZombies" then return value end
        local n = tonumber(value)
        if not n then return value end
        local config = M.getConfig()
        local st = state()
        local hour = worldHour()
        local wave = upcomingWave(st, hour, config)
        -- spawnCataclysmHorde reads the size right before it spawns.
        if key == "CataclysmMinZombies" and config.strongZombies then
            openWindow(st, hour, config, wave)
        end
        if config.waveCount <= 1 then return value end
        local pct = M.wavePercent(wave, config.waveCount, config.firstWavePercent)
        return math.max(1, math.floor(n * pct / 100 + 0.5))
    end

    if type(addZombiesInOutfit) == "function" and not W.originalAddZombiesInOutfit then
        local originalAdd = addZombiesInOutfit
        W.originalAddZombiesInOutfit = originalAdd
        addZombiesInOutfit = function(...)
            local n = select("#", ...)
            local args = { ... }
            local st = M.state
            local active = st and st.active
            local before = nil
            if active then
                local ok, list = pcall(zombiesOnSquare, args[1], args[2], args[3])
                if ok then before = list end
            end
            local result = originalAdd(unpack(args, 1, n))
            if active then
                local ok, err = pcall(markSpawn, result, args[1], args[2], args[3], before)
                if not ok then print(LOG .. "mark failed: " .. tostring(err)) end
            end
            return result
        end
    end

    local config = M.getConfig()
    print(LOG .. string.format(
        "installed: waves %d, every %s h, first wave %d%%, strong zombies %s (health %d%%, sprinters %d%%)",
        config.waveCount, tostring(config.waveIntervalHours), config.firstWavePercent,
        tostring(config.strongZombies), config.healthPercent, config.sprinterPercent))
    return true
end

local tickCount = 0
function W.onTick()
    tickCount = tickCount + 1
    local st = M.state
    if not st then return end
    if tickCount % W.EXPIRY_CHECK_TICKS == 0 and st.active then
        local untilHour = tonumber(st.activeUntil)
        if not untilHour or worldHour() > untilHour then closeWindow(st, "expired") end
    end
    transmit(false)
end

local function onStart()
    state()
    if not W.install() then
        print(LOG .. "Dynamic Horde Events not loaded; skipped")
        return
    end
    local st = M.state
    if st.active then
        local untilHour = tonumber(st.activeUntil)
        if not untilHour or worldHour() > untilHour then closeWindow(st, "expired at start") end
    end
end
W.onStart = onStart

if Events then
    if Events.OnServerStarted then Events.OnServerStarted.Add(onStart) end
    if Events.OnGameStart and not (isServer and isServer()) then Events.OnGameStart.Add(onStart) end
    if Events.OnTick then Events.OnTick.Add(W.onTick) end
end
