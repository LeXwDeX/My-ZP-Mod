--[[
MZTPanelRestyle - lets this mod change one window of another mod when its class is a file local there and
cannot be reached: the instance is handed over just before it is put on the screen and its children are made.

    MZTPanelRestyle.register("ClassName", function(panel) ... end)   -- name given to ISPanel:derive

If the function fails, the window appears as its author made it, so it must change the panel last.
If it returns false, the window is not put on the screen at all.
]]--

if isServer() then return end

require "ISUI/ISPanel"

MZTPanelRestyle = MZTPanelRestyle or { byType = {} }
local M = MZTPanelRestyle

function M.register(name, fn) M.byType[name] = fn end

-- ISPanel inherits addToUIManager from ISUIElement, so this is reached only by panels; the inherited one is
-- looked up on every call, so a mod that wraps it later still counts
if not M.installed then
    M.installed = true
    local own = rawget(ISPanel, "addToUIManager")
    function ISPanel:addToUIManager(...)
        local fn = self.javaObject == nil and self.Type and M.byType[self.Type]
        if fn then
            local ok, err = pcall(fn, self)
            if ok and err == false then return end
            if not ok then print("[MyZombieTweaks] " .. self.Type .. " keeps its own layout: " .. tostring(err)) end
        end
        return (own or ISUIElement.addToUIManager)(self, ...)
    end
end
