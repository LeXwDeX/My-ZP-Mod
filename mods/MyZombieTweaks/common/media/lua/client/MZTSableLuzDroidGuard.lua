-- A trait can be marked as disabled in multiplayer, but the game's character screen ignores that mark and sells it anyway.
-- (Until 0.3.92 this also kept the droid of the lightsaber mod switched off; since 2.95.1-mz5 the droid works in multiplayer.)
require "OptionScreens/CharacterCreationProfession"

MZTDroidGuard = MZTDroidGuard or {}

-- every trait marked as single player only, whichever mod it comes from
function MZTDroidGuard.hideTraits()
    local screen = CharacterCreationProfession
    if not (screen and screen.isTraitEnabled) or screen.mztSinglePlayerTraits then return end
    screen.mztSinglePlayerTraits = true
    local enabled = screen.isTraitEnabled
    screen.isTraitEnabled = function(self, trait)
        if isMultiplayer() and trait:isDisabledInMultiplayer() then return false end
        return enabled(self, trait)
    end
end

MZTDroidGuard.hideTraits()
