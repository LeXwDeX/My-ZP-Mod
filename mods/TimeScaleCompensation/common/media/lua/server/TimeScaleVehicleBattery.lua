--[[
    TimeScaleCompensation 0.1.41 - vehicle alternator charging boost.

    Vanilla Build 42.22.2 charges a running vehicle battery by
    0.001 usedDelta per game minute in Vehicles.Update.Battery
    (media/lua/server/Vehicles/Vehicles.lua:505-521).

    This wrapper keeps the vanilla update (including Build42ConsoleFixes'
    accessory-load reduction and any vehicle mod's earlier wrapper) and adds
    two extra "vanilla rate" units while the engine is running. The nominal
    total is 3x the vanilla rate; an earlier wrapper can still reduce the
    native part when accessories are running, while the extra units are
    preserved. Electrical accessories still consume their own power and are
    not disabled.

    The file lives under server/ so it only runs on the server/SP side. In MP,
    the server is authoritative and transmits the resulting battery delta.
]]

if TimeScaleVehicleBatteryInstalled then return end
TimeScaleVehicleBatteryInstalled = true

local VANILLA_CHARGE_PER_GAME_MINUTE = 0.001
local ALTERNATOR_MULTIPLIER = 3.0
local EXTRA_CHARGE_PER_GAME_MINUTE =
    VANILLA_CHARGE_PER_GAME_MINUTE * (ALTERNATOR_MULTIPLIER - 1.0)

local originalBatteryUpdate = Vehicles and Vehicles.Update and Vehicles.Update.Battery
if type(originalBatteryUpdate) ~= "function" then
    print("[TimeScaleCompensation] vehicle battery patch skipped: Vehicles.Update.Battery not found")
    return
end

local function addAlternatorCharge(vehicle, part, elapsedMinutes)
    if isClient() then return end
    if not vehicle or not part then return end
    if type(elapsedMinutes) ~= "number" or elapsedMinutes <= 0 then return end
    if not vehicle:isEngineRunning() then return end

    local item = part:getInventoryItem()
    if not item then return end

    local before = item:getCurrentUsesFloat()
    if type(before) ~= "number" or before >= 1.0 then return end

    local after = math.min(before + elapsedMinutes * EXTRA_CHARGE_PER_GAME_MINUTE, 1.0)
    if after <= before then return end

    item:setUsedDelta(after)
    if isServer() then
        vehicle:transmitPartUsedDelta(part)
    end
end

function Vehicles.Update.Battery(vehicle, part, elapsedMinutes)
    originalBatteryUpdate(vehicle, part, elapsedMinutes)
    addAlternatorCharge(vehicle, part, elapsedMinutes)
end

print(string.format(
    "[TimeScaleCompensation] alternator charging multiplier %.1fx installed",
    ALTERNATOR_MULTIPLIER
))