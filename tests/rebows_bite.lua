-- lua5.1 tests/rebows_bite.lua
local handlers, ticks, sent, clock = {}, {}, 0, 1000
Events = { OnClientCommand = { Add = function(f) handlers[#handlers + 1] = f end }, OnTick = { Add = function(f) ticks[#ticks + 1] = f end } }
isClient = function() return false end
sendDamage = function() sent = sent + 1 end
getTimestamp = function() return clock end
BodyPartType = { MAX = 17, ToIndex = function(v) return v end, FromIndex = function(i) return i end }

local parts = {}
local function part(i)
    parts[i] = parts[i] or { bit = false, t = 0, bleed = false, sick = false,
        bitten = function(s) return s.bit end, IsInfected = function(s) return s.sick end,
        getBiteTime = function(s) return s.t end, setBiteTime = function(s, v) s.t = v end,
        getBleedingTime = function() return 0 end, setBleeding = function(s, v) s.bleed = v end,
        SetBitten = function(s, v, infected) assert(v == false and infected == false, "two arguments") s.bit = v end }
    return parts[i]
end
local global, dead = {}, false
ModData = { getOrCreate = function(k) global[k] = global[k] or {} return global[k] end }
local function bites() return ModData.getOrCreate("MZTREBowsBites").me end
local player = { isDead = function() return dead end, getUsername = function() return "me" end,
    getBodyDamage = function() return { getBodyPart = function(_, i) return part(i) end } end }
getOnlinePlayers = function() return { size = function() return 1 end, get = function() return player end } end
dofile("mods/MyZombieTweaks/common/media/lua/server/MZTREBowsBite.lua")

local function tick() for _, f in ipairs(ticks) do f() end end
local function bite(i, args, module)
    for _, f in ipairs(handlers) do f(module or "REBows", "dmg", player, args or { k = "bite", p = i }) end
    part(i).bit, part(i).bleed = true, true      -- what ResidentEvilBOWs does, whichever handler comes first
    tick()
end

bite(3)
assert(part(3).t == 50 and sent == 1, "a bite gets a time, so that it survives a bandage")
clock = clock + 299 tick()
assert(part(3).bit and part(3).t == 50, "not before five minutes")
part(3).bit = false                              -- bandaged: the game hides the flag, the time stays
clock = clock + 6 tick()
assert(part(3).t == 0 and not part(3).bit and not part(3).bleed and sent == 2 and bites()["3"] == nil, "healed")

bite(4)                                          -- bitten again on the same part: five minutes from then
clock = clock + 200
bite(4)
clock = clock + 200 tick()
assert(part(4).bit, "the second bite starts over")
clock = clock + 110 tick()
assert(not part(4).bit)

part(5).t = 70                                   -- a zombie's bite, already running: not ours
bite(5)
clock = clock + 400 tick()
assert(part(5).bit and part(5).t == 70, "an ordinary bite is left alone")

bite(6)                                          -- an infection that came meanwhile stays
part(6).sick = true
clock = clock + 400 tick()
assert(part(6).bit and bites()["6"] == nil)

part(8).sick = true                              -- infected before the creature bit: the wound heals, the infection stays
bite(8)
clock = clock + 400 tick()
assert(not part(8).bit and part(8).t == 0 and part(8).sick)

bite(9)                                          -- a dead character's bites are forgotten
dead = true
clock = clock + 10 tick()
assert(bites() == nil)
dead = false

local before = sent
for _, f in ipairs(handlers) do
    f("REBows", "dmg", player, { k = "scratch", p = 7 })
    f("REBows", "dmg", player, { k = "bite", p = 99 })
    f("Other", "dmg", player, { k = "bite", p = 7 })
end
tick()
assert(sent == before and part(7).t == 0, "only creature bites")
print("rebows bite: ok")
