-- Sable de Luz (mod id sableluz): everything the mod knows about the player (Force, quests, archive, story) goes back to
-- old values in multiplayer. It changes them only in this computer's copy of the player's mod data and never tells the
-- server. Other mods (Dynamic Traits) send the server's whole copy to the player every second or so, which replaces them:
-- quests vanish and the archive starts over, with its notice, again and again.
-- So the mod's entries are put back when that happens, and the server is told of every change.
if isServer() then return end

local LOOK_MS = 2000
-- an entry only this computer has: when it is not the same table any more, a copy has come in
local MARK = "MZTSableLuzMark"
local owner, mark, kept, gone, sent
local nextLook = 0

local function text(t)
    if type(t) ~= "table" then return tostring(t) end
    local parts = {}
    for k, v in pairs(t) do parts[#parts + 1] = tostring(k) .. "=" .. text(v) end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end

-- looked at every frame, so each key is matched once
local known = {}
local function ours(key)
    local is = known[key]
    if is == nil then
        is = type(key) == "string" and (string.find(key, "^SL_") or string.find(key, "^SableLuz")) ~= nil
        known[key] = is
    end
    return is
end

local function restore(data)
    for k, v in pairs(kept) do data[k] = v end
    for k in pairs(gone) do data[k] = nil end
    data[MARK] = mark
end

local function remember(data)
    local now = {}
    for k, v in pairs(data) do
        if ours(k) then now[k], gone[k] = v, nil end
    end
    for k in pairs(kept) do
        if now[k] == nil then gone[k] = "tell" end
    end
    kept = now
end

local function tell(player)
    for k, v in pairs(kept) do
        local state = text(v)
        if sent[k] ~= state then
            sent[k] = state
            sendClientCommand(player, "MZTSableLuz", "data", { key = k, value = v })
        end
    end
    for k, state in pairs(gone) do
        if state == "tell" then
            gone[k], sent[k] = "told", nil
            sendClientCommand(player, "MZTSableLuz", "data", { key = k })
        end
    end
end

-- runs right after the packets of the frame, before the mod looks at its data
local function look()
    local player = getSpecificPlayer(0)
    if not player or player:isDead() then return end
    local data = player:getModData()
    -- a new character starts with its own data
    if player ~= owner then
        owner, mark, kept, gone, sent = player, {}, {}, {}, {}
        data[MARK] = mark
    end
    if data[MARK] ~= mark then restore(data) end
    remember(data)
    local now = getTimestampMs()
    if now < nextLook then return end
    nextLook = now + LOOK_MS
    tell(player)
end

-- the end of the frame: what the mod changed in it, before the packets of the next one
local function lookAgain()
    local player = getSpecificPlayer(0)
    if not player or player ~= owner or player:isDead() then return end
    local data = player:getModData()
    if data[MARK] == mark then remember(data) end
end

local started = false
Events.OnGameStart.Add(function()
    if started or not isClient() or not (SableLuz and SableLuz.Nivel) then return end
    started = true
    Events.OnTickEvenPaused.Add(look)
    Events.OnRenderTick.Add(lookAgain)
end)
