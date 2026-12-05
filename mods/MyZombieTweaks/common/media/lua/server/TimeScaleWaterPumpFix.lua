--[[
TimeScaleWaterPumpFix - server-side balance for the WaterPipes mod.

WaterPipes consumes pump filter and efficiency per game minute. This
server runs a 30-minute day against a 180-minute reference day, so the
generator fuel setting was reduced from 0.01 to 0.0016667 (1/6) when the
reference-day profile was applied. The pump still used its default rates,
so it aged and consumed charcoal about six times faster than the rest of
the time-scaled world.

Scale the two pump consumption values by the same ratio the generator
uses relative to its pre-reference-day value. The scaling is applied once
at server start, in memory only; the sandbox file is not rewritten.

Safe when WaterPipes is absent: the Plumbing table is simply missing.
]]--

local GENERATOR_REFERENCE = 0.01
local installed = false

local function applyPumpBalance()
    if installed then return end

    local plumbing = SandboxVars and SandboxVars.Plumbing
    if type(plumbing) ~= "table" then
        print("[MyZombieTweaks:WaterPump] WaterPipes/Plumbing not loaded; skipped")
        return
    end

    local generator = tonumber(SandboxVars.GeneratorFuelConsumption)
    if not generator then
        generator = GENERATOR_REFERENCE
    end

    local ratio = generator / GENERATOR_REFERENCE
    if ratio < 0 then ratio = 0 end
    if ratio > 1 then ratio = 1 end

    for _, key in ipairs({ "PumpFilterUsage", "PumpEfficiencyLoss" }) do
        local old = tonumber(plumbing[key])
        if old then
            plumbing[key] = old * ratio
            print(string.format(
                "[MyZombieTweaks:WaterPump] %s: %.8f -> %.8f (generator ratio %.6f)",
                key, old, plumbing[key], ratio
            ))
        end
    end

    installed = true
end

Events.OnServerStarted.Add(applyPumpBalance)