VHSQueueServer = VHSQueueServer or {}

local S = VHSQueueShared

local safeCall = S.safeCall
local getCoordinates = S.getCoordinates
local distance = S.distance
local findObjectAt = S.findObjectAt
local isPremiumTelevision = S.isPremiumTelevision
local isDesktopComputer = S.isDesktopComputer
local containerOf = S.containerOf
local sameTileStorage = S.sameTileStorage
local nearbyComputer = S.nearbyComputer
local linkedComputer = S.linkedComputer
local linkedStorage = S.linkedStorage
local inventoryItems = S.inventoryItems
local isVHS = S.isVHS
local mediaItemId = S.mediaItemId
local mediaKindLabel = S.mediaKindLabel
local installationParts = S.installationParts
local hasElectricalLevelOne = S.hasElectricalLevelOne
local playerFinishedVHS = S.playerFinishedVHS
local PC_RANGE = S.PC_RANGE

local function getModData(object)
    return object and safeCall(object, "getModData") or nil
end

-- Build 42 transmits IsoObject ModData through the object method.  The old
-- sendObjectModData global is not part of the server Lua API; calling it
-- aborts the command after the server has already changed the marker/items.
local function transmitModData(object)
    return safeCall(object, "transmitModData")
end

local function isInstalledMarker(object)
    local data = getModData(object)
    return data and data.vhsQueueInstalled == true or false
end

local function isStationTv(object)
    return isPremiumTelevision(object) or isInstalledMarker(object)
end

local function isNearStation(player, tv)
    local d = distance(player, tv)
    return d ~= nil and d <= 3
end

local function samePlayer(a, b)
    if a == b then return true end
    local aId = safeCall(a, "getOnlineID")
    local bId = safeCall(b, "getOnlineID")
    return aId ~= nil and bId ~= nil and aId == bId
end

local function onlinePlayerList()
    if type(getOnlinePlayers) == "function" then
        local ok, list = pcall(getOnlinePlayers)
        if ok and list then return list end
    end
    if type(getPlayers) == "function" then
        local ok, list = pcall(getPlayers)
        if ok and list then return list end
    end
    return nil
end

local function playerOnline(player)
    if not player then return false end
    local list = onlinePlayerList()
    if not list then return true end
    local size = safeCall(list, "size") or 0
    for index = 0, size - 1 do
        local candidate = safeCall(list, "get", index)
        if candidate and samePlayer(candidate, player) then return true end
    end
    return false
end

local function removeItem(item)
    local container = safeCall(item, "getContainer")
    if not container then return false end
    safeCall(container, "Remove", item)
    local removed = not safeCall(container, "contains", item)
    -- Build 42 inventory is server-side. Mirror the vanilla server pattern so
    -- the initiating client receives the removal immediately as well.
    if removed and type(sendRemoveItemFromContainer) == "function" then
        pcall(sendRemoveItemFromContainer, container, item)
    end
    return removed
end

local function restoreItem(container, item)
    if not container or not item then return false end
    local restored = safeCall(container, "AddItem", item)
    if not restored and not safeCall(container, "contains", item) then return false end
    if type(sendAddItemToContainer) == "function" then
        pcall(sendAddItemToContainer, container, item)
    end
    return true
end

local function reply(player, success, message, tv, pc, storage)
    local x, y, z = getCoordinates(tv)
    local pcx, pcy, pcz = getCoordinates(pc)
    local sx, sy, sz = getCoordinates(storage)
    sendServerCommand(player, "VHSQueue", "installResult", {
        success = success,
        message = message,
        messageKey = S.serverTextKey(message),
        tvX = x, tvY = y, tvZ = z,
        pcX = pcx, pcY = pcy, pcZ = pcz,
        storageX = sx, storageY = sy, storageZ = sz,
    })
end

