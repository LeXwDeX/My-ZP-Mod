-- MZTAutoLearnSync: the server runs the engine's skill check once per character that comes online.
local root = (arg and arg[0] or ""):match("^(.*)/tests/[^/]+$") or "."
local FILE = root .. "/mods/MyZombieTweaks/common/media/lua/server/MZTAutoLearnSync.lua"

local server, online, minute, synced, autoCalls, metaCalls, printed
local realPrint = print

local function list(t)
    return { t = t, size = function(s) return #s.t end, get = function(s, i) return s.t[i + 1] end }
end

local function has(known, name)
    for _, v in ipairs(known.t) do if v == name then return true end end
    return false
end

-- the recipes' own rules, as ScriptManager applies them
local RECIPES = { MakeElectricMachete = 4, MakeElectricAxe = 5 }
local ORDER = { "MakeElectricMachete", "MakeElectricAxe" }

local function newPlayer(id, name, level, dead)
    local p = { known = list({ "Old" }), level = level, dead = dead }
    function p:getKnownRecipes() return self.known end
    function p:getOnlineID() return id end
    function p:getUsername() return name end
    function p:isDead() return self.dead == true end
    return p
end

local manager = {
    checkAutoLearn = function(_, p)
        autoCalls = autoCalls + 1
        if p.broken then error("engine says no") end
        for _, name in ipairs(ORDER) do
            if p.level >= RECIPES[name] and not has(p.known, name) then table.insert(p.known.t, name) end
        end
    end,
    checkMetaRecipes = function(_, p)
        metaCalls = metaCalls + 1
        if has(p.known, "MakeElectricAxe") and not has(p.known, "Meta") then table.insert(p.known.t, "Meta") end
    end,
}

local function load_()
    MZTAutoLearnSync = nil
    online, minute, synced, autoCalls, metaCalls, printed = {}, {}, {}, 0, 0, {}
    isServer = function() return server end
    getScriptManager = function() return manager end
    getOnlinePlayers = function() return list(online) end
    sendSyncPlayerFields = function(p, f) synced[#synced + 1] = { p, f } end
    Events = { EveryOneMinute = { Add = function(f) minute[#minute + 1] = f end } }
    print = function(s) printed[#printed + 1] = tostring(s) end
    dofile(FILE)
end
local function tick() for _, f in ipairs(minute) do f() end end
local function printedWith(s)
    local n = 0
    for _, l in ipairs(printed) do if l:find(s, 1, true) then n = n + 1 end end
    return n
end

-- a client loads nothing: its own IsoWorld.init already did the check
server = false
load_()
assert(#minute == 0 and MZTAutoLearnSync == nil)

server = true
load_()
assert(#minute == 1)
dofile(FILE)
assert(#minute == 1, "loaded twice, hooked once")

tick() -- nobody online
assert(autoCalls == 0)

-- the reported case: Electricity 7 before the mod was added
local rssss = newPlayer(3, "rssss", 7)
online = { rssss }
tick()
assert(has(rssss.known, "MakeElectricMachete") and has(rssss.known, "MakeElectricAxe") and has(rssss.known, "Meta"))
assert(#synced == 1 and synced[1][1] == rssss and synced[1][2] == 1)
assert(printedWith("rssss learned 3 recipes by skill") == 1)

-- once per character, not every minute
tick(); tick()
assert(autoCalls == 1 and metaCalls == 1 and #synced == 1)

-- below the level: nothing learned, nothing sent
local novice = newPlayer(4, "novice", 3)
online = { rssss, novice }
tick()
assert(#novice.known.t == 1 and #synced == 1 and autoCalls == 2)

-- a new object under the same id (login again, new character) is checked again
local again = newPlayer(3, "rssss", 4)
online = { again, novice }
tick()
assert(has(again.known, "MakeElectricMachete") and not has(again.known, "MakeElectricAxe"))
assert(#synced == 2 and autoCalls == 3)

-- the same object after it left and came back
online = {}
tick()
online = { again }
tick()
assert(autoCalls == 4 and #synced == 2)

-- the dead are left alone
online = { newPlayer(5, "dead", 9, true) }
tick()
assert(autoCalls == 4)

-- one character failing neither stops the others nor repeats in the log
local bad, bad2, good = newPlayer(6, "bad", 9), newPlayer(8, "bad2", 9), newPlayer(7, "good", 9)
bad.broken, bad2.broken = true, true
online = { bad, bad2, good }
tick(); tick()
assert(has(good.known, "MakeElectricAxe") and printedWith("check failed") == 1 and autoCalls == 7)

print = realPrint
print("auto_learn_sync: OK")
