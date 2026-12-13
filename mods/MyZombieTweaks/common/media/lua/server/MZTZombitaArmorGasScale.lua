--[[
    MyZombieTweaks 0.3.22 - Zombita Armor extra fuel burn scale.

    Zombita Armor (workshop 3815663564) wraps Vehicles.Update.GasTank and burns
    extra fuel for every installed armor piece, air scoop, bullbar and plow
    (ZArmor_Server.lua extraGas, summing entry.gasUsage). That extra burn does
    not use SandboxVars.CarGasConsumption, so on this server, where the vanilla
    consumption is tuned far below 1.0, an armored vehicle burns almost only the
    armor part.

    ZArmor.entry() returns a cached copy of an armor entry with the sandbox
    values already applied (protection*GasUsage / div). This file wraps it and
    scales that copy's gasUsage once, so the result is
    "sandbox value x GAS_USAGE_SCALE". The scale is applied per cached copy
    (flagged on the copy); ZArmor.clearCache() makes a new copy, which is scaled
    again. Nothing else on the entry changes.

    Only gasUsage is read by the extra burn (ZArmor_Server.lua:570); the client
    UI does not use it. The file lives under server/ so it only runs on the
    server/SP side and does nothing when Zombita Armor is not loaded.
]]

if MZTZombitaArmorGasScaleInstalled then return end
MZTZombitaArmorGasScaleInstalled = true

local GAS_USAGE_SCALE = 0.1

pcall(require, "ZArmor_Core")

if type(ZArmor) ~= "table" or type(ZArmor.entry) ~= "function" then
    print("[MyZombieTweaks] Zombita Armor gas scale skipped: ZArmor.entry not found")
    return
end

local originalEntry = ZArmor.entry

function ZArmor.entry(vehicle, partId, model)
    local e = originalEntry(vehicle, partId, model)
    if type(e) == "table" and not e.mztGasScaled then
        e.mztGasScaled = true
        if type(e.gasUsage) == "number" then
            e.gasUsage = e.gasUsage * GAS_USAGE_SCALE
        end
    end
    return e
end

print(string.format(
    "[MyZombieTweaks] Zombita Armor extra fuel burn scaled to %.0f%% installed",
    GAS_USAGE_SCALE * 100
))
