-- MZTREBounty: who is paid, how much, and only once. MZTREBountyNotice: what the player sees.
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")", 2) end end
local D = "mods/MyZombieTweaks/common/media/lua/"
local on, now, server = {}, 1000, true
local function ev(n) return { Add = function(f) on[n] = f end } end
Events = { OnServerStarted = ev("start"), OnClientCommand = ev("command"), OnTick = ev("tick"), OnZombieDead = ev("zombie"), OnServerCommand = ev("notice") }
function isServer() return server end
function getTimestampMs() return now end
function getActivatedMods() return { contains = function(_, m) return m == "ResidentEvilBOWs" end } end
local creatures = {}
ModData = { exists = function(k) return k == "REBowsCreatures" end, get = function() return { list = creatures } end }
local paid, told = {}, {}
Zamazon = { Srv = { giveMoney = function(p, n) paid[p] = (paid[p] or 0) + n end } }
function sendServerCommand(p, m, c, a) told[#told + 1] = { p, m, c, a.n } end
local function player(id) return { class = "IsoPlayer", getOnlineID = function() return id end } end
local jedi, friend = player(1), player(2)
function getPlayerByOnlineID(id) return id == 1 and jedi or id == 2 and friend or nil end
function instanceof(o, c) return type(o) == "table" and o.class == c end
dofile(D .. "server/MZTREBounty.lua")
on.start()

local function dies(id, kind, owner, killer, extra)
    creatures[id] = { t = kind }
    for k, v in pairs(extra or {}) do creatures[id][k] = v end
    if killer then on.command("REBows", "kill", owner, { a = killer }) end
    on.command("REBows", "st", owner, { l = { { i = id, d = true } } })
    creatures[id].d = true
    on.tick()
end
dies(10, "retyrant", friend, 1); eq(paid[jedi], 1000, "the killer is paid, not the player whose game runs it"); eq(paid[friend], nil, "nobody else")
eq(told[1][1], jedi, "and told"); eq(told[1][3], "reBounty", "with the command the client knows"); eq(told[1][4], 1000, "and the sum")
on.command("REBows", "st", friend, { l = { { i = 10, d = true } } }); on.tick(); eq(paid[jedi], 1000, "a second death report pays nothing")
dies(11, "relicker", jedi, nil); eq(paid[jedi], 1000, "turrets and fire pay nothing")
on.command("REBows", "kill", jedi, { a = 1 }); on.command("REBows", "evolve", jedi, {}); dies(12, "relicker", jedi, nil); eq(paid[jedi], 1000, "a G that goes on pays nothing, nor does the next death")
dies(13, "reg1", jedi, 1, { e = true }); eq(paid[jedi], 1000, "a stage that is not the last pays nothing")
dies(14, "reg3", jedi, 1); eq(paid[jedi], 2000, "the last does")
on.command("REBows", "kill", jedi, { a = 1 }); now = now + 6000; dies(15, "relicker", jedi, nil); eq(paid[jedi], 2000, "an old kill is forgotten")
on.command("REBows", "st", jedi, { l = { { i = 99, d = true } } }); on.tick()
on.command("REBows", "kill", jedi, { a = 1 }); creatures[16] = { t = "relicker" }; on.command("REBows", "st", jedi, { l = { { i = 16, d = true } } }); on.tick(); eq(paid[jedi], 2000, "a death the mod refused pays nothing")

local function zombie(md, skin, by) return { class = "IsoZombie", getModData = function() return md end, getAttackedBy = function() return by end, getHumanVisual = function() return { getSkinTexture = function() return skin end } end } end
paid = {}
on.zombie(zombie({}, "M_ZedBody01", jedi)); eq(paid[jedi], nil, "an ordinary zombie pays nothing")
local crimson = zombie({}, "REBows_Crimson_M1", jedi)
on.zombie(crimson); on.zombie(crimson); eq(paid[jedi], 10, "a Crimson Head pays 10, once")
on.zombie(zombie({ REBowsParasite = true }, nil, jedi)); eq(paid[jedi], 20, "a parasite zombie pays 10")
on.zombie(zombie({ REBowsCrimson = true }, nil, nil)); eq(paid[jedi], 20, "without a killer nothing")

local n = 0
for kind, sum in pairs(MZTREBounty.PAY) do n = n + 1; assert(sum >= 10 and sum <= 1000, kind) end
eq(n, 20, "every creature has a price")

server = false
local said
HaloTextHelper = { addGoodText = function(_, t) said = t end }
function getText(k, v) return k .. ":" .. v end
function getSpecificPlayer() return jedi end
dofile(D .. "client/MZTREBountyNotice.lua")
on.notice("Other", "reBounty", { n = 5 }); eq(said, nil, "other mods are left alone")
on.notice("MyZombieTweaks", "reBounty", { n = 1000.0 }); eq(said, "IGUI_MZT_REBounty:1000", "the notice shows the sum")
for _, lang in ipairs({ "CN", "CH", "EN" }) do
    local f = io.open(D .. "shared/Translate/" .. lang .. "/IG_UI.json"):read("*a")
    assert(f:match('"IGUI_MZT_REBounty": "[^"]*%%1"'), lang .. " text")
end
print("re_bounty: OK")