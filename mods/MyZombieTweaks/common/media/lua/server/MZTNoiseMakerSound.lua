-- Noise makers go off on the server only: a server plays no sound, and the packet it then sends (AddExplosiveTrap without
-- an item) does nothing on the players' side. Zombies hear the noise, players do not. Tell the players nearby
-- (client/MZTNoiseMakerSound.lua).
if not isServer() then return end

local RESEND_MS = 3000      -- with something standing next to it, a sensor goes off again and again
local MARGIN = 10
local sent = {}

Events.OnThrowableExplode.Add(function(trap, square)
    if not trap or not square or not instanceof(trap, "IsoTrap") or trap:isInstantExplosion() then return end
    local range = trap:getNoiseRange()
    if range <= 0 or trap:getNoiseDuration() <= 0 then return end
    local x, y, z, now = square:getX(), square:getY(), square:getZ(), getTimestampMs()
    local recent = {}      -- a new table: the game's Lua may not remove from one while going through it
    for key, at in pairs(sent) do
        if now - at < RESEND_MS then recent[key] = at end
    end
    sent = recent
    local key = x .. "," .. y .. "," .. z
    if sent[key] then return end
    sent[key] = now
    local players = getOnlinePlayers()
    for i = 0, players:size() - 1 do
        local p = players:get(i)
        if math.max(math.abs(p:getX() - x), math.abs(p:getY() - y)) <= range + MARGIN then
            sendServerCommand(p, "MyZombieTweaks", "noiseMaker", { x = x, y = y, z = z, sound = trap:getExplosionSound() })
        end
    end
end)
