--[[
MZTAreaTasksCorpseDiag - console.txt trace of the Area Tasks (workshop 3793163745) corpse jobs:
"Move corpses" to the ground, to a container, to a vehicle, to a trash can, through a window.

Why: on the multiplayer server a "move to container" job grabbed the first corpse, moved one
tile and stopped with "blocked 10: destination unreachable while dragging". Area Tasks shows
that text for two different causes (no free tile next to the container, or the walk to it was
cancelled) and logs neither, and the walk can be cancelled by the path finder, by Area Tasks'
own stall retry, by Queued Actions clearing the queue (hit reaction, being grabbed, movement
keys) or by something hitting the dragged corpse. This trace names the step and the cause.

What is logged (prefix "[MZT-ATDiag]"), only while a corpse job of the local player runs:
- job start and end: task, target count, destination / storage endpoint, final counts and reason;
- each change of the job's decision: phase before and after queueTarget, its result
  (queued / defer / completed / blocked / unreachable) and detail; a repeated identical
  decision (the transitions wait several ticks) is logged once;
- every native step that completes (onStepCompleted) and every cancellation Area Tasks
  classifies: action type, pathFailed, targetStillValid, actionStarted, the decision;
- Queued Actions clearing the player's queue and the timed-action queue being reset;
- the dragged corpse being hit or dying;
- the player's position, drag state, grapple animation, queue head, active action and path result.
No behaviour is changed. Without Area Tasks nothing is installed.
]]--

if isServer and isServer() then
    return
end

if _G.MZTAreaTasksCorpseDiag then
    return _G.MZTAreaTasksCorpseDiag
end

local M = {}
_G.MZTAreaTasksCorpseDiag = M
M.VERSION = (_G.MZTCombatTuning and _G.MZTCombatTuning.VERSION) or "unknown"
M.installed = false
M.queueHooksInstalled = false
M.active = {}      -- job id -> job
M.lastKey = {}     -- job id -> last logged queueTarget decision

local PREFIX = "[MZT-ATDiag] "
local TASK_KEYS = { "MoveCorpses", "ThrowCorpsesThroughWindow", "MoveCorpsesToContainer",
    "MoveCorpsesToVehicle", "MoveCorpsesToTrashAndEmpty" }
local WRAPPED = "mztCorpseDiag"

local function log(text)
    print(PREFIX .. text)
end
M.log = log

local function call(obj, name, ...)
    if obj == nil then return nil end
    local okFn, fn = pcall(function() return obj[name] end)
    if not okFn or fn == nil then return nil end
    local ok, value = pcall(fn, obj, ...)
    if ok then return value end
    return nil
end

local function num(v)
    if type(v) ~= "number" then return tostring(v) end
    return string.format("%.2f", v)
end

local function isCorpseTask(task)
    local id = type(task) == "table" and task.id or nil
    if type(id) ~= "string" then return false end
    return id == "moveCorpses" or id == "throwCorpsesThroughWindow" or id:sub(1, 12) == "moveCorpses."
end
M.isCorpseTask = isCorpseTask

local function anyActive()
    for _ in pairs(M.active) do return true end
    return false
end

local function activeFor(player)
    for _, job in pairs(M.active) do
        if job.playerObj == player then return job end
    end
    return nil
end

local function isDragged(zed)
    local shared = _G.MZTDraggedCorpse
    if type(shared) == "table" and type(shared.isDragged) == "function" then return shared.isDragged(zed) end
    return call(zed, "isReanimatedForGrappleOnly") == true
end

local function actionName(action)
    if type(action) ~= "table" then return tostring(action) end
    return tostring(action.Type or "?")
end

local function state(job)
    local p = job and job.playerObj
    if p == nil then return "player=nil" end
    local queueText = "?"
    local queues = _G.ISTimedActionQueue and ISTimedActionQueue.queues
    local q = type(queues) == "table" and queues[p] or nil
    if type(q) == "table" and type(q.queue) == "table" then
        queueText = tostring(#q.queue) .. ":" .. actionName(q.queue[1])
    end
    local pathText = "-"
    local pathAction = job.activePathAction
    if type(pathAction) == "table" then
        pathText = actionName(pathAction) .. "/" .. tostring(pathAction.result)
    end
    return string.format("pos=%s,%s,%s drag=%s grappling=%s grapAnim=%s queue=%s active=%s path=%s",
        num(call(p, "getX")), num(call(p, "getY")), num(call(p, "getZ")),
        tostring(call(p, "isDraggingCorpse")), tostring(call(p, "isGrappling")),
        tostring(call(p, "isPerformingGrappleAnimation")),
        queueText, job.activeAction and actionName(job.activeAction) or "-", pathText)
end
M.state = state

local function where(t)
    if type(t) ~= "table" then return tostring(t) end
    return string.format("%s,%s,%s", tostring(t.x), tostring(t.y), tostring(t.z))
end

local function endpointText(task)
    local e = type(task) == "table" and task.corpseStorage or nil
    if type(e) ~= "table" then return "-" end
    return tostring(e.kind or "container") .. "@" .. where(e)
end

local function jobId(job)
    return type(job) == "table" and job.id or "?"
end

local function wrapTask(task)
    if type(task) ~= "table" or task[WRAPPED] then return false end
    local queueTarget, classify, stepCompleted = task.queueTarget, task.classifyCancellation, task.onStepCompleted
    if type(queueTarget) == "function" then
        task.queueTarget = function(job, target, resolved)
            local before = type(target) == "table" and target.phase or nil
            local queued, reason, detail, delta = queueTarget(job, target, resolved)
            local ok, err = pcall(function()
                local after = type(target) == "table" and target.phase or nil
                local key = tostring(before) .. ">" .. tostring(after) .. ":" .. tostring(queued) .. ":" ..
                    tostring(reason) .. ":" .. tostring(detail)
                if M.lastKey[jobId(job)] ~= key then
                    M.lastKey[jobId(job)] = key
                    log(string.format("job=%s queueTarget target=%s phase=%s>%s queued=%s reason=%s detail=%s %s",
                        tostring(jobId(job)), where(target), tostring(before), tostring(after), tostring(queued),
                        tostring(reason), tostring(detail), state(job)))
                end
            end)
            if not ok then log("queueTarget trace failed: " .. tostring(err)) end
            return queued, reason, detail, delta
        end
    end
    if type(classify) == "function" then
        task.classifyCancellation = function(job, target, action, cancellation)
            local before = type(target) == "table" and target.phase or nil
            local decision, detail, delta = classify(job, target, action, cancellation)
            local ok, err = pcall(function()
                local c = type(cancellation) == "table" and cancellation or {}
                M.lastKey[jobId(job)] = nil
                log(string.format("job=%s cancelled action=%s phase=%s>%s pathFailed=%s targetStillValid=%s " ..
                    "actionStarted=%s decision=%s detail=%s %s", tostring(jobId(job)), actionName(action),
                    tostring(before), tostring(type(target) == "table" and target.phase or nil),
                    tostring(c.pathFailed), tostring(c.targetStillValid), tostring(c.actionStarted),
                    tostring(decision), tostring(detail), state(job)))
            end)
            if not ok then log("cancellation trace failed: " .. tostring(err)) end
            return decision, detail, delta
        end
    end
    if type(stepCompleted) == "function" then
        task.onStepCompleted = function(job, target, action)
            local before = type(target) == "table" and target.phase or nil
            local decision, delta = stepCompleted(job, target, action)
            local ok, err = pcall(function()
                M.lastKey[jobId(job)] = nil
                log(string.format("job=%s completed action=%s phase=%s>%s decision=%s %s", tostring(jobId(job)),
                    actionName(action), tostring(before), tostring(type(target) == "table" and target.phase or nil),
                    tostring(decision), state(job)))
            end)
            if not ok then log("completion trace failed: " .. tostring(err)) end
            return decision, delta
        end
    end
    task[WRAPPED] = true
    return true
end
M.wrapTask = wrapTask

local function traceTaskStarted(job)
    if type(job) ~= "table" or not isCorpseTask(job.task) then return end
    M.active[jobId(job)] = job
    M.lastKey[jobId(job)] = nil
    log(string.format("job=%s start task=%s targets=%s destination=%s storage=%s window=%s %s", tostring(jobId(job)),
        tostring(job.task.id), tostring(type(job.pending) == "table" and #job.pending or "?"), where(job.destination),
        endpointText(job.task), tostring(job.task.destinationWindow ~= nil), state(job)))
end
local function traceTaskFinished(job, outcome)
    if type(job) ~= "table" or not isCorpseTask(job.task) then return end
    local shared = _G.MZTDraggedCorpse
    local stats = type(shared) == "table" and shared.stats or nil
    log(string.format("job=%s end outcome=%s completed=%s stale=%s unreachable=%s skipped=%s blocked=%s " ..
        "reason=%s filter=%s hidden=%s %s", tostring(jobId(job)), tostring(outcome), tostring(job.completed),
        tostring(job.stale), tostring(job.unreachable), tostring(job.skipped), tostring(job.blocked),
        tostring(job.blockedReason or job.failure), tostring(shared and shared.dispatchOk),
        tostring(stats and stats.hidden), state(job)))
    M.active[jobId(job)] = nil
    M.lastKey[jobId(job)] = nil
end

-- AreaTaskFinished also fires on Area Tasks' own error path; a trace failure must not add to it
local function onTaskStarted(job)
    local ok, err = pcall(traceTaskStarted, job)
    if not ok then log("start trace failed: " .. tostring(err)) end
end
M.onTaskStarted = onTaskStarted

local function onTaskFinished(job, outcome)
    local ok, err = pcall(traceTaskFinished, job, outcome)
    if not ok then
        if type(job) == "table" then M.active[jobId(job)] = nil end
        log("end trace failed: " .. tostring(err))
    end
end
M.onTaskFinished = onTaskFinished

local function onHitZombie(zombie, attacker, _bodyPart, weapon)
    if not anyActive() or not isDragged(zombie) then return end
    log(string.format("dragged corpse hit by %s weapon=%s", tostring(attacker),
        tostring(call(weapon, "getFullType") or weapon)))
end

local function onZombieDead(zombie)
    if not anyActive() or not isDragged(zombie) then return end
    log(string.format("dragged corpse died at %s,%s,%s", num(call(zombie, "getX")), num(call(zombie, "getY")),
        num(call(zombie, "getZ"))))
end

-- Queued Actions and the timed-action queue install their own hooks at OnGameStart; these
-- wrappers go on top of them, after them.
local function installQueueHooks()
    if M.queueHooksInstalled then return end
    local qa = _G.QueuedActions
    if type(qa) == "table" and type(qa.clearAll) == "function" then
        local clearAll = qa.clearAll
        qa.clearAll = function(player, ...)
            local job = activeFor(player)
            if job then
                pcall(function()
                    log(string.format("job=%s QueuedActions.clearAll hitReaction=%s beingGrappled=%s move=%s cancel=%s %s",
                        tostring(jobId(job)), tostring(call(player, "hasHitReaction")),
                        tostring(call(player, "isBeingGrappled")), tostring(call(player, "pressedMovement", false)),
                        tostring(call(player, "pressedCancelAction")), state(job)))
                end)
            end
            return clearAll(player, ...)
        end
    end
    local queueClass = _G.ISTimedActionQueue
    if type(queueClass) == "table" and type(queueClass.resetQueue) == "function" then
        local resetQueue = queueClass.resetQueue
        queueClass.resetQueue = function(queue, ...)
            local job = type(queue) == "table" and activeFor(queue.character) or nil
            if job then
                pcall(function()
                    log(string.format("job=%s resetQueue size=%s head=%s %s", tostring(jobId(job)),
                        tostring(type(queue.queue) == "table" and #queue.queue or "?"),
                        actionName(type(queue.queue) == "table" and queue.queue[1] or nil), state(job)))
                end)
            end
            return resetQueue(queue, ...)
        end
    end
    M.queueHooksInstalled = true
end
M.installQueueHooks = installQueueHooks

local function install()
    local at = _G.AreaTasks
    if type(at) ~= "table" or type(at.Tasks) ~= "table" then return false end
    local count = 0
    for _, key in ipairs(TASK_KEYS) do
        if wrapTask(at.Tasks[key]) then count = count + 1 end
    end
    -- Area Tasks creates its two events when its worker loads; register once they exist
    if not M.eventsInstalled and Events and Events.AreaTaskStarted and Events.AreaTaskStarted.Add and
            Events.AreaTaskFinished and Events.AreaTaskFinished.Add then
        Events.AreaTaskStarted.Add(onTaskStarted)
        Events.AreaTaskFinished.Add(onTaskFinished)
        if Events.OnHitZombie and Events.OnHitZombie.Add then Events.OnHitZombie.Add(onHitZombie) end
        if Events.OnZombieDead and Events.OnZombieDead.Add then Events.OnZombieDead.Add(onZombieDead) end
        M.eventsInstalled = true
    end
    M.installed = true
    if count > 0 then
        log("corpse job trace installed on " .. tostring(count) .. " Area Tasks tasks (" .. tostring(M.VERSION) .. ")")
    end
    return true
end
M.install = install

local function onGameStart()
    if not install() then return end
    installQueueHooks()
end

install()
if Events and Events.OnGameStart and Events.OnGameStart.Add then
    Events.OnGameStart.Add(onGameStart)
end

return M
