require "MZTCombatTuning"

local installed = false
local lastScan = 0

local function scanPlayers()
    local now = getTimestampMs()
    if now - lastScan < 1000 then return end
    lastScan = now

    if not getOnlinePlayers then return end
    local players = getOnlinePlayers()
    if not players then return end
    for i = 0, players:size() - 1 do
        local player = players:get(i)
        if player and not player:isDead() then
            local weapon = player:getPrimaryHandItem()
            if weapon then
                MZTCombatTuning.applyWeapon(weapon, "server")
            end
        end
    end
end

local function onServerStarted()
    MZTCombatTuning.enforceSuppressorNoWear()
    if not installed then
        installed = true
        Events.OnTick.Add(scanPlayers)
        print("[MyZombieTweaks:Combat] server tuning active (" .. MZTCombatTuning.VERSION .. ")")
    end
end

Events.OnServerStarted.Add(onServerStarted)
