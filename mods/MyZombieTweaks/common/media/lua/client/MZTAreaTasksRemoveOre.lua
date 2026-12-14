-- MyZombieTweaks: Area Tasks (workshop 3793163745) integration: "Remove Mineral Deposit".
-- Vanilla offers ContextMenu_Remove_Ore per tile (ISPickAxeGroundCoverItem on square:getOre()); Area Tasks
-- ships no area version of it. This registers one top-level task through the public Area Tasks API 1 and
-- queues the unmodified vanilla timed action, so rewards, XP and MP replication stay vanilla.
-- Strings: menu label reuses vanilla ContextMenu_Remove_Ore; the rest lives in Translate/*/IG_UI.json (IGUI_MZT_AT_*).

if isServer and isServer() and not (isClient and isClient()) then
    return
end

-- Skip the require when the mod is known to be inactive, so no "require failed" line is logged per start.
if getActivatedMods and not getActivatedMods():contains("AreaTasks") then
    return
end

local okApi = pcall(require, "AreaTasks/API")
if not okApi or not AreaTasks or AreaTasks.API_VERSION ~= 1 then
    return
end

require "TimedActions/ISTimedActionQueue"
require "TimedActions/ISPickAxeGroundCoverItem"
require "luautils"

if _G.MZTAreaTasksRemoveOre then
    return
end
local M = {}
_G.MZTAreaTasksRemoveOre = M

local TASK_ID = "mzt.removeOre"

-- Same tool set as vanilla's onRemoveGroundCoverItemHammerOrPickAxe predicate.
local function isUsableTool(item)
    return item ~= nil and not item:isBroken() and
        (item:hasTag(ItemTag.PICK_AXE) or item:hasTag(ItemTag.STONE_MAUL) or
         item:hasTag(ItemTag.SLEDGEHAMMER) or item:hasTag(ItemTag.CLUB_HAMMER))
end

local function findTool(playerObj)
    local equipped = playerObj:getPrimaryHandItem()
    if isUsableTool(equipped) then
        return equipped
    end
    return playerObj:getInventory():getBestEvalRecurse(isUsableTool, function(left, right)
        return left:getCondition() - right:getCondition()
    end)
end

local function liveOre(square)
    if not square then
        return nil
    end
    local ore = square:getOre()
    if ore and ore:getObjectIndex() >= 0 then
        return ore
    end
    return nil
end

local function isAvailable(playerObj)
    if findTool(playerObj) then
        return true, nil
    end
    return false, getText("IGUI_MZT_AT_RequiresOreTool")
end

local function collectTargets(_playerObj, bounds)
    local targets = {}
    local cell = getCell()
    for y = bounds.y1, bounds.y2 do
        for x = bounds.x1, bounds.x2 do
            if liveOre(cell:getGridSquare(x, y, bounds.z)) then
                table.insert(targets, { x = x, y = y, z = bounds.z })
            end
        end
    end
    return targets
end

local function resolveTarget(_playerObj, target)
    return liveOre(getCell():getGridSquare(target.x, target.y, target.z))
end

local function queueTarget(job, target, ore)
    local playerObj = job.playerObj
    local tool = findTool(playerObj)
    if not tool then
        return false, "blocked", getText("IGUI_MZT_AT_RequiresOreTool")
    end

    local action = ISPickAxeGroundCoverItem:new(playerObj, ore)
    -- The native constructor snapshots the primary hand before the queued equip runs; bind the chosen tool.
    action.pickAxe = tool

    local function prepare()
        -- Mirrors ISWorldObjectContextMenu.onRemoveGroundCoverItemHammerOrPickAxe: walk adjacent, equip, then act.
        local queue = ISTimedActionQueue.getTimedActionQueue(playerObj)
        local queueLength = #queue.queue
        if not luautils.walkAdj(playerObj, ore:getSquare(), true) then
            return false, "unreachable", nil
        end
        local pathAction = nil
        if #queue.queue > queueLength then
            pathAction = queue.queue[#queue.queue]
        end
        if playerObj:getPrimaryHandItem() ~= tool then
            AreaTasks.queueEquipWeapon(playerObj, tool, true, true)
        end
        return true, nil, pathAction
    end

    return AreaTasks.queueActionSequence(job, target, action, prepare)
end

local function classifyCancellation(job, _target, action, _cancellation)
    if not findTool(job.playerObj) then
        return "blocked", getText("IGUI_MZT_AT_RequiresOreTool")
    end
    if action.pickAxe and action.pickAxe:isBroken() then
        return "retry", nil
    end
    return nil, nil
end

AreaTasks.registerTask({
    id = TASK_ID,
    textKey = "ContextMenu_Remove_Ore",
    descriptionKey = "IGUI_MZT_AT_RemoveOreDescription",
    order = 215,
    isAvailable = isAvailable,
    collectTargets = collectTargets,
    resolveTarget = resolveTarget,
    queueTarget = queueTarget,
    classifyCancellation = classifyCancellation,
})
