-- Resident Evil BOWs: the voice of the Crimson Heads (the red zombies that rise again) at half its volume.
-- The mod's Java code and animations start these sounds, so there is no call to change here. Each sound script is loaded
-- again from its own text with the volumes halved: new clips or volumes of a later version of the mod are halved too.
-- Steps, swings and bites stay as they are, and so do the distances. Every computer plays the sounds by itself.
if isServer() then return end

local GAIN = 0.5
local VOICE = { "Moan", "Growl", "Scream", "Attack", "Hurt", "Death" }

local function quieterClip(clip)
    local _, last, value = string.find(clip, "volume%s*=%s*([%d%.]+)")
    if not last then return (string.gsub(clip, "{", "{ volume = " .. tostring(GAIN) .. ",", 1)) end    -- the game's default is 1
    return string.sub(clip, 1, last - #value) .. tostring(tonumber(value) * GAIN) .. string.sub(clip, last + 1)
end

-- No gsub with a function: the game's Lua engine does not hand it every capture.
local function quieter(text)
    local out, from = "", 1
    while true do
        local first, last = string.find(text, "clip%s*{[^{}]*}", from)
        if not first then return out .. string.sub(text, from) end
        out = out .. string.sub(text, from, first - 1) .. quieterClip(string.sub(text, first, last))
        from = last + 1
    end
end

local function load(script, name, text)
    script:reset()
    script:Load(name, text)
    GameSounds.OnReloadSound(script)
end

Events.OnGameStart.Add(function()
    for _, voice in ipairs(VOICE) do
        local name = "REBows_Crimson_" .. voice
        local script = getScriptManager():getGameSound(name)
        local bodies = script and script:getLoadedScriptBodies()    -- mod, text, mod, text: the last one counts
        if bodies and bodies:size() > 1 then
            local text = bodies:get(bodies:size() - 1)
            if not pcall(function() load(script, name, quieter(text)) end) then
                print("[MZT] WARN " .. name .. " keeps its volume")
                pcall(load, script, name, text)
            end
        end
    end
end)
