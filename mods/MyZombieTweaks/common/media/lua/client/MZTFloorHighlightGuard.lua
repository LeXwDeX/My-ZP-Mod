--[[
MZTFloorHighlightGuard - Floor Attack Highlight Fix (Workshop 3832274571) no longer throws an
error on every frame while the player aims at the floor next to a creature.

Why: for each outlined target on the floor the mod calls HumanVisual.getModelScript on its
visual. Animals and the creatures of Resident Evil BOWs have another kind of visual, so the
call fails. The mod already skips every target that has not the male or female body model.

How: the mod picks up its Java methods in its OnGameStart handler. While that handler runs,
HumanVisual.getModelScript is one that answers nil for any other visual; the mod then skips
the target by its own rule. Afterwards the original method is put back.
]]--

local M = _G.MZTFloorHighlightGuard or {}
_G.MZTFloorHighlightGuard = M

function M.install()
    local mod = _G.FloorAttackHighlightFix
    local original = mod and mod.events and mod.events.OnGameStart
    if not original or original == M.handler then return end
    M.handler = function(...)
        local methods = __classmetatables[zombie.core.skinnedmodel.visual.HumanVisual.class].__index
        local getModelScript = methods.getModelScript
        methods.getModelScript = function(visual)
            if instanceof(visual, "HumanVisual") then return getModelScript(visual) end
            return nil
        end
        local ok, err = pcall(original, ...)
        methods.getModelScript = getModelScript
        if not ok then print("[MZT:FloorHighlight] " .. tostring(err)) end
    end
    Events.OnGameStart.Remove(original)
    mod.events.OnGameStart = M.handler -- the mod removes this one when its file is reloaded
    Events.OnGameStart.Add(M.handler)
end

-- now if the mod is loaded already, otherwise once every file is
M.install()
Events.OnGameBoot.Add(M.install)
