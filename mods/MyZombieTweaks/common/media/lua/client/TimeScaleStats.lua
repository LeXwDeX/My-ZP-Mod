--[[
MyZombieTweaks - client side

This file is a thin executor. The server owns the parameters
(ReferenceDayMinutes, GlobalScalePercent, DebugLog). The client requests them
once after the game starts and receives them through a client command. Changing
server parameters therefore does not require recopying the client mod.

The reference day is the day length that represents one human 24-hour day. The
default is 180 minutes (3 real hours). This client file applies that ratio to
the client-local food-healing timer only; nutrition, fire fuel and the
hunger/thirst base constants are handled on the server side.
]]

local DEFAULTS = {
    referenceMinutes = 180,
    globalScale = 1.0,
    debugLog = false,
}

local params = {
    referenceMinutes = DEFAULTS.referenceMinutes,
    globalScale = DEFAULTS.globalScale,
    debugLog = DEFAULTS.debugLog,
    factor = nil,
    received = false,
}

local lastRequest = 0
local lastFoodHealing = {}
local lastLog = 0

local function clampParams(args)
    if type(args) ~= "table" then
        return
    end
    local reference = tonumber(args.referenceMinutes)
    if not reference or reference < 15 then
        reference = DEFAULTS.referenceMinutes
    end
    if reference > 1440 then
        reference = 1440
    end
    local scale = tonumber(args.globalScale)
    if not scale or scale < 0 then
        scale = 0
    end
    if scale > 2 then
        scale = 2
    end
    params.referenceMinutes = reference
    params.globalScale = scale
    params.debugLog = args.debugLog == true
    local factor = tonumber(args.factor)
    if factor and factor >= 0 then
        params.factor = math.min(factor, 1)
    else
        params.factor = nil
    end
    params.received = true
    print(string.format(
        "[MyZombieTweaks] params from server: reference=%dmin scale=%.2f debug=%s factor=%s",
        params.referenceMinutes, params.globalScale, tostring(params.debugLog),
        params.factor and string.format("%.4f", params.factor) or "local"
    ))
end

-- Server -> client commands arrive on OnServerCommand. (OnClientCommand is the
-- server-side event for client -> server commands.)
Events.OnServerCommand.Add(function(module, command, args)
    if module ~= "MyZombieTweaks" then
        return
    end
    if command == "setParams" then
        clampParams(args)
    end
end)

local function requestParams()
    if params.received then
        return
    end
    local now = os.time()
    if now - lastRequest < 10 then
        return
    end
    lastRequest = now
    sendClientCommand("MyZombieTweaks", "requestParams", {})
end

Events.OnGameStart.Add(requestParams)

-- ratio = actual day length / (reference day length * fast-forward multiplier)
-- A 30-minute day with a 180-minute reference gives 1/6: survival stats run at
-- one sixth of vanilla real-time speed, i.e. as if a day were 3 real hours.
local function computeFactor()
    if not params.received then
        return 1.0
    end
    if type(params.factor) == "number" then
        return params.factor
    end
    local gameTime = getGameTime()
    if not gameTime then
        return 1.0
    end
    local minutes = gameTime:getMinutesPerDay()
    local multiplier = gameTime:getMultiplier()
    if not minutes or minutes <= 0 then
        return 1.0
    end
    if not multiplier or multiplier <= 0 then
        multiplier = 1.0
    end
    local factor = minutes / (params.referenceMinutes * multiplier)
    if factor < 0 then
        factor = 0
    end
    factor = factor * params.globalScale
    if factor > 1 then
        factor = 1
    end
    return factor
end

-- Hunger, thirst and fatigue base rates are scaled once in the shared
-- TimeScaleGlobals.lua table; this file only handles the client-local
-- food-healing timer below.
--
-- Vanilla BodyDamage.update() drains healthFromFoodTimer by
-- 1.0 * GameTime.getMultiplier() per update; the Modern Status "Food Healing"
-- timer therefore drains about 4.8x too fast on a 4.8x fast-forward server.
-- Scale only the negative delta so the food-healing buff lasts for the same
-- reference-day duration (30 min day + 180 min reference = 1/6 of vanilla).
local cachedPlayer = nil
local cachedUsername = nil
local function usernameKey(player)
    if player ~= cachedPlayer then
        cachedPlayer = player
        cachedUsername = tostring(player:getUsername())
    end
    return cachedUsername
end

local function adjustFoodHealing(player, factor)
    local bodyDamage = player:getBodyDamage()
    if not bodyDamage then
        return
    end
    local current = bodyDamage:getHealthFromFoodTimer()
    if not current then
        return
    end
    local key = usernameKey(player)
    local previous = lastFoodHealing[key]
    if factor >= 0.999 then
        -- Not scaling now, but keep the baseline current: a stale one would turn
        -- the next drain into a large "delta" and push the timer back up.
        lastFoodHealing[key] = current
        return
    end
    if previous == nil then
        lastFoodHealing[key] = current
        return
    end
    local delta = current - previous
    if delta < 0 then
        local adjusted = previous + delta * factor
        bodyDamage:setHealthFromFoodTimer(adjusted)
        lastFoodHealing[key] = adjusted
    else
        -- A meal refilled the timer; keep the new value as the baseline.
        lastFoodHealing[key] = current
    end
end

local function onPlayerUpdate(player)
    if not player or player ~= getPlayer() then
        return
    end
    if not params.received then
        requestParams()
        return
    end

    -- Every update, not a throttled sample: vanilla drains the timer on each
    -- update, so correcting only every few updates lets the displayed value
    -- fall by the full vanilla drain and jump back (a saw-tooth in the UI).
    -- The work is two Java getters and, only while the timer drains, one setter.
    local factor = computeFactor()
    adjustFoodHealing(player, factor)

    if params.debugLog then
        local now = os.time()
        if now - lastLog >= 60 then
            lastLog = now
            local stats = player:getStats()
            local gameTime = getGameTime()
            local bodyDamage = player:getBodyDamage()
            if stats and gameTime then
                print(string.format(
                    "[MyZombieTweaks] factor=%.4f day=%.1f mult=%.2f hunger=%.2f thirst=%.2f fatigue=%.2f foodHealing=%.0f",
                    factor,
                    gameTime:getMinutesPerDay(),
                    gameTime:getMultiplier(),
                    stats:get(CharacterStat.HUNGER),
                    stats:get(CharacterStat.THIRST),
                    stats:get(CharacterStat.FATIGUE),
                    bodyDamage and bodyDamage:getHealthFromFoodTimer() or -1
                ))
            end
        end
    end
end

local function onPlayerDeath(player)
    if not player then return end
    lastFoodHealing[tostring(player:getUsername())] = nil
end

Events.OnPlayerUpdate.Add(onPlayerUpdate)
Events.OnPlayerDeath.Add(onPlayerDeath)

print("[MyZombieTweaks] client loaded; requesting parameters from server")
