-- Regression: VHSQueue local (single-player) mode with auto-pause: a held tape stays held until resumed;
-- resume exempts only that tape, and next/previous while held drop the hold instead of leaving a stale reason.
_G.next = nil
local function eq(a, b, m) if a ~= b then error("ASSERTION FAILED: " .. m .. " expected=" .. tostring(b) .. " actual=" .. tostring(a)) end end
local function ok(c, m) if not c then error("ASSERTION FAILED: " .. m) end end

local ROOT = "mods/MyZombieTweaks/common/media/lua/"
print = function() end
function require() end
_G.getText = function(key) return key end
local ticks = {}
local noop = function() end
Events = setmetatable({ OnTick = {
    Add = function(f) ticks[#ticks + 1] = f end,
    Remove = function(f) for i = #ticks, 1, -1 do if ticks[i] == f then table.remove(ticks, i) end end end,
} }, { __index = function() return { Add = noop, Remove = noop } end })
function getSpecificPlayer() return nil end

dofile(ROOT .. "shared/VHSQueueShared.lua")
dofile(ROOT .. "client/VHSQueue/VHSQueue.lua")
local Q = VHSQueue

local function reset(queue, history)
    Q.state, Q.paused, Q.pauseAfterCurrent = "paused", true, false
    Q.pauseReason, Q.heldTape, Q.queueCategory = "noBonus", queue[1], "all"
    Q.queue, Q.history, Q.currentTape = queue, history, nil
end

local a, b, x = { name = "a" }, { name = "b" }, { name = "x" }

-- resume exempts exactly the held tape
reset({ a, b }, {})
Q.resume()
eq(Q.heldTape, a, "resume remembers the held tape")
eq(Q.pauseReason, nil, "resume clears the reason")
eq(Q.state, "queued", "resume queues the batch again")

-- next while held: drops the held tape and clears the hold
reset({ a, b }, {})
Q.next()
eq(Q.pauseReason, nil, "next clears the no-bonus reason")
eq(Q.heldTape, nil, "next forgets the held tape")
eq(Q.queue[1], b, "next skips the held tape")
eq(Q.state, "queued", "next continues")

-- previous while held: goes back and clears the hold
reset({ a, b }, { x })
Q.previous()
eq(Q.pauseReason, nil, "previous clears the no-bonus reason")
eq(Q.heldTape, nil, "previous forgets the held tape")
eq(Q.queue[1], x, "previous replays the earlier tape")

-- a later manual pause + resume must not exempt an unrelated tape
Q.state, Q.paused = "paused", true
Q.queue = { b }
Q.resume()
eq(Q.heldTape, nil, "plain pause/resume sets no exemption")