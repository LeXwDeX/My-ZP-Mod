-- MyZombieTweaks: Area Tasks (workshop 3793163745) selection rectangle that blinks or vanishes.
-- The selection panel (AreaTasks.SelectionUI) draws its green/blue rectangles from prerender() with
-- addAreaHighlightForPlayer. The engine keeps such a highlight only for the UI frame it was added in
-- (FBORenderAreaHighlights drops every highlight whose stamp is not UIManager.uiRenderTimeMS), so
-- prerender() has to run on every UI frame. PZ_Optimization (uiRetained) replays a window's kept picture
-- instead of running its Lua when nothing it can see has changed; the selection panel is 1x1 off screen
-- and draws nothing, so it is replayed while the mouse rests: the rectangle blinks while dragging and is
-- gone once the mouse stops.
-- Fix: run the panel's own prerender() from OnPreUIDraw, which fires on every UI frame and is not
-- retained, and skip the later call of the same frame so a rectangle is added only once.

if isServer and isServer() and not (isClient and isClient()) then
    return
end

if getActivatedMods and not getActivatedMods():contains("AreaTasks") then
    return
end

pcall(require, "AreaTasks/AreaTasksSelection")

if _G.MZTAreaTasksSelectionHighlight then
    return
end
local M = {}
_G.MZTAreaTasksSelectionHighlight = M

local ORIGINAL = "mztOriginalPrerender"

local function frameDone(ui)
    return ui.mztDrawnThisFrame == true
end

local function install()
    local at = _G.AreaTasks
    local class = type(at) == "table" and at.SelectionUI or nil
    if type(class) ~= "table" or type(class.prerender) ~= "function" then
        return false
    end
    if class[ORIGINAL] then
        return true
    end
    local original = class.prerender
    class[ORIGINAL] = original
    class.prerender = function(self)
        if frameDone(self) then return end
        return original(self)
    end
    return true
end

local function activePanels()
    local at = _G.AreaTasks
    local selection = type(at) == "table" and at.Selection or nil
    local panels = {}
    if type(selection) == "table" and type(selection.activeByPlayer) == "table" then
        for _, ui in pairs(selection.activeByPlayer) do
            if ui and not ui.closed then
                panels[#panels + 1] = ui
            end
        end
    end
    return panels
end

function M.onPreUIDraw()
    local class = type(_G.AreaTasks) == "table" and _G.AreaTasks.SelectionUI or nil
    local original = type(class) == "table" and class[ORIGINAL] or nil
    if not original then return end
    for _, ui in ipairs(activePanels()) do
        -- a failed call is left to the engine's own prerender call, which logs the error
        ui.mztDrawnThisFrame = pcall(original, ui)
    end
end

function M.onPostUIDraw()
    for _, ui in ipairs(activePanels()) do
        ui.mztDrawnThisFrame = false
    end
end

local warned = false

local function onReady()
    if not install() and not warned and type(_G.AreaTasks) == "table" then
        warned = true
        print("[MyZombieTweaks] AreaTasks selection highlight fix NOT applied (AreaTasks.SelectionUI.prerender missing)")
    end
end

if install() then
    print("[MyZombieTweaks] AreaTasks: selection rectangle drawn on every UI frame")
elseif Events then
    if Events.OnGameBoot and Events.OnGameBoot.Add then Events.OnGameBoot.Add(install) end
    if Events.OnGameStart and Events.OnGameStart.Add then Events.OnGameStart.Add(onReady) end
end

if Events then
    if Events.OnPreUIDraw and Events.OnPreUIDraw.Add then Events.OnPreUIDraw.Add(M.onPreUIDraw) end
    if Events.OnPostUIDraw and Events.OnPostUIDraw.Add then Events.OnPostUIDraw.Add(M.onPostUIDraw) end
end
