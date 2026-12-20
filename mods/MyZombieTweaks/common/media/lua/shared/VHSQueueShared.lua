VHSQueueShared = VHSQueueShared or {}

VHSQueueShared.PC_RANGE = 3

local textKeyByFallback = {}

-- English fallbacks used by server messages. The dedicated server has no
-- client locale, so these let the client translate a message even when the
-- server sends a composed or legacy-free string.
local SERVER_TEXT_KEYS = {
    ["Power Bar"] = "ContextMenu_VHSQueue_ItemPowerBar",
    ["Radio Receiver"] = "ContextMenu_VHSQueue_ItemReceiver",
    ["Radio Transmitter"] = "ContextMenu_VHSQueue_ItemTransmitter",
    ["Electric Wire"] = "ContextMenu_VHSQueue_ItemWire",
    ["Scrap Electronics"] = "ContextMenu_VHSQueue_ItemScrap",
    ["Screwdriver"] = "ContextMenu_VHSQueue_ItemScrewdriver",
    ["The VHSQ server could not identify that television."] = "IGUI_VHSQueue_SrvTvUnknown",
    ["The Premium Technologies Television could not be found."] = "IGUI_VHSQueue_SrvPremiumNotFound",
    ["This television already has VHSQueue installed."] = "IGUI_VHSQueue_SrvAlreadyInstalled",
    ["Move closer to the television before installing VHSQueue."] = "IGUI_VHSQueue_SrvMoveCloserInstall",
    ["Electrical level 1"] = "ContextMenu_VHSQueue_ReqElectrical",
    ["storage on the TV tile"] = "ContextMenu_VHSQueue_ReqStorage",
    ["nearby Desktop Computer"] = "ContextMenu_VHSQueue_ReqComputer",
    ["Cannot install programme. Missing: "] = "ContextMenu_VHSQueue_ServerMissing",
    ["The VHSQ server could not consume the installation parts safely. No station was installed."] = "IGUI_VHSQueue_SrvConsumeFailed",
    ["Some parts could not be restored; check the server log."] = "IGUI_VHSQueue_SrvConsumeRollbackFailed",
    ["The VHSQ server could not read the station hardware coordinates. No station was installed."] = "IGUI_VHSQueue_SrvCoordsFailed",
    ["VHS Batch Play Programme installed. The station is now available to all players."] = "IGUI_VHSQueue_SrvInstallDone",
    ["Linked TV hardware is missing or moved."] = "IGUI_VHSQueue_SrvLinkedMissing",
    ["Linked VHS storage is no longer on the TV tile."] = "IGUI_VHSQueue_SrvStorageMoved",
    ["Linked Desktop Computer is no longer within three tiles of the TV."] = "IGUI_VHSQueue_SrvPcFar",
    ["TV is turned off."] = "IGUI_VHSQueue_SrvTvOff",
    ["Linked VHS storage is unavailable."] = "IGUI_VHSQueue_SrvStorageUnavailable",
    ["This television is not configured as a VHSQueue station."] = "IGUI_VHSQueue_SrvNotStation",
    ["Move closer to the VHSQueue station."] = "IGUI_VHSQueue_SrvMoveCloser",
    ["Only the player who started this VHS Batch can stop it."] = "IGUI_VHSQueue_SrvOnlyStarter",
    ["VHS Batch stopped, but the tape is still in the VCR"] = "IGUI_VHSQueue_SrvStopTapeStuckPrefix",
    ["; use MASTER RESET to force-eject it."] = "IGUI_VHSQueue_SrvStopTapeStuckSuffix",
    ["VHS Batch stopped. Current tape returned to storage."] = "IGUI_VHSQueue_SrvStopTapeReturned",
    ["VHS Batch stopped."] = "IGUI_VHSQueue_SrvStopped",
    ["Unknown VHS programme category."] = "IGUI_VHSQueue_SrvCategoryInvalid",
    ["The TV location could not be read."] = "IGUI_VHSQueue_SrvTvCoords",
    ["A VHS Batch session is already running on this TV."] = "IGUI_VHSQueue_SrvSessionRunning",
    ["TV/VCR already contains another tape."] = "IGUI_VHSQueue_SrvVcrHasTape",
    ["VHS Batch found no unwatched tapes in the selected programme category."] = "IGUI_VHSQueue_SrvNoKindTapes",
    ["%s batch started with %d unwatched tape(s)."] = "IGUI_VHSQueue_SrvStartedKind",
    ["VHS Batch stopped: TV station no longer exists."] = "IGUI_VHSQueue_SrvStationGone",
    ["VHS Batch stopped: "] = "IGUI_VHSQueue_SrvReasonPrefix",
    ["VHS Batch stopped: TV/VCR contains another tape."] = "IGUI_VHSQueue_SrvVcrHasTapeStopped",
    ["VHS Batch complete."] = "IGUI_VHSQueue_SrvComplete",
    ["VHS Batch stopped: server could not remove the tape from storage."] = "IGUI_VHSQueue_SrvRemoveFailed",
    ["VHS Batch stopped: server could not insert the tape."] = "IGUI_VHSQueue_SrvInsertFailed",
    ["VHS Batch stopped: server could not return the tape to storage."] = "IGUI_VHSQueue_SrvReturnFailed",
    ["The configured television could not be found."] = "IGUI_VHSQueue_SrvTvNotFound",
    ["Move closer to the VHSQueue station before reconnecting hardware."] = "IGUI_VHSQueue_SrvMoveCloserReconnect",
    ["Reconnect request did not identify replacement hardware."] = "IGUI_VHSQueue_SrvReconnectNoHardware",
    ["Reconnect requires a Desktop Computer within three tiles and storage on the TV tile."] = "IGUI_VHSQueue_SrvReconnectRequires",
    ["Hardware reconnected. The replacement PC and storage are now linked."] = "IGUI_VHSQueue_SrvReconnectDone",
    ["Move closer to the VHSQueue station before using MASTER RESET."] = "IGUI_VHSQueue_SrvMoveCloserReset",
    ["This television is already at factory state."] = "IGUI_VHSQueue_SrvFactoryAlready",
    ["MASTER RESET failed: the server could not clear the television state."] = "IGUI_VHSQueue_SrvResetFailed",
    ["MASTER RESET complete. VHSQueue has returned to factory state; install it again to use this TV."] = "IGUI_VHSQueue_SrvResetDone",
    ["No VHS Batch session is running on this TV."] = "IGUI_VHSQueue_SrvNoSession",
    ["Only the player who started this VHS Batch can control it."] = "IGUI_VHSQueue_SrvOnlyStarter",
    ["Unknown VHS Batch control action."] = "IGUI_VHSQueue_SrvControlUnknown",
}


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
    if type(fallback) == "string" and fallback ~= "" then
        textKeyByFallback[fallback] = key
    end
    if type(getText) == "function" then
        local value = getText(key)
        if value and value ~= "" and value ~= key then return value end
    end
    return fallback
