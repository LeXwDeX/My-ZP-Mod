VHSQueueShared = VHSQueueShared or {}

VHSQueueShared.PC_RANGE = 3

local function log(message)
    print("[VHSQueue] " .. tostring(message))
end

VHSQueueShared.log = log

function VHSQueueShared.safeCall(object, method, ...)
    if not object then return nil end
    local fn = object[method]
    if not fn then return nil end
    local ok, result = pcall(fn, object, ...)
    if ok then return result end
    log(method .. " failed: " .. tostring(result))
    return nil
end

function VHSQueueShared.getSquare(object)
    return VHSQueueShared.safeCall(object, "getSquare")
end

function VHSQueueShared.getCoordinates(object)
    local square = VHSQueueShared.getSquare(object)
    if not square then return nil end
    return square:getX(), square:getY(), square:getZ()
end

function VHSQueueShared.distance(a, b)
    local ax, ay, az = VHSQueueShared.getCoordinates(a)
    local bx, by, bz = VHSQueueShared.getCoordinates(b)
    if not ax or not bx or az ~= bz then return nil end
    local dx, dy = ax - bx, ay - by
    return math.sqrt(dx * dx + dy * dy)
end

function VHSQueueShared.containsAny(text, values)
    text = tostring(text):upper()
    for _, value in ipairs(values) do
        if string.find(text, value, 1, true) then return true end
    end
    return false
end

function VHSQueueShared.objectName(object)
    return tostring(VHSQueueShared.safeCall(object, "getName")
        or VHSQueueShared.safeCall(object, "getObjectName") or "")
end

function VHSQueueShared.objectSprite(object)
    return tostring(VHSQueueShared.safeCall(object, "getSpriteName") or "")
end

function VHSQueueShared.objectText(object)
    return VHSQueueShared.objectName(object) .. " " .. VHSQueueShared.objectSprite(object)
end

function VHSQueueShared.deviceData(object)
    return VHSQueueShared.safeCall(object, "getDeviceData")
end

function VHSQueueShared.isTelevision(device)
    local data = VHSQueueShared.deviceData(device)
    return data and VHSQueueShared.safeCall(data, "getIsTelevision") == true
end

function VHSQueueShared.isPremiumTelevision(device)
    local data = VHSQueueShared.deviceData(device)
    if not data or VHSQueueShared.safeCall(data, "getIsTelevision") ~= true then return false end
    local names = {
        VHSQueueShared.safeCall(data, "getDeviceName"),
        VHSQueueShared.objectName(device),
        VHSQueueShared.objectSprite(device),
    }
    for _, name in ipairs(names) do
        if VHSQueueShared.containsAny(name, {"TVWIDESCREEN", "WIDESCREEN", "PREMIUM"}) then return true end
    end
    return false
end

function VHSQueueShared.isDesktopComputer(object)
    return VHSQueueShared.containsAny(
        VHSQueueShared.objectText(object),
        {"COMPUTER", "APPLIANCES_COM_01_72", "APPLIANCES_COM_01_73",
         "APPLIANCES_COM_01_74", "APPLIANCES_COM_01_75"}
    )
end

function VHSQueueShared.containerOf(object)
    return VHSQueueShared.safeCall(object, "getContainer")
end

local function objectsAt(x, y, z)
    local cell = getCell()
    local square = cell and cell:getGridSquare(x, y, z)
    return square and VHSQueueShared.safeCall(square, "getObjects") or nil
end

-- Coordinates are validated before they reach getGridSquare so malformed
-- network arguments can never throw inside the Java binding.
function VHSQueueShared.findObjectAt(x, y, z, predicate)
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if not x or not y or not z then return nil end
    local objects = objectsAt(x, y, z)
    if not objects then return nil end
    local size = VHSQueueShared.safeCall(objects, "size") or 0
    for index = 0, size - 1 do
        local object = VHSQueueShared.safeCall(objects, "get", index)
        if object and predicate(object) then return object end
    end
    return nil
end

