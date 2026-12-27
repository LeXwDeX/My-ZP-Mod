-- The server runs OnGameTimeLoaded before its network is up, and asking for the online players then throws in Java.
-- Dynamic Outposts does that whenever its bandits have a change to send at startup: its first pass is cut short, and the
-- startup check sees a Lua error and rolls the restart back. Nobody can be online yet, so answer with an empty list.
if not isServer() then return end

local original = getOnlinePlayers
local started = false

function getOnlinePlayers()
    if started then return original() end
    return ArrayList.new()
end

Events.OnServerStarted.Add(function()
    started = true
    -- whoever wrapped it after us keeps their wrapper
    if getOnlinePlayers == MZTPlayersBeforeStart then getOnlinePlayers = original end
    MZTPlayersBeforeStart = nil
end)
MZTPlayersBeforeStart = getOnlinePlayers
