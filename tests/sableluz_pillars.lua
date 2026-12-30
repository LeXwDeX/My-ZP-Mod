-- the pillars of the lightsaber mod: saved with the player, put down by the server
local function eq(a, b, msg) if a ~= b then error("ASSERTION FAILED: " .. msg .. " (" .. tostring(a) .. " ~= " .. tostring(b) .. ")", 2) end end
local D = "mods/MyZombieTweaks/common/media/lua/"
local on, now, server, sent = {}, 1000, false, {}
local function ev(n) return { Add = function(f) on[n] = f end } end
Events = { OnGameStart = ev("start"), OnCreatePlayer = ev("create"), OnClientCommand = ev("command") }
function isServer() return server end
function isClient() return not server end
function getTimestampMs() return now end
local md = { SL_MZTPilares = { pilares = { obelisco = { x = 5 } }, giro = 2 } }
local player = { getModData = function() return md end, getX = function() return 100 end, getY = function() return 100 end }
function getSpecificPlayer() return player end
function sendClientCommand(p, m, c, a) sent[#sent + 1] = { m, c, a } end
local world, restarts, stone = {}, 0, nil
ModData = { getOrCreate = function() return world end }
SableLuz = {
    Pilares = { GLOBAL = "SableLuzPilares", datos = function() return world end, pilar = function(k) return world.pilares[k] end, reiniciar = function() restarts = restarts + 1 end },
    PilarModelo = { crear = function() error("the client must not put it down") end, buscar = function() return stone end },
}
dofile(D .. "client/MZTSableLuzPillars.lua")
on.create(0, player)     -- the game creates the player first, then starts
eq(world.pilares, nil, "nothing is drawn yet"); eq(md.SL_MZTPilares.pilares.obelisco.x, 5, "the saved places are not overwritten before they are read")
on.start()
eq(world.pilares.obelisco.x, 5, "the place comes back"); eq(world.giro, 2, "with the rest"); eq(restarts, 1, "a cut off trial waits again")
eq(md.SL_MZTPilares, world, "the live table hangs on the player")
local other = {}; on.create(0, { getModData = function() return other end }); eq(other.SL_MZTPilares, world, "a new character keeps them")
local M = SableLuz.PilarModelo
eq(M.crear("obelisco", 110, 104.5), nil, "no stone yet"); eq(#sent, 1, "the server is asked"); eq(sent[1][2], "pillar", "with the command"); eq(sent[1][3].y, 104, "for a square")
M.crear("obelisco", 110, 104.5); eq(#sent, 1, "not every second"); now = now + 3000; M.crear("obelisco", 110, 104.5); eq(#sent, 2, "but again")
now = now + 3000; M.crear("obelisco", 110, 104.5); eq(#sent, 2, "after a longer pause"); now = now + 3000; M.crear("obelisco", 110, 104.5); eq(#sent, 3, "six seconds")
for _ = 1, 600 do now = now + 1000; M.crear("obelisco", 110, 104.5) end
assert(#sent <= 17, "at most once a minute in the end: " .. #sent)
eq(world.pilares.obelisco.fallosModelo, 5, "the failures of the mod do not change the saved table each time")
eq(M.crear("obelisco", 200, 104), nil, "another place"); eq(sent[#sent][3].x, 200, "is asked for at once")
stone = { clave = "roto" }; eq(M.crear("obelisco", 110, 104), nil, "another pillar is not it")
stone = { clave = "obelisco" }; eq(M.crear("obelisco", 110, 104), stone, "the stone the server put down is used")

server = true
local squares, added, refuse = {}, {}, false
local outside = true
local function square(x, y)
    local k = x .. "," .. y
    squares[k] = squares[k] or { getVehicleContainer = function(s) return s.v end, isOutside = function() return outside end }
    return squares[k]
end
function getCell() return { getGridSquare = function(_, x, y) return square(x, y) end } end
IsoDirections = { S = "S" }
Vector3f = { new = function() return {} end }
function addVehicleDebug(script, _, _, sq)
    local v = { angle = 0, getScriptName = function() return script end, setSkinIndex = function(s, i) s.skin = i end, setAngles = function(s, _, g) s.angle = g end,
        getSquare = function() return not refuse and sq or nil end }
    v.getForwardVector = function() local r = math.rad(v.angle); return { x = function() return math.sin(r) end, z = function() return math.cos(r) end } end
    if not refuse then sq.v = v; added[#added + 1] = v end
    return v
end
local real, out = print, {}
print = function(s) out[#out + 1] = s end
dofile(D .. "server/MZTSableLuzPillarSpawn.lua")
local function ask(a, m, c) on.command(m or "MZTSableLuz", c or "pillar", player, a) end
ask({ key = "obelisco", x = 110, y = 104 }); eq(#added, 1, "put down"); eq(added[1].skin, 0, "waiting light"); eq(added[1].angle, 45, "front to the camera")
ask({ key = "obelisco", x = 111, y = 105 }); eq(#added, 1, "one is enough")
ask({ key = "car", x = 90, y = 90 }); ask({ key = "roto" }); ask({ key = "roto", x = 300, y = 90 }); ask({ key = "roto", x = 90, y = 90 }, "x"); eq(#added, 1, "only pillars, only near the player")
outside = false; ask({ key = "roto", x = 90, y = 90 }); eq(#added, 1, "not indoors"); outside = true
refuse = true; ask({ key = "roto", x = 90, y = 90 }); assert(out[#out]:find("refused"), "a refusal is in the log")
print = real

-- hands: the server thinks the item is held, the player does not
local equips, vanilla = 0, 0
package.preload["TimedActions/ISEquipWeaponAction"] = function() return true end
ISEquipWeaponAction = { complete = function() vanilla = vanilla + 1; return "vanilla" end, isAlreadyEquipped = function(s) return s.held end }
function sendEquip() equips = equips + 1 end
dofile(D .. "server/MZTEquipResync.lua")
eq(ISEquipWeaponAction.complete({ item = {}, held = true, isAlreadyEquipped = ISEquipWeaponAction.isAlreadyEquipped }), true, "done"); eq(equips, 1, "the player is told what they hold"); eq(vanilla, 0, "and nothing else")
eq(ISEquipWeaponAction.complete({ item = {}, held = false, isAlreadyEquipped = ISEquipWeaponAction.isAlreadyEquipped }), "vanilla", "otherwise the game's own way"); eq(equips, 1, "without a message")
print("sableluz_pillars: OK")