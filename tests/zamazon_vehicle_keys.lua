-- MZTZamazonVehicleKeys: the shop's drones and crates never spawn a car key; a script that says so already, or is
-- missing, is left alone.
local function vehicle(never)
    return { never = never, loads = 0, neverSpawnKey = function(self) return self.never end,
        Load = function(self, name, body)
            self.loads, self.name = self.loads + 1, name
            self.never = body:find("neverSpawnKey = true") ~= nil
        end }
end
local all = { ["Base.ZamazonDrone"] = vehicle(false), ["Base.ZamazonAirdropCrate"] = vehicle(false), ["Base.ZamazonAirdropCrateLarge"] = vehicle(true) }
ScriptManager = { instance = { getVehicle = function(_, name) return all[name] end } }
dofile("mods/MyZombieTweaks/common/media/lua/shared/MZTZamazonVehicleKeys.lua")
for name, v in pairs(all) do assert(v.never, name) end
assert(all["Base.ZamazonDrone"].name == "ZamazonDrone" and all["Base.ZamazonDrone"].loads == 1)
assert(all["Base.ZamazonAirdropCrateLarge"].loads == 0, "left alone")
print("zamazon_vehicle_keys OK")
