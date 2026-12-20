--[[
TimeScaleWaterPumpFix - server-side balance for the WaterPipes mod.

WaterPipes consumes pump filter and efficiency per game minute. Both values are
scaled by MZTTimeScale.FACTOR, the same factor as every other time-scaled
consumable, and then capped at MAX_LOSS per game minute, so the pump always wears
(never 0, as long as the sandbox value is above 0) but never quickly. Applied
once at server start, in memory only; the sandbox file is not rewritten.

Safe when WaterPipes is absent: the Plumbing table is simply missing.
]]--

require "MZTTimeScale"

local MAX_LOSS = 0.01
local installed = false

local function applyPumpBalance()
    if installed then return end

    local plumbing = SandboxVars and SandboxVars.Plumbing
    if type(plumbing) ~= "table" then
        print("[MyZombieTweaks:WaterPump] WaterPipes/Plumbing not loaded; skipped")
        return
    end

    for _, key in ipairs({ "PumpFilterUsage", "PumpEfficiencyLoss" }) do
        local old = tonumber(plumbing[key])
        if old then
            plumbing[key] = math.min(old * MZTTimeScale.FACTOR, MAX_LOSS)
            print(string.format(
                "[MyZombieTweaks:WaterPump] %s: %.8f -> %.8f (x%.4f, cap %.2f)",
                key, old, plumbing[key], MZTTimeScale.FACTOR, MAX_LOSS
            ))
        end
    end

    installed = true
end

Events.OnServerStarted.Add(applyPumpBalance)
