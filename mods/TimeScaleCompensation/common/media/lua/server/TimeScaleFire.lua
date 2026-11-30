--[[
TimeScaleCompensation - server side

The server owns the parameters (ReferenceDayMinutes, GlobalScalePercent,
DebugLog) and sends them to each client that asks for them. The client is a thin
executor, so changing these server-side values does not require recopying the
client mod.

Vanilla SCampfireSystem:lowerFuelAmount() subtracts one fuel unit from every lit
campfire/BBQ/fireplace on Events.EveryOneMinute, i.e. once per *game* minute.
With a 30-minute day that is six times more real-time fuel use than with a
3-hour reference day. This file replaces the method with a fractional drain
computed from the same reference-day ratio.

This file only touches the campfire system. Hunger/thirst/fatigue are handled by
the client-side part of the mod, because those stats are simulated on the client.
]]

local DEFAULTS = {
    ReferenceDayMinutes = 180,
    GlobalScalePercent = 100,
    DebugLog = false,
}

local params = {
    referenceMinutes = DEFAULTS.ReferenceDayMinutes,
    globalScale = DEFAULTS.GlobalScalePercent / 100,
    debugLog = DEFAULTS.DebugLog,
}

local installed = false
local lastLog = 0
local lastNutrition = {}
local lastNutritionLog = 0

local function getSection()
    if SandboxVars and SandboxVars.TimeScaleCompensation then
        return SandboxVars.TimeScaleCompensation
    end
    return nil
end

local function getInteger(section, name, default)
    local value = section and section[name] or default
    if type(value) ~= "number" then
        value = default
    end
    return math.floor(value + 0.5)
end

-- Re-read the server-owned sandbox values. Called at server start and on every
-- client parameter request, so an admin change is picked up by the next
-- requesting client without touching the client mod.
local function readParams()
    local section = getSection()
    local reference = getInteger(section, "ReferenceDayMinutes", DEFAULTS.ReferenceDayMinutes)
    if reference < 15 then
        reference = 15
    end
    if reference > 1440 then
        reference = 1440
    end
    local scale = getInteger(section, "GlobalScalePercent", DEFAULTS.GlobalScalePercent) / 100
    if scale < 0 then
        scale = 0
    end
    if scale > 2 then
        scale = 2
    end
    params.referenceMinutes = reference
    params.globalScale = scale
    params.debugLog = section and section.DebugLog == true or DEFAULTS.DebugLog
end

local computeFactor

local function sendParams(player)
    readParams()
    -- Server -> client must use sendServerCommand; sendClientCommand is the
    -- client -> server direction and never reaches the client.
    sendServerCommand(player, "TimeScaleCompensation", "setParams", {
        referenceMinutes = params.referenceMinutes,
        globalScale = params.globalScale,
        debugLog = params.debugLog,
        factor = computeFactor(),
    })
end

-- ratio = actual day length / (reference day length * fast-forward multiplier)
-- A 30-minute day with a 180-minute reference gives 1/6: fire fuel burns at one
-- sixth of vanilla real-time speed, i.e. as if a day were 3 real hours.
computeFactor = function()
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

local function logStatus(factor)
    if not params.debugLog or not SCampfireSystem or not SCampfireSystem.instance then
        return
    end
    local now = os.time()
    if now - lastLog < 60 then
        return
    end
    lastLog = now
    local gameTime = getGameTime()
    local system = SCampfireSystem.instance
    local lit = 0
    local fuel = 0
    for i = 1, system:getLuaObjectCount() do
        local object = system:getLuaObjectByIndex(i)
        if object.isLit then
            lit = lit + 1
            fuel = fuel + (object.fuelAmt or 0)
        end
    end
    print(string.format(
        "[TimeScaleCompensation] fire factor=%.4f day=%.1f mult=%.2f lit=%d totalFuel=%.2f",
        factor,
        gameTime and gameTime:getMinutesPerDay() or -1,
        gameTime and gameTime:getMultiplier() or -1,
        lit, fuel
    ))
end

