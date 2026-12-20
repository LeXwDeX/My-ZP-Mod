-- Regression tests for MZTAreaTasksQueuedActions (Area Tasks + Queued Actions, multiplayer client).
-- Area Tasks (workshop 3793163745) reports "completed" from perform() when the action already left the queue;
-- Queued Actions (3849813213) defers ISTimedActionQueue.onCompleted until its perform() wrapper returns. The two
-- local models below reproduce just those two behaviours (see the module header); no workshop file is copied.
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).

_G.next = nil

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTAreaTasksQueuedActions.lua"
local realPrint = print
print = function() end

local handlers = {}
local function eventList(name)
    return {
        Add = function(f)
            handlers[name] = handlers[name] or {}
            handlers[name][#handlers[name] + 1] = f
        end,
        Remove = function(f)
            local list = handlers[name] or {}
            for i = #list, 1, -1 do
                if list[i] == f then table.remove(list, i) end
            end
        end,
    }
end
Events = setmetatable({}, { __index = function(t, k) local e = eventList(k); rawset(t, k, e); return e end })
local function fire(name) for _, f in ipairs({ unpack(handlers[name] or {}) }) do f() end end

-- vanilla queue: onCompleted removes the action
local queue = {}
local Q = {}
ISTimedActionQueue = {}
function ISTimedActionQueue.hasAction(a)
    for _, x in ipairs(queue) do if x == a then return true end end
    return false
end
function ISTimedActionQueue.onCompleted(_, a)
    for i, x in ipairs(queue) do if x == a then table.remove(queue, i) break end end
end

-- model of Queued Actions: hold completion while perform() runs
local function installQueuedActionsModel()
    local vanilla = ISTimedActionQueue.onCompleted
    ISTimedActionQueue.onCompleted = function(q, a)
        if a and a._qaHold then a._qaPending = q; return end
        return vanilla(q, a)
    end
    QueuedActions = { hooksInstalled = true }
    return vanilla
end
local function qaInstrument(action)
    local f = action.perform
    action.perform = function(self, ...)
        self._qaHold = true
        local ok, err = pcall(f, self, ...)
        self._qaHold = nil
        local pending = self._qaPending
        self._qaPending = nil
        if pending then ISTimedActionQueue.onCompleted(pending, self) end
        if not ok then error(err) end
    end
end

-- model of the Area Tasks observer (AreaTasksActionObserver.lua observedPerform/notify)
local function observe(action, notifyOnPerform)
    local calls = { completed = 0 }
    local observer = { notifyOnPerform = notifyOnPerform, originalPerform = action.perform }
    action.areaTasksObserver = observer
    action.perform = function(self)
        observer.originalPerform(self)
        if observer.notifyOnPerform and not ISTimedActionQueue.hasAction(self) then
            self.areaTasksObserver = nil
            calls.completed = calls.completed + 1
        end
    end
    return calls
end

local function newAction()
    local a = {}
    function a.perform(self) ISTimedActionQueue.onCompleted(Q, self) end
    queue[#queue + 1] = a
    return a
end

local function loadModule()
    _G.MZTAreaTasksQueuedActions = nil
    return dofile(path)
end

-- 1. without the module the two mods lose the completion (the reported error)
queue = {}
installQueuedActionsModel()
do
    local a = newAction()
    local calls = observe(a, true)
    qaInstrument(a)
    a:perform()
    assertEq(calls.completed, 0, "control: no callback without the compat module")
    assertTrue(not ISTimedActionQueue.hasAction(a), "control: yet the action left the queue")
end

-- 2. install waits for Queued Actions' hooks and retries on ticks
handlers = {}
AreaTasks = {}
QueuedActions = {}
local M = loadModule()
assertTrue(M and not M.installed, "not installed while Queued Actions has no hooks")
fire("OnGameStart")
assertTrue(not M.installed, "still waiting after game start")
assertEq(#handlers.OnTick, 1, "tick retry registered")
local origBefore = ISTimedActionQueue.onCompleted
QueuedActions.hooksInstalled = true
fire("OnTick")
assertTrue(M.installed, "installed once Queued Actions hooks exist")
assertTrue(ISTimedActionQueue.onCompleted ~= origBefore, "onCompleted wrapped")
assertEq(#(handlers.OnTick or {}), 0, "tick retry removed after install")
local wrapped = ISTimedActionQueue.onCompleted
assertTrue(M.install(), "install again is a no-op")
assertEq(ISTimedActionQueue.onCompleted, wrapped, "not wrapped twice")

-- 3. with the module the observed action reports completed from perform()
do
    queue = {}
    local a = newAction()
    local calls = observe(a, true)
    qaInstrument(a)
    a:perform()
    assertEq(calls.completed, 1, "observed action reports completed")
    assertTrue(not ISTimedActionQueue.hasAction(a), "action removed from the queue")
end

-- 4. other actions keep Queued Actions' hold until perform() returns
do
    queue = {}
    local a = newAction()
    local seenQueued
    local inner = a.perform
    a.perform = function(self) inner(self); seenQueued = ISTimedActionQueue.hasAction(self) end
    qaInstrument(a)
    a:perform()
    assertTrue(seenQueued, "unobserved action is still queued inside perform()")
    assertTrue(not ISTimedActionQueue.hasAction(a), "and removed when perform() returns")
end

-- 5. an observer that reports from complete() (single player) keeps the hold too
do
    queue = {}
    local a = newAction()
    local calls = observe(a, false)
    local seenQueued
    local inner = a.perform
    a.perform = function(self) inner(self); seenQueued = ISTimedActionQueue.hasAction(self) end
    qaInstrument(a)
    a:perform()
    assertTrue(seenQueued, "complete()-style observer keeps the hold")
    assertEq(calls.completed, 0, "no perform-time callback in that mode")
end

-- 6. no Area Tasks / Queued Actions: nothing happens
handlers = {}
AreaTasks = nil
QueuedActions = nil
local before = ISTimedActionQueue.onCompleted
M = loadModule()
fire("OnGameStart")
assertTrue(not M.installed, "inactive without both mods")
assertEq(ISTimedActionQueue.onCompleted, before, "queue untouched without both mods")
assertEq(#(handlers.OnTick or {}), 0, "no tick retry without both mods")

-- 7. a dedicated server never loads it
isServer = function() return true end
_G.MZTAreaTasksQueuedActions = nil
assertEq(dofile(path), nil, "server returns nothing")
assertTrue(_G.MZTAreaTasksQueuedActions == nil, "server registers nothing")
isServer = nil

print = realPrint
print("areatasks_queuedactions: OK")
