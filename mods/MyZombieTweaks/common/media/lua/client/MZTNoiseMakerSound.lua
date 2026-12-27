-- A noise maker went off on the server (server/MZTNoiseMakerSound.lua): let the one lying here sound too. The game's own
-- code then keeps the sound going and stops it when its time is over or it is picked up. For as long, "zzZZ" rises
-- above it the way a radio's words do, and a moodle says that one is heard (with MoodleFramework, Workshop 3396446795).
-- Mod options: the sound can be turned off on this computer; the text and the moodle stay, zombies still hear it.
if isServer() then return end

local options = PZAPI.ModOptions:create("MyZombieTweaks", "UI_MZT_Options")
local mute = options:addTickBox("muteNoiseMaker", "UI_MZT_MuteNoiseMaker", false, "UI_MZT_MuteNoiseMaker_Tip")
local MOODLE = "MZTNoiseMaker"
local GOOD, SHOWN, HIDDEN = 1, 0.6, 0.5
local hasMoodles = getActivatedMods():contains("MoodleFramework")
if hasMoodles then
    require "MF_ISMoodle"
    hasMoodles = MF and MF.createMoodle and MF.getMoodle and true or false
    if hasMoodles then MF.createMoodle(MOODLE) end
end

local TEXTS = { "zz", "zzZ", "zzZZ", "bzzZZ!" }
local EVERY_MS, LIFE_MS, RISE_PX, SWAY_PX = 500, 1800, 70, 14
local ALONE_MS = 4000        -- the object is not in this player's game, so its own time is unknown
local DEFAULT_RANGE = 75
local CHECK_MS = 250
local nextCheck = 0
local active = {}            -- "x,y,z" -> where, until when, and the texts in the air

local function show(args, object)
    local key = args.x .. "," .. args.y .. "," .. args.z
    local a = active[key] or { x = args.x + 0.5, y = args.y + 0.5, z = args.z, texts = {}, count = 0, nextAt = 0 }
    a.object = object
    a.range = object and object:getNoiseRange() or DEFAULT_RANGE
    a.startMs = getTimestampMs()
    a.startHour = getGameTime():getWorldAgeHours()
    active[key] = a
end

-- the same rule as IsoTrap.updateSounds
local function isSounding(a, now)
    local o = a.object
    if not o then return now - a.startMs < ALONE_MS end
    return o:getObjectIndex() ~= -1
        and getGameTime():getWorldAgeHours() - a.startHour <= o:getNoiseDuration() / getSandboxOptions():getDayLengthMinutes()
end

local function draw(a, now)
    local x, y = isoToScreenX(0, a.x, a.y, a.z), isoToScreenY(0, a.x, a.y, a.z)
    local tm = getTextManager()
    for _, t in ipairs(a.texts) do
        local age = (now - t.at) / LIFE_MS
        local tx, ty = x + t.side * SWAY_PX * (0.5 + age), y - 40 - RISE_PX * age
        local alpha = math.min(1, 2 * (1 - age))
        for _, d in ipairs({ -1, 1 }) do
            tm:DrawStringCentre(UIFont.Medium, tx + d, ty, t.text, 0, 0, 0, alpha)
            tm:DrawStringCentre(UIFont.Medium, tx, ty + d, t.text, 0, 0, 0, alpha)
        end
        tm:DrawStringCentre(UIFont.Medium, tx, ty, t.text, 1, 0.8, 0.3, alpha)
    end
end

-- distance to the nearest one this player hears
local function nearest(player, now)
    local best
    for _, a in pairs(active) do
        if isSounding(a, now) then
            local dx, dy = player:getX() - a.x, player:getY() - a.y
            local d = math.sqrt(dx * dx + dy * dy)
            if d <= a.range and (not best or d < best) then best = d end
        end
    end
    return best
end

if hasMoodles then
    Events.OnPlayerUpdate.Add(function(player)
        local now = getTimestampMs()
        if player ~= getSpecificPlayer(0) or now < nextCheck then return end
        nextCheck = now + CHECK_MS
        local moodle = MF.getMoodle(MOODLE, 0)
        if not moodle or moodle.disable then return end
        local distance = nearest(player, now)
        if distance then
            moodle:setPicture(GOOD, 1, getTexture("Item_NoiseMaker"))
            moodle:setTitle(GOOD, 1, getText("IGUI_MZT_NoiseMaker_Title"))
            moodle:setDescription(GOOD, 1, getText("IGUI_MZT_NoiseMaker_Text", tostring(math.floor(distance + 0.5))))
        end
        if (distance ~= nil) ~= (moodle:getLevel() > 0) then moodle:setValue(distance and SHOWN or HIDDEN) end
    end)
end

Events.OnPreUIDraw.Add(function()
    local now, left, any = getTimestampMs(), {}, false
    for key, a in pairs(active) do
        any = true
        local texts = {}
        for _, t in ipairs(a.texts) do
            if now - t.at < LIFE_MS then texts[#texts + 1] = t end
        end
        a.texts = texts
        local sounding = isSounding(a, now)
        if sounding and now >= a.nextAt then
            a.count = a.count + 1
            a.nextAt = now + EVERY_MS
            texts[#texts + 1] = { at = now, text = TEXTS[(a.count - 1) % #TEXTS + 1], side = a.count % 2 == 0 and 1 or -1 }
        end
        if sounding or #texts > 0 then
            left[key] = a
            if getSpecificPlayer(0) then draw(a, now) end
        end
    end
    if any then active = left end
end)

Events.OnServerCommand.Add(function(module, command, args)
    if module ~= "MyZombieTweaks" or command ~= "noiseMaker" then return end
    local square = getCell() and getCell():getGridSquare(args.x, args.y, args.z)
    if not square then return end
    local objects = square:getObjects()
    for i = 0, objects:size() - 1 do
        local o = objects:get(i)
        if instanceof(o, "IsoTrap") and o:getNoiseRange() > 0 then
            if not mute:getValue() then o:playExplosionSound() end
            show(args, o)
            return
        end
    end
    -- this player's game does not have the object: at least the sound and the text, in the right place
    if args.sound and not mute:getValue() then getWorld():getFreeEmitter(args.x + 0.5, args.y + 0.5, args.z):playSound(args.sound) end
    show(args, nil)
end)
