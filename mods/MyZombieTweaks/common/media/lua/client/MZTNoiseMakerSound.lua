-- A noise maker went off on the server (server/MZTNoiseMakerSound.lua): let the one lying here sound too. The game's own
-- code then keeps the sound going and stops it when its time is over or it is picked up.
if isServer() then return end

Events.OnServerCommand.Add(function(module, command, args)
    if module ~= "MyZombieTweaks" or command ~= "noiseMaker" then return end
    local square = getCell() and getCell():getGridSquare(args.x, args.y, args.z)
    if not square then return end
    local objects = square:getObjects()
    for i = 0, objects:size() - 1 do
        local o = objects:get(i)
        if instanceof(o, "IsoTrap") and o:getNoiseRange() > 0 then
            o:playExplosionSound()
            return
        end
    end
    -- this player's game does not have the object: at least the sound, from the right place
    if args.sound then getWorld():getFreeEmitter(args.x + 0.5, args.y + 0.5, args.z):playSound(args.sound) end
end)