end

function VHSQueueShared.serverTextKey(value)
    if type(value) ~= "string" then return nil end
    return textKeyByFallback[value]
end

-- Server Lua can load the English fallback because the dedicated server has
-- no client language choice. The client receives the fallback text plus its
-- key and localizes it here, where the player's CN/CH/EN locale is active.
function VHSQueueShared.localizeServerText(message, key, category)
    if type(message) ~= "string" then return message end
    if type(key) == "string" then
        local translated = VHSQueueShared.text(key, nil)
        if translated and translated ~= "" and translated ~= key and not string.find(translated, "%", 1, true) then
            return translated
        end
    end
    local staticKey = SERVER_TEXT_KEYS[message] or textKeyByFallback[message]
    if staticKey then
        local translated = VHSQueueShared.text(staticKey, nil)
        if translated and translated ~= "" and translated ~= staticKey and not string.find(translated, "%", 1, true) then
            return translated
        end
    end

    local count = string.match(message, "(%d+) unwatched tape%(s%)%.$")
    if count then
        local kind = category
        if not kind then
            local lower = string.lower(message)
            kind = (string.find(lower, "relax", 1, true) or string.find(lower, "entertainment", 1, true))
                and VHSQueueShared.MEDIA_KIND_RELAX or VHSQueueShared.MEDIA_KIND_LEARN
        end
        local template = VHSQueueShared.text("IGUI_VHSQueue_SrvStartedKind", message)
        return string.format(template, VHSQueueShared.mediaKindLabel(kind), tonumber(count))
    end

    local stoppedPrefix = "VHS Batch stopped: "
    if message:sub(1, #stoppedPrefix) == stoppedPrefix then
        return VHSQueueShared.text("IGUI_VHSQueue_SrvReasonPrefix", stoppedPrefix)
            .. VHSQueueShared.localizeServerText(message:sub(#stoppedPrefix + 1), nil, category)
    end

    local stuckPrefix = "VHS Batch stopped, but the tape is still in the VCR"
    local stuckSuffix = "; use MASTER RESET to force-eject it."
    if message:sub(1, #stuckPrefix) == stuckPrefix then
        local rest = message:sub(#stuckPrefix + 1)
        if rest:sub(-#stuckSuffix) == stuckSuffix then
            rest = rest:sub(1, #rest - #stuckSuffix)
            local lead = rest:match("^(%s*)") or ""
            local body = rest:match("^%s*(.-)%s*$") or rest
            local wrapped = body:match("^%((.*)%)$")
            if wrapped then
                local inner = VHSQueueShared.localizeServerText(wrapped, nil, category)
                body = "(" .. inner .. ")"
            else
                body = VHSQueueShared.localizeServerText(body, nil, category)
            end
            return VHSQueueShared.text("IGUI_VHSQueue_SrvStopTapeStuckPrefix", stuckPrefix)
                .. lead .. body
                .. VHSQueueShared.text("IGUI_VHSQueue_SrvStopTapeStuckSuffix", stuckSuffix)
        end
    end

    local missingPrefix = "Cannot install programme. Missing: "
    if message:sub(1, #missingPrefix) == missingPrefix then
        local rest = message:sub(#missingPrefix + 1)
        local parts = {}
        for part in string.gmatch(rest, "([^,]+)") do
            parts[#parts + 1] = VHSQueueShared.localizeServerText(part:match("^%s*(.-)%s*$"), nil, category)
        end
        return VHSQueueShared.text("ContextMenu_VHSQueue_ServerMissing", missingPrefix)
            .. table.concat(parts, ", ")
    end

    local consumePrefix = "The VHSQ server could not consume the installation parts safely. No station was installed."
    if message:sub(1, #consumePrefix) == consumePrefix then
        local rest = message:sub(#consumePrefix + 1):match("^%s*(.-)%s*$")
        local tail = rest ~= "" and (" " .. VHSQueueShared.localizeServerText(rest, nil, category)) or ""
        return VHSQueueShared.text("IGUI_VHSQueue_SrvConsumeFailed", consumePrefix) .. tail
    end

    return message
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
-- `codes` field. Skill tapes grant skill XP or unlock a recipe; ordinary
-- entertainment tapes only carry mood/status effects. MediaCategory is not
-- sufficient here: both Retail-VHS and Home-VHS contain both kinds.
VHSQueueShared.MEDIA_KIND_LEARN = "learn"
VHSQueueShared.MEDIA_KIND_RELAX = "relax"
VHSQueueShared.MEDIA_KIND_OTHER = "other"

-- Play categories used by the control panel tabs. A tape is classified by the
-- skill XP its lines grant; a tape granting several skills belongs to each of
-- them. "learn" and "relax" double as the legacy context-menu categories.
VHSQueueShared.CATEGORY_ALL = "all"
VHSQueueShared.CATEGORY_RECIPE = "recipe"
VHSQueueShared.SKILL_PREFIX = "skill:"

-- RecordedMedia code prefix -> perk (Perks.<perk>) and the suffix of the
-- vanilla IGUI_perks_<label> key that names the skill.
local SKILLS = {
    { code = "ELC", perk = "Electricity", label = "Electricity" },
    { code = "MEC", perk = "Mechanics", label = "Mechanics" },
    { code = "COO", perk = "Cooking", label = "Cooking" },
    { code = "CRP", perk = "Woodwork", label = "Carpentry" },
    { code = "MTL", perk = "MetalWelding", label = "MetalWelding" },
    { code = "FRM", perk = "Farming", label = "Farming" },
    { code = "DOC", perk = "Doctor", label = "Doctor" },
    { code = "AIM", perk = "Aiming", label = "Aiming" },
    { code = "REL", perk = "Reloading", label = "Reloading" },
    { code = "TAI", perk = "Tailoring", label = "Tailoring" },
    { code = "FIS", perk = "Fishing", label = "Fishing" },
    { code = "TRA", perk = "Trapping", label = "Trapping" },
    { code = "FOR", perk = "PlantScavenging", label = "Foraging" },
    { code = "HUS", perk = "Husbandry", label = "Husbandry" },
    { code = "POT", perk = "Pottery", label = "Pottery" },
    { code = "BLA", perk = "Blacksmith", label = "Blacksmith" },
    { code = "FKN", perk = "FlintKnapping", label = "FlintKnapping" },
    { code = "CRV", perk = "Carving", label = "Carving" },
    { code = "MAS", perk = "Masonry", label = "Masonry" },
    { code = "GLA", perk = "Glassmaking", label = "Glassmaking" },
    { code = "BUT", perk = "Butchering", label = "Butchering" },
    { code = "TRK", perk = "Tracking", label = "Tracking" },
    { code = "CMB", perk = "Combat", label = "Combat" },
    { code = "BAA", perk = "Axe", label = "Axe" },
    { code = "BUA", perk = "Blunt", label = "Blunt" },
    { code = "SBU", perk = "SmallBlunt", label = "SmallBlunt" },
    { code = "LBA", perk = "LongBlade", label = "LongBlade" },
    { code = "SBA", perk = "SmallBlade", label = "SmallBlade" },
    { code = "SPE", perk = "Spear", label = "Spear" },
    { code = "SPR", perk = "Sprinting", label = "Sprinting" },
    { code = "LFT", perk = "Lightfoot", label = "Lightfooted" },
    { code = "NIM", perk = "Nimble", label = "Nimble" },
    { code = "SNE", perk = "Sneak", label = "Sneaking" },
}
VHSQueueShared.SKILLS = SKILLS

local SKILL_BY_CODE = {}
for _, spec in ipairs(SKILLS) do SKILL_BY_CODE[spec.code] = spec end

local MEDIA_EFFECT_CODES = {
    BOR = true, STS = true, FAT = true, PAN = true,
}

local mediaInfoCache = {}

local function mediaInfoCacheKey(item)
    local id = VHSQueueShared.safeCall(item, "getID")
    if id == nil then id = VHSQueueShared.safeCall(item, "getIDUnique") end
    if id == nil then id = VHSQueueShared.safeCall(item, "getItemID") end
    if id == nil then return nil end
    return tostring(id) .. ":" .. tostring(VHSQueueShared.safeCall(item, "getRecordedMediaIndex"))
end

-- Returns the classification and whether the media data could be resolved
-- (unresolved results are not cached so a later call can retry).
local function readMediaInfo(item)
    local info = { kind = VHSQueueShared.MEDIA_KIND_OTHER, skills = {}, recipe = false }
    local media = VHSQueueShared.mediaDataForItem(item)
    if not media then return info, false end

    local count = tonumber(VHSQueueShared.safeCall(media, "getLineCount")) or 0
    if count <= 0 then return info, true end

    -- Java exposes getLine(int) as a zero-based index. Probe once so a future
    -- binding change cannot silently turn every tape into "other".
    local start = 0
    if not VHSQueueShared.safeCall(media, "getLine", 0) then start = 1 end

    local hasBoredom = false
    local hasUnknown = false
    local found = {}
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
                        info.recipe = true
                    elseif SKILL_BY_CODE[prefix] then
                        found[prefix] = true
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

    for _, spec in ipairs(SKILLS) do
        if found[spec.code] then info.skills[#info.skills + 1] = spec.code end
    end

    if #info.skills > 0 or info.recipe then
        info.kind = VHSQueueShared.MEDIA_KIND_LEARN
    elseif hasBoredom and not hasUnknown then
        info.kind = VHSQueueShared.MEDIA_KIND_RELAX
    end
    return info, true
end

local EMPTY_INFO = { kind = VHSQueueShared.MEDIA_KIND_OTHER, skills = {}, recipe = false }

-- { kind = "learn"|"relax"|"other", skills = {code, ...}, recipe = bool }
-- Treat the result as read-only: it is cached per tape.
function VHSQueueShared.mediaInfo(item)
    if not item then return EMPTY_INFO end
    local key = mediaInfoCacheKey(item)
    if key and mediaInfoCache[key] then return mediaInfoCache[key] end
    local info, resolved = readMediaInfo(item)
    if key and resolved then mediaInfoCache[key] = info end
    return info
end

function VHSQueueShared.mediaKind(item)
    return VHSQueueShared.mediaInfo(item).kind
end

function VHSQueueShared.skillCategory(code)
    return VHSQueueShared.SKILL_PREFIX .. tostring(code)
end

-- Returns the skill code of a "skill:<CODE>" category, or nil.
function VHSQueueShared.categorySkill(category)
    local prefix = VHSQueueShared.SKILL_PREFIX
    if type(category) ~= "string" or string.sub(category, 1, #prefix) ~= prefix then return nil end
    local code = string.sub(category, #prefix + 1)
    if SKILL_BY_CODE[code] then return code end
    return nil
end

function VHSQueueShared.validCategory(category)
    return category == VHSQueueShared.CATEGORY_ALL
        or category == VHSQueueShared.MEDIA_KIND_LEARN
        or category == VHSQueueShared.MEDIA_KIND_RELAX
        or category == VHSQueueShared.CATEGORY_RECIPE
        or VHSQueueShared.categorySkill(category) ~= nil
end

function VHSQueueShared.infoMatchesCategory(info, category)
    if category == nil or category == VHSQueueShared.CATEGORY_ALL then return true end
    if category == VHSQueueShared.MEDIA_KIND_LEARN or category == VHSQueueShared.MEDIA_KIND_RELAX then
        return info.kind == category
    end
    if category == VHSQueueShared.CATEGORY_RECIPE then return info.recipe == true end
    local code = VHSQueueShared.categorySkill(category)
    if not code then return false end
    for _, have in ipairs(info.skills) do
        if have == code then return true end
    end
    return false
end

function VHSQueueShared.matchesCategory(item, category)
    return VHSQueueShared.infoMatchesCategory(VHSQueueShared.mediaInfo(item), category)
end

function VHSQueueShared.mediaKindLabelKey(kind)
    if kind == VHSQueueShared.MEDIA_KIND_LEARN then return "IGUI_VHSQueue_KindLearn" end
    if kind == VHSQueueShared.MEDIA_KIND_RELAX then return "IGUI_VHSQueue_KindRelax" end
    return "IGUI_VHSQueue_KindOther"
end

function VHSQueueShared.skillLabel(code)
    local spec = SKILL_BY_CODE[code]
    if not spec then return tostring(code) end
    return VHSQueueShared.text("IGUI_perks_" .. spec.label, spec.label)
end

-- Short tab / row label of a play category.
function VHSQueueShared.categoryLabel(category)
    if category == nil or category == VHSQueueShared.CATEGORY_ALL then
        return VHSQueueShared.text("IGUI_VHSQueue_TabAll", "All")
    end
    if category == VHSQueueShared.MEDIA_KIND_RELAX then
        return VHSQueueShared.text("IGUI_VHSQueue_TabRelax", "Entertainment")
    end
    if category == VHSQueueShared.MEDIA_KIND_LEARN then
        return VHSQueueShared.text("IGUI_VHSQueue_TabSkills", "All skills")
    end
    if category == VHSQueueShared.CATEGORY_RECIPE then
        return VHSQueueShared.text("IGUI_VHSQueue_TabRecipe", "Recipes")
    end
    local code = VHSQueueShared.categorySkill(category)
    if code then return VHSQueueShared.skillLabel(code) end
    return tostring(category)
end

function VHSQueueShared.mediaKindLabel(kind)
    if kind == VHSQueueShared.MEDIA_KIND_LEARN or kind == VHSQueueShared.MEDIA_KIND_RELAX
        or kind == VHSQueueShared.MEDIA_KIND_OTHER or kind == nil then
        return VHSQueueShared.text(VHSQueueShared.mediaKindLabelKey(kind), kind or "other")
    end
    return VHSQueueShared.categoryLabel(kind)
end

-- A book bonus is the XP multiplier the game keeps per perk after a skill book
-- was read (vanilla shows it as the arrows in the skill list).
function VHSQueueShared.skillHasBonus(player, code)
    local spec = SKILL_BY_CODE[code]
    if not spec or not player or not Perks then return false end
    local perk = Perks[spec.perk]
    if not perk then return false end
    local xp = VHSQueueShared.safeCall(player, "getXp")
    local multiplier = xp and VHSQueueShared.safeCall(xp, "getMultiplier", perk)
    return type(multiplier) == "number" and multiplier > 0
end

function VHSQueueShared.bonusCodes(player)
    local list = {}
    for _, spec in ipairs(SKILLS) do
        if VHSQueueShared.skillHasBonus(player, spec.code) then list[#list + 1] = spec.code end
    end
    return list
end

-- Network lists are untrusted: keep only known skill codes.
function VHSQueueShared.bonusSet(list)
    local set = {}
    if type(list) ~= "table" then return set end
    for _, code in ipairs(list) do
        if type(code) == "string" and SKILL_BY_CODE[code] then set[code] = true end
    end
    return set
end

-- True (plus the skills that were checked) when the tape grants skill XP for
-- the played category but the player holds no book bonus for any of them.
-- Entertainment, recipe-only and unclassified tapes never need a bonus.
function VHSQueueShared.lacksBonus(info, category, bonus)
    local relevant = info.skills
    local only = VHSQueueShared.categorySkill(category)
    if only then
        relevant = {}
        for _, code in ipairs(info.skills) do
            if code == only then relevant[1] = code end
        end
    end
    if #relevant == 0 then return false, relevant end
    for _, code in ipairs(relevant) do
        if bonus and bonus[code] then return false, relevant end
    end
    return true, relevant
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
