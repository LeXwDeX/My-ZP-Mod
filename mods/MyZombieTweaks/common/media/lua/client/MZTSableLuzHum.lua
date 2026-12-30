-- Sable de Luz (mod id sableluz): the lightsaber's hum goes on after the blade is put away in multiplayer.
-- Every computer plays the hum of every player it sees by itself, yet each of those is also sent to the others. One that
-- arrives after the blade is off is a loop nobody stops; the hum of a thrown saber even stays at a spot on the map.
-- So the hum is only played locally, and one that is still heard on a player without a lit blade is stopped.
if isServer() then return end

local HUM = "SableLuzHum"

-- positional: FMODSoundEmitter has two playSoundImpl(name, x), and nil picks the one that needs a square and throws. Its
-- playSoundImpl(name, boolean, object) is the same without that doubt.
local function playLocally(class, positional)
    local methods = class and __classmetatables[class.class] and __classmetatables[class.class].__index
    local playSound = methods and methods.playSound
    if not (playSound and methods.playSoundImpl) then return end
    methods.playSound = function(self, name, ...)
        if type(name) == "string" and string.sub(name, 1, #HUM) == HUM then
            if positional then return self:playSoundImpl(name, false, nil) end
            return self:playSoundImpl(name, nil)
        end
        return playSound(self, name, ...)
    end
end

local names
local nextLook = 0
local function look()
    local now = getTimestampMs()
    if now < nextLook then return end
    nextLook = now + 500
    for _, player in ipairs(SableLuz.players()) do
        local emitter = not SableLuz.heldColor(player) and player:getEmitter()
        if emitter then
            for _, name in ipairs(names) do
                if emitter:isPlaying(name) then emitter:stopSoundByName(name) end
            end
        end
    end
end

Events.OnGameStart.Add(function()
    if names or not isClient() or not (SableLuz and SableLuz.players and SableLuz.heldColor) then return end
    names = { HUM }
    for _, set in ipairs(SableLuz.PERFILES or {}) do names[#names + 1] = HUM .. "_" .. set end
    playLocally(CharacterSoundEmitter)
    playLocally(FMODSoundEmitter, true)
    Events.OnTick.Add(look)
end)
