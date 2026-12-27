-- Sable de Luz (mod id sableluz): the equipped power, experience and points of the Force go back to old values in
-- multiplayer. The mod changes them only in this computer's copy of the player's mod data and never tells the server.
-- Other mods (Dynamic Traits) send the server's whole copy to the player every so often, which replaces them.
-- So this computer's Force data is put back when that happens, and the server is told of every change.
if isServer() then return end

local LOOK_MS = 2000
local datos, owner, kept, sent
local nextLook = 0

local function text(t)
    if type(t) ~= "table" then return tostring(t) end
    local parts = {}
    for k, v in pairs(t) do parts[#parts + 1] = tostring(k) .. "=" .. text(v) end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end

local function look()
    local now = getTimestampMs()
    if now < nextLook then return end
    nextLook = now + LOOK_MS
    local player = getSpecificPlayer(0)
    if not player or player:isDead() or not SableLuz.Poderes.tieneFuerza(player) then return end
    local d = SableLuz.Nivel.datos(player)
    local state = d and text(d)
    if not d or state == sent then return end
    sent = state
    sendClientCommand(player, "MZTSableLuz", "force", { data = d })
end

Events.OnGameStart.Add(function()
    if datos or not isClient() or not (SableLuz and SableLuz.Nivel and SableLuz.Nivel.datos and SableLuz.Poderes) then return end
    datos = SableLuz.Nivel.datos
    SableLuz.Nivel.datos = function(player)
        if not player or player ~= getSpecificPlayer(0) then return datos(player) end
        -- a new character starts with its own data
        if player ~= owner then owner, kept, sent = player, nil, nil end
        if kept and player:getModData().SableLuzFuerza ~= kept then player:getModData().SableLuzFuerza = kept end
        kept = datos(player)
        return kept
    end
    Events.OnTick.Add(look)
end)
