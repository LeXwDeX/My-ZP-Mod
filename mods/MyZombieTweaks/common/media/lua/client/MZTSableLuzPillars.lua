-- Sable de Luz (mod id sableluz): the obelisk and the other pillars stood somewhere else after every login to a server.
-- The mod keeps their places and progress in global mod data, which only single player saves; without it the places are
-- drawn again. Here the same table also hangs on the player as SL_MZTPilares: MZTSableLuzForceData sends every SL_ entry
-- to the server, which saves it with the character. At the next login it is put back before the first draw.
-- They also could not be seen: the server puts the stones down now (server/MZTSableLuzPillarSpawn.lua says why).
if isServer() then return end

local KEY = "SL_MZTPilares"
local ASK_MS, ASK_MAX_MS = 3000, 60000   -- the pause doubles while no stone comes

local function keep(player)
    local P = SableLuz and SableLuz.Pilares
    if player and P and P.datos then player:getModData()[KEY] = P.datos() end
end

-- the mod calls this again every second until it gets the stone
local function askServer(model)
    if model.mztAsk then return end
    model.mztAsk = true
    local again, pause = {}, {}
    model.crear = function(key, x, y)
        local stone = model.buscar(x, y, 3)
        local place = key .. " " .. x .. " " .. y
        if stone and stone.clave == key then
            again[place], pause[place] = nil, nil
            return stone
        end
        -- the mod counts its failures in the saved table and logs the first five; from there on the number stands still
        local P = SableLuz.Pilares
        local pl = P and P.pilar and P.pilar(key)
        if pl then pl.fallosModelo = 5 end
        local now = getTimestampMs()
        if now >= (again[place] or 0) then
            pause[place] = math.min(ASK_MAX_MS, pause[place] and pause[place] * 2 or ASK_MS)
            again[place] = now + pause[place]
            sendClientCommand(getSpecificPlayer(0), "MZTSableLuz", "pillar", { key = key, x = math.floor(x), y = math.floor(y) })
        end
        return nil, "waiting for the server"
    end
end

local function atStart()
    local P = SableLuz and SableLuz.Pilares
    local player = getSpecificPlayer(0)
    if not isClient() or not player then return end
    local model = SableLuz and SableLuz.PilarModelo
    if model and model.crear and model.buscar then askServer(model) end
    if not (P and P.GLOBAL and P.datos and P.reiniciar) then return end
    local saved = player:getModData()[KEY]
    local world = ModData.getOrCreate(P.GLOBAL)
    if type(saved) == "table" and type(saved.pilares) == "table" and saved ~= world then
        for k, v in pairs(saved) do world[k] = v end
        P.reiniciar()           -- a trial that was cut off waits again
    end
    keep(player)
end

Events.OnGameStart.Add(atStart)
-- a new character in the same session: the pillars belong to the world and stay. At login this comes BEFORE OnGameStart:
-- a character who already has saved places must keep them until atStart has read them.
Events.OnCreatePlayer.Add(function(_, player)
    if isClient() and player and player:getModData()[KEY] == nil then keep(player) end
end)