function VHSQueueShared.sameTileStorage(tv)
    local square = VHSQueueShared.getSquare(tv)
    local objects = square and VHSQueueShared.safeCall(square, "getObjects")
    if not objects then return nil end
    local size = VHSQueueShared.safeCall(objects, "size") or 0
    for index = 0, size - 1 do
        local object = VHSQueueShared.safeCall(objects, "get", index)
        if object and object ~= tv and VHSQueueShared.containerOf(object) then return object end
    end
    return nil
end

function VHSQueueShared.nearbyComputer(tv, range)
    range = range or VHSQueueShared.PC_RANGE
    local x, y, z = VHSQueueShared.getCoordinates(tv)
    if not x then return nil end
    for dx = -range, range do
        for dy = -range, range do
            local computer = VHSQueueShared.findObjectAt(x + dx, y + dy, z, VHSQueueShared.isDesktopComputer)
            local d = computer and VHSQueueShared.distance(tv, computer)
            if computer and d and d <= range then return computer end
        end
    end
    return nil
end

function VHSQueueShared.linkedObjectAt(tv, prefix, predicate)
    local data = tv and VHSQueueShared.safeCall(tv, "getModData")
    if not data or data[prefix .. "X"] == nil then return nil end
    return VHSQueueShared.findObjectAt(data[prefix .. "X"], data[prefix .. "Y"], data[prefix .. "Z"], predicate)
end

function VHSQueueShared.linkedComputer(tv)
    return VHSQueueShared.linkedObjectAt(tv, "vhsQueuePc", VHSQueueShared.isDesktopComputer)
end

function VHSQueueShared.linkedStorage(tv)
    return VHSQueueShared.linkedObjectAt(tv, "vhsQueueStorage", function(object)
        return VHSQueueShared.containerOf(object) ~= nil
    end)
end

function VHSQueueShared.text(key, fallback)
    if type(key) ~= "string" or key == "" then return fallback end
    if type(getText) == "function" then
        local value = getText(key)
        if value and value ~= "" and value ~= key then return value end
    end
    return fallback
end

function VHSQueueShared.specLabel(spec)
    if type(spec) ~= "table" then return "" end
    return VHSQueueShared.text(spec.labelKey, spec.label or spec.key or "")
end

