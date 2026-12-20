-- Regression tests for MZTAreaTasksSelectionHighlight (Area Tasks selection rectangle redrawn on every UI frame).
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

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTAreaTasksSelectionHighlight.lua"

local activeMods = { AreaTasks = true }
function getActivatedMods()
    return { contains = function(_, id) return activeMods[id] == true end }
end

local handlers = {}
local function ev(name)
    return { Add = function(f) handlers[name] = f end }
end
local function resetEvents()
    handlers = {}
    Events = {
        OnGameBoot = ev("boot"), OnGameStart = ev("start"),
        OnPreUIDraw = ev("pre"), OnPostUIDraw = ev("post"),
    }
end

local drawn = 0
local function installAreaTasks()
    local class = {}
    function class.prerender(_self) drawn = drawn + 1 end
    AreaTasks = { SelectionUI = class, Selection = { activeByPlayer = {} } }
    return class
end

local function newPanel(class)
    return setmetatable({ closed = false }, { __index = class })
end

local function loadPatch(label)
    _G.MZTAreaTasksSelectionHighlight = nil
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    chunk()
end

local realPrint = print
local printed = {}
local function capture() printed = {}; print = function(s) printed[#printed + 1] = s end end
local function release() print = realPrint end

-- ---- installed when AreaTasks is loaded: the engine's own call still draws when nothing ran before
resetEvents()
local class = installAreaTasks()
capture()
loadPatch("load")
release()
assertEq(#printed, 1, "one log line")
assertTrue(handlers.pre and handlers.post, "UI frame events registered")

local ui = newPanel(class)
AreaTasks.Selection.activeByPlayer[0] = ui
ui:prerender()
assertEq(drawn, 1, "no frame guard yet: engine call draws")

-- ---- OnPreUIDraw draws, the engine's later call of the same frame is skipped
drawn = 0
handlers.pre()
assertEq(drawn, 1, "OnPreUIDraw draws the rectangle")
ui:prerender()
assertEq(drawn, 1, "the engine call of the same frame is skipped")
handlers.post()
ui:prerender()
assertEq(drawn, 2, "after the frame the engine call draws again")

-- ---- a replayed window (no engine call) still gets its rectangle on every frame
drawn = 0
for _ = 1, 5 do
    handlers.pre()
    handlers.post()
end
assertEq(drawn, 5, "five UI frames, five rectangles, no engine call")

-- ---- an error in the original is left to the engine call
local failing = true
local original = AreaTasks.SelectionUI.mztOriginalPrerender
drawn = 0
AreaTasks.SelectionUI.mztOriginalPrerender = function(_self)
    if failing then error("boom") end
    drawn = drawn + 1
end
handlers.pre()
assertEq(ui.mztDrawnThisFrame, false, "failed draw leaves the frame open for the engine call")
failing = false
handlers.pre()
assertEq(ui.mztDrawnThisFrame, true, "successful draw closes the frame")
AreaTasks.SelectionUI.mztOriginalPrerender = original
handlers.post()

-- ---- closed panels and missing panels
resetEvents()
class = installAreaTasks()
loadPatch("closed")
drawn = 0
local closed = newPanel(class)
closed.closed = true
AreaTasks.Selection.activeByPlayer[0] = closed
handlers.pre()
assertEq(drawn, 0, "closed panel: no rectangle")
AreaTasks.Selection.activeByPlayer = {}
handlers.pre(); handlers.post()
assertEq(drawn, 0, "no panel: nothing")

-- ---- loading twice wraps once
local wrapped = AreaTasks.SelectionUI.prerender
loadPatch("reload")
assertEq(AreaTasks.SelectionUI.prerender, wrapped, "prerender not wrapped twice")

-- ---- AreaTasks inactive: nothing registered
resetEvents()
activeMods.AreaTasks = false
AreaTasks = nil
loadPatch("inactive")
assertEq(handlers.pre, nil, "inactive: no hooks")
activeMods.AreaTasks = true

-- ---- AreaTasks loads after this mod
resetEvents()
AreaTasks = nil
capture()
loadPatch("late")
assertTrue(handlers.boot and handlers.start, "boot hooks registered while AreaTasks is missing")
handlers.pre(); handlers.post()
assertEq(#printed, 0, "nothing logged while AreaTasks is missing")
class = installAreaTasks()
handlers.boot()
ui = newPanel(class)
AreaTasks.Selection.activeByPlayer[0] = ui
drawn = 0
handlers.pre()
ui:prerender()
release()
assertEq(drawn, 1, "late install: drawn once per frame")

-- ---- upstream layout changed: one warning
resetEvents()
AreaTasks = { SelectionUI = {}, Selection = { activeByPlayer = {} } }
capture()
loadPatch("layout")
handlers.start(); handlers.start()
release()
assertEq(#printed, 1, "one warning only")
assertTrue(printed[1]:find("NOT applied", 1, true) ~= nil, "warning text")

_G.next = origNext
io.write("area_tasks_selection_highlight OK\n")