local function installStation(player, args)
    local tx, ty, tz = tonumber(args.tvX), tonumber(args.tvY), tonumber(args.tvZ)
    if not tx or not ty or not tz then
        reply(player, false, S.text("IGUI_VHSQueue_SrvTvUnknown", "The VHSQ server could not identify that television."))
        return
    end

    local tv = findObjectAt(tx, ty, tz, isPremiumTelevision)
    if not tv then
        reply(player, false, S.text("IGUI_VHSQueue_SrvPremiumNotFound", "The Premium Technologies Television could not be found."), tv)
        return
    end
    local tvData = getModData(tv)
    if not tvData or tvData.vhsQueueInstalled == true then
        reply(player, false, S.text("IGUI_VHSQueue_SrvAlreadyInstalled", "This television already has VHSQueue installed."), tv)
        return
    end
    if not isNearStation(player, tv) then
        reply(player, false, S.text("IGUI_VHSQueue_SrvMoveCloserInstall", "Move closer to the television before installing VHSQueue."), tv)
        return
    end

    local storage = sameTileStorage(tv)
    local pc = nearbyComputer(tv, PC_RANGE)
    local parts = installationParts(player)
    local missing = {}
    for _, spec in ipairs(S.INSTALL_ITEMS) do
        if not parts[spec.key] then missing[#missing + 1] = S.specLabel(spec) end
    end
    if not hasElectricalLevelOne(player) then missing[#missing + 1] = S.text("ContextMenu_VHSQueue_ReqElectrical", "Electrical level 1") end
    if not storage then missing[#missing + 1] = S.text("ContextMenu_VHSQueue_ReqStorage", "storage on the TV tile") end
    if not pc then missing[#missing + 1] = S.text("ContextMenu_VHSQueue_ReqComputer", "nearby Desktop Computer") end
    if #missing > 0 then
        reply(player, false, S.text("ContextMenu_VHSQueue_ServerMissing", "Cannot install programme. Missing: ") .. table.concat(missing, ", "), tv)
        return
    end

    local consumed = {}
    for _, key in ipairs(S.CONSUMABLE_KEYS) do
        local item = parts[key]
        local originalContainer = safeCall(item, "getContainer")
        if not originalContainer or not removeItem(item) then
            local rollbackComplete = true
            for index = #consumed, 1, -1 do
                local entry = consumed[index]
                if not restoreItem(entry.container, entry.item) then rollbackComplete = false end
            end
            local message = S.text("IGUI_VHSQueue_SrvConsumeFailed", "The VHSQ server could not consume the installation parts safely. No station was installed.")
            if not rollbackComplete then
                message = message .. " " .. S.text("IGUI_VHSQueue_SrvConsumeRollbackFailed", "Some parts could not be restored; check the server log.")
                print("[VHSQueue] Installation rollback was incomplete at " .. tostring(tx) .. "," .. tostring(ty) .. "," .. tostring(tz))
            end
            reply(player, false, message, tv)
            return
        end
        consumed[#consumed + 1] = { container = originalContainer, item = item }
    end

    local pcx, pcy, pcz = getCoordinates(pc)
    local sx, sy, sz = getCoordinates(storage)
    if not pcx or not sx then
        for index = #consumed, 1, -1 do
            local entry = consumed[index]
            restoreItem(entry.container, entry.item)
        end
        reply(player, false, S.text("IGUI_VHSQueue_SrvCoordsFailed", "The VHSQ server could not read the station hardware coordinates. No station was installed."), tv)
        return
    end

    tvData.vhsQueueInstalled = true
    tvData.vhsQueuePcX, tvData.vhsQueuePcY, tvData.vhsQueuePcZ = pcx, pcy, pcz
    tvData.vhsQueueStorageX, tvData.vhsQueueStorageY, tvData.vhsQueueStorageZ = sx, sy, sz
    tvData.vhsQueueTvX, tvData.vhsQueueTvY, tvData.vhsQueueTvZ = tx, ty, tz
    local pcData = getModData(pc)
    if pcData then
        pcData.vhsQueueController = true
        pcData.vhsQueueTvX, pcData.vhsQueueTvY, pcData.vhsQueueTvZ = tx, ty, tz
    end
    transmitModData(tv)
    if pcData then transmitModData(pc) end
    reply(player, true, S.text("IGUI_VHSQueue_SrvInstallDone", "VHS Batch Play Programme installed. The station is now available to all players."), tv, pc, storage)
end

local function stationResult(player, success, message, tv, action)
    local x, y, z = getCoordinates(tv)
    sendServerCommand(player, "VHSQueue", "stationResult", {
        success = success,
        message = message,
        messageKey = S.serverTextKey(message),
        tvX = x, tvY = y, tvZ = z,
        action = action,
    })
end

-- Build 42 has server-side inventory and timed actions. Keep the complete
-- queue lifecycle here as well: a client only starts/stops a session, while
-- this server advances insert -> start -> playback -> eject in order.
local batchSessions = {}
local processBatchSessions
local batchTickRegistered = false
local batchTickCounter = 0
local SERVER_POLL_INTERVAL = 10
local INITIAL_INSERT_DELAY_MS = 170
local START_PLAYBACK_DELAY_MS = 330
local PLAYBACK_SETTLE_DELAY_MS = 500
local EJECT_DELAY_MS = 170
local NEXT_TAPE_DELAY_MS = 330

local function schedulePhase(session, phase, delayMs)
    session.phase = phase
    session.readyAt = getTimestampMs() + delayMs
end

local function enableBatchProcessing()
    if batchTickRegistered then return end
    batchTickCounter = 0
    Events.OnTick.Add(processBatchSessions)
    batchTickRegistered = true
end

local function isEmpty(tbl)
    for _ in pairs(tbl) do
        return false
    end
    return true
end

local function disableBatchProcessingIfIdle()
    if not batchTickRegistered or not isEmpty(batchSessions) then return end
    Events.OnTick.Remove(processBatchSessions)
    batchTickRegistered = false
    batchTickCounter = 0
end

local function batchKey(tv)
    local x, y, z = getCoordinates(tv)
    return x and (tostring(x) .. ":" .. tostring(y) .. ":" .. tostring(z)) or nil
end

local function batchReply(player, success, message, running)
    if not playerOnline(player) then return end
    sendServerCommand(player, "VHSQueue", "batchResult", {
        success = success,
        message = message,
        messageKey = S.serverTextKey(message),
        running = running == true,
    })
end

local function sendBatchState(session)
    if not session or not playerOnline(session.player) then return end
    sendServerCommand(session.player, "VHSQueue", "batchState", {
        category = session.category,
        phase = session.phase,
        paused = session.paused == true,
        pauseAfterCurrent = session.pauseAfterCurrent == true,
        autoPause = session.autoPause == true,
        pauseReason = session.phase == "paused" and session.pauseReason or nil,
        index = session.index,
        total = #session.ids,
        currentId = session.currentId,
        currentName = session.currentName,
    })
end

local function batchHardware(tv)
    local data = safeCall(tv, "getDeviceData")
    local storage = linkedStorage(tv)
    local pc = linkedComputer(tv)
    if not data or not storage or not pc then return nil, nil, S.text("IGUI_VHSQueue_SrvLinkedMissing", "Linked TV hardware is missing or moved.") end
    local tx, ty, tz = getCoordinates(tv)
    local sx, sy, sz = getCoordinates(storage)
    if not tx or sx ~= tx or sy ~= ty or sz ~= tz then
        return nil, nil, S.text("IGUI_VHSQueue_SrvStorageMoved", "Linked VHS storage is no longer on the TV tile.")
    end
    local d = distance(tv, pc)
    if not d or d > PC_RANGE then
        return nil, nil, S.text("IGUI_VHSQueue_SrvPcFar", "Linked Desktop Computer is no longer within three tiles of the TV.")
    end
    if not safeCall(data, "getIsTurnedOn") then return nil, nil, S.text("IGUI_VHSQueue_SrvTvOff", "TV is turned off.") end
    local container = containerOf(storage)
    if not container then return nil, nil, S.text("IGUI_VHSQueue_SrvStorageUnavailable", "Linked VHS storage is unavailable.") end
    return data, container
end

local function queuedVhsIds(player, container, category)
    local ids = {}
    for _, item in ipairs(inventoryItems(container)) do
        if isVHS(item) and S.matchesCategory(item, category) and not playerFinishedVHS(player, item) then
            local id = mediaItemId(item)
            if id then ids[#ids + 1] = tostring(id) end
        end
    end
    return ids
end

local function findItemById(container, wantedId)
    if not wantedId then return nil end
    for _, item in ipairs(inventoryItems(container)) do
        local id = mediaItemId(item)
        if id and tostring(id) == tostring(wantedId) then return item end
    end
    return nil
end

local function stopBatch(player, args)
    local tx, ty, tz = tonumber(args.tvX), tonumber(args.tvY), tonumber(args.tvZ)
    local tv = findObjectAt(tx, ty, tz, isStationTv)
    if not tv or not isInstalledMarker(tv) then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvNotStation", "This television is not configured as a VHSQueue station."))
    end
    if not isNearStation(player, tv) then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvMoveCloser", "Move closer to the VHSQueue station."))
    end
    local key = batchKey(tv)
    local session = key and batchSessions[key]
    if session and not samePlayer(player, session.player) then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvOnlyStarter", "Only the player who started this VHS Batch can stop it."))
    end
    local data, container, reason = batchHardware(tv)
    local hadMedia = data ~= nil and container ~= nil and safeCall(data, "hasMedia") == true
    local removed = false
    if hadMedia then
        if safeCall(data, "isPlayingMedia") then safeCall(data, "StopPlayMedia") end
        safeCall(data, "removeMediaItem", container)
        removed = safeCall(data, "hasMedia") ~= true
    end
    if key then batchSessions[key] = nil end
    disableBatchProcessingIfIdle()
    if hadMedia and not removed then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvStopTapeStuckPrefix", "VHS Batch stopped, but the tape is still in the VCR")
            .. (reason and (" (" .. tostring(reason) .. ")") or "")
            .. S.text("IGUI_VHSQueue_SrvStopTapeStuckSuffix", "; use MASTER RESET to force-eject it."))
    end
    if hadMedia then
        return batchReply(player, true, S.text("IGUI_VHSQueue_SrvStopTapeReturned", "VHS Batch stopped. Current tape returned to storage."))
    end
    return batchReply(player, true, S.text("IGUI_VHSQueue_SrvStopped", "VHS Batch stopped."))
end

local function startBatch(player, args)
    local category = tostring(args.category or "")
    if not S.validCategory(category) then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvCategoryInvalid", "Unknown VHS programme category."))
    end
    local tx, ty, tz = tonumber(args.tvX), tonumber(args.tvY), tonumber(args.tvZ)
    local tv = findObjectAt(tx, ty, tz, isStationTv)
    if not tv or not isInstalledMarker(tv) then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvNotStation", "This television is not configured as a VHSQueue station."))
    end
    if not isNearStation(player, tv) then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvMoveCloser", "Move closer to the VHSQueue station."))
    end
    local key = batchKey(tv)
    if not key then return batchReply(player, false, S.text("IGUI_VHSQueue_SrvTvCoords", "The TV location could not be read.")) end
    if batchSessions[key] then return batchReply(player, false, S.text("IGUI_VHSQueue_SrvSessionRunning", "A VHS Batch session is already running on this TV.")) end
    local data, container, reason = batchHardware(tv)
    if not data then return batchReply(player, false, reason) end
    if safeCall(data, "hasMedia") then return batchReply(player, false, S.text("IGUI_VHSQueue_SrvVcrHasTape", "TV/VCR already contains another tape.")) end
    local ids = queuedVhsIds(player, container, category)
    if #ids == 0 then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvNoKindTapes", "VHS Batch found no unwatched tapes in the selected programme category."))
    end
    local session = {
        player = player,
        tvX = tx, tvY = ty, tvZ = tz,
        ids = ids,
        index = 1,
        category = category,
        paused = false,
        pauseAfterCurrent = false,
        pendingJump = nil,
        autoPause = args.autoPause == true,
    }
    schedulePhase(session, "insert", INITIAL_INSERT_DELAY_MS)
    batchSessions[key] = session
    enableBatchProcessing()
    sendBatchState(session)
    batchReply(player, true, string.format(
        S.text("IGUI_VHSQueue_SrvStartedKind", "%s batch started with %d unwatched tape(s)."),
        mediaKindLabel(category), #ids), true)
end

-- With "auto-pause without book bonus" on, a skill tape is held back while the
-- player has no XP multiplier for any skill it trains in the played category.
-- Resuming plays the held tape once anyway.
local function lacksBookBonus(session, info)
    if not session.autoPause or session.bonusSkipIndex == session.index then return false end
    if not info or #info.skills == 0 then return false end
    return (S.lacksBonus(info, session.category, S.bonusSet(S.bonusCodes(session.player))))
end

local function holdForBonus(session)
    print("[VHSQueue] Held tape " .. tostring(session.index) .. "/" .. tostring(#session.ids)
        .. " for missing book bonus; bonus skills: " .. table.concat(S.bonusCodes(session.player), ","))
    session.paused = true
    session.pauseAfterCurrent = false
    session.phase = "paused"
    session.pauseReason = "noBonus"
    sendBatchState(session)
    batchReply(session.player, true, S.text("IGUI_VHSQueue_SrvPausedNoBonus",
        "VHS Batch paused: no book bonus for this tape's skill. Resume to play it anyway."), true)
end

local function finishBatch(key, session, success, message)
    batchSessions[key] = nil
    batchReply(session.player, success, message)
end

local function abandonSession(key, session)
    local tv = findObjectAt(session.tvX, session.tvY, session.tvZ, isStationTv)
    if tv then
        local data, container = batchHardware(tv)
        if data and container and safeCall(data, "hasMedia") then
            if safeCall(data, "isPlayingMedia") then safeCall(data, "StopPlayMedia") end
            safeCall(data, "removeMediaItem", container)
        end
    end
    batchSessions[key] = nil
end

processBatchSessions = function()
    batchTickCounter = batchTickCounter + 1
    if batchTickCounter < SERVER_POLL_INTERVAL then return end
    batchTickCounter = 0
    local now = getTimestampMs()

    for key, session in pairs(batchSessions) do
        if not playerOnline(session.player) then
            abandonSession(key, session)
        else
            local tv = findObjectAt(session.tvX, session.tvY, session.tvZ, isPremiumTelevision)
            if not tv or not isInstalledMarker(tv) then
                finishBatch(key, session, false, S.text("IGUI_VHSQueue_SrvStationGone", "VHS Batch stopped: TV station no longer exists."))
            else
                local data, container, reason = batchHardware(tv)
                if not data then
                    finishBatch(key, session, false, S.text("IGUI_VHSQueue_SrvReasonPrefix", "VHS Batch stopped: ") .. reason)
                elseif session.readyAt and now < session.readyAt then
                elseif session.phase == "paused" then
                elseif session.phase == "insert" then
                    if safeCall(data, "hasMedia") then
                        finishBatch(key, session, false, S.text("IGUI_VHSQueue_SrvVcrHasTapeStopped", "VHS Batch stopped: TV/VCR contains another tape."))
                    elseif session.index > #session.ids then
                        finishBatch(key, session, true, S.text("IGUI_VHSQueue_SrvComplete", "VHS Batch complete."))
                    else
                        local tape = findItemById(container, session.ids[session.index])
                        if not tape then
                            session.index = session.index + 1
                        elseif lacksBookBonus(session, S.mediaInfo(tape)) then
                            holdForBonus(session)
                        else
                            local sourceContainer = safeCall(tape, "getContainer")
                            if not sourceContainer or not removeItem(tape) then
                                finishBatch(key, session, false, S.text("IGUI_VHSQueue_SrvRemoveFailed", "VHS Batch stopped: server could not remove the tape from storage."))
                            else
                                safeCall(data, "addMediaItem", tape)
                                if not safeCall(data, "hasMedia") then
                                    restoreItem(sourceContainer, tape)
                                    finishBatch(key, session, false, S.text("IGUI_VHSQueue_SrvInsertFailed", "VHS Batch stopped: server could not insert the tape."))
                                else
                                    session.currentId = session.ids[session.index]
                                    session.currentName = safeCall(tape, "getName") or ""
                                    session.currentInfo = S.mediaInfo(tape)
                                    schedulePhase(session, "start", START_PLAYBACK_DELAY_MS)
                                    sendBatchState(session)
                                    print("[VHSQueue] Server inserted tape " .. tostring(session.index) .. "/" .. tostring(#session.ids))
                                end
                            end
                        end
                    end
                elseif session.phase == "start" then
                    safeCall(data, "StartPlayMedia")
                    schedulePhase(session, "playing", PLAYBACK_SETTLE_DELAY_MS)
                    sendBatchState(session)
                    print("[VHSQueue] Server started tape " .. tostring(session.index) .. "/" .. tostring(#session.ids))
                elseif session.phase == "playing" then
                    if not safeCall(data, "isPlayingMedia") then
                        schedulePhase(session, "eject", EJECT_DELAY_MS)
                        sendBatchState(session)
                    elseif session.autoPause and not session.pendingJump then
                        if lacksBookBonus(session, session.currentInfo) then
                            session.pendingJump = "hold"
                            schedulePhase(session, "eject", 1)
                            sendBatchState(session)
                        end
                    end
                elseif session.phase == "eject" then
                    if safeCall(data, "isPlayingMedia") then safeCall(data, "StopPlayMedia") end
                    if safeCall(data, "hasMedia") then safeCall(data, "removeMediaItem", container) end
                    if safeCall(data, "hasMedia") then
                        finishBatch(key, session, false, S.text("IGUI_VHSQueue_SrvReturnFailed", "VHS Batch stopped: server could not return the tape to storage."))
                    else
                        local action = session.pendingJump
                        session.pendingJump = nil
                        session.currentId = nil
                        session.currentName = nil
                        session.currentInfo = nil

                        if action == "hold" then
                            holdForBonus(session)
                        elseif action == "prev" then
                            session.index = math.max(1, session.index - 1)
                            session.paused = false
                            session.pauseAfterCurrent = false
                            schedulePhase(session, "insert", NEXT_TAPE_DELAY_MS)
                            sendBatchState(session)
                        elseif action == "next" then
                            session.index = session.index + 1
                            session.paused = false
                            session.pauseAfterCurrent = false
                            if session.index > #session.ids then
                                finishBatch(key, session, true, S.text("IGUI_VHSQueue_SrvComplete", "VHS Batch complete."))
                            else
                                schedulePhase(session, "insert", NEXT_TAPE_DELAY_MS)
                                sendBatchState(session)
                            end
                        elseif session.pauseAfterCurrent then
                            session.pauseAfterCurrent = false
                            session.index = session.index + 1
                            if session.index > #session.ids then
                                finishBatch(key, session, true, S.text("IGUI_VHSQueue_SrvComplete", "VHS Batch complete."))
                            else
                                session.paused = true
                                session.phase = "paused"
                                sendBatchState(session)
                            end
                        else
                            session.index = session.index + 1
                            if session.index > #session.ids then
                                finishBatch(key, session, true, S.text("IGUI_VHSQueue_SrvComplete", "VHS Batch complete."))
                            else
                                schedulePhase(session, "insert", NEXT_TAPE_DELAY_MS)
                                sendBatchState(session)
                            end
                        end
                    end
                end
            end
        end
    end
    disableBatchProcessingIfIdle()
end

local function reconnectStation(player, args)
    local tx, ty, tz = tonumber(args.tvX), tonumber(args.tvY), tonumber(args.tvZ)
    local tv = findObjectAt(tx, ty, tz, isStationTv)
    if not tv then return stationResult(player, false, S.text("IGUI_VHSQueue_SrvTvNotFound", "The configured television could not be found."), tv) end
    if not isNearStation(player, tv) then
        return stationResult(player, false, S.text("IGUI_VHSQueue_SrvMoveCloserReconnect", "Move closer to the VHSQueue station before reconnecting hardware."), tv)
    end
    local tvData = getModData(tv)
    if not tvData or tvData.vhsQueueInstalled ~= true then
        return stationResult(player, false, S.text("IGUI_VHSQueue_SrvNotStation", "This television is not configured as a VHSQueue station."), tv)
    end
    local reqPcx, reqPcy, reqPcz = tonumber(args.pcX), tonumber(args.pcY), tonumber(args.pcZ)
    local reqSx, reqSy, reqSz = tonumber(args.storageX), tonumber(args.storageY), tonumber(args.storageZ)
    if not (reqPcx and reqPcy and reqPcz and reqSx and reqSy and reqSz) then
        return stationResult(player, false, S.text("IGUI_VHSQueue_SrvReconnectNoHardware", "Reconnect request did not identify replacement hardware."), tv)
    end
    local pc = findObjectAt(reqPcx, reqPcy, reqPcz, isDesktopComputer)
    local storage = findObjectAt(reqSx, reqSy, reqSz, function(object)
        return containerOf(object) ~= nil
    end)
    local tvx, tvy, tvz = getCoordinates(tv)
    local pcgx, pcgy, pcgz = getCoordinates(pc)
    local sgsx, sgsy, sgsz = getCoordinates(storage)
    if not pc or not storage or not tvx or not pcgx or not sgsx
        or sgsx ~= tvx or sgsy ~= tvy or sgsz ~= tvz
        or not distance(tv, pc) or distance(tv, pc) > PC_RANGE then
        return stationResult(player, false, S.text("IGUI_VHSQueue_SrvReconnectRequires", "Reconnect requires a Desktop Computer within three tiles and storage on the TV tile."), tv)
    end
    local oldPc = linkedComputer(tv)
    if oldPc and oldPc ~= pc then
        local oldData = getModData(oldPc)
        if oldData then
            oldData.vhsQueueController = nil
            oldData.vhsQueueTvX, oldData.vhsQueueTvY, oldData.vhsQueueTvZ = nil, nil, nil
            transmitModData(oldPc)
        end
    end
    tvData.vhsQueuePcX, tvData.vhsQueuePcY, tvData.vhsQueuePcZ = pcgx, pcgy, pcgz
    tvData.vhsQueueStorageX, tvData.vhsQueueStorageY, tvData.vhsQueueStorageZ = sgsx, sgsy, sgsz
    local pcData = getModData(pc)
    if pcData then
        pcData.vhsQueueController = true
        pcData.vhsQueueTvX, pcData.vhsQueueTvY, pcData.vhsQueueTvZ = tx, ty, tz
    end
    transmitModData(tv)
    if pcData then transmitModData(pc) end
    stationResult(player, true, S.text("IGUI_VHSQueue_SrvReconnectDone", "Hardware reconnected. The replacement PC and storage are now linked."), tv)
end

local function masterReset(player, args)
    local tx, ty, tz = tonumber(args.tvX), tonumber(args.tvY), tonumber(args.tvZ)
    local tv = findObjectAt(tx, ty, tz, isStationTv)
    if not tv then return stationResult(player, false, S.text("IGUI_VHSQueue_SrvTvNotFound", "The configured television could not be found."), tv, "masterReset") end
    if not isNearStation(player, tv) then
        return stationResult(player, false, S.text("IGUI_VHSQueue_SrvMoveCloserReset", "Move closer to the VHSQueue station before using MASTER RESET."), tv, "masterReset")
    end
    local tvData = getModData(tv)
    if not tvData or tvData.vhsQueueInstalled ~= true then
        return stationResult(player, true, S.text("IGUI_VHSQueue_SrvFactoryAlready", "This television is already at factory state."), tv, "masterReset")
    end
    local storage = linkedStorage(tv) or sameTileStorage(tv)
    local data = safeCall(tv, "getDeviceData")
    if data and safeCall(data, "hasMedia") and storage then
        if safeCall(data, "isPlayingMedia") then safeCall(data, "StopPlayMedia") end
        safeCall(data, "removeMediaItem", containerOf(storage))
    end
    local key = batchKey(tv)
    if key and batchSessions[key] then
        batchSessions[key] = nil
        disableBatchProcessingIfIdle()
    end
    local pc = linkedComputer(tv)
    if pc then
        local pcData = getModData(pc)
        if pcData then
            pcData.vhsQueueController = nil
            pcData.vhsQueueTvX, pcData.vhsQueueTvY, pcData.vhsQueueTvZ = nil, nil, nil
            transmitModData(pc)
        end
    end
    for key, _ in pairs(tvData) do
        if string.find(tostring(key), "^vhsQueue") then tvData[key] = nil end
    end
    if tvData.vhsQueueInstalled ~= nil then
        return stationResult(player, false, S.text("IGUI_VHSQueue_SrvResetFailed", "MASTER RESET failed: the server could not clear the television state."), tv, "masterReset")
    end
    transmitModData(tv)
    stationResult(player, true, S.text("IGUI_VHSQueue_SrvResetDone", "MASTER RESET complete. VHSQueue has returned to factory state; install it again to use this TV."), tv, "masterReset")
end

local function controlBatch(player, args)
    local tx, ty, tz = tonumber(args.tvX), tonumber(args.tvY), tonumber(args.tvZ)
    local tv = findObjectAt(tx, ty, tz, isStationTv)
    if not tv or not isInstalledMarker(tv) then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvNotStation", "This television is not configured as a VHSQueue station."))
    end
    if not isNearStation(player, tv) then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvMoveCloser", "Move closer to the VHSQueue station."))
    end
    local key = batchKey(tv)
    local session = key and batchSessions[key]
    if not session then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvNoSession", "No VHS Batch session is running on this TV."))
    end
    if not samePlayer(player, session.player) then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvOnlyStarter", "Only the player who started this VHS Batch can control it."))
    end

    local action = tostring(args.action or "")
    if action == "autoPause" then
        session.autoPause = args.value == true
        sendBatchState(session)
        return
    end
    if action == "pause" then
        if session.phase == "paused" then return end
        if session.phase == "playing" or session.phase == "start" or session.phase == "eject" then
            session.pauseAfterCurrent = true
            sendBatchState(session)
            return
        end
        session.paused = true
        session.phase = "paused"
        sendBatchState(session)
        return
    end

    if action == "resume" then
        if session.phase == "paused" then
            session.paused = false
            session.pauseAfterCurrent = false
            if session.pauseReason == "noBonus" then session.bonusSkipIndex = session.index end
            session.pauseReason = nil
            schedulePhase(session, "insert", NEXT_TAPE_DELAY_MS)
            sendBatchState(session)
        elseif session.pauseAfterCurrent then
            session.pauseAfterCurrent = false
            sendBatchState(session)
        end
        return
    end

    if action ~= "next" and action ~= "previous" then
        return batchReply(player, false, S.text("IGUI_VHSQueue_SrvControlUnknown", "Unknown VHS Batch control action."))
    end

    local hasCurrent = session.phase == "playing" or session.phase == "start" or session.phase == "eject"
    if not hasCurrent then
        if action == "previous" then
            if session.index <= 1 then return end
            session.index = session.index - 1
        else
            session.index = session.index + 1
        end
        session.paused = false
        session.pauseAfterCurrent = false
        session.pauseReason = nil
        session.bonusSkipIndex = nil
        if session.index > #session.ids then
            return finishBatch(key, session, true, S.text("IGUI_VHSQueue_SrvComplete", "VHS Batch complete."))
        end
        schedulePhase(session, "insert", NEXT_TAPE_DELAY_MS)
        sendBatchState(session)
        return
    end

    if action == "previous" and session.index <= 1 then return end
    session.pendingJump = action == "previous" and "prev" or action
    session.bonusSkipIndex = nil
    session.paused = false
    session.pauseAfterCurrent = false
    if session.phase ~= "eject" then
        schedulePhase(session, "eject", 1)
    end
    sendBatchState(session)
end

Events.OnClientCommand.Add(function(module, command, player, args)
    args = args or {}
    if module == "VHSQueue" then
        if command == "installStation" then
            installStation(player, args)
        elseif command == "reconnectStation" then
            reconnectStation(player, args)
        elseif command == "masterReset" then
            masterReset(player, args)
        elseif command == "startBatch" then
            startBatch(player, args)
        elseif command == "stopBatch" then
            stopBatch(player, args)
        elseif command == "batchControl" then
            controlBatch(player, args)
        end
    end
end)
