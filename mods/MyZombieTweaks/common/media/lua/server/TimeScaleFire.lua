--[[
MyZombieTweaks - server side: fire fuel.

Vanilla SCampfireSystem:lowerFuelAmount() subtracts one fuel unit from every lit
campfire / BBQ / fireplace on Events.EveryOneMinute, i.e. once per game minute.
This replaces it with a drain of MZTTimeScale.FACTOR units per game minute.
The call is already per game minute, so the factor needs no game-speed term.
]]

require "MZTTimeScale"

local installed = false

local function install()
    if installed then
        return
    end
    if not SCampfireSystem or not SCampfireSystem.lowerFuelAmount then
        print("[MyZombieTweaks] SCampfireSystem not found; fire scaling not installed")
        return
    end
    installed = true

    function SCampfireSystem:lowerFuelAmount()
        local drain = MZTTimeScale.FACTOR
        for i = 1, self:getLuaObjectCount() do
            local luaObject = self:getLuaObjectByIndex(i)
            if luaObject.isLit then
                luaObject.fuelAmt = math.max((luaObject.fuelAmt or 0) - drain, 0)
                luaObject:changeFireLvl()
            end
        end
    end

    print(string.format("[MyZombieTweaks] fire fuel scaling installed: %.4f per game minute", MZTTimeScale.FACTOR))
end

Events.OnServerStarted.Add(install)
