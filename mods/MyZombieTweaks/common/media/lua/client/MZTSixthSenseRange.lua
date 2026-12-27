--[[
MZTSixthSenseRange - Sixth Sense (workshop 2863908612, mod id SixthSenseMoodle) is passive
(every player has it), senses less far, and only on the player's own floor.

Upstream has no setting for the range: the moodle shows while the nearest target is under
16 squares away, and the scan looks at squares up to SixthSense.maxCheckSquare = 17.

Here the scan stops at M.RANGE squares. The scan covers a square area, so its corners are
farther than that: SixthSense.getSixthSenseDistance answers 1000 (the mod's own "nothing
found") from M.RANGE on. Upstream also scans one floor up and one down: SixthSense.SquareUpdate
skips every square that is not on the player's floor. These are looked up in the SixthSense
table on every update.

Upstream only works with its trait (picked at character creation or unlocked later):
SixthSense.hasSixthSense answers true for every local player instead, without giving the trait. The trait is therefore left out of character creation
(CharacterCreationProfession.isTraitEnabled, patched at load time: that screen comes before
OnGameStart), and the upstream unlock with its pop-up (SixthSenseDynamic) is switched off.
No workshop file is changed; without Sixth Sense nothing is done.
]]

if not MZT_SIXTH_SENSE then return end -- shared/MZTSixthSenseSwitch.lua
if isServer() then return end

MZTSixthSenseRange = MZTSixthSenseRange or {}
local M = MZTSixthSenseRange

M.RANGE = 6 -- squares; upstream 16
local NOTHING = 1000

if CharacterCreationProfession and not M.isTraitEnabled then
    M.isTraitEnabled = CharacterCreationProfession.isTraitEnabled
    function CharacterCreationProfession:isTraitEnabled(trait)
        if SixthSense and SixthSense.Trait and trait:getType() == SixthSense.Trait then return false end
        return M.isTraitEnabled(self, trait)
    end
end

-- SixthSenseDynamicInit may run before or after this: the flag stops a later registration,
-- Remove undoes an earlier one.
local function stopUnlock()
    if SandboxVars and SandboxVars.Moodles then SandboxVars.Moodles.SixthSenseDynamic = false end
    if SixthSenseDynamic then
        Events.LevelPerk.Remove(SixthSenseDynamic)
        Events.EveryDays.Remove(SixthSenseDynamic)
        Events.OnZombieDead.Remove(SixthSenseDynamic)
    end
end

function M.install()
    if M.installed or not SixthSense or not SixthSense.maxCheckSquare or not SixthSense.getSixthSenseDistance
        or not SixthSense.SquareUpdate or not SixthSense.hasSixthSense then return end
    M.installed = true
    stopUnlock()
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
