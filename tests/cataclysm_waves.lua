-- MZTCataclysm (shared) + MZTCataclysmWaves (server): cataclysm waves and strong zombies.
local LUA = "mods/MyZombieTweaks/common/media/lua/"
package.path = LUA .. "shared/?.lua;" .. package.path

local function near(a, b) return math.abs(a - b) < 1e-6 end

-- ---------------------------------------------------------------- fakes
local env

local function newList(items)
    return {
        items = items,
        size = function(self) return #self.items end,
        get = function(self, i) return self.items[i + 1] end,
    }
end

local function newZombie(pid, health, speedType)
    local z = { isZombie = true, pid = pid, health = health or 1.9, speedType = speedType or 3,
                statsCalls = 0, speedCalls = {} }
    function z:getPersistentOutfitID() return self.pid end
    function z:getHealth() return self.health end
    function z:setHealth(h) self.health = h end
    function z:getSpeedType() return self.speedType end
    function z:doZombieSpeed(t) self.speedCalls[#self.speedCalls + 1] = t; self.speedType = t end
    -- 42.23: DoZombieStats does not change strength of a spawned zombie; must not be called.
    function z:DoZombieStats() self.statsCalls = self.statsCalls + 1 end
    return z
end

local function reset(opts)
    opts = opts or {}
    env = {
        hour = 100, ms = 0, transmits = 0, requests = 0,
        lore = { Strength = 2, Toughness = 2 },
        moddata = {},
        events = {},
        spawnCalls = {},
        spawnResult = nil,
        squareObjects = {},
        interval = 120,
        originalMarks = 0,
    }
    _G.MZTCataclysm = nil
    _G.MZTCataclysmWaves = nil
    _G.MZTCataclysmWavesInstalled = nil
    package.loaded["MZTCataclysm"] = nil

    _G.isClient = function() return opts.client == true end
    _G.isServer = function() return opts.client ~= true end
    _G.getGameTime = function() return { getWorldAgeHours = function() return env.hour end } end
    _G.getTimestampMs = function() return env.ms end
    _G.getSandboxOptions = function()
        return { getOptionByName = function(_, name)
            local short = name:match("^ZombieLore%.(.+)$")
            if short and env.lore[short] ~= nil then
                return { getValue = function() return env.lore[short] end,
                         setValue = function(_, v) env.lore[short] = v end }
            end
            return nil
        end }
    end
    _G.SandboxVars = { MyZombieTweaks = opts.vars or {} }
    _G.instanceof = function(o, cls) return cls == "IsoZombie" and type(o) == "table" and o.isZombie == true end
    _G.ModData = {
        getOrCreate = function(key)
            env.moddata[key] = env.moddata[key] or {}
            return env.moddata[key]
        end,
        transmit = function() env.transmits = env.transmits + 1 end,
        request = function() env.requests = env.requests + 1 end,
    }
    _G.getCell = function()
        return { getGridSquare = function()
            return { getMovingObjects = function() return newList(env.squareObjects) end }
        end }
    end
    _G.Events = setmetatable({}, { __index = function(t, name)
        local ev = { Add = function(fn) env.events[name] = env.events[name] or {}; table.insert(env.events[name], fn) end }
        rawset(t, name, ev)
        return ev
    end })
    _G.addZombiesInOutfit = function(...)
        local n = select("#", ...)
        env.spawnCalls[#env.spawnCalls + 1] = { n = n, args = { ... } }
        if env.onSpawn then env.onSpawn() end
        return env.spawnResult
    end

    if opts.noDHE then
        _G.DynamicHordeEvents = nil
        return
    end
    local numbers = { CataclysmMinZombies = 1000, CataclysmMaxZombies = 1000, CataclysmPursuitHours = 12 }
    env.numbers = numbers
    local scheduler = { ModDataKey = "DHE_Sched" }
    -- Fixed mode like DHE_Scheduler.nextFixedHour: previous deadline + interval, past hour.
    scheduler.MarkSuccess = function(eventType, hour)
        local root = ModData.getOrCreate(scheduler.ModDataKey)
        root.events = root.events or {}
        local ev = root.events[eventType] or {}
        root.events[eventType] = ev
        local target = (tonumber(ev.nextHour) or hour) + env.interval
        while target <= hour + 0.0001 do target = target + env.interval end
        ev.nextHour = target
        ev.nextAttemptHour = target
        env.originalMarks = env.originalMarks + 1
        return target
    end
    _G.DynamicHordeEvents = {
        Scheduler = scheduler,
        GetNumber = function(key) return numbers[key] end,
    }
    -- the regular deadline that fires at hour 100
    ModData.getOrCreate("DHE_Sched").events = { cataclysm = { nextHour = 100, nextAttemptHour = 100 } }
end

local function fire(name, ...)
    for _, fn in ipairs(env.events[name] or {}) do fn(...) end
end

local function load(withServer)
    assert(loadfile(LUA .. "shared/MZTCataclysm.lua"))()
    if withServer then assert(loadfile(LUA .. "server/MZTCataclysmWaves.lua"))() end
end

local function schedNext()
    return env.moddata["DHE_Sched"].events.cataclysm.nextHour
end

local function sizeFor(hour)
    env.hour = hour
    local lo = DynamicHordeEvents.GetNumber("CataclysmMinZombies")
    local hi = DynamicHordeEvents.GetNumber("CataclysmMaxZombies")
    assert(lo == hi, "min and max scale the same")
    return lo
end

local function serverReady(opts)
    reset(opts)
    load(true)
    fire("OnServerStarted")
    return DynamicHordeEvents.Scheduler
end

-- 1. Dynamic Horde Events absent: nothing wrapped, no error.
do
    reset({ noDHE = true })
    local before = addZombiesInOutfit
    load(true)
    fire("OnServerStarted")
    assert(addZombiesInOutfit == before, "addZombiesInOutfit must stay untouched without DHE")
end

-- 2. Four waves 400/600/800/1000, two hours apart, then the regular schedule resumes.
do
    local S = serverReady()
    assert(sizeFor(100) == 400, "wave 1 = 40%")
    assert(MZTCataclysm.isActive(), "window opens when the cataclysm size is read")
    assert(S.MarkSuccess("cataclysm", 100) == 102, "wave 2 two hours later")
    assert(schedNext() == 102, "scheduler deadline moved to wave 2")
    assert(MZTCataclysm.getState().resumeHour == 220, "regular next cataclysm kept")
    assert(MZTCataclysm.getState().anchorHour == 100, "deadline that fired kept as anchor")

    assert(sizeFor(102) == 600, "wave 2 = 60%")
    assert(S.MarkSuccess("cataclysm", 102) == 104)
    assert(sizeFor(104) == 800, "wave 3 = 80%")
    assert(S.MarkSuccess("cataclysm", 104) == 106)
    assert(sizeFor(106) == 1000, "wave 4 = 100%")
    assert(S.MarkSuccess("cataclysm", 106) == 220, "after the last wave the regular deadline returns")
    assert(schedNext() == 220, "scheduler deadline restored")
    assert(MZTCataclysm.getState().wave == 0, "wave counter reset")
    assert(env.originalMarks == 1, "DHE MarkSuccess runs once per cataclysm (wave 1)")

    assert(S.MarkSuccess("normal", 106) ~= nil and env.originalMarks == 2, "normal horde passes through")
    assert(sizeFor(220) == 400, "next cataclysm starts with wave 1")
end

-- 3. A wave retried (spawn failed) keeps its size; the counter does not advance.
do
    local S = serverReady()
    sizeFor(100); S.MarkSuccess("cataclysm", 100)
    assert(sizeFor(102) == 600, "wave 2")
    assert(sizeFor(103) == 600, "retry of wave 2 an hour later has the same size")
    assert(S.MarkSuccess("cataclysm", 103) == 105, "wave 3 two hours after the late wave 2")
end

-- 4. Interrupted sequence (wave 2 failed for 10 h): no drift of the fixed hour of day.
do
    local S = serverReady()
    sizeFor(100); S.MarkSuccess("cataclysm", 100)
    assert(schedNext() == 102)
    assert(sizeFor(112) == 400, "expired sequence -> sized as wave 1")
    assert(S.MarkSuccess("cataclysm", 112) == 220, "regular deadline 220 kept (not 102 + 120)")
    assert(schedNext() == 220, "scheduler back on the regular deadline")
    assert(MZTCataclysm.getState().wave == 0 and MZTCataclysm.getState().resumeHour == nil, "sequence cleared")
end

-- 5. Interrupted sequence whose regular deadline already passed: DHE rolls on from the anchor.
do
    local S = serverReady()
    sizeFor(100); S.MarkSuccess("cataclysm", 100)
    sizeFor(230)
    assert(S.MarkSuccess("cataclysm", 230) == 340, "anchor 100 + 2 x 120 (hour of day kept)")
end

-- 6. Waves longer than the regular interval (S3): no back-to-back cataclysm, hour of day kept.
do
    local S = serverReady({ vars = { CataclysmWaveCount = 10, CataclysmWaveIntervalHours = 12 } })
    env.interval = 24
    local h = 100
    sizeFor(h); S.MarkSuccess("cataclysm", h)
    for _ = 2, 9 do h = h + 12; sizeFor(h); S.MarkSuccess("cataclysm", h) end
    h = h + 12
    sizeFor(h)
    local nextHour = S.MarkSuccess("cataclysm", h)
    assert(nextHour > h, "next cataclysm is in the future, got " .. tostring(nextHour) .. " at " .. h)
    assert((nextHour - 100) % 24 == 0, "same hour of day as the anchor, got " .. tostring(nextHour))
end

-- 6b. WaveCount lowered to 1 during a sequence: the current wave closes it, no drift.
do
    local S = serverReady()
    sizeFor(100); S.MarkSuccess("cataclysm", 100)
    SandboxVars.MyZombieTweaks.CataclysmWaveCount = 1
    assert(sizeFor(102) == 1000, "full size with one wave")
    assert(S.MarkSuccess("cataclysm", 102) == 220, "regular deadline 220 kept (not 102 + 120)")
    assert(env.originalMarks == 1, "DHE not asked again from the wave deadline")
    assert(MZTCataclysm.getState().wave == 0, "sequence cleared")
end

-- 7. Window expires after the last wave + pursuit hours; set cleared and transmitted.
do
    serverReady()
    sizeFor(100)
    env.spawnResult = newList({ newZombie(10), newZombie(11) })
    addZombiesInOutfit(1, 2, 0, 1, nil, 50)
    assert(MZTCataclysm.getState().pids[10] == 100, "marked with the spawn hour")
    local untilHour = MZTCataclysm.getState().activeUntil
    assert(near(untilHour, 100 + 3 * 2 + 12 + 1), "window = remaining waves + pursuit + 1, got " .. tostring(untilHour))
    env.hour = untilHour + 0.5
    local t = env.transmits
    for _ = 1, MZTCataclysmWaves.EXPIRY_CHECK_TICKS do fire("OnTick") end
    assert(not MZTCataclysm.isActive(), "window closed after expiry")
    local any = false
    for _ in pairs(MZTCataclysm.getState().pids) do any = true end
    assert(not any, "marked set cleared")
    assert(env.transmits > t, "closing is transmitted")
end

-- 8. WaveCount = 1: DHE unchanged.
do
    local S = serverReady({ vars = { CataclysmWaveCount = 1 } })
    assert(sizeFor(100) == 1000, "no scaling with one wave")
    assert(S.MarkSuccess("cataclysm", 100) == 220, "regular schedule with one wave")
end

-- 9. Spawn wrapper: arguments forwarded exactly (nils kept), result returned, zombies buffed.
do
    serverReady()
    sizeFor(100)
    local z = newZombie(1229, 1.9, 3)       -- 1229 % 100 = 29 < 30 -> sprinter
    local z2 = newZombie(1250, 1.2, 3)      -- 50 -> not sprinter; damaged -> health kept
    env.spawnResult = newList({ z, z2 })
    local r = addZombiesInOutfit(5, 6, 0, 1, nil, 50, false, false, false, false, false, false, 1.0)
    assert(r == env.spawnResult, "result returned")
    local call = env.spawnCalls[#env.spawnCalls]
    assert(call.n == 13 and call.args[5] == nil and call.args[13] == 1.0, "13 args forwarded with nil kept")
    assert(z.statsCalls == 0, "DoZombieStats is not called (strength cannot be changed)")
    assert(near(z.health, 3.8), "fresh health doubled, got " .. tostring(z.health))
    assert(z.speedCalls[1] == 1, "chosen zombie becomes a sprinter")
    assert(near(z2.health, 1.2), "damaged zombie keeps its health")
    assert(#z2.speedCalls == 0, "not chosen -> speed unchanged")
    assert(env.transmits == 0, "no transmit before the throttle tick")
    fire("OnTick")
    assert(env.transmits == 1, "changed set transmitted on tick")
    fire("OnTick")
    assert(env.transmits == 1, "unchanged set not transmitted again")

    -- empty result: only zombies that are new on the spawn square are marked
    local old = newZombie(700)
    local fresh = newZombie(777)
    env.squareObjects = { old, { isZombie = false } }
    env.spawnResult = newList({})
    env.onSpawn = function() env.squareObjects = { old, fresh } end
    addZombiesInOutfit(5, 6, 0, 1, nil, 50)
    env.onSpawn = nil
    assert(MZTCataclysm.getState().pids[777], "fallback marks the new zombie on the spawn square")
    assert(not MZTCataclysm.getState().pids[700], "zombie that was already there is not marked")

    -- outside the window nothing is marked
    MZTCataclysmWaves.closeWindow(MZTCataclysm.getState(), "test")
    local z4 = newZombie(888)
    env.spawnResult = newList({ z4 })
    addZombiesInOutfit(5, 6, 0, 1, nil, 50)
    assert(not MZTCataclysm.getState().pids[888] and near(z4.health, 1.9), "no marking outside the window")
end

-- 10. Strong zombies off: waves still work, nothing marked.
do
    serverReady({ vars = { CataclysmStrongZombies = false } })
    assert(sizeFor(100) == 400, "waves work without strong zombies")
    assert(not MZTCataclysm.isActive(), "no window without strong zombies")
    local z = newZombie(5)
    env.spawnResult = newList({ z })
    addZombiesInOutfit(1, 1, 0, 1)
    assert(near(z.health, 1.9) and #z.speedCalls == 0, "not buffed")
end

-- 11. Health rules.
do
    reset()
    load(false)
    local z = newZombie(1, 2.0)
    assert(MZTCataclysm.applyHealth(z, 1, 100, 200) and near(z.health, 4.0), "fresh -> doubled")
    z.health = 2.0  -- wounded back into the undamaged range
    assert(not MZTCataclysm.applyHealth(z, 1, 100, 200) and near(z.health, 2.0), "same pid never raised twice")
    local late = newZombie(2, 2.0)
    env.hour = 100 + MZTCataclysm.FRESH_HOURS + 0.01
    assert(not MZTCataclysm.applyHealth(late, 2, 100, 200) and near(late.health, 2.0), "not raised long after the spawn")
    env.hour = 100
    env.lore.Toughness = 4
    local r = newZombie(3, 2.0)
    assert(not MZTCataclysm.applyHealth(r, 3, 100, 200) and near(r.health, 2.0), "random toughness untouched")
    env.lore.Toughness = 1
    local t = newZombie(4, 3.6)
    assert(MZTCataclysm.applyHealth(t, 4, 100, 150) and near(t.health, 5.4), "tough range")
    assert(MZTCataclysm.wavePercent(1, 4, 40) == 40 and MZTCataclysm.wavePercent(4, 4, 40) == 100)
    assert(MZTCataclysm.wavePercent(3, 1, 40) == 100, "single wave = 100%")
end

-- 12. Client: state from the server, each zombie buffed once, late set entries picked up,
--     a wounded zombie first seen later is not healed (H2).
do
    reset({ client = true })
    load(false)
    assert(env.events.OnServerStarted == nil, "server file not loaded on a client")
    fire("OnGameStart")
    assert(env.requests == 1, "client requests the state at start")
    local z = newZombie(42, 1.9)
    fire("OnZombieUpdate", z)
    assert(near(z.health, 1.9), "nothing before any state")

    fire("OnReceiveGlobalModData", MZTCataclysm.KEY, { active = true, pids = {} })
    fire("OnZombieUpdate", z)
    assert(near(z.health, 1.9), "not in the set yet")
    fire("OnReceiveGlobalModData", MZTCataclysm.KEY, { active = true, pids = { [42] = 100 } })
    fire("OnZombieUpdate", z)
    assert(near(z.health, 1.9), "recheck waits RECHECK_TICKS")
    for _ = 1, MZTCataclysm.RECHECK_TICKS do fire("OnTick") end
    fire("OnZombieUpdate", z)
    assert(near(z.health, 3.8), "buffed after the set arrived")
    for _ = 1, MZTCataclysm.RECHECK_TICKS * 3 do fire("OnTick"); fire("OnZombieUpdate", z) end
    assert(near(z.health, 3.8), "buffed once per identity")

    -- the same zombie wounded to 2.0, then created as a new object on this client
    local again = newZombie(42, 2.0)
    for _ = 1, MZTCataclysm.RECHECK_TICKS do fire("OnTick") end
    fire("OnZombieUpdate", again)
    assert(near(again.health, 2.0), "wounded zombie seen again is not healed")

    -- another client sees a wounded cataclysm zombie for the first time, an hour later
    MZTCataclysm.getState().pids[43] = 100
    env.hour = 101
    local seenLate = newZombie(43, 2.0)
    for _ = 1, MZTCataclysm.RECHECK_TICKS do fire("OnTick") end
    fire("OnZombieUpdate", seenLate)
    assert(near(seenLate.health, 2.0), "not healed when first seen after the fresh window")

    fire("OnReceiveGlobalModData", MZTCataclysm.KEY, { active = false, pids = {} })
    assert(not MZTCataclysm.isActive(), "inactive after the server closes the window")
end

-- 13. Server file guarded on clients.
do
    reset({ client = true })
    local before = addZombiesInOutfit
    load(true)
    assert(addZombiesInOutfit == before and MZTCataclysmWaves == nil, "server file does nothing on a client")
end

print("CATACLYSM_WAVES_TEST_OK")
