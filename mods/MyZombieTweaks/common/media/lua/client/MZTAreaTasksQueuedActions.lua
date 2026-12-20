-- MyZombieTweaks: Area Tasks (workshop 3793163745) + Queued Actions (workshop 3849813213) compatibility.
-- Symptom (multiplayer client, any Area Tasks job): "AreaTasks native action left the queue without a terminal
-- callback", the job stops and the player sees "Move to container stopped because of an error".
-- Cause: on an MP client Area Tasks treats perform() as the terminal callback: right after the action's own perform()
-- returns it checks ISTimedActionQueue.hasAction(action) and reports "completed" only when the action already left
-- the queue. Queued Actions wraps perform() and defers ISTimedActionQueue.onCompleted (which removes the action) until
-- the wrapper returns, so the action is still queued at that check, no callback is ever sent, and the action is
-- removed a moment later. Area Tasks then finds its active action gone and aborts the job.
-- Fix: for an action observed by Area Tasks in that mode, release Queued Actions' hold before onCompleted, so the
-- action is removed inside perform() as in the vanilla queue. Nothing else changes; every other action keeps the hold.
-- Single player is not affected (Area Tasks reports from complete() there) and is left alone by the same test.

if isServer and isServer() then
    return
end

if _G.MZTAreaTasksQueuedActions then
    return _G.MZTAreaTasksQueuedActions
end

local M = {}
_G.MZTAreaTasksQueuedActions = M
M.VERSION = (_G.MZTCombatTuning and _G.MZTCombatTuning.VERSION) or "unknown"
M.installed = false

local RETRY_FRAMES = 300

local function observedOnPerform(action)
    local observer = type(action) == "table" and action.areaTasksObserver or nil
    return type(observer) == "table" and observer.notifyOnPerform == true
end

local function install()
    if M.installed then
        return true
    end
    local qa = _G.QueuedActions
    -- Queued Actions replaces onCompleted when its hooks go in; wrap only after that, so this wrapper is the outer one
    if type(qa) ~= "table" or qa.hooksInstalled ~= true then
        return false
    end
    local queueClass = _G.ISTimedActionQueue
    if type(queueClass) ~= "table" or type(queueClass.onCompleted) ~= "function" then
        return false
    end

    local original = queueClass.onCompleted
    queueClass.onCompleted = function(queue, completedAction, ...)
        if type(completedAction) == "table" and completedAction._qaHold and observedOnPerform(completedAction) then
            completedAction._qaHold = nil
        end
        return original(queue, completedAction, ...)
    end
    M.installed = true
    print("[MyZombieTweaks] AreaTasks + QueuedActions: queue completion released during perform")
    return true
end
M.install = install

local retryLeft = 0
local function onTick()
    retryLeft = retryLeft - 1
    if install() or retryLeft <= 0 then
        Events.OnTick.Remove(onTick)
    end
end

local function onGameStart()
    if type(_G.AreaTasks) ~= "table" or type(_G.QueuedActions) ~= "table" then
        return
    end
    if install() then
        return
    end
    retryLeft = RETRY_FRAMES
    Events.OnTick.Add(onTick)
end

if Events and Events.OnGameStart and Events.OnGameStart.Add then
    Events.OnGameStart.Add(onGameStart)
end

return M