-- Nutrition is simulated on the server in multiplayer: Nutrition.update only
-- decreases calories, carbohydrates, lipids and proteins when GameClient.client
-- is false. Scale the negative delta of every field by the same reference-day
-- factor; eating or admin edits (positive changes) are not reduced.
local function adjustNutrition(player, factor)
    if not player or player:isDead() then
        return
    end
    local nutrition = player:getNutrition()
    if not nutrition then
        return
    end
    local name = tostring(player:getUsername())

    local function scale(field, current, setter)
        local key = name .. ":" .. field
        local previous = lastNutrition[key]
        if previous == nil then
            lastNutrition[key] = current
            return
        end
        local delta = current - previous
        if delta < 0 and factor < 0.999 then
            local adjusted = previous + delta * factor
            setter(adjusted)
            lastNutrition[key] = adjusted
        else
            -- Eating, drinking, admin edits, or factor 1.0:
            -- keep the new value as the baseline.
            lastNutrition[key] = current
        end
    end

    scale("calories", nutrition:getCalories(), function(value) nutrition:setCalories(value) end)
    scale("carbohydrates", nutrition:getCarbohydrates(), function(value) nutrition:setCarbohydrates(value) end)
    scale("lipids", nutrition:getLipids(), function(value) nutrition:setLipids(value) end)
    scale("proteins", nutrition:getProteins(), function(value) nutrition:setProteins(value) end)
end

-- Hunger, thirst and fatigue are scaled by the server-only ZomboidGlobals
-- constants in media/lua/shared/TimeScaleGlobals.lua. Do not add a second
-- per-update adjustment here: the server-side OnPlayerUpdate event is
-- client-only and never fires for remote players.

local function logNutrition()
    if not params.debugLog then
        return
    end
    local now = os.time()
    if now - lastNutritionLog < 60 then
        return
    end
    lastNutritionLog = now
    local players = getOnlinePlayers()
    if not players then
        return
    end
    for i = 0, players:size() - 1 do
        local player = players:get(i)
        if player then
            local nutrition = player:getNutrition()
            local stats = player:getStats()
            if nutrition then
                print(string.format(
                    "[TimeScaleCompensation] needs user=%s hunger=%.4f thirst=%.4f fatigue=%.4f | nutrition user=%s protein=%.4f calories=%.2f carbs=%.2f lipids=%.2f",
                    tostring(player:getUsername()),
                    stats and stats:get(CharacterStat.HUNGER) or -1,
                    stats and stats:get(CharacterStat.THIRST) or -1,
                    stats and stats:get(CharacterStat.FATIGUE) or -1,
                    tostring(player:getUsername()),
                    nutrition:getProteins(),
                    nutrition:getCalories(),
                    nutrition:getCarbohydrates(),
                    nutrition:getLipids()
                ))
            end
        end
    end
end

local function install()
    if installed then
        return
    end
    if not SCampfireSystem or not SCampfireSystem.lowerFuelAmount then
        print("[TimeScaleCompensation] SCampfireSystem not found; fire compensation not installed")
        return
    end

    -- SandboxVars is only guaranteed to be populated after the server has
    -- loaded the sandbox options, so read it here (OnServerStarted) rather than
    -- at file load time.
    readParams()
    installed = true

    function SCampfireSystem:lowerFuelAmount()
        local factor = computeFactor()
        if factor <= 0 then
            return
        end
        for i = 1, self:getLuaObjectCount() do
            local luaObject = self:getLuaObjectByIndex(i)
            if luaObject.isLit then
                local current = luaObject.fuelAmt or 0
                luaObject.fuelAmt = math.max(current - factor, 0)
                luaObject:changeFireLvl()
            end
        end
        logStatus(factor)
    end

    print(string.format(
        "[TimeScaleCompensation] fire compensation installed: reference=%dmin scale=%.2f debug=%s",
        params.referenceMinutes, params.globalScale, tostring(params.debugLog)
    ))

    -- Nutrition.update() runs inside IsoPlayer.update() before the
    -- OnPlayerUpdate event. Adjusting from OnTick ran before that update, so the
    -- game immediately subtracted the full delta again. Use OnPlayerUpdate so
    -- the scaled value is the one that survives the frame.
    Events.OnPlayerUpdate.Add(function(player)
        if player then
            adjustNutrition(player, computeFactor())
        end
    end)

    Events.OnTick.Add(function()
        logNutrition()
    end)

    Events.OnPlayerDeath.Add(function(player)
        if player then
            local prefix = tostring(player:getUsername()) .. ":"
            for key, _ in pairs(lastNutrition) do
                if string.sub(key, 1, #prefix) == prefix then
                    lastNutrition[key] = nil
                end
            end
        end
    end)
end

Events.OnServerStarted.Add(install)

Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= "TimeScaleCompensation" then
        return
    end
    if command == "requestParams" and player then
        sendParams(player)
        print(string.format(
            "[TimeScaleCompensation] sent params to %s: reference=%dmin scale=%.2f debug=%s",
            tostring(player:getUsername()),
            params.referenceMinutes, params.globalScale, tostring(params.debugLog)
        ))
    end
end)
