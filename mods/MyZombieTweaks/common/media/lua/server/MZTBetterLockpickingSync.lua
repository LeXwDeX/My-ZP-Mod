-- MyZombieTweaks: Server-side building door / window sync for zReBetterLockpicking in B42.22.2 MP.
-- Upstream zReBL_commands.lua only synced vehicle doors and hotwiring; building doors/windows
-- were only mutated on the client, causing MP server/client lock desync.

local CMD_MODULE = "MZTBetterLockpicking"
local MAX_INTERACT_DIST_XY = 4
local MAX_INTERACT_DIST_Z = 1

local REINFORCED_DOOR_SPRITES = {
    ["fixtures_doors_01_32"] = true,
    ["fixtures_doors_01_33"] = true,
    ["location_community_police_01_4"] = true,
    ["location_community_police_01_5"] = true,
}

local M = _G.MZTBetterLockpickingSync or {}
_G.MZTBetterLockpickingSync = M
M.VERSION = "0.3.13"

local function isDoorObject(obj)
    if not obj or not instanceof then
        return false
    end
    if instanceof(obj, "IsoDoor") then
        return true
    end
    if instanceof(obj, "IsoThumpable") and obj.isDoor and obj:isDoor() then
        return true
    end
    return false
end

local function isWindowObject(obj)
    return obj ~= nil and instanceof ~= nil and instanceof(obj, "IsoWindow") == true
end

local function isReinforcedDoor(door)
    local sprite = door and door.getSprite and door:getSprite() or nil
    local spriteName = sprite and sprite.getName and sprite:getName() or nil
    return spriteName ~= nil and REINFORCED_DOOR_SPRITES[spriteName] == true
end

local function isPlayerNearSquare(player, sq)
    if not player or not sq or not player.getSquare then
        return false
    end
    local psq = player:getSquare()
    if not psq then
        return false
    end
    local dx = math.abs(sq:getX() - psq:getX())
    local dy = math.abs(sq:getY() - psq:getY())
    local dz = math.abs(sq:getZ() - psq:getZ())
    return dx <= MAX_INTERACT_DIST_XY and dy <= MAX_INTERACT_DIST_XY and dz <= MAX_INTERACT_DIST_Z
end

local function resolveTargetObject(player, args)
    if not player or type(args) ~= "table" then
        return nil
    end
    local x = tonumber(args.x)
    local y = tonumber(args.y)
    local z = tonumber(args.z)
    local idx = tonumber(args.index)
    if not x or not y or not z or not idx then
        return nil
    end
    local cell = getCell and getCell() or nil
    if not cell or not cell.getGridSquare then
        return nil
    end
    local sq = cell:getGridSquare(x, y, z)
    if not sq or not isPlayerNearSquare(player, sq) then
        return nil
    end
    local objects = sq:getObjects()
    if not objects or idx < 0 or idx >= objects:size() then
        return nil
    end
    return objects:get(idx)
end

local function collectDoorObjects(door)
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

    if buildUtil and buildUtil.getGarageDoorObjects then
        local garages = buildUtil.getGarageDoorObjects(door)
        if garages then
            for i = 1, #garages do
                addObj(garages[i])
            end
        end
    elseif IsoDoor and IsoDoor.getGarageDoorIndex and IsoDoor.getGarageDoorIndex(door) ~= -1 then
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

local function syncWorldObject(obj)
    if not obj then
        return
    end
    if obj.syncIsoObject then
        obj:syncIsoObject(false, 0, nil, nil)
    end
    if obj.sync then
        obj:sync()
    end
end

local function setDoorLocked(door, locked)
    if door.setLockedByKey then
        door:setLockedByKey(locked)
    end
    if door.setIsLocked then
        door:setIsLocked(locked)
    end
    if door.setLocked then
        door:setLocked(locked)
    end
end

function M.onClientCommand(module, command, player, args)
    if module ~= CMD_MODULE then
        return
    end

    local obj = resolveTargetObject(player, args)
    if not obj then
        return
    end

    if command == "crowbarUnlockDoor" then
        if not isDoorObject(obj) or isReinforcedDoor(obj) then
            return
        end
        local doors = collectDoorObjects(obj)
        for i = 1, #doors do
            setDoorLocked(doors[i], false)
        end
        if obj.setKeyId then
            obj:setKeyId(-3)
        end
        if obj.Damage then
            obj:Damage(50)
        end
        for i = 1, #doors do
            syncWorldObject(doors[i])
        end
    elseif command == "bobbypinUnlockDoor" then
        if not isDoorObject(obj) then
            return
        end
        local doors = collectDoorObjects(obj)
        for i = 1, #doors do
            setDoorLocked(doors[i], false)
            syncWorldObject(doors[i])
        end
    elseif command == "bobbypinLockDoor" then
        if not isDoorObject(obj) then
            return
        end
        local doors = collectDoorObjects(obj)
        for i = 1, #doors do
            setDoorLocked(doors[i], true)
            syncWorldObject(doors[i])
        end
    elseif command == "bobbypinBreakDoor" then
        if not isDoorObject(obj) then
            return
        end
        local doors = collectDoorObjects(obj)
        for i = 1, #doors do
            if doors[i].setKeyId then
                doors[i]:setKeyId(-3)
            end
            syncWorldObject(doors[i])
        end
    elseif command == "crowbarUnlockWindow" then
        if not isWindowObject(obj) then
            return
        end
        if obj.setIsLocked then
            obj:setIsLocked(false)
        end
        if obj.setPermaLocked then
            obj:setPermaLocked(false)
        end
        if args.damage == true and obj.Damage then
            obj:Damage(100)
        end
        syncWorldObject(obj)
    end
end

if Events and Events.OnClientCommand and not M._registered then
    M._registered = true
    Events.OnClientCommand.Add(M.onClientCommand)
end

return M
