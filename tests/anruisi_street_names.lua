-- MZTAnruisiStreetNames: AnruisiTown street names go to Minidoracat MiniMap's street name table.
-- Usage: lua5.1 tests/anruisi_street_names.lua [dir]
--   dir may hold the real workshop files streets.xml (AnruisiTown), MinidoracatMiniMap.lua and
--   MinidoracatMiniMap_StreetData.lua; the real validators and the real street list are then used.

local ROOT = "mods/MyZombieTweaks/common/media/lua/"
local PATCH = ROOT .. "client/MZTAnruisiStreetNames.lua"
local dir = arg and arg[1]

local function check(cond, msg) if not cond then error("ASSERTION FAILED: " .. msg, 2) end end
local function eq(a, b, msg)
    if a ~= b then error("ASSERTION FAILED: " .. msg .. " (expected " .. tostring(b) .. ", got " .. tostring(a) .. ")", 2) end
end
local function read(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return (s:gsub("\r\n", "\n"))
end
local function section(source, name)
    local _, from = source:find("-- test:" .. name .. ":start", 1, true)
    local to = source:find("-- test:" .. name .. ":end", 1, true)
    check(from and to, "marker " .. name .. " is gone from the workshop file; check MZTAnruisiStreetNames against it")
    return source:sub(source:find("\n", from, true), to - 1)
end

local texts = {}
for _, lang in ipairs({ "CN", "CH", "EN" }) do
    local t = {}
    for key, value in read(ROOT .. "shared/Translate/" .. lang .. "/UI.json"):gmatch('"(UI_MZT_[%w_]+)"%s*:%s*"([^"]*)"') do
        t[key] = value
    end
    texts[lang] = t
end

local output, active, onInitWorld
local realPrint = print
local function reset(mods, server)
    output, onInitWorld, active = {}, {}, mods
    MinidoracatMiniMapAPI, MinidoracatMiniMapCore = nil, nil
    isServer = function() return server == true end
    getActivatedMods = function()
        return { contains = function(_, id) return active[id] == true end }
    end
    Events = { OnInitWorld = { Add = function(fn) onInitWorld[#onInitWorld + 1] = fn end } }
end
local function load_() assert(loadfile(PATCH))() end
local function fire()
    print = function(s) output[#output + 1] = tostring(s) end
    local ok, err = pcall(function() for _, fn in ipairs(onInitWorld) do fn() end end)
    print = realPrint
    if not ok then error(err, 0) end
end
local function logged(text)
    for _, line in ipairs(output) do if line:find(text, 1, true) then return true end end
    return false
end

-- registerMaps: the real function when available, else the same contract.
local mainSource = dir and read(dir .. "/MinidoracatMiniMap.lua")
local streetSource = dir and read(dir .. "/MinidoracatMiniMap_StreetData.lua")
local function installMiniMap()
    local packs = {}
    MinidoracatMiniMapAPI = {}
    if mainSource then
        local chunk = assert(loadstring("local registeredPacks, LEGACY_CANONICAL = ...\n" .. section(mainSource, "register-maps")))
        chunk(packs, "minidoracat_minimap.pyramid.zip")
    else
        function MinidoracatMiniMapAPI.registerMaps(owner, entries)
            packs[#packs + 1] = { owner = owner, entries = entries }
        end
    end
    MinidoracatMiniMapCore = { registeredPacks = packs }
    return packs
end

-- 1. Registered once, with every key present in all three languages.
reset({ AnruisiTown = true })
load_()
local packs = installMiniMap() -- Minidoracat may load after this file
fire()
fire()
eq(#packs, 1, "one pack, also when the event repeats")
eq(packs[1].owner, "MyZombieTweaks", "owner")
eq(#packs[1].entries, 1, "one entry")
local entry = packs[1].entries[1]
eq(entry.mapDir, "AnruisiTown", "mapDir")
eq(entry.mapMod, "AnruisiTown", "mapMod")
eq(texts.CN[entry.nameKey], "安瑞斯镇", "map name CN")
local used, count = { [entry.nameKey] = true }, 0
for name, key in pairs(entry.streetNames) do
    check(not used[key], "key used twice: " .. key)
    used[key] = true
    count = count + 1
    check(key:match("^UI_[%w_.%-]+$"), "key form: " .. key)
    eq(texts.EN[key], name, "EN text is the original name")
    for _, lang in ipairs({ "CN", "CH" }) do
        local text = texts[lang][key]
        check(text and text:find("[\228-\233]"), lang .. " text missing for " .. key)
    end
end
for lang, t in pairs(texts) do
    for key in pairs(t) do
        if key:find("^UI_MZT_Street_") or key:find("^UI_MZT_Map_") then check(used[key], lang .. " key is not used: " .. key) end
    end
end
check(logged(count .. " names registered"), "log line")

-- 2. The real street list and the real Minidoracat lookup.
local streets = dir and read(dir .. "/streets.xml")
if streets then
    local n = 0
    for name in streets:gmatch('<street name="([^"]*)"') do
        n = n + 1
        check(entry.streetNames[name], "street without a translation (the author changed the map?): " .. name)
    end
    check(n > 0, "no streets in streets.xml")
end
if streetSource then
    local build, resolve, translate = assert(loadstring(
        section(streetSource, "street-i18n") .. "\nreturn buildStreetSourceIndex, resolveStreetSource, translateStreetName"))()
    local complaints = {}
    local index = build(packs, function(m) complaints[#complaints + 1] = m end)
    eq(#complaints, 0, "Minidoracat rejects the table: " .. tostring(complaints[1]))
    local source = resolve(index["anruisitown"], { AnruisiTown = true })
    check(source and source.names, "Minidoracat finds the table for the map")
    local function cn(key) return texts.CN[key] end
    eq(translate("Forest  St", source.names["Forest  St"], cn), "森林街", "lookup through Minidoracat")
    eq(translate("New St", source.names["New St"], cn), "New St", "unknown street keeps its name")
end

-- 3. Another pack already describes the map: stay out. A pack with only an image does not count.
reset({ AnruisiTown = true })
packs = installMiniMap()
packs[1] = { owner = "OtherPack", entries = { { zip = "a.zip", mapDir = "anruisitown", streetNames = { A = "UI_A" } } } }
load_(); fire()
eq(#packs, 1, "existing pack wins")
check(logged("left to map pack OtherPack"), "says which pack")
reset({ AnruisiTown = true })
packs = installMiniMap()
packs[1] = { owner = "ImagePack", entries = { { zip = "a.zip" }, { zip = "b.zip", mapDir = "AnruisiTown" } } }
load_(); fire()
eq(#packs, 2, "an image-only pack does not block the names")

reset({ AnruisiTown = true })
packs = installMiniMap()
packs[1] = { owner = "VariantPack", entries = { { zip = "a.zip", mapMod = "AnruisiTownOld", mapDir = "AnruisiTown", streetNames = { A = "UI_A" } } } }
load_(); fire()
eq(#packs, 2, "a pack for an inactive map mod does not block the names")

-- 4. Nothing to do: map mod off, no Minidoracat, server.
reset({})
packs = installMiniMap()
load_(); fire()
eq(#packs, 0, "map mod not active")
eq(#output, 0, "silent when the map mod is not active")
reset({ AnruisiTown = true })
load_(); fire()
check(logged("names stay English"), "no Minidoracat: one log line, no error")
reset({ AnruisiTown = true }, true)
load_()
eq(#onInitWorld, 0, "server installs nothing")

print("anruisi_street_names: OK (" .. count .. " names, "
    .. (streets and "real" or "no") .. " streets.xml, "
    .. (mainSource and streetSource and "real" or "model") .. " Minidoracat)")
