-- Regression tests for MZTBetterLockpickingFix (client) and MZTBetterLockpickingSync (server)
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).

local origNext = _G.next
_G.next = nil

local function assertTrue(cond, msg)
    if not cond then
        error("ASSERTION FAILED: " .. tostring(msg))
    end
end

local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local clientPath = "mods/MyZombieTweaks/common/media/lua/client/MZTBetterLockpickingFix.lua"
local serverPath = "mods/MyZombieTweaks/common/media/lua/server/MZTBetterLockpickingSync.lua"

local function makeSquare(x, y, z, objs)
    local list = objs or {}
    return {
        getX = function() return x end,
        getY = function() return y end,
        getZ = function() return z end,
        getObjects = function()
            return {
                size = function() return #list end,
                get = function(_, idx) return list[idx + 1] end,
            }
        end,
    }
end

local function makePlayer(sq)
    local p = {
        faced = {},
        said = {},
        sounds = {},
        xpAdded = {},
        modData = { zReBLStopFlag = 0 },
    }
    -- Intentionally NO getPlayerMoveDir() to match B42.22.2 IsoPlayer!
    function p:getSquare() return sq end
    function p:faceThisObject(obj) p.faced[#p.faced + 1] = obj end
    function p:Say(msg) p.said[#p.said + 1] = msg end
    function p:getModData() return p.modData end
    function p:getEmitter()
        return {
            playSound = function(_, name) p.sounds[#p.sounds + 1] = name end,
        }
    end
    function p:getXp()
        return {
            AddXP = function(_, perk, amt) p.xpAdded[#p.xpAdded + 1] = { perk = perk, amt = amt } end,
        }
    end
    return p
end

local function makeDoor(opts)
    local o = {
        _type = opts.typeName or "IsoDoor",
        _locked = opts.locked ~= false,
        _lockedByKey = opts.locked ~= false,
        _keyId = opts.keyId or 100,
        _spriteName = opts.spriteName or "fixtures_doors_01_0",
        _damage = 0,
        _sq = opts.sq,
        _idx = opts.index or 0,
        _modData = opts.modData or { LockpickLevel = { num = 2, xp = 20, name = "Easy" } },
        syncIsoCount = 0,
        syncCount = 0,
    }
    function o:getSquare() return o._sq end
    function o:getObjectIndex() return o._idx end
    function o:isLocked() return o._locked end
    function o:setLockedByKey(v) o._lockedByKey = v end
    function o:setIsLocked(v) o._locked = v end
    if opts.hasSetLocked ~= false then
        function o:setLocked(v) o._locked = v end
    end
    function o:getKeyId() return o._keyId end
    function o:setKeyId(v) o._keyId = v end
    function o:isDoor() return true end
    function o:Damage(v) o._damage = o._damage + v end
    function o:getSprite() return { getName = function() return o._spriteName end } end
    function o:getModData() return o._modData end
    function o:syncIsoObject() o.syncIsoCount = o.syncIsoCount + 1 end
    function o:sync() o.syncCount = o.syncCount + 1 end
    return o
end

local function makeWindow(opts)
    local o = {
        _type = "IsoWindow",
        _locked = opts.locked ~= false,
        _permaLocked = opts.permaLocked == true,
        _destroyed = false,
        _damage = 0,
        _sq = opts.sq,
        _idx = opts.index or 0,
        _modData = opts.modData or { LockpickLevel = { num = 1, xp = 15, name = "Easy" } },
        syncIsoCount = 0,
        syncCount = 0,
    }
    function o:getSquare() return o._sq end
    function o:getObjectIndex() return o._idx end
    function o:isLocked() return o._locked end
    function o:setIsLocked(v) o._locked = v end
    function o:setPermaLocked(v) o._permaLocked = v end
    function o:isDestroyed() return o._destroyed end
    function o:isSmashed() return o._destroyed end
    function o:Damage(v) o._damage = o._damage + v; if v >= 100 then o._destroyed = true end end
    function o:getModData() return o._modData end
    function o:syncIsoObject() o.syncIsoCount = o.syncIsoCount + 1 end
    function o:sync() o.syncCount = o.syncCount + 1 end
    return o
end

-- Set up shared mock globals
local sentCommands = {}
local stoppedSounds = {}
local baseStopCount = 0

_G.isServer = function() return false end
_G.isClient = function() return true end
_G.getText = function(k) return k end
_G.getTexture = function(p) return "TEX:" .. p end
_G.getCore = function() return { getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end } end
_G.Perks = { Nimble = "Nimble" }
_G.instanceof = function(obj, cls) return obj ~= nil and obj._type == cls end
_G.sendClientCommand = function(player, module, command, args)
    sentCommands[#sentCommands + 1] = { player = player, module = module, command = command, args = args }
end
_G.getSoundManager = function()
    return { StopSound = function(_, s) stoppedSounds[#stoppedSounds + 1] = s end }
end
_G.ISBaseTimedAction = { stop = function() baseStopCount = baseStopCount + 1 end }

local garageSiblings = {}
_G.IsoDoor = {
    getGarageDoorIndex = function(d) return garageSiblings[d] and 0 or -1 end,
    getGarageDoorPrev = function() return nil end,
    getGarageDoorNext = function(d) return garageSiblings[d] end,
}

local doubleDoorMap = {}
_G.buildUtil = {
    getDoubleDoorObjects = function(d) return doubleDoorMap[d] or {} end,
    getGarageDoorObjects = function(d)
        if garageSiblings[d] then
            return { d, garageSiblings[d] }
        end
        return {}
    end,
}

local createdModals = {}
local function makeWindowClass(name)
    local cls = {}
    function cls:new(x, y, w, h)
        local m = { _cls = name, x = x, y = y, w = w, h = h, initialised = false, added = false, removed = false }
        function m:initialise() self.initialised = true; cls.instance = self end
        function m:addToUIManager() self.added = true end
        function m:removeFromUIManager() self.removed = true end
        createdModals[#createdModals + 1] = m
        return m
    end
    function cls:createBuildingDoor() error("unpatched getPlayerMoveDir crash") end
    function cls:createBuildingWindow() error("unpatched getPlayerMoveDir crash") end
    function cls:doUnlock()
        if self.mode == 1 then
            self.lockpick_object:setIsLocked(false)
            self.lockpick_object:setPermaLocked(false)
            if self._forceBreakWindow then
                self.lockpick_object:Damage(100)
            end
        elseif self.mode == 2 then
            self.lockpick_object:setLockedByKey(false)
        end
    end
    function cls:doLock()
        self.lockpick_object:setLockedByKey(true)
        self.lockpick_object:setLocked(true)
    end
    function cls:doBreakLock()
        if self.mode == 2 then
            self.lockpick_object:setKeyId(-3)
        end
    end
    function cls:close()
        self.closed = true
        cls.instance = nil
    end
    return cls
end

_G.CrowbarWindow = makeWindowClass("CrowbarWindow")
_G.BobbyPinWindow = makeWindowClass("BobbyPinWindow")
_G.CrowbarActionAnim = { stop = function() error("unpatched") end }
_G.BobbyPinActionAnim = { stop = function() error("unpatched") end }
_G.Events = {
    OnGameBoot = { Add = function() end },
    OnGameStart = { Add = function() end },
    OnClientCommand = { Add = function() end },
}

-- Load client fix
local clientFix = dofile(clientPath)
assertTrue(clientFix ~= nil, "client fix loaded")

-- Test 1: CrowbarWindow.createBuildingDoor works without getPlayerMoveDir() (called with self=nil like EmptyAction!)
local doorSq = makeSquare(10, 20, 0, {})
local playerSq = makeSquare(10, 21, 0, {})
local player = makePlayer(playerSq)
local door = makeDoor({ sq = doorSq, index = 2, locked = true })
CrowbarWindow.createBuildingDoor(nil, player, door)
assertEq(#createdModals, 1, "CrowbarWindow modal created for building door")
assertTrue(createdModals[1].initialised and createdModals[1].added, "CrowbarWindow door modal initialised and added")
assertEq(player.faced[1], door, "player faced door via faceThisObject")

-- Test 2: Reinforced door rejected cleanly
local reinforcedDoor = makeDoor({ sq = doorSq, index = 3, locked = true, spriteName = "location_community_police_01_4" })
CrowbarWindow.createBuildingDoor(nil, player, reinforcedDoor)
assertEq(#createdModals, 1, "reinforced door does not open modal")
assertEq(player.said[#player.said], "IGUI_zreIsReinforced", "reinforced door feedback")

-- Test 3: CrowbarWindow.createBuildingWindow works without getPlayerMoveDir()
local win = makeWindow({ sq = doorSq, index = 4, locked = true, permaLocked = true })
CrowbarWindow.createBuildingWindow(nil, player, win)
assertEq(#createdModals, 2, "CrowbarWindow modal created for building window")
assertEq(player.faced[#player.faced], win, "player faced window via faceThisObject")

-- Test 4: BobbyPinWindow.createBuildingDoor works without getPlayerMoveDir()
BobbyPinWindow.createBuildingDoor(nil, player, door, true)
assertEq(#createdModals, 3, "BobbyPinWindow modal created for building door")
assertEq(player.faced[#player.faced], door, "player faced door for bobby pin")

-- Test 5: CrowbarWindow:doUnlock sends MP sync for building door & window (and close calls removeFromUIManager)
local doorModal = createdModals[1]
CrowbarWindow.doUnlock(doorModal)
assertEq(#sentCommands, 1, "crowbarUnlockDoor sent")
assertEq(sentCommands[1].module, "MZTBetterLockpicking", "module matches")
assertEq(sentCommands[1].command, "crowbarUnlockDoor", "command matches")
assertEq(sentCommands[1].args.index, 2, "door object index matches")
CrowbarWindow.close(doorModal)
assertTrue(doorModal.removed, "CrowbarWindow:close removes panel from UIManager")

local winModal = createdModals[2]
winModal._forceBreakWindow = true
CrowbarWindow.doUnlock(winModal)
assertEq(#sentCommands, 2, "crowbarUnlockWindow sent")
assertEq(sentCommands[2].command, "crowbarUnlockWindow", "window command matches")
assertEq(sentCommands[2].args.damage, true, "window damage flag propagated")

-- Test 6: BobbyPinWindow:doLock safely handles IsoThumpable (no setLocked method) + sends MP sync
local thumpDoor = makeDoor({ typeName = "IsoThumpable", sq = doorSq, index = 5, locked = false, hasSetLocked = false })
local thumpModal = { lockpick_object = thumpDoor, mode = 2, character = player, addingXP = 15 }
BobbyPinWindow.doLock(thumpModal)
assertEq(thumpDoor._locked, true, "IsoThumpable door locked via setIsLocked")
assertEq(thumpDoor._lockedByKey, true, "IsoThumpable door lockedByKey set")
assertEq(sentCommands[#sentCommands].command, "bobbypinLockDoor", "bobbypinLockDoor sent")

-- Test 7: CrowbarActionAnim:stop and BobbyPinActionAnim:stop handle nil instance and nil sound safely
CrowbarWindow.instance = nil
BobbyPinWindow.instance = nil
player.modData.zReBLStopFlag = 0
CrowbarActionAnim.stop({ character = player, sound = nil })
assertEq(#stoppedSounds, 0, "StopSound not called on nil sound")
assertEq(player.modData.zReBLStopFlag, 1, "zReBLStopFlag reset")
player.modData.zReBLStopFlag = 0
BobbyPinActionAnim.stop({ character = player })
assertEq(player.modData.zReBLStopFlag, 1, "bobbypin zReBLStopFlag reset")
assertEq(baseStopCount, 2, "ISBaseTimedAction.stop invoked for both anims")

-- Test 8: Server-side sync handler unlocks door + double-door sibling + syncs, and rejects far player
local serverDoorMain = makeDoor({ sq = nil, index = 0, locked = true })
local serverDoorSibling = makeDoor({ sq = nil, index = 1, locked = true })
local serverWin = makeWindow({ sq = nil, index = 2, locked = true, permaLocked = true })
local serverSq = makeSquare(10, 20, 0, { serverDoorMain, serverDoorSibling, serverWin })
serverDoorMain._sq = serverSq
serverDoorSibling._sq = serverSq
serverWin._sq = serverSq
doubleDoorMap[serverDoorMain] = { serverDoorSibling }

_G.getCell = function()
    return {
        getGridSquare = function(_, x, y, z)
            if x == 10 and y == 20 and z == 0 then
                return serverSq
            end
            return nil
        end,
    }
end

local serverSync = dofile(serverPath)
assertTrue(serverSync ~= nil, "server sync loaded")

-- Far player should be ignored
local farPlayer = makePlayer(makeSquare(100, 100, 0, {}))
serverSync.onClientCommand("MZTBetterLockpicking", "crowbarUnlockDoor", farPlayer, { x = 10, y = 20, z = 0, index = 0 })
assertEq(serverDoorMain._locked, true, "far player cannot unlock door remotely")

-- Near player unlocks door + sibling + damages + syncs
serverSync.onClientCommand("MZTBetterLockpicking", "crowbarUnlockDoor", player, { x = 10, y = 20, z = 0, index = 0 })
assertEq(serverDoorMain._locked, false, "server door unlocked")
assertEq(serverDoorMain._lockedByKey, false, "server door lockedByKey false")
assertEq(serverDoorMain._keyId, -3, "server door keyId broken")
assertEq(serverDoorMain._damage, 50, "server door damaged by 50")
assertEq(serverDoorMain.syncIsoCount, 1, "server door syncIsoObject called")
assertEq(serverDoorMain.syncCount, 1, "server door sync called")
assertEq(serverDoorSibling._locked, false, "double door sibling unlocked")
assertEq(serverDoorSibling.syncIsoCount, 1, "double door sibling synced")

-- Near player unlocks window + applies damage flag + syncs
serverSync.onClientCommand("MZTBetterLockpicking", "crowbarUnlockWindow", player, { x = 10, y = 20, z = 0, index = 2, damage = true })
assertEq(serverWin._locked, false, "server window unlocked")
assertEq(serverWin._permaLocked, false, "server window permaLocked cleared")
assertEq(serverWin._damage, 100, "server window damaged when damage=true")
assertEq(serverWin.syncCount, 1, "server window synced")

-- Test 9: Dedicated server no-op for client module
_G.isServer = function() return true end
_G.MZTBetterLockpickingFix = nil
dofile(clientPath)
assertTrue(_G.MZTBetterLockpickingFix == nil, "client fix is a no-op on dedicated server")

_G.next = origNext
print("better_lockpicking_fix.lua: ALL TESTS PASSED")
