--[[
MZTSableLuzLocalActions - timed actions of Sable de Luz (mod id sableluz) in multiplayer.

In multiplayer the game asks the server to run every Lua timed action next to the client's own bar. The server builds
it from its class, and the classes of this mod exist only on the client, so the server rejects the action and the bar
vanishes at once ("repair the droid" did nothing). setCustomRemoteTimedActionSync tells the game not to ask: the
action runs here as in single player, and the mod's own server commands (from perform) change what has to change.
]]--

if isServer() then return end

MZTSableLuzLocalActions = MZTSableLuzLocalActions or {}
local L = MZTSableLuzLocalActions

-- every ISBaseTimedAction the mod defines
L.ACTIONS = {
    "ISSLCariciaDroide", "ISSLMejoraDroide", "ISSLPira", "ISSLSacarChip", "SLBancoAccion", "SLEstudiarPlanos",
    "SLForjaAccion", "SLRecargarCelda", "SLRepararDroide", "SableLuzAbsorberEco", "SableLuzSintonizarCristal",
}

function L.install()
    if not isClient() then return end
    for _, name in ipairs(L.ACTIONS) do
        local class = _G[name]
        if class and not rawget(class, "mztLocal") then
            class.mztLocal = true
            local start = class.start
            -- the game reads the flag right after start returns, so it is set here
            class.start = function(self, ...)
                if self.action then self.action:setCustomRemoteTimedActionSync(true) end
                return start(self, ...)
            end
        end
    end
end

Events.OnGameStart.Add(L.install)
