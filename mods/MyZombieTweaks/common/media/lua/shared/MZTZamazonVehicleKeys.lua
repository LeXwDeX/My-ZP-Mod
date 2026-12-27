-- The shop's delivery drones and airdrop crates are vehicles, so the game drops a car key for them near every
-- delivery. Such a key opens nothing: these vehicles get the game's own "never spawn a key" setting.
-- Scripts are loaded before Lua, so this runs once while loading.
for _, name in ipairs({ "ZamazonDrone", "ZamazonAirdropCrate", "ZamazonAirdropCrateLarge", "ZamazonAirdropCrateHuge" }) do
    local script = ScriptManager.instance:getVehicle("Base." .. name)
    if script and not script:neverSpawnKey() then
        script:Load(name, "{ neverSpawnKey = true, }")
    end
end
