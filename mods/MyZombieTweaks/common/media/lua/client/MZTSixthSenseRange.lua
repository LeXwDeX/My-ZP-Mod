--[[
MZTSixthSenseRange - Sixth Sense (workshop 2863908612, mod id SixthSenseMoodle) is passive
(every player has it), senses less far, and only on the player's own floor.

Upstream has no setting for the range: the moodle shows while the nearest target is under
16 squares away, and the scan looks at squares up to SixthSense.maxCheckSquare = 17.

Here the scan stops at M.RANGE squares. The scan covers a square area, so its corners are
farther than that: SixthSense.getSixthSenseDistance answers 1000 (the mod's own "nothing
found") from M.RANGE on. Upstream also scans one floor up and one down: SixthSense.SquareUpdate
skips every square that is not on the player's floor. All three are looked up in the SixthSense
table on every update.

Upstream only works with its trait (picked at character creation or unlocked later):
SixthSense.hasSixthSense answers true for every local player instead, without giving the trait.
No workshop file is changed; without Sixth Sense nothing is done.
]]

if isServer() then return end

MZTSixthSenseRange = MZTSixthSenseRange or {}
local M = MZTSixthSenseRange

M.RANGE = 6 -- squares; upstream 16
local NOTHING = 1000

function M.install()
    if M.installed or not SixthSense or not SixthSense.maxCheckSquare or not SixthSense.getSixthSenseDistance
        or not SixthSense.SquareUpdate or not SixthSense.hasSixthSense then return end
    M.installed = true
    function SixthSense.hasSixthSense(player)
        return player ~= nil and player:isLocalPlayer()
    end
    SixthSense.maxCheckSquare = M.RANGE
    local getSixthSenseDistance = SixthSense.getSixthSenseDistance
    function SixthSense.getSixthSenseDistance(playerObj)
        local distance = getSixthSenseDistance(playerObj)
        if distance >= M.RANGE then return NOTHING end
        return distance
    end
    local squareUpdate = SixthSense.SquareUpdate
    function SixthSense.SquareUpdate(x, y, z, playerObj, memo)
        if math.floor(z) ~= math.floor(playerObj:getZ()) then return end
        return squareUpdate(x, y, z, playerObj, memo)
    end
    print("[MyZombieTweaks] SixthSense: range " .. M.RANGE .. " squares, own floor only, passive")
end

Events.OnGameStart.Add(M.install)
