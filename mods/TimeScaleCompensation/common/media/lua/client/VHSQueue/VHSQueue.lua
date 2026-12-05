VHSQueue = VHSQueue or {}

local S = VHSQueueShared

VHSQueue.VERSION = "0.9.2"
VHSQueue.PC_RANGE = S.PC_RANGE
VHSQueue.POLL_INTERVAL = 10
VHSQueue.state = "idle"
VHSQueue.blockedReason = nil
VHSQueue.selectedDevice = nil
VHSQueue.selectedPC = nil
VHSQueue.selectedStorage = nil
VHSQueue.queue = {}
VHSQueue.currentTape = nil
VHSQueue.tickCounter = 0
VHSQueue.ejectAttempts = 0

local function log(message)
    print("[VHSQueue] " .. tostring(message))
end

local safeCall = S.safeCall
local getCoordinates = S.getCoordinates
local distance = S.distance
local findObjectAt = S.findObjectAt
local isPremiumTelevision = S.isPremiumTelevision
local isTelevision = S.isTelevision
local getContainer = S.containerOf
local linkedComputer = S.linkedComputer
local linkedStorage = S.linkedStorage
local sameTileStorage = S.sameTileStorage
local nearbyComputer = S.nearbyComputer
local inventoryItems = S.inventoryItems
local containsAny = S.containsAny
local isVHS = S.isVHS
local playerFinishedVHS = S.playerFinishedVHS
local installationParts = S.installationParts
local hasElectricalLevelOne = S.hasElectricalLevelOne
local PC_RANGE = VHSQueue.PC_RANGE

local fail
local showScreen
local isInstalled
local onTick
local queuePollingRegistered = false

local function enableQueuePolling()
    if isClient and isClient() then return end
    if queuePollingRegistered then return end
    Events.OnTick.Add(onTick)
    queuePollingRegistered = true
end

local function disableQueuePolling()
    if not queuePollingRegistered then return end
    Events.OnTick.Remove(onTick)
    queuePollingRegistered = false
end

local function getPlayer()
    return getSpecificPlayer(0)
end

local function T(key, fallback)
    local value = getText(key)
    if not value or value == "" or value == key then
        return fallback
    end
    return value
end

local function say(message)
    log(message)
    local player = getPlayer()
    if player and player.Say then
        player:Say(T("IGUI_VHSQueue_ChatPrefix", "[VHS Queue] ") .. tostring(message))
    end
end

local function sameSquare(a, b)
    local ax, ay, az = getCoordinates(a)
    local bx, by, bz = getCoordinates(b)
    return ax and bx and ax == bx and ay == by and az == bz
end

local function getDeviceData(device)
    return S.deviceData(device)
end

local function getModData(object)
    return object and safeCall(object, "getModData") or nil
end

isInstalled = function(tv)
    local data = getModData(tv)
    return data and data.vhsQueueInstalled == true
end

local function copyStationDataToObject(source, object)
    local sourceData = getModData(source)
    local data = getModData(object)
    if not sourceData or not data then return false end
    for _, key in ipairs(S.STATION_KEYS) do
        data[key] = sourceData[key]
    end
    return data.vhsQueueInstalled == true
end

