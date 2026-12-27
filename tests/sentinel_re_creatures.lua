-- Regression test for MZTSentinelRECreatures: gun turrets shoot at Resident Evil creatures.
-- The turret side is a model of SNT_Server.lua (target list, pending damage, hit, kill count).
local origNext = _G.next
_G.next = nil
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (expected=" .. tostring(b) .. ", actual=" .. tostring(a) .. ")") end end
local function near(a, b, msg) if type(a) ~= "number" or math.abs(a - b) > 0.01 then error("ASSERTION FAILED: " .. msg .. " (expected=" .. tostring(b) .. ", actual=" .. tostring(a) .. ")") end end

local now, started = 100000, nil
function getTimestampMs() return now end
function isServer() return true end
Events = { OnServerStarted = { Add = function(f) started = f end } }
local mods = { SentinelTurrets = true, ResidentEvilBOWs = true }
function getActivatedMods() return { contains = function(_, id) return mods[id] == true end } end
local world = { list = {} }
ModData = { exists = function(n) return n == "REBowsCreatures" end, get = function() return world end }
local zombies = {}
local index = { getZombieList = function() return { size = function() return #zombies end, get = function(_, i) return zombies[i + 1] end } end }
IsoCell = { class = "IsoCell" }
__classmetatables = { IsoCell = { __index = index } }
local cell = setmetatable({}, { __index = index })
local sent = {}
function triggerEvent(name, module, command, player, args) sent[#sent + 1] = { name = name, module = module, command = command, player = player, args = args } end

-- the turret mod
local pending, plan, seen, teslaSaw = {}, {}, nil, nil
local d = { kills = 0 }
local rec = { kind = 0, cx = 0, cy = 0, r2 = 144, kc = { dmgMax = 0.8 }, x = 0, y = 0, z = 0 }
local obj = { getSquare = function() return { getX = function() return 0 end, getY = function() return 0 end, getZ = function() return 0 end } end,
              getContainer = function() return "box" end }
rec.obj = obj
local Server = {}
function Server._pendingHp(zed, t)
    local hp, e = zed:getHealth(), pending[zed]
    if e and t - e.t < 3000 then hp = math.min(hp, e.h0 - e.d) end
    return hp
end
function Server._nearestPlayer() return "player" end
function Server._onOwnSquare() return true end
function Server.loadedObjects() return { obj } end
function Server.getRec() return rec end
function Server.teslaTick() teslaSaw = cell:getZombieList():size() end
local function shoot(zed, dmg)
    local hp = Server._pendingHp(zed, now)
    if hp > 0 and dmg >= hp then d.kills = d.kills + 1; rec.killsDirty = true end
    local e = pending[zed]
    if e and now - e.t < 3000 then e.d = e.d + dmg; e.t = now
    else pending[zed] = { d = dmg, t = now, h0 = zed:getHealth() } end
end
function Server.tick()
    local l = cell:getZombieList()
    seen = {}
    for i = 0, l:size() - 1 do seen[#seen + 1] = l:get(i) end
    if plan.fn then plan.fn() end
    Server.teslaTick()
end
SNT = { Server = Server, KIND_UNIVERSAL = 4, isTurret = function(o) return o == obj end, data = function() return d end,
        U = { findWeapon = function(c) return c == "box" and { getFullType = function() return "Base.M16" end } end },
        Tick = { byName = { turrets = { fn = Server.tick } } } }

local realPrint, printed = print, {}
print = function(m) printed[#printed + 1] = m end
assert(loadfile("mods/MyZombieTweaks/common/media/lua/server/MZTSentinelRECreatures.lua"))()
mods.ResidentEvilBOWs = false; started()
eq(SNT.Tick.byName.turrets.fn, Server.tick, "nothing without the creatures' mod")
mods.ResidentEvilBOWs = true; started()
print = realPrint
eq(printed[1], "[MyZombieTweaks] turrets shoot at Resident Evil creatures", "logged")
local wrapped = SNT.Tick.byName.turrets.fn
MZTSentinelRECreatures.install()
eq(SNT.Tick.byName.turrets.fn, wrapped, "installed once")
local function tick(fn) now = now + 300; plan.fn = fn; sent = {}; wrapped(now) end

-- no creatures: the plain list
zombies = { { name = "z1" } }
tick(); eq(#seen, 1, "only zombies")

world.list = { b1 = { t = "rehuntergamma", x = 3.5, y = 4.5, z = 0, s = "0.1|1|walk|1|0|300|80|0|0|-1" },
               b2 = { t = "rehunter", x = 5, y = 5, z = 0, d = true, s = "" } }
tick()
eq(#seen, 2, "the living creature follows the zombies"); eq(seen[1].name, "z1", "zombies first")
local z = seen[2]
eq(z:getX(), 3.5, "x"); eq(z:getY(), 4.5, "y"); eq(z:isDead(), false, "alive"); eq(z:getOnlineID(), nil, "no id")
eq(z:isOnFloor(), false, "standing")
world.list.b1.s = "0.1|1|down|1|65|300|80|0|0|-1"; eq(z:isOnFloor(), true, "flag 64: on the floor")
world.list.b1.s = ""; eq(z:isOnFloor(), false, "just come: standing")
world.list.b1.x = 4; eq(z:getX(), 4, "it is followed")
eq(teslaSaw, 1, "the other devices keep the plain list")
eq(cell:getZombieList():size(), 1, "and so does everybody outside the tick")
eq(#sent, 0, "no shot, no hit")

-- hits: exact, also while earlier damage is still counted, and after the count began anew
rec.target = z
tick(function() shoot(z, 0.5) end)
eq(#sent, 1, "one message"); eq(sent[1].name, "OnClientCommand", "event"); eq(sent[1].module, "REBows", "module"); eq(sent[1].command, "hit", "command")
eq(sent[1].player, "player", "player"); eq(sent[1].args.i, "b1", "creature"); eq(sent[1].args.a, -1, "no attacker"); eq(sent[1].args.p, -1, "no part")
eq(sent[1].args.w, "Base.AssaultRifle", "rifle turret"); near(sent[1].args.d, 17.5, "damage * 35")
tick(function() shoot(z, 0.4); shoot(z, 0.6) end)
eq(#sent, 1, "a burst is one message"); near(sent[1].args.d, 35, "its sum")
tick(); eq(#sent, 0, "not sent twice")
now = now + 5000
tick(function() shoot(z, 0.6) end); near(sent[1].args.d, 21, "after a pause")
rec.kind = 4; rec.base = 2
tick(function() shoot(z, 0.6) end); eq(sent[1].args.w, "Base.M16", "universal turret: its own weapon")
rec.kind, rec.base = 0, nil
tick(function() z:setHealth(z:getHealth() - 0.6) end); near(sent[1].args.d, 21, "damage applied on the server")

rec.target = z
-- an instant kill: normal damage, not counted, and the stand-in is a new one (no ghost, no pause)
tick(function() shoot(z, z:getHealth() + 1) end)
near(sent[1].args.d, 28, "highest normal damage"); eq(d.kills, 0, "no kill counted")
tick(); eq(seen[2] ~= z, true, "new stand-in"); eq(Server._pendingHp(seen[2], now), MZTSentinelRECreatures.FULL, "unhurt for the turret")
z = seen[2]; rec.target = z
-- several in one tick (burst on a watchtower, two turrets), alone and mixed with a normal hit
for n = 2, 3 do
    tick(function() for _ = 1, n do shoot(z, z:getHealth() + 1) end end)
    near(sent[1].args.d, 28, n .. " instant kills are one normal hit"); eq(d.kills, 0, "none counted")
    tick(); z = seen[2]; rec.target = z
end
tick(function() shoot(z, 0.5); shoot(z, z:getHealth() + 1); shoot(z, z:getHealth() + 1) end)
near(sent[1].args.d, 45.5, "with a normal hit"); tick(); z = seen[2]

-- spikes: nobody aims at it
rec.target = nil
tick(function() shoot(z, 0.02) end); eq(#sent, 0, "spikes do nothing")
-- shotgun aiming at something else, spread
rec.target, rec.kind = zombies[1], 1; now = now + 5000
tick(function() shoot(z, 0.3) end); eq(sent[1].args.w, "Base.Shotgun", "shotgun spread")

-- it dies: out of the list, the kill belongs to the turret, once
world.list.b1.d = true
tick(); eq(#seen, 1, "dead: no target"); eq(d.kills, 1, "counted for the turret")
tick(); eq(d.kills, 1, "once")

-- an error in the turret mod is passed on and leaves the plain list behind
world.list.b3 = { t = "rehunter", x = 1, y = 1, z = 0, s = "" }
local ok, err = pcall(tick, function() error("boom", 0) end)
eq(ok, false, "passed on"); eq(err, "boom", "unchanged"); eq(cell:getZombieList():size(), 1, "plain list again")
world = nil
tick(); eq(#seen, 1, "no list at all")

_G.next = origNext
print("sentinel_re_creatures: OK")