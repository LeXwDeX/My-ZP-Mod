-- Regression tests for MZTAreaTasksCorpseDiag (console trace of the Area Tasks corpse jobs).
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).

local origNext = _G.next
_G.next = nil

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTAreaTasksCorpseDiag.lua"

local printed
local realPrint = print
local function capture() printed = {}; print = function(s) printed[#printed + 1] = tostring(s) end end
local function release() print = realPrint end
local function count(pattern)
    local n = 0
    for _, line in ipairs(printed) do if line:find(pattern, 1, true) then n = n + 1 end end
    return n
end
local function last() return printed[#printed] or "" end

isServer = function() return false end

local handlers
local function installEvents()
    handlers = {}
    local function ev(name) return { Add = function(fn) handlers[name] = fn end } end
    Events = { OnGameStart = ev("start"), AreaTaskStarted = ev("started"), AreaTaskFinished = ev("finished"),
        OnHitZombie = ev("hit"), OnZombieDead = ev("dead") }
end

local calls
-- task shape as Area Tasks registers it (MoveCorpses.lua); return values chosen per test
local function corpseTask(id)
    local t = { id = id }
    t.nextQueue = { false, "defer", nil, nil }
    t.queueTarget = function(job, target, resolved)
        calls[#calls + 1] = "queue"
        if t.setPhase then target.phase = t.setPhase end
        return t.nextQueue[1], t.nextQueue[2], t.nextQueue[3], t.nextQueue[4]
    end
    t.classifyCancellation = function(job, target, action, c)
        calls[#calls + 1] = "classify"
        return "blocked", "DestinationBlocked", 3
    end
    t.onStepCompleted = function(job, target, action)
        calls[#calls + 1] = "step"
        target.phase = "pickupTransition"
        return "continue", 2
    end
    return t
end

local function installAreaTasks()
    AreaTasks = { Tasks = {
        MoveCorpses = corpseTask("moveCorpses"),
        ThrowCorpsesThroughWindow = corpseTask("throwCorpsesThroughWindow"),
        MoveCorpsesToContainer = corpseTask("moveCorpses.container"),
        MoveCorpsesToVehicle = corpseTask("moveCorpses.vehicle"),
        MoveCorpsesToTrashAndEmpty = corpseTask("moveCorpses.trash"),
        CutDownTree = corpseTask("cutDownTree"),
    } }
end

local me = {
    getX = function() return 12065.5 end, getY = function() return 2207.25 end, getZ = function() return 0 end,
    isDraggingCorpse = function() return true end, isPerformingGrappleAnimation = function() return false end,
    hasHitReaction = function() return true end, isBeingGrappled = function() return false end,
    pressedMovement = function() return false end, pressedCancelAction = function() return false end,
}
local other = { getX = function() return 1 end, getY = function() return 1 end, getZ = function() return 0 end }

local qaCleared, resetCalls
local function installQueues()
    qaCleared, resetCalls = 0, 0
    QueuedActions = { clearAll = function(player) qaCleared = qaCleared + 1 end }
    ISTimedActionQueue = { queues = {} }
    ISTimedActionQueue.resetQueue = function(queue) resetCalls = resetCalls + 1 end
    ISTimedActionQueue.queues[me] = { character = me, queue = { { Type = "ISWalkToTimedAction" } } }
end

local function load(label)
    _G.MZTAreaTasksCorpseDiag = nil
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    return chunk()
end

-- ---- install: corpse tasks wrapped, other tasks left alone, events registered
calls = {}
installEvents(); installAreaTasks(); installQueues()
local treeQueue = AreaTasks.Tasks.CutDownTree.queueTarget
capture()
local M = load("install")
release()
assertTrue(M.installed and M.eventsInstalled, "installed with events")
assertTrue(printed[1]:find("installed on 5 Area Tasks tasks", 1, true) ~= nil, "five corpse tasks wrapped")
assertTrue(AreaTasks.Tasks.CutDownTree.queueTarget == treeQueue, "other tasks untouched")
assertTrue(handlers.started and handlers.finished and handlers.hit and handlers.dead, "events registered")

local task = AreaTasks.Tasks.MoveCorpsesToContainer
task.corpseStorage = { kind = "container", x = 12066, y = 2206, z = 0 }
local job = { id = 7, task = task, playerObj = me, pending = { {}, {} }, destination = { x = 12066, y = 2206, z = 0 },
    completed = 0, stale = 0, unreachable = 0, skipped = 0, blocked = 10, blockedReason = "unreachable while dragging",
    activeAction = { Type = "ISWalkToTimedAction" }, activePathAction = { Type = "ISWalkToTimedAction", result = "Failed" } }
local target = { x = 12067, y = 2208, z = 0, phase = "pickup" }

-- ---- start of a corpse job
capture()
handlers.started(job)
release()
assertEq(#printed, 1, "start logged")
assertTrue(last():find("job=7 start task=moveCorpses.container targets=2", 1, true) ~= nil, "start line")
assertTrue(last():find("storage=container@12066,2206,0", 1, true) ~= nil, "storage endpoint")
assertTrue(last():find("pos=12065.50,2207.25,0.00 drag=true", 1, true) ~= nil, "player state")
assertTrue(last():find("queue=1:ISWalkToTimedAction", 1, true) ~= nil, "queue head")
assertTrue(last():find("path=ISWalkToTimedAction/Failed", 1, true) ~= nil, "path result")

-- ---- queueTarget: results passed through, logged once per distinct decision
calls = {}
capture()
task.setPhase = "pickupTransition"
task.nextQueue = { true, nil, nil, nil }
local q, r, d, delta = task.queueTarget(job, target, "resolved")
assertEq(q, true, "queued passed through")
assertEq(r, nil, "reason passed through")
assertTrue(count("queueTarget target=12067,2208,0 phase=pickup>pickupTransition queued=true") == 1, "decision logged")
task.setPhase = nil
task.nextQueue = { false, "defer", nil, nil }
task.queueTarget(job, target, "resolved")
task.queueTarget(job, target, "resolved")
task.queueTarget(job, target, "resolved")
assertEq(count("reason=defer"), 1, "identical waiting decisions logged once")
task.nextQueue = { false, "blocked", "unreachable while dragging", 4 }
q, r, d, delta = task.queueTarget(job, target, "resolved")
release()
assertEq(r, "blocked", "blocked passed through")
assertEq(d, "unreachable while dragging", "detail passed through")
assertEq(delta, 4, "completed delta passed through")
assertEq(count("reason=blocked detail=unreachable while dragging"), 1, "blocked logged")
assertEq(#calls, 5, "upstream called every time")

-- ---- cancellation and completion: upstream result and phase change logged
capture()
local decision, detail, cdelta = task.classifyCancellation(job, target, { Type = "ISWalkToTimedAction" },
    { pathFailed = true, targetStillValid = true, actionStarted = false })
assertEq(decision, "blocked", "decision passed through")
assertEq(detail, "DestinationBlocked", "detail passed through")
assertEq(cdelta, 3, "delta passed through")
assertTrue(last():find("cancelled action=ISWalkToTimedAction", 1, true) ~= nil, "cancel line")
assertTrue(last():find("pathFailed=true targetStillValid=true actionStarted=false decision=blocked", 1, true) ~= nil,
    "cancel flags")
target.phase = "pickup"
local sd, sdelta = task.onStepCompleted(job, target, { Type = "ISGrabCorpseAction" })
assertEq(sd, "continue", "step decision passed through")
assertEq(sdelta, 2, "step delta passed through")
assertTrue(last():find("completed action=ISGrabCorpseAction phase=pickup>pickupTransition decision=continue", 1, true) ~= nil,
    "completion line")
-- after a completion the next identical decision is logged again
task.nextQueue = { false, "defer", nil, nil }
task.queueTarget(job, target, "resolved")
release()
assertEq(count("reason=defer"), 1, "decision logged again after a step")

-- ---- Queued Actions and the queue reset, only for the player of an active corpse job
handlers.start()
capture()
QueuedActions.clearAll(me)
QueuedActions.clearAll(other)
ISTimedActionQueue.resetQueue(ISTimedActionQueue.queues[me])
ISTimedActionQueue.resetQueue({ character = other, queue = {} })
release()
assertEq(qaCleared, 2, "clearAll still runs")
assertEq(resetCalls, 2, "resetQueue still runs")
assertEq(count("QueuedActions.clearAll hitReaction=true beingGrappled=false"), 1, "clearAll logged for the job's player")
assertEq(count("resetQueue size=1 head=ISWalkToTimedAction"), 1, "reset logged for the job's player")
local wrappedClear = QueuedActions.clearAll
handlers.start()
assertTrue(QueuedActions.clearAll == wrappedClear, "queue hooks installed once")

-- ---- the dragged corpse being hit / dying during the job
local dragged = { isReanimatedForGrappleOnly = function() return true end, getX = function() return 1 end,
    getY = function() return 2 end, getZ = function() return 0 end }
local walker = { isReanimatedForGrappleOnly = function() return false end }
capture()
handlers.hit(dragged, "turret", nil, { getFullType = function() return "Base.Shotgun" end })
handlers.hit(walker, "me", nil, nil)
handlers.dead(dragged)
release()
assertEq(count("dragged corpse hit by turret weapon=Base.Shotgun"), 1, "hit logged")
assertEq(count("dragged corpse died"), 1, "death logged")
assertEq(#printed, 2, "a living zombie is not logged")

-- ---- end of the job
capture()
handlers.finished(job, "blocked")
release()
assertTrue(last():find("job=7 end outcome=blocked completed=0 stale=0 unreachable=0 skipped=0 blocked=10", 1, true) ~= nil,
    "end line")
assertTrue(last():find("reason=unreachable while dragging", 1, true) ~= nil, "end reason")
assertEq(M.active[7], nil, "job forgotten")

-- after the job nothing is logged
capture()
QueuedActions.clearAll(me)
handlers.hit(dragged, "turret", nil, nil)
release()
assertEq(#printed, 0, "silent outside corpse jobs")

-- ---- other Area Tasks jobs are not traced
capture()
handlers.started({ id = 8, task = AreaTasks.Tasks.CutDownTree, playerObj = me })
handlers.finished({ id = 8, task = AreaTasks.Tasks.CutDownTree, playerObj = me }, "completed")
release()
assertEq(#printed, 0, "tree job not traced")

-- ---- a failing upstream error still propagates (trace never swallows it)
task.queueTarget = nil
AreaTasks.Tasks.MoveCorpses.queueTarget = function() error("upstream boom") end
AreaTasks.Tasks.MoveCorpses.mztCorpseDiag = nil
M.wrapTask(AreaTasks.Tasks.MoveCorpses)
local ok, err = pcall(AreaTasks.Tasks.MoveCorpses.queueTarget, job, target, nil)
assertTrue(not ok and tostring(err):find("upstream boom", 1, true) ~= nil, "upstream error propagates")

-- ---- second load returns the module, tasks not wrapped twice
local before = AreaTasks.Tasks.MoveCorpsesToVehicle.queueTarget
local again = loadfile(path)()
assertTrue(again == M, "second load returns the module")
assertTrue(AreaTasks.Tasks.MoveCorpsesToVehicle.queueTarget == before, "not wrapped twice")

-- ---- Area Tasks events created after load: registered at game start
installEvents()
local savedStarted, savedFinished = Events.AreaTaskStarted, Events.AreaTaskFinished
Events.AreaTaskStarted, Events.AreaTaskFinished = nil, nil
installAreaTasks(); installQueues()
capture()
M = load("lateevents")
assertEq(M.eventsInstalled, nil, "events not there yet")
Events.AreaTaskStarted, Events.AreaTaskFinished = savedStarted, savedFinished
handlers.start()
release()
assertEq(M.eventsInstalled, true, "events registered at game start")

-- ---- without Area Tasks: nothing installed
installEvents()
AreaTasks = nil
capture()
M = load("absent")
handlers.start()
release()
assertEq(M.installed, false, "not installed without Area Tasks")
assertEq(#printed, 0, "silent without Area Tasks")

-- ---- dedicated server: not loaded
isServer = function() return true end
assertEq(load("server"), nil, "server returns early")
isServer = function() return false end

_G.next = origNext
io.write("areatasks_corpse_diag OK\n")