local function stationRequirements(player, tv)
    local parts = installationParts(player)
    local missing = {}
    for _, spec in ipairs(S.INSTALL_ITEMS) do
        if not parts[spec.key] then missing[#missing + 1] = S.specLabel(spec) end
    end
    if not hasElectricalLevelOne(player) then missing[#missing + 1] = T("ContextMenu_VHSQueue_ReqElectrical", "Electrical level 1") end
    if not sameTileStorage(tv) then missing[#missing + 1] = T("ContextMenu_VHSQueue_ReqStorage", "storage on the TV tile") end
    if not nearbyComputer(tv, PC_RANGE) then missing[#missing + 1] = T("ContextMenu_VHSQueue_ReqComputer", "nearby Desktop Computer") end
    return #missing == 0, missing, parts
end

function VHSQueue.showInstallationRequirements(tv)
    if not isPremiumTelevision(tv) then
        showScreen(T("ContextMenu_VHSQueue_Title", "VHS Batch Play Programme"), T("ContextMenu_VHSQueue_NotPremium", "This is not a Premium Technologies Television.\n\nThe programme requires a Premium Technologies Television."))
        return
    end
    local valid, missing = stationRequirements(getPlayer(), tv)
    if valid then
        showScreen(T("ContextMenu_VHSQueue_Title", "VHS Batch Play Programme"), T("ContextMenu_VHSQueue_ReqReady", "All installation requirements are present.\n\nChoose Install VHS Batch Play Programme to configure this TV."))
    else
        showScreen(T("ContextMenu_VHSQueue_Title", "VHS Batch Play Programme"), T("ContextMenu_VHSQueue_ReqMissing", "Installation requirements missing:") .. "\n\n- " .. table.concat(missing, "\n- "))
    end
end

local function removeItem(item)
    local container = safeCall(item, "getContainer")
    if not container then return false end
    safeCall(container, "Remove", item)
    return not safeCall(container, "contains", item)
end

local function installStationLocally(tv)
    local player = getPlayer()
    local valid, missing, parts = stationRequirements(player, tv)
    if not valid then
        say(T("ContextMenu_VHSQueue_ServerMissing", "Cannot install programme. Missing: ") .. table.concat(missing, ", "))
        return
    end

    -- A new station has no stored links yet. Record the hardware that passed
    -- the installation requirements check, rather than trying to resolve
    -- links that are only written below.
    local storage = sameTileStorage(tv)
    local pc = nearbyComputer(tv, PC_RANGE)
    if not storage or not pc then
        return say(T("IGUI_VHSQueue_MsgInstallNeedStoragePc", "Cannot install programme. The required storage or Desktop Computer could not be read."))
    end
    local tx, ty, tz = getCoordinates(tv)
    local sx, sy, sz = getCoordinates(storage)
    local px, py, pz = getCoordinates(pc)
    if not tx or not sx or not px then
        return say(T("IGUI_VHSQueue_MsgInstallNeedCoords", "Cannot install programme. The station hardware coordinates could not be read."))
    end
    for _, key in ipairs(S.CONSUMABLE_KEYS) do
        removeItem(parts[key])
    end

    local tvData = getModData(tv)
    tvData.vhsQueueInstalled = true
    tvData.vhsQueuePcX, tvData.vhsQueuePcY, tvData.vhsQueuePcZ = px, py, pz
    tvData.vhsQueueStorageX, tvData.vhsQueueStorageY, tvData.vhsQueueStorageZ = sx, sy, sz
    tvData.vhsQueueTvX, tvData.vhsQueueTvY, tvData.vhsQueueTvZ = tx, ty, tz

    local pcData = getModData(pc)
    if pcData then
        pcData.vhsQueueController = true
        pcData.vhsQueueTvX, pcData.vhsQueueTvY, pcData.vhsQueueTvZ = tx, ty, tz
    end

    VHSQueue.selectedDevice = tv
    VHSQueue.selectedPC = pc
    VHSQueue.selectedStorage = storage
    say(T("IGUI_VHSQueue_MsgInstallDone", "VHS Batch Play Programme installed. The TV is now a VHS station."))
end

local function installStation(tv)
    if isClient and isClient() then
        local tx, ty, tz = getCoordinates(tv)
        if not tx then
            say(T("IGUI_VHSQueue_MsgInstallTvCoords", "Cannot install programme. The TV location could not be read."))
            return
        end
        sendClientCommand(getPlayer(), "VHSQueue", "installStation", {
            tvX = tx,
            tvY = ty,
            tvZ = tz,
        })
        say(T("IGUI_VHSQueue_MsgInstallRequest", "Installation request sent to the VHSQ server..."))
        return
    end
    installStationLocally(tv)
end

local function handleServerCommand(module, command, args)
    if module ~= "VHSQueue" or not args then return end
    if command == "batchResult" then
        if args.success and args.running then
            VHSQueue.state = "remote"
            VHSQueue.blockedReason = nil
        else
            VHSQueue.state = "idle"
            VHSQueue.queue = {}
            VHSQueue.currentTape = nil
            VHSQueue.ejectAttempts = 0
            VHSQueue.blockedReason = args.success and nil or args.message
        end
        say(args.message or T("IGUI_VHSQueue_MsgServerUpdate", "VHSQueue server update complete."))
        return
    end
    if command == "stationResult" then
        if args.action == "masterReset" then
            local tv = findObjectAt(args.tvX, args.tvY, args.tvZ, function(object)
                return isPremiumTelevision(object) or isInstalled(object)
            end)
            local data = tv and getModData(tv)
            if data then
                for _, key in ipairs(S.STATION_KEYS) do data[key] = nil end
            end
            VHSQueue.selectedDevice = nil
            VHSQueue.selectedPC = nil
            VHSQueue.selectedStorage = nil
            VHSQueue.state = "idle"
            VHSQueue.queue = {}
            VHSQueue.currentTape = nil
            VHSQueue.blockedReason = nil
            say(args.message or T("IGUI_VHSQueue_MsgMasterResetClientDone", "MASTER RESET complete. Install VHSQueue again."))
            return
        end
        if args.success then
            local tv = findObjectAt(args.tvX, args.tvY, args.tvZ, function(object)
                return isInstalled(object)
            end)
            if tv then
                VHSQueue.selectedDevice = tv
                VHSQueue.selectedPC = linkedComputer(tv)
                VHSQueue.selectedStorage = linkedStorage(tv)
            end
            VHSQueue.state = "idle"
            VHSQueue.queue = {}
            VHSQueue.currentTape = nil
        end
        say(args.message or T("IGUI_VHSQueue_MsgStationUpdate", "VHSQueue station update complete."))
        return
    end
    if command ~= "installResult" then return end
    if args.success then
        local tv = findObjectAt(args.tvX, args.tvY, args.tvZ, function(object)
            return isInstalled(object)
        end)
        if tv then
            VHSQueue.selectedDevice = tv
            VHSQueue.selectedPC = linkedComputer(tv)
            VHSQueue.selectedStorage = linkedStorage(tv)
        end
        say(args.message or T("IGUI_VHSQueue_MsgInstallDone", "VHS Batch Play Programme installed. The TV is now a VHS station."))
    else
        say(args.message or T("IGUI_VHSQueue_MsgInstallRejected", "The VHSQ server rejected the installation request."))
    end
end

local function diagnosticsHeader()
    return T("IGUI_VHSQueue_DiagHeaderTitle", "VHS-BATCH PLAY PROGRAMME v") .. VHSQueue.VERSION .. "\n"
        .. T("IGUI_VHSQueue_DiagHeaderSystem", "ADVANCED HOME VIDEO MANAGEMENT SYSTEM") .. "\n"
        .. T("IGUI_VHSQueue_DiagHeaderCopyright", "COPYRIGHT 1993 VHSQ SYSTEMS") .. "\n"
        .. "----------------------------------------\n\n"
end

local function stationStatus(tv)
    local header = diagnosticsHeader()
    if not tv or not isInstalled(tv) then
        return header .. T("IGUI_VHSQueue_DiagStateNotInstalled",
            "SYSTEM STATUS: NOT INSTALLED\n\n"
            .. "This Premium Technologies Television is not configured.\n"
            .. "Run the installation programme to continue.")
    end
    local storage = linkedStorage(tv)
    if not storage then
        return header .. T("IGUI_VHSQueue_DiagStateStorageLost",
            "SYSTEM STATUS: PAUSED\n\n"
            .. "FAULT 04: VHS STORAGE LINK LOST\n\n"
            .. "The VHS container must occupy the same tile as the television.\n"
            .. "OPERATOR ACTION: Restore the container and select RECONNECT.")
    end
    local pc = linkedComputer(tv)
    if not pc then
        return header .. T("IGUI_VHSQueue_DiagStatePcLost",
            "SYSTEM STATUS: PAUSED\n\n"
            .. "FAULT 07: DESKTOP COMPUTER LINK LOST\n\n"
            .. "The computer must be within three tiles of the television.\n"
            .. "OPERATOR ACTION: Restore the computer link and select RECONNECT.")
    end
    local pcDistance = distance(tv, pc)
    if not pcDistance or pcDistance > PC_RANGE then
        return header .. T("IGUI_VHSQueue_DiagStatePcRange",
            "SYSTEM STATUS: PAUSED\n\n"
            .. "FAULT 08: COMPUTER LINK OUT OF RANGE\n\n"
            .. "Maximum cable/network distance is three tiles.\n"
            .. "OPERATOR ACTION: Move the computer closer and select RECONNECT.")
    end
    if VHSQueue.blockedReason then
        return header .. T("IGUI_VHSQueue_DiagStateBlockedPrefix",
            "SYSTEM STATUS: PAUSED\n\n"
            .. "FAULT 99: OPERATOR INTERVENTION REQUIRED\n\n")
            .. tostring(VHSQueue.blockedReason) .. "\n\n"
            .. T("IGUI_VHSQueue_DiagActionCorrect",
                "OPERATOR ACTION: Correct the fault, then select RECONNECT.")
    end
    if VHSQueue.state == "playing" or VHSQueue.state == "remote" then
        return header .. T("IGUI_VHSQueue_DiagStatePlayingPrefix",
            "SYSTEM STATUS: PLAYBACK IN PROGRESS\n\n"
            .. "TV/VCR LINK .............. ONLINE\n"
            .. "COMPUTER LINK ............ ONLINE\n"
            .. "CURRENT PROGRAMME ........ ")
            .. tostring(VHSQueue.currentTape or T("IGUI_VHSQueue_DiagMediaFallback", "VHS MEDIA"))
            .. T("IGUI_VHSQueue_DiagStatePlayingSuffix",
                "\n\nPLEASE DO NOT ADJUST THE EQUIPMENT.")
    end
    if VHSQueue.state ~= "idle" then
        return header .. T("IGUI_VHSQueue_DiagStateQueuePrefix",
            "SYSTEM STATUS: QUEUE READY\n\n"
            .. "TV/VCR LINK .............. ONLINE\n"
            .. "COMPUTER LINK ............ ONLINE\n"
            .. "UNWATCHED TAPES .......... ")
            .. tostring(#VHSQueue.queue)
            .. T("IGUI_VHSQueue_DiagStateQueueSuffix",
                "\n\nSELECT START TO BEGIN AUTOMATED PLAYBACK.")
    end
    return header .. T("IGUI_VHSQueue_DiagStateStandby",
        "SYSTEM STATUS: STANDBY\n\n"
        .. "TV/VCR LINK .............. ONLINE\n"
        .. "COMPUTER LINK ............ ONLINE\n"
        .. "PROGRAMME MEMORY ......... OK\n\n"
        .. "READY FOR UNWATCHED MEDIA.")
end

showScreen = function(title, text)
    local ok = pcall(require, "ISUI/ISModalDialog")
    if ok and ISModalDialog then
        local x, y = 0, 0
        local sizeOk, screenW, screenH = pcall(function()
            local core = getCore()
            return core:getScreenWidth(), core:getScreenHeight()
        end)
        if sizeOk and screenW and screenH then
            x = math.max(0, math.floor((screenW - 520) / 2))
            y = math.max(0, math.floor((screenH - 260) / 2))
        end
        local modal = ISModalDialog:new(x, y, 520, 260, text, false, nil, nil)
        modal.title = title
        modal:initialise()
        modal:addToUIManager()
        modal:bringToTop()
    else
        say(text)
    end
end

local function requestStationCommand(command, tv, pc, storage)
    local tx, ty, tz = getCoordinates(tv)
    if not tx then return false end
    local pcx, pcy, pcz = getCoordinates(pc)
    local sx, sy, sz = getCoordinates(storage)
    sendClientCommand(getPlayer(), "VHSQueue", command, {
        tvX = tx, tvY = ty, tvZ = tz,
        pcX = pcx, pcY = pcy, pcZ = pcz,
        storageX = sx, storageY = sy, storageZ = sz,
    })
    return true
end

local function reconnectHardware(tv)
    local pc = nearbyComputer(tv, PC_RANGE)
    local storage = sameTileStorage(tv)
    if not pc or not storage then
        return fail(T("IGUI_VHSQueue_MsgReconnectNeedHardware", "Replacement hardware must include a nearby Desktop Computer and storage on the TV tile."))
    end
    if isClient and isClient() then
        requestStationCommand("reconnectStation", tv, pc, storage)
        return say(T("IGUI_VHSQueue_MsgReconnectRequest", "Hardware reconnect request sent to the VHSQ server..."))
    end
    local tvData = getModData(tv)
    local tx, ty, tz = getCoordinates(tv)
    local px, py, pz = getCoordinates(pc)
    local sx, sy, sz = getCoordinates(storage)
    if not tvData or not tx or not px or not sx then
        return fail(T("IGUI_VHSQueue_MsgReconnectCoords", "Replacement hardware coordinates could not be read."))
    end

    local oldPc = linkedComputer(tv)
    if oldPc and oldPc ~= pc then
        local oldData = getModData(oldPc)
        if oldData then
            oldData.vhsQueueController = nil
            oldData.vhsQueueTvX, oldData.vhsQueueTvY, oldData.vhsQueueTvZ = nil, nil, nil
        end
    end

    tvData.vhsQueuePcX, tvData.vhsQueuePcY, tvData.vhsQueuePcZ = px, py, pz
    tvData.vhsQueueStorageX, tvData.vhsQueueStorageY, tvData.vhsQueueStorageZ = sx, sy, sz
    local pcData = getModData(pc)
    if pcData then
        pcData.vhsQueueController = true
        pcData.vhsQueueTvX, pcData.vhsQueueTvY, pcData.vhsQueueTvZ = tx, ty, tz
    end
    say(T("IGUI_VHSQueue_MsgReconnectDone", "Hardware reconnected. The replacement PC and storage are now linked."))
    return VHSQueue.reconnect()
end

local function resetLocally(tv)
    local data = getDeviceData(tv)
    local storage = linkedStorage(tv) or sameTileStorage(tv)
    if data and safeCall(data, "hasMedia") and storage then
        if safeCall(data, "isPlayingMedia") then safeCall(data, "StopPlayMedia") end
        safeCall(data, "removeMediaItem", getContainer(storage))
    end
    local pc = linkedComputer(tv)
    local tvData = getModData(tv)
    if tvData then
        for _, key in ipairs(S.STATION_KEYS) do tvData[key] = nil end
    end
    if pc then
        local pcData = getModData(pc)
        if pcData then
            pcData.vhsQueueController = nil
            pcData.vhsQueueTvX, pcData.vhsQueueTvY, pcData.vhsQueueTvZ = nil, nil, nil
        end
    end
    VHSQueue.state = "idle"
    VHSQueue.queue = {}
    VHSQueue.currentTape = nil
    VHSQueue.blockedReason = nil
    VHSQueue.ejectAttempts = 0
    VHSQueue.selectedPC = nil
    VHSQueue.selectedStorage = nil
    disableQueuePolling()
    say(T("IGUI_VHSQueue_MsgMasterResetDone", "VHSQueue MASTER RESET complete. The station must be installed again."))
end

local function masterReset(tv)
    if isClient and isClient() then
        requestStationCommand("masterReset", tv)
        return say(T("IGUI_VHSQueue_MsgMasterResetRequest", "MASTER RESET request sent. The station will return to factory state..."))
    end
    return resetLocally(tv)
end

fail = function(message)
    VHSQueue.state = "blocked"
    VHSQueue.blockedReason = message
    disableQueuePolling()
    say(T("IGUI_VHSQueue_MsgPaused", "VHS Batch paused: ") .. message)
end

local function storageTapes(storage, player)
    local result = {}
    local total = 0
    local alreadyFinished = 0
    local container = getContainer(storage)
    if not container then return result, total, alreadyFinished end
    for _, item in ipairs(inventoryItems(container)) do
        if isVHS(item) then
            total = total + 1
            if playerFinishedVHS(player, item) then
                alreadyFinished = alreadyFinished + 1
            else
                result[#result + 1] = item
            end
        end
    end
    return result, total, alreadyFinished
end

local function stationReady()
    local tv = VHSQueue.selectedDevice
    local data = getDeviceData(tv)
    if not data or not isInstalled(tv) then return false, T("IGUI_VHSQueue_MsgStationGone", "TV station no longer exists.") end
    local storage = linkedStorage(tv)
    if not storage or not sameSquare(tv, storage) then
        return false, T("IGUI_VHSQueue_MsgStorageMissing", "the linked storage container is missing or no longer on the TV tile.")
    end
    local pc = linkedComputer(tv)
    local d = pc and distance(tv, pc)
    if not d or d > PC_RANGE then
        return false, T("IGUI_VHSQueue_MsgPcMissing", "the linked Desktop Computer is missing or more than three tiles away.")
    end
    if not safeCall(data, "getIsTurnedOn") then return false, T("IGUI_VHSQueue_MsgTvOff", "TV is turned off.") end
    return true
end

local function isMoveableTelevisionItem(item)
    local text = S.itemToken(item) .. " "
        .. tostring(safeCall(item, "getDisplayName") or "") .. " "
        .. tostring(safeCall(item, "getWorldTexture") or "") .. " "
        .. tostring(safeCall(item, "getWorldStaticItem") or "")
    return containsAny(text, {"PREMIUMTECHNOLOGIES", "TELEVISION", "TVWIDE", "MOVEABLESTV"})
end

local function findTransferredTelevisionItem(player, television)
    local inventory = player and safeCall(player, "getInventory")
    local deviceData = getDeviceData(television)
    if not inventory or not deviceData then return nil end
    for _, item in ipairs(inventoryItems(inventory)) do
        if isMoveableTelevisionItem(item) and safeCall(item, "getDeviceData") == deviceData then
            return item
        end
    end
    return nil
end

local function rememberMovedStation(object)
    -- In MP this client callback is not authoritative. It previously copied
    -- an old TV's local marker onto any replacement TV after deletion.
    if isClient and isClient() then return end
    if not isInstalled(object) then return end
    local player = getPlayer()
    local item = findTransferredTelevisionItem(player, object)
    if not item then
        log("Could not identify the picked-up television item; station marker was not transferred.")
        return
    end
    if copyStationDataToObject(object, item) then
        log("VHS station marker copied to the picked-up television.")
    end
end

local function onObjectAboutToBeRemoved(object)
    rememberMovedStation(object)
end

local function onObjectAdded(object)
    if isClient and isClient() then return end
    local item = findTransferredTelevisionItem(getPlayer(), object)
    if item and isInstalled(item) and not isInstalled(object) then
        copyStationDataToObject(item, object)
    end
    if not isInstalled(object) then return end
    VHSQueue.selectedDevice = object
    VHSQueue.selectedPC = linkedComputer(object)
    VHSQueue.selectedStorage = linkedStorage(object)
    log("VHS station marker restored on the placed television.")
end

function VHSQueue.start()
    local tv = VHSQueue.selectedDevice
    local player = getPlayer()
    local ready, reason = stationReady()
    if not ready then return fail(reason) end
    if isClient and isClient() then
        local x, y, z = getCoordinates(tv)
        if not x then return fail(T("IGUI_VHSQueue_MsgStationCoords", "TV station location could not be read.")) end
        sendClientCommand(player, "VHSQueue", "startBatch", { tvX = x, tvY = y, tvZ = z })
        VHSQueue.state = "remote"
        return say(T("IGUI_VHSQueue_MsgStartRequest", "VHS Batch start request sent to the VHSQ server..."))
    end
    local storage = linkedStorage(tv)
    VHSQueue.selectedStorage = storage
    VHSQueue.selectedPC = linkedComputer(tv)
    local tapes, total, alreadyFinished = storageTapes(storage, player)
    if #tapes == 0 then
        VHSQueue.queue = {}
        VHSQueue.currentTape = nil
        VHSQueue.blockedReason = nil
        VHSQueue.state = "idle"
        disableQueuePolling()
        if total > 0 and alreadyFinished == total then
            return say(T("IGUI_VHSQueue_MsgNoUnwatched", "VHS Batch found no unwatched tapes for this character."))
        end
        return say(T("IGUI_VHSQueue_MsgNoTapes", "VHS Batch found no VHS tapes in the storage container."))
    end
    VHSQueue.queue = tapes
    VHSQueue.currentTape = nil
    VHSQueue.blockedReason = nil
    VHSQueue.state = "queued"
    VHSQueue.tickCounter = VHSQueue.POLL_INTERVAL
    enableQueuePolling()
    local skipped = ""
    if alreadyFinished > 0 then
        skipped = " " .. string.format(T("IGUI_VHSQueue_MsgSkipped", "(skipped %d already watched)"), alreadyFinished)
    end
    say(string.format(T("IGUI_VHSQueue_MsgStarted", "VHS Batch started with %d unwatched tape(s)."), #VHSQueue.queue) .. skipped)
end

function VHSQueue.stop()
    if isClient and isClient() then
        local tv = VHSQueue.selectedDevice
        local x, y, z = getCoordinates(tv)
        if not x then return fail(T("IGUI_VHSQueue_MsgStationCoords", "TV station location could not be read.")) end
        sendClientCommand(getPlayer(), "VHSQueue", "stopBatch", { tvX = x, tvY = y, tvZ = z })
        VHSQueue.state = "idle"
        VHSQueue.queue = {}
        VHSQueue.currentTape = nil
        VHSQueue.blockedReason = nil
        return say(T("IGUI_VHSQueue_MsgStopRequest", "VHS Batch stop request sent to the VHSQ server..."))
    end
    local message = T("IGUI_VHSQueue_MsgStopped", "VHS Batch stopped.")
    if stationReady() then
        local data = getDeviceData(VHSQueue.selectedDevice)
        if data and safeCall(data, "hasMedia") then
            if safeCall(data, "isPlayingMedia") then safeCall(data, "StopPlayMedia") end
            local storage = linkedStorage(VHSQueue.selectedDevice)
            if storage then safeCall(data, "removeMediaItem", getContainer(storage)) end
            if safeCall(data, "hasMedia") then
                message = T("IGUI_VHSQueue_MsgStopTapeStuck", "VHS Batch stopped. The tape could not be returned to storage; use MASTER RESET to force-eject it.")
            else
                message = T("IGUI_VHSQueue_MsgStopTapeReturned", "VHS Batch stopped. Current tape returned to storage.")
                log("Ejected VHS tape.")
            end
        end
    end
    VHSQueue.state = "idle"
    VHSQueue.queue = {}
    VHSQueue.currentTape = nil
    VHSQueue.blockedReason = nil
    VHSQueue.ejectAttempts = 0
    disableQueuePolling()
    say(message)
end

function VHSQueue.reconnect()
    local tv = VHSQueue.selectedDevice
    local ready, reason = stationReady()
    if not ready then return fail(reason) end
    VHSQueue.selectedStorage = linkedStorage(tv)
    VHSQueue.selectedPC = linkedComputer(tv)
    VHSQueue.blockedReason = nil
    local data = getDeviceData(tv)
    local recoveredStrand = false
    if safeCall(data, "hasMedia") then
        if safeCall(data, "isPlayingMedia") then
            VHSQueue.state = "playing"
        else
            local storage = linkedStorage(tv)
            safeCall(data, "removeMediaItem", getContainer(storage))
            if safeCall(data, "hasMedia") then
                return fail(T("IGUI_VHSQueue_MsgReconnectTapeStuck", "A tape remains stuck in the VCR. Use MASTER RESET to force-eject it."))
            end
            recoveredStrand = true
            log("Ejected stranded VHS tape during reconnect.")
            VHSQueue.state = #VHSQueue.queue > 0 and "queued" or "idle"
        end
    elseif #VHSQueue.queue > 0 then
        VHSQueue.state = "queued"
    else
        VHSQueue.state = "idle"
    end
    if VHSQueue.state == "idle" then disableQueuePolling() else enableQueuePolling() end
    if recoveredStrand then
        return say(T("IGUI_VHSQueue_MsgReconnectStranded", "VHS Batch station reconnected. A stranded tape was returned to storage."))
    end
    say(T("IGUI_VHSQueue_MsgReconnectStation", "VHS Batch station reconnected."))
end

local function processQueue()
    local tv = VHSQueue.selectedDevice
    local data = getDeviceData(tv)
    if not data then return fail(T("IGUI_VHSQueue_MsgVcrGone", "TV/VCR no longer exists.")) end

    if VHSQueue.state == "queued" then
        local ready, reason = stationReady()
        if not ready then return fail(reason) end
        if safeCall(data, "hasMedia") then return fail(T("IGUI_VHSQueue_MsgVcrHasTape", "TV/VCR already contains another tape.")) end
        local tape = VHSQueue.queue[1]
        if not tape then
            VHSQueue.state = "idle"
            VHSQueue.blockedReason = nil
            disableQueuePolling()
            return say(T("IGUI_VHSQueue_MsgComplete", "VHS Batch complete."))
        end
        VHSQueue.currentTape = tape
        local sourceContainer = safeCall(tape, "getContainer")
        if not sourceContainer or not removeItem(tape) then
            return fail(T("IGUI_VHSQueue_MsgRemoveFailed", "VHS could not be removed from the linked storage."))
        end
        safeCall(data, "addMediaItem", tape)
        if not safeCall(data, "hasMedia") then
            safeCall(sourceContainer, "AddItem", tape)
            return fail(T("IGUI_VHSQueue_MsgInsertFailed", "VHS was not inserted."))
        end
        table.remove(VHSQueue.queue, 1)
        VHSQueue.state = "starting"
        log("Inserted VHS tape.")
        return
    end

    if VHSQueue.state == "starting" then
        safeCall(data, "StartPlayMedia")
        VHSQueue.state = "playing"
        return
    end

    if VHSQueue.state == "playing" then
        if safeCall(data, "isPlayingMedia") then return end
        local ready, reason = stationReady()
        if not ready then return fail(reason .. " " .. T("IGUI_VHSQueue_MsgTapeRemains", "Tape remains in the VCR.")) end
        VHSQueue.state = "ejecting"
        VHSQueue.ejectAttempts = 0
        return
    end

    if VHSQueue.state == "ejecting" then
        if not safeCall(data, "hasMedia") then
            VHSQueue.currentTape = nil
            VHSQueue.blockedReason = nil
            VHSQueue.ejectAttempts = 0
            VHSQueue.state = "queued"
            return
        end
        VHSQueue.ejectAttempts = VHSQueue.ejectAttempts + 1
        if VHSQueue.ejectAttempts > 5 then
            return fail(T("IGUI_VHSQueue_MsgTapeStuck", "the tape is stuck in the VCR; MASTER RESET will force-eject it."))
        end
        local storage = linkedStorage(tv)
        if not storage then
            return fail(T("IGUI_VHSQueue_MsgStorageMissingTape", "the linked storage container is missing; the tape remains in the VCR."))
        end
        safeCall(data, "removeMediaItem", getContainer(storage))
        return
    end
end

onTick = function()
    if VHSQueue.state == "idle" or VHSQueue.state == "blocked" then return end
    VHSQueue.tickCounter = VHSQueue.tickCounter - 1
    if VHSQueue.tickCounter > 0 then return end
    VHSQueue.tickCounter = VHSQueue.POLL_INTERVAL
    processQueue()
end

local function addWorldMenuEntry(playerNum, context, worldobjects)
    local tv
    for _, object in ipairs(worldobjects) do
        if not tv and isTelevision(object) then tv = object end
    end

    -- Once the server has synchronized the installation marker, trust that
    -- marker for the station controls. A connected client may not be able to
    -- classify the vanilla TV's device-name/sprite fields exactly like the
    -- installing client, but it can still safely identify the configured TV.
    if tv and (isPremiumTelevision(tv) or isInstalled(tv)) then
        if not isInstalled(tv) then
            context:addOption(T("ContextMenu_VHSQueue_MenuCheck", "VHS Batch: Check Installation Requirements"), tv, VHSQueue.showInstallationRequirements)
            context:addOption(T("ContextMenu_VHSQueue_MenuInstall", "Install VHS Batch Play Programme"), tv, installStation)
        else
            VHSQueue.selectedDevice = tv
            context:addOption(T("ContextMenu_VHSQueue_MenuStart", "VHS Batch: Start Playback"), nil, VHSQueue.start)

            local deviceData = getDeviceData(tv)
            local hasTape = deviceData ~= nil and safeCall(deviceData, "hasMedia") == true
            local sessionRunning = VHSQueue.state ~= "idle"
                and VHSQueue.state ~= "blocked"
                and VHSQueue.selectedDevice == tv
            if sessionRunning then
                context:addOption(T("ContextMenu_VHSQueue_MenuStop", "VHS Batch: Stop Playback"), nil, VHSQueue.stop)
            elseif hasTape then
                context:addOption(T("ContextMenu_VHSQueue_MenuRetrieve", "VHS Batch: Retrieve Tape"), tv, VHSQueue.stop)
            end

            context:addOption(T("ContextMenu_VHSQueue_MenuReconnect", "VHS Batch: Reconnect Hardware"), tv, reconnectHardware)
            context:addOption(T("ContextMenu_VHSQueue_MenuDiagnostics", "VHS Batch: Diagnostics"), tv, function(target) showScreen(T("ContextMenu_VHSQueue_DiagTitle", "VHS-BATCH Diagnostics"), stationStatus(target)) end)
            context:addOption(T("ContextMenu_VHSQueue_MenuReset", "VHS Batch: MASTER RESET (Reinstall)"), tv, masterReset)
        end
    end

end

Events.OnFillWorldObjectContextMenu.Add(addWorldMenuEntry)
if Events.OnServerCommand then
    Events.OnServerCommand.Add(handleServerCommand)
end
if Events.OnObjectAboutToBeRemoved then
    Events.OnObjectAboutToBeRemoved.Add(onObjectAboutToBeRemoved)
end
if Events.OnObjectAdded then
    Events.OnObjectAdded.Add(onObjectAdded)
end

log("Loaded station probe " .. VHSQueue.VERSION)
