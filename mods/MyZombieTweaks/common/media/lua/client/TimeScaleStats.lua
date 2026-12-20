--[[
MyZombieTweaks - client side: Food Healing timer.

Vanilla BodyDamage.update() drains healthFromFoodTimer by
1.0 * GameTime.getMultiplier() per update, so it runs on game time. Each update
the drain is multiplied by MZTTimeScale.FACTOR, the same factor as hunger and
thirst, so the Food Healing buff lasts SLOW times longer. Eating (the timer
rising) is never reduced.

Correcting on every update matters: a throttled sample lets the displayed
value fall by the full vanilla drain and jump back (a saw-tooth in the UI).
]]

require "MZTTimeScale"

local baseline = nil

local function adjustFoodHealing(player)
    local bodyDamage = player:getBodyDamage()
    if not bodyDamage then
        return
    end
    local current = bodyDamage:getHealthFromFoodTimer()
    if not current then
        return
    end
    local previous = baseline
    if previous ~= nil and current < previous then
        current = previous + (current - previous) * MZTTimeScale.FACTOR
        bodyDamage:setHealthFromFoodTimer(current)
    end
    baseline = current
end

local function onPlayerUpdate(player)
    if player and player == getPlayer() then
        adjustFoodHealing(player)
    end
end

local function reset()
    baseline = nil
end

Events.OnPlayerUpdate.Add(onPlayerUpdate)
Events.OnPlayerDeath.Add(reset)
Events.OnGameStart.Add(reset)

print(string.format("[MyZombieTweaks] food healing scaling loaded: x%.4f", MZTTimeScale.FACTOR))
