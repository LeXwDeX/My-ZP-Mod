--[[
MZTAnruisiStreetNames - Chinese street names for AnruisiTown (Workshop 3659676359) on the world map,
the mini-map and in the map search.

The author ships translations in Translate/<lang>/Streets.json, but the engine has no "Streets" category:
Translator only reads its fixed files, and WorldMapStreet.getTranslatedText() passes the raw name to
Translator.getText(), which returns any text without a known prefix unchanged. So the map stays English.

Minidoracat MiniMap (Workshop 3763913359) already translates the display copy of a map's streets from a
name -> UI_ key table given to MinidoracatMiniMapAPI.registerMaps; raw names, navigation and the author's
file are left alone. This file only supplies that table. Texts are in Translate/<CN|CH|EN>/UI.json.

Registered in OnInitWorld: every mod's Lua is loaded by then and no map exists yet. Earlier (before
OnGameBoot) Minidoracat would add a "mod maps" option group for map images we do not have. registerMaps
insists on an image name, so Minidoracat logs "missing AnruisiTown.pyramid.zip" whenever the world map is
opened or the mini-map is rebuilt; nothing else happens.
]]--

if isServer() then return end

local MAP = "AnruisiTown" -- mod id and map folder
local PREFIX = "UI_MZT_Street_"

-- Exact names in the author's streets.xml ("Forest  St" really has two spaces) -> key suffix.
local STREETS = {
    ["Agriculture Boulevard"] = "Agriculture",
    ["Anruisi St"] = "Anruisi",
    ["Arms St"] = "Arms",
    ["ArmyStreet"] = "Army",
    ["Business Road"] = "Business",
    ["Doom St"] = "Doom",
    ["Engineering Road"] = "Engineering",
    ["Fire Protection Boulevard"] = "FireProtection",
    ["Forest  St"] = "Forest",
    ["Forest Trail"] = "ForestTrail",
    ["Fountain Road"] = "Fountain",
    ["Gas Road"] = "Gas",
    ["Gongan Road"] = "Gongan",
    ["Hope Boulevard"] = "Hope",
    ["Lake Road (Under Construction)"] = "Lake",
    ["M16 Trail"] = "M16",
    ["Military Runway 18L/36R"] = "MilitaryRunway",
    ["Military Taxiway A"] = "MilitaryTaxiwayA",
    ["MilitaryStreet"] = "Military",
    ["OathKeepersRoad"] = "OathKeepers",
    ["Office Street"] = "Office",
    ["Pilot Street"] = "Pilot",
    ["Pretty Path"] = "Pretty",
    ["Purple Sky Path"] = "PurpleSky",
    ["Residential St"] = "Residential",
    ["Rose Trail"] = "Rose",
    ["Safety Road"] = "Safety",
    ["Spike Boulevard"] = "Spike",
    ["Warehouse Road"] = "Warehouse",
    ["Wheat Field Road"] = "WheatField",
    ["Woodland Path"] = "WoodlandPath",
    ["Woodland St"] = "Woodland",
}

local function log(message)
    print("[MyZombieTweaks] AnruisiTown street names: " .. message)
end

-- Two packs that both describe one map make Minidoracat drop both, so an existing one wins.
-- Entries for a map mod that is not active are ignored, as Minidoracat does.
local function describedByAnotherPack()
    local core, mods = MinidoracatMiniMapCore, getActivatedMods()
    for _, pack in ipairs(core and core.registeredPacks or {}) do
        for _, entry in ipairs(pack.entries) do
            if entry.mapDir and entry.mapDir:lower() == MAP:lower()
                and (entry.mapMod == nil or mods:contains(entry.mapMod))
                and (entry.streetNames or entry.streetRepairs or entry.streetSupplement) then
                return pack.owner
            end
        end
    end
    return nil
end

local registered = false

local function register()
    if registered or not getActivatedMods():contains(MAP) then return end
    local api = MinidoracatMiniMapAPI
    if not (api and api.registerMaps) then
        log("Minidoracat MiniMap is not available, names stay English")
        return
    end
    registered = true
    local owner = describedByAnotherPack()
    if owner then
        log("left to map pack " .. tostring(owner))
        return
    end
    local names, count = {}, 0
    for name, suffix in pairs(STREETS) do
        names[name] = PREFIX .. suffix
        count = count + 1
    end
    api.registerMaps("MyZombieTweaks", { {
        zip = MAP .. ".pyramid.zip", mapMod = MAP, mapDir = MAP,
        nameKey = "UI_MZT_Map_AnruisiTown", streetNames = names,
    } })
    log(count .. " names registered")
end

Events.OnInitWorld.Add(register)