function VHSQueueShared.inventoryItems(container, result, depth, seen)
    result = result or {}
    depth = depth or 0
    seen = seen or {}
    if not container or depth > 4 or seen[container] then return result end
    seen[container] = true
    local items = VHSQueueShared.safeCall(container, "getItems")
    if not items then return result end
    local size = VHSQueueShared.safeCall(items, "size") or 0
    for index = 0, size - 1 do
        local item = VHSQueueShared.safeCall(items, "get", index)
        if item then
            result[#result + 1] = item
            local nested = VHSQueueShared.safeCall(item, "getInventoryContainer")
                or VHSQueueShared.safeCall(item, "getItemContainer")
            if nested and nested ~= container then
                VHSQueueShared.inventoryItems(nested, result, depth + 1, seen)
            end
        end
    end
    return result
end

function VHSQueueShared.itemToken(item)
    local raw = tostring(VHSQueueShared.safeCall(item, "getFullType")
        or VHSQueueShared.safeCall(item, "getType") or "")
    return (raw:upper():gsub("[^A-Z0-9]", ""))
end

-- Match on explicit item tokens only, never bare substrings, so items such as
-- Base.BarbedWire can never satisfy or be consumed as Electric Wire.
local function tokenMatches(token, wanted)
    return #token >= #wanted and string.sub(token, -#wanted) == wanted
end

function VHSQueueShared.itemMatchesAny(item, patterns)
    local token = VHSQueueShared.itemToken(item)
    for _, wanted in ipairs(patterns) do
        if tokenMatches(token, wanted) then return true end
    end
    return false
end

function VHSQueueShared.isVHS(item)
    return string.find(VHSQueueShared.itemToken(item), "VHS", 1, true) ~= nil
end

-- Recorded-media VHS programs store their gameplay effects in the per-line
-- `codes` field. Skill tapes grant a perk point or unlock a recipe; ordinary
-- entertainment tapes only carry mood/status effects. MediaCategory is not
-- sufficient here: both Retail-VHS and Home-VHS contain both kinds.
VHSQueueShared.MEDIA_KIND_LEARN = "learn"
VHSQueueShared.MEDIA_KIND_RELAX = "relax"
VHSQueueShared.MEDIA_KIND_OTHER = "other"

local MEDIA_SKILL_CODES = {
    AIM = true, BLA = true, BUA = true, COO = true, CRP = true,
    DOC = true, ELC = true, FIS = true, FKN = true, FOR = true,
    FRM = true, HUS = true, LFT = true, MEC = true, MTL = true,
    POT = true, REL = true, SBA = true, TAI = true, TRA = true,
}

local MEDIA_EFFECT_CODES = {
    BOR = true, STS = true, FAT = true, PAN = true,
}

local mediaKindCache = {}

local function mediaKindCacheKey(item)
    local id = VHSQueueShared.safeCall(item, "getID")
    if id == nil then id = VHSQueueShared.safeCall(item, "getIDUnique") end
    if id == nil then id = VHSQueueShared.safeCall(item, "getItemID") end
    if id == nil then return nil end
    return tostring(id) .. ":" .. tostring(VHSQueueShared.safeCall(item, "getRecordedMediaIndex"))
end

local function readMediaKind(item)
    local media = VHSQueueShared.mediaDataForItem(item)
    if not media then return VHSQueueShared.MEDIA_KIND_OTHER end

    local count = tonumber(VHSQueueShared.safeCall(media, "getLineCount")) or 0
    if count <= 0 then return VHSQueueShared.MEDIA_KIND_OTHER end

    -- Java exposes getLine(int) as a zero-based index. Probe once so a future
    -- binding change cannot silently turn every tape into "other".
    local start = 0
    if not VHSQueueShared.safeCall(media, "getLine", 0) then start = 1 end

    local hasBoredom = false
    local hasSkill = false
    local hasUnknown = false
    for index = start, start + count - 1 do
        local line = VHSQueueShared.safeCall(media, "getLine", index)
        local codes = line and VHSQueueShared.safeCall(line, "getCodes") or ""
        if type(codes) == "string" then
            for code in string.gmatch(codes, "[^,]+") do
                code = string.gsub(code, "^%s+", ""):gsub("%s+$", "")
                local prefix = string.match(code, "^([A-Za-z]+)")
                if prefix then
                    prefix = string.upper(prefix)
                    if prefix == "RCP" and string.find(code, "=", 1, true) then
                        hasSkill = true
                    elseif MEDIA_SKILL_CODES[prefix] then
                        hasSkill = true
                    elseif prefix == "BOR" then
                        hasBoredom = true
                    elseif MEDIA_EFFECT_CODES[prefix] then
                        -- Mood/status effect; still entertainment.
                    else
                        hasUnknown = true
                    end
                end
            end
        end
    end

    if hasSkill then return VHSQueueShared.MEDIA_KIND_LEARN end
    if hasBoredom and not hasUnknown then return VHSQueueShared.MEDIA_KIND_RELAX end
    return VHSQueueShared.MEDIA_KIND_OTHER
end

function VHSQueueShared.mediaKind(item)
    if not item then return VHSQueueShared.MEDIA_KIND_OTHER end
    local key = mediaKindCacheKey(item)
    if key and mediaKindCache[key] then return mediaKindCache[key] end
    local kind = readMediaKind(item)
    if key then mediaKindCache[key] = kind end
    return kind
end

function VHSQueueShared.mediaKindLabelKey(kind)
    if kind == VHSQueueShared.MEDIA_KIND_LEARN then return "IGUI_VHSQueue_KindLearn" end
    if kind == VHSQueueShared.MEDIA_KIND_RELAX then return "IGUI_VHSQueue_KindRelax" end
    return "IGUI_VHSQueue_KindOther"
end

function VHSQueueShared.mediaKindLabel(kind)
    return VHSQueueShared.text(VHSQueueShared.mediaKindLabelKey(kind), kind or "other")
end

VHSQueueShared.INSTALL_ITEMS = {
    { key = "powerBar",     label = "Power Bar",         labelKey = "ContextMenu_VHSQueue_ItemPowerBar",     match = {"BASEPOWERBAR"} },
    { key = "receiver",     label = "Radio Receiver",    labelKey = "ContextMenu_VHSQueue_ItemReceiver",     match = {"RADIORECEIVER"} },
    { key = "transmitter",  label = "Radio Transmitter", labelKey = "ContextMenu_VHSQueue_ItemTransmitter",  match = {"RADIOTRANSMITTER"} },
    { key = "wire",         label = "Electric Wire",     labelKey = "ContextMenu_VHSQueue_ItemWire",         match = {"BASEELECTRICWIRE", "RADIOELECTRICWIRE"} },
    { key = "scrap",        label = "Scrap Electronics", labelKey = "ContextMenu_VHSQueue_ItemScrap",        match = {"ELECTRONICSSCRAP", "SCRAPELECTRONICS"} },
    { key = "screwdriver",  label = "Screwdriver",       labelKey = "ContextMenu_VHSQueue_ItemScrewdriver",  match = {"SCREWDRIVER"}, reusable = true },
}

VHSQueueShared.CONSUMABLE_KEYS = {"powerBar", "receiver", "transmitter", "wire", "scrap"}

VHSQueueShared.STATION_KEYS = {
    "vhsQueueInstalled",
    "vhsQueuePcX", "vhsQueuePcY", "vhsQueuePcZ",
    "vhsQueueStorageX", "vhsQueueStorageY", "vhsQueueStorageZ",
    "vhsQueueTvX", "vhsQueueTvY", "vhsQueueTvZ",
}

function VHSQueueShared.findMatchingItem(player, patterns)
    local inventory = player and VHSQueueShared.safeCall(player, "getInventory")
    if not inventory then return nil end
    for _, item in ipairs(VHSQueueShared.inventoryItems(inventory)) do
        if VHSQueueShared.itemMatchesAny(item, patterns) then return item end
    end
    return nil
end

function VHSQueueShared.installationParts(player)
    local parts = {}
    for _, spec in ipairs(VHSQueueShared.INSTALL_ITEMS) do
        parts[spec.key] = VHSQueueShared.findMatchingItem(player, spec.match)
    end
    return parts
end

function VHSQueueShared.hasElectricalLevelOne(player)
    return Perks ~= nil and Perks.Electricity ~= nil
        and (VHSQueueShared.safeCall(player, "getPerkLevel", Perks.Electricity) or 0) >= 1
end

function VHSQueueShared.mediaItemId(item)
    return VHSQueueShared.safeCall(item, "getID")
        or VHSQueueShared.safeCall(item, "getIDUnique")
        or VHSQueueShared.safeCall(item, "getItemID")
end

function VHSQueueShared.getRecordedMediaSystem()
    if type(getZomboidRadio) ~= "function" then return nil end
    local ok, radio = pcall(getZomboidRadio)
    if not ok then
        log("getZomboidRadio failed: " .. tostring(radio))
        return nil
    end
    return radio and VHSQueueShared.safeCall(radio, "getRecordedMedia") or nil
end

function VHSQueueShared.mediaDataForItem(item)
    local data = VHSQueueShared.safeCall(item, "getMediaData")
    if data then return data end
    local recorded = VHSQueueShared.getRecordedMediaSystem()
    local index = VHSQueueShared.safeCall(item, "getRecordedMediaIndex")
    if index == nil or not recorded then return nil end
    return VHSQueueShared.safeCall(recorded, "getMediaDataFromIndex", index)
end

function VHSQueueShared.playerFinishedVHS(player, item)
    local recorded = VHSQueueShared.getRecordedMediaSystem()
    local media = VHSQueueShared.mediaDataForItem(item)
    if not recorded or not media then
        log("Could not resolve recorded-media data for " .. VHSQueueShared.itemToken(item))
        return false
    end
    return VHSQueueShared.safeCall(recorded, "hasListenedToAll", player, media) == true
end
