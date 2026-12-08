require "MZTCombatTuning"

local installed = false
local lastScan = 0

local function applyLocal(player)
    if not player or player:isDead() then return end
    local weapon = player:getPrimaryHandItem()
    if weapon then
        MZTCombatTuning.applyWeapon(weapon, "client")
    end
end

local function onEquipPrimary(player, item)
    if player and player == getPlayer() and item then
        MZTCombatTuning.applyWeapon(item, "client")
    end
end

local function onPlayerUpdate(player)
    if not player or player ~= getPlayer() then return end
    local now = getTimestampMs()
    if now - lastScan < 1000 then return end
    lastScan = now
    applyLocal(player)
end

local function onGameStart()
    MZTCombatTuning.enforceSuppressorNoWear()
    applyLocal(getPlayer())

    if not installed then
        installed = true
        Events.OnEquipPrimary.Add(onEquipPrimary)
        Events.OnPlayerUpdate.Add(onPlayerUpdate)
        print("[MyZombieTweaks:Combat] client tuning active (" .. MZTCombatTuning.VERSION .. ")")
    end

    if MZTAmmoHUD and MZTAmmoHUD.install then
        MZTAmmoHUD.install()
    end
end

Events.OnGameStart.Add(onGameStart)
