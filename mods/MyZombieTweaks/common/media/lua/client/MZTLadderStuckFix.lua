--[[
MZTLadderStuckFix - a ladder climb that never starts no longer blocks everything after it.

IsoGameCharacter.climb() marks the character as "on a ladder" and then asks the animation for the climb. Only the
standing (idle) animation state takes that request: while the character still walks, runs or aims it is dropped.
The mark is only removed at the end of a climb, so it stays for good. Queued Actions (Workshop 3849813213) holds back
every action while the character is marked, and nothing can be done any more until the player leaves the game.

Here the request is repeated until the climb starts. When it does not within WAIT_MS, or the player walks away or cancels, the mark
is removed.
]]--

if isServer() then return end

require "TimedActions/ISClimbLadderAction"

-- Each request sends a network packet (dropHeavyItems), so not one per frame.
MZTLadderStuckFix = { WAIT_MS = 2000, RETRY_MS = 200 }
local FIX = MZTLadderStuckFix

local asked = {}    -- player -> { down, square } of the climb the player chose
local since = {}    -- player -> when the mark was first seen without a climb

local originalPerform = ISClimbLadderAction.perform
function ISClimbLadderAction:perform()
    asked[self.character] = { down = self.down, square = self.character:getCurrentSquare() }
    return originalPerform(self)
end

local function forget(player)
    asked[player], since[player] = nil, nil
end

function FIX.check(player, now)
    if not (player:isClimbingLadder() or player:isClimbingDownLadder()) then return forget(player) end
    local state = player:getCurrentState()
    if state == ClimbState.instance() or state == ClimbDownState.instance() then return forget(player) end

    since[player] = since[player] or now
    local climb = asked[player]
    local left = player:isDead() or player:pressedMovement(false) or player:pressedCancelAction()
        or climb ~= nil and climb.square ~= player:getCurrentSquare()
    if left or now - since[player] >= FIX.WAIT_MS then
        print("[MZT:Ladder] the climb did not start, animation state " .. tostring(player:getActionStateName())
            .. (left and ", player left" or "") .. ": mark removed")
        player:clear(ClimbState.instance())
        player:clear(ClimbDownState.instance())
        return forget(player)
    end
    if climb and player:getActionStateName() == "idle" and now - (climb.retried or 0) >= FIX.RETRY_MS then
        climb.retried = now
        if climb.down then player:climbDown() else player:climb() end
    end
end

Events.OnTick.Add(function()
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player then FIX.check(player, getTimestampMs()) end
    end
end)
