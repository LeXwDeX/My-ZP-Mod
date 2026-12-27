-- MZTLadderStuckFix: a dropped climb request is repeated, and the "on a ladder" mark never outlives it.
local function eq(a, b, what) if a ~= b then error((what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local tick
Events = { OnTick = { Add = function(f) tick = f end } }
function isServer() return false end
local realRequire = require
require = function() end
local UP, DOWN = {}, {}
ClimbState, ClimbDownState = { instance = function() return UP end }, { instance = function() return DOWN end }
ISClimbLadderAction = {}
function ISClimbLadderAction:perform() if self.down then self.character:climbDown() else self.character:climb() end return "done" end
local now, player = 0
function getTimestampMs() return now end
function getNumActivePlayers() return 1 end
function getSpecificPlayer() return player end
dofile("mods/MyZombieTweaks/common/media/lua/client/MZTLadderStuckFix.lua")
require = realRequire

-- the game: climb() marks first, and only the idle animation state takes the request
local function newPlayer(anim)
    local p = { anim = anim, square = "a", climbs = 0 }
    function p:getCurrentSquare() return self.square end
    function p:getActionStateName() return self.anim end
    function p:getCurrentState() return self.state end
    function p:isClimbingLadder() return self.up == true end
    function p:isClimbingDownLadder() return self.dn == true end
    function p:climb() self.climbs, self.up = self.climbs + 1, true if self.anim == "idle" then self.state = UP end end
    function p:climbDown() self.climbs, self.dn = self.climbs + 1, true if self.anim == "idle" then self.state = DOWN end end
    function p:clear(s) if s == UP then self.up = false elseif s == DOWN then self.dn = false end end
    function p:isDead() return self.dead == true end
    function p:pressedMovement() return self.keys == true end
    function p:pressedCancelAction() return self.cancel == true end
    return p
end
local function run(ms) for _ = 1, ms / 100 do now = now + 100 tick() end end
local function act(p, down) player = p return ISClimbLadderAction.perform({ character = p, down = down }) end

-- normal climb: left alone
local p = newPlayer("idle")
eq(act(p, false), "done", "the action's own result")
run(5000)
eq(p.climbs, 1, "no second request") eq(p.up, true, "mark kept during the climb")
p.state, p.up = nil, false run(200) eq(p.climbs, 1, "nothing after the climb")

-- still walking when asked: starts as soon as the character stands
for _, down in ipairs({ false, true }) do
    p = newPlayer("movement") act(p, down) run(500)
    eq(p.climbs, 1, "not repeated while walking") eq(p.state, nil, "not started")
    p.anim = "idle" run(100)
    eq(p.climbs, 2, "repeated once") eq(p.state, down and DOWN or UP, "climbs")
end

-- never possible: the mark goes after the wait, and a later climb gets its full wait again
p = newPlayer("aim") act(p, false) run(1900) eq(p.up, true, "still waiting")
run(300) eq(p.up, false, "mark removed") eq(p.climbs, 1, "no request while aiming")
p.anim = "idle" run(1000) eq(p.climbs, 1, "given up for good")
p.anim = "movement" act(p, false) run(1000) eq(p.up, true, "a new wait")

-- the player walks off, by key or to another square
p = newPlayer("movement") act(p, false) p.keys = true run(200) eq(p.up, false, "keys")
p = newPlayer("movement") act(p, true) p.square = "b" run(200) eq(p.dn, false, "another square")
p.anim = "idle" run(500) eq(p.climbs, 1, "not pulled back")

p = newPlayer("movement") act(p, false) p.cancel = true run(200) eq(p.up, false, "cancel key")

-- the game keeps refusing although the character stands: a few requests, not one per tick
p = newPlayer("idle") p.climb = function(self) self.climbs, self.up = self.climbs + 1, true end
act(p, false) for _ = 1, 300 do now = now + 10 tick() end
eq(p.up, false, "given up") assert(p.climbs >= 5 and p.climbs <= 12, "requests: " .. p.climbs)

-- marked by something else than the action: removed, not repeated
p = newPlayer("idle") player = p p.up = true run(1000) eq(p.climbs, 0, "not ours") run(1500) eq(p.up, false, "removed")
print("ladder_stuck_fix OK")
