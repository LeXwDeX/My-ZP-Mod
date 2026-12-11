-- MyZombieTweaks: zReBetterLockpicking (B42.13+) compatibility fix for B42.22.2 MP.
-- 1) Replaces removed IsoPlayer:getPlayerMoveDir() / getFacingPosition() calls in
--    CrowbarWindow:createBuildingDoor, CrowbarWindow:createBuildingWindow, and
--    BobbyPinWindow:createBuildingDoor with B42 faceThisObject().
-- 2) Syncs building door / window lock state changes to the server in MP via
--    MZTBetterLockpicking client commands (upstream only synced vehicle doors).
-- 3) Guards nil instance/sound references in CrowbarActionAnim/BobbyPinActionAnim:stop
--    and ensures UIManager cleanup on close().

if isServer and isServer() then
    return
end

local FIX_VERSION = "0.3.14"
local CMD_MODULE = "MZTBetterLockpicking"

local WINDOW_WIDTH = 340
local WINDOW_HEIGHT = 150

local MODE_WINDOW = 1
local MODE_BUILDING_DOOR = 2

local REINFORCED_DOOR_SPRITES = {
    ["fixtures_doors_01_32"] = true,
    ["fixtures_doors_01_33"] = true,
    ["location_community_police_01_4"] = true,
    ["location_community_police_01_5"] = true,
}

local M = _G.MZTBetterLockpickingFix or {}
_G.MZTBetterLockpickingFix = M
M.VERSION = FIX_VERSION

local function isMpClient()
    return isClient ~= nil and isClient() == true
end

local function getScreenSize()
    local core = nil
    if getCore then
        core = getCore()
    elseif Core and Core.getInstance then
        core = Core:getInstance()
    end
    if core then
        return core:getScreenWidth(), core:getScreenHeight()
    end
    return 1920, 1080
end

local function faceTargetObject(playerObj, target)
    if not playerObj or not target then
        return
    end
    if playerObj.faceThisObject then
        playerObj:faceThisObject(target)
    end
end

local function ensureLockpickLevel(target)
    if not target or not target.getModData then
        return { num = 1, xp = 10, name = "" }
    end
    local modData = target:getModData()
    if modData and modData.LockpickLevel then
        return modData.LockpickLevel
    end
    if BetLock and BetLock.Utils and BetLock.Utils.getLockpickLevelBuildingObj then
        local level = BetLock.Utils.getLockpickLevelBuildingObj(target)
        if modData then
            modData.LockpickLevel = level
        end
        return level
    end
    return { num = 1, xp = 10, name = "" }
end

local function isWithinInteractRange(playerObj, target)
    if not playerObj or not target then
        return false
    end
    local tSq = target.getSquare and target:getSquare() or nil
    local pSq = playerObj.getSquare and playerObj:getSquare() or nil
    if not tSq or not pSq then
        return false
    end
    local dx = tSq:getX() - pSq:getX()
    local dy = tSq:getY() - pSq:getY()
    local zGood = math.abs(tSq:getZ() - pSq:getZ()) < 2
    local dist = math.sqrt(dx * dx + dy * dy)
    return zGood and dist <= 2
end

local function getObjectCoords(target)
    if not target or not target.getSquare or not target.getObjectIndex then
        return nil
    end
    local sq = target:getSquare()
    if not sq then
        return nil
    end
    local idx = target:getObjectIndex()
    if idx == nil or idx < 0 then
        return nil
    end
    return {
        x = sq:getX(),
        y = sq:getY(),
        z = sq:getZ(),
        index = idx,
    }
end

local function collectSiblingDoors(door)
    local list = {}
    local seen = {}
    local function addObj(obj)
        if obj and not seen[obj] then
            seen[obj] = true
            list[#list + 1] = obj
        end
    end

    addObj(door)

    if buildUtil and buildUtil.getDoubleDoorObjects then
        local doubles = buildUtil.getDoubleDoorObjects(door)
        if doubles then
            for i = 1, #doubles do
                addObj(doubles[i])
            end
        end
    end

    if IsoDoor and IsoDoor.getGarageDoorIndex and IsoDoor.getGarageDoorIndex(door) ~= -1 then
        if IsoDoor.getGarageDoorPrev then
            local prev = IsoDoor.getGarageDoorPrev(door)
            while prev ~= nil do
                addObj(prev)
                prev = IsoDoor.getGarageDoorPrev(prev)
            end
        end
        if IsoDoor.getGarageDoorNext then
            local nxt = IsoDoor.getGarageDoorNext(door)
            while nxt ~= nil do
                addObj(nxt)
                nxt = IsoDoor.getGarageDoorNext(nxt)
            end
        end
    end

    return list
end

local function applyLocalDoorLockedState(door, locked)
    local doors = collectSiblingDoors(door)
    for i = 1, #doors do
        local d = doors[i]
        if d.setLockedByKey then
            d:setLockedByKey(locked)
        end
        if d.setIsLocked then
            d:setIsLocked(locked)
        elseif d.setLocked then
            d:setLocked(locked)
        end
    end
end

local function sendLockpickingCommand(playerObj, command, args)
    if not isMpClient() or not sendClientCommand or not playerObj or not args then
        return
    end
    sendClientCommand(playerObj, CMD_MODULE, command, args)
end

local function isWindowBrokenOrDestroyed(window)
    if not window then
        return false
    end
    if window.isDestroyed and window:isDestroyed() then
        return true
    end
    if window.isSmashed and window:isSmashed() then
        return true
    end
    return false
end

local function patchCrowbarWindow()
    if not CrowbarWindow or CrowbarWindow._mztLockpickFixApplied then
        return
    end
    CrowbarWindow._mztLockpickFixApplied = true

    CrowbarWindow.createBuildingWindow = function(_, playerObj, window)
        if not isWithinInteractRange(playerObj, window) then
            return
        end

        if window.isLocked and not window:isLocked() then
            if playerObj.Say and getText then
                playerObj:Say(getText("UI_window_is_unlocked"))
            end
            return
        end

        local sw, sh = getScreenSize()
        local modal = CrowbarWindow:new(sw / 2 - WINDOW_WIDTH / 2 + 300, sh / 2 - 500 / 2, WINDOW_WIDTH, WINDOW_HEIGHT)
        local level = ensureLockpickLevel(window)

        modal.lockpick_object = window
        modal.mode = MODE_WINDOW
        modal.character = playerObj
        modal.diffLevel = level.num
        modal.addingXP = level.xp
        modal.isGarage = false

        faceTargetObject(playerObj, window)

        modal:initialise()
        modal:addToUIManager()
    end

    CrowbarWindow.createBuildingDoor = function(_, playerObj, door)
        if not isWithinInteractRange(playerObj, door) then
            return
        end

        if door.isLocked and not door:isLocked() then
            if playerObj.Say and getText then
                playerObj:Say(getText("UI_door_is_unlocked"))
            end
            return
        end

        local sprite = door.getSprite and door:getSprite() or nil
        local spriteName = sprite and sprite.getName and sprite:getName() or nil
        if spriteName and REINFORCED_DOOR_SPRITES[spriteName] then
            if playerObj.Say and getText then
                playerObj:Say(getText("IGUI_zreIsReinforced"))
            end
            return
        end

        local sw, sh = getScreenSize()
        local modal = CrowbarWindow:new(sw / 2 - WINDOW_WIDTH / 2 + 300, sh / 2 - 500 / 2, WINDOW_WIDTH, WINDOW_HEIGHT)
        local level = ensureLockpickLevel(door)

        modal.lockpick_object = door
        modal.mode = MODE_BUILDING_DOOR
        modal.character = playerObj
        modal.addingXP = level.xp
        modal.diffLevel = level.num
        modal.isGarage = IsoDoor ~= nil and IsoDoor.getGarageDoorIndex ~= nil and IsoDoor.getGarageDoorIndex(door) ~= -1 or false

        faceTargetObject(playerObj, door)

        modal:initialise()
        modal:addToUIManager()
    end

    local origDoUnlock = CrowbarWindow.doUnlock
    if type(origDoUnlock) == "function" then
        CrowbarWindow.doUnlock = function(self)
            local target = self and self.lockpick_object or nil
            local mode = self and self.mode or nil
            local wasDamaged = (mode == MODE_WINDOW) and isWindowBrokenOrDestroyed(target) or false

            origDoUnlock(self)

            if not target then
                return
            end

            if mode == MODE_WINDOW then
                local coords = getObjectCoords(target)
                if coords then
                    coords.damage = (not wasDamaged) and isWindowBrokenOrDestroyed(target)
                    sendLockpickingCommand(self.character, "crowbarUnlockWindow", coords)
                end
            elseif mode == MODE_BUILDING_DOOR then
                applyLocalDoorLockedState(target, false)
                local coords = getObjectCoords(target)
                if coords then
                    sendLockpickingCommand(self.character, "crowbarUnlockDoor", coords)
                end
            end
        end
    end

    local origClose = CrowbarWindow.close
    if type(origClose) == "function" then
        CrowbarWindow.close = function(self)
            origClose(self)
            if self and self.removeFromUIManager then
                self:removeFromUIManager()
            end
        end
    end
end

local function patchBobbyPinWindow()
    if not BobbyPinWindow or BobbyPinWindow._mztLockpickFixApplied then
        return
    end
    BobbyPinWindow._mztLockpickFixApplied = true

    BobbyPinWindow.createBuildingDoor = function(_, playerObj, door, goToOpen)
        if not isWithinInteractRange(playerObj, door) then
            return
        end

        if goToOpen and door.isLocked and not door:isLocked() then
            if playerObj.Say and getText then
                playerObj:Say(getText("UI_door_is_unlocked"))
            end
            return
        end

        if not goToOpen and door.isLocked and door:isLocked() then
            if playerObj.Say and getText then
                playerObj:Say(getText("UI_door_is_locked"))
            end
            return
        end

        if door.getKeyId and door:getKeyId() == -3 then
            if playerObj.Say and getText then
                playerObj:Say(getText("IGUI_PlayerText_VehicleLockIsBroken"))
            end
            return
        end

        local sw, sh = getScreenSize()
        local modal = BobbyPinWindow:new(sw / 2 - 250 / 2 + 300, sh / 2 - 500 / 2, 250, 90)
        local level = ensureLockpickLevel(door)

        modal.lockpick_object = door
        modal.mode = MODE_BUILDING_DOOR
        modal.tex_LockBack = getTexture and getTexture("media/textures/BetLock_Back_VehDoor.png") or nil
        modal.tex_LockFront = getTexture and getTexture("media/textures/BetLock_Front_VehDoor.png") or nil
        modal.tex_LockPick = getTexture and getTexture("media/textures/BetLock_PickLock.png") or nil
        modal.tex_LockPickBreak = getTexture and getTexture("media/textures/BetLock_PickLock_Break.png") or nil
        modal.tex_Screwdriver = getTexture and getTexture("media/textures/BetLock_Screwdriver.png") or nil
        modal.character = playerObj
        modal.goToOpen = goToOpen
        modal.addingXP = level.xp

        faceTargetObject(playerObj, door)

        modal:initialise()
        modal:addToUIManager()
    end

    local origDoUnlock = BobbyPinWindow.doUnlock
    if type(origDoUnlock) == "function" then
        BobbyPinWindow.doUnlock = function(self)
            origDoUnlock(self)
            local target = self and self.lockpick_object or nil
            if self and self.mode == MODE_BUILDING_DOOR and target then
                applyLocalDoorLockedState(target, false)
                local coords = getObjectCoords(target)
                if coords then
                    sendLockpickingCommand(self.character, "bobbypinUnlockDoor", coords)
                end
            end
        end
    end

    local origDoLock = BobbyPinWindow.doLock
    if type(origDoLock) == "function" then
        BobbyPinWindow.doLock = function(self)
            local target = self and self.lockpick_object or nil
            if target and not target.setLocked then
                applyLocalDoorLockedState(target, true)
                if self.character and self.character.getEmitter then
                    self.character:getEmitter():playSound("bobby_success")
                end
                if self.character and self.character.getXp and Perks and Perks.Nimble then
                    self.character:getXp():AddXP(Perks.Nimble, self.addingXP or 0)
                end
            else
                origDoLock(self)
                if target then
                    applyLocalDoorLockedState(target, true)
                end
            end

            if target then
                local coords = getObjectCoords(target)
                if coords then
                    sendLockpickingCommand(self.character, "bobbypinLockDoor", coords)
                end
            end
        end
    end

    local origDoBreakLock = BobbyPinWindow.doBreakLock
    if type(origDoBreakLock) == "function" then
        BobbyPinWindow.doBreakLock = function(self)
            origDoBreakLock(self)
            local target = self and self.lockpick_object or nil
            if self and self.mode == MODE_BUILDING_DOOR and target then
                local coords = getObjectCoords(target)
                if coords then
                    sendLockpickingCommand(self.character, "bobbypinBreakDoor", coords)
                end
            end
        end
    end

    local origClose = BobbyPinWindow.close
    if type(origClose) == "function" then
        BobbyPinWindow.close = function(self)
            origClose(self)
            if self and self.removeFromUIManager then
                self:removeFromUIManager()
            end
        end
    end
end

local function patchActionAnims()
    if CrowbarActionAnim and not CrowbarActionAnim._mztLockpickFixApplied then
        CrowbarActionAnim._mztLockpickFixApplied = true
        CrowbarActionAnim.stop = function(self)
            if self.sound and getSoundManager then
                getSoundManager():StopSound(self.sound)
            end
            local modData = self.character and self.character.getModData and self.character:getModData() or nil
            if modData and modData.zReBLStopFlag == 0 then
                if CrowbarWindow and CrowbarWindow.instance and CrowbarWindow.instance.close then
                    CrowbarWindow.instance:close()
                end
                modData.zReBLStopFlag = 1
            end
            if ISBaseTimedAction and ISBaseTimedAction.stop then
                ISBaseTimedAction.stop(self)
            end
        end
    end

    if BobbyPinActionAnim and not BobbyPinActionAnim._mztLockpickFixApplied then
        BobbyPinActionAnim._mztLockpickFixApplied = true
        BobbyPinActionAnim.stop = function(self)
            local modData = self.character and self.character.getModData and self.character:getModData() or nil
            if modData and modData.zReBLStopFlag == 0 then
                if BobbyPinWindow and BobbyPinWindow.instance and BobbyPinWindow.instance.close then
                    BobbyPinWindow.instance:close()
                end
                modData.zReBLStopFlag = 1
            end
            if ISBaseTimedAction and ISBaseTimedAction.stop then
                ISBaseTimedAction.stop(self)
            end
        end
    end
end

function M.install()
    patchCrowbarWindow()
    patchBobbyPinWindow()
    patchActionAnims()
end

M.install()

if Events and not M._eventsRegistered then
    M._eventsRegistered = true
    if Events.OnGameBoot then
        Events.OnGameBoot.Add(M.install)
    end
    if Events.OnGameStart then
        Events.OnGameStart.Add(M.install)
    end
end

return M
