-- Sable de Luz (mod id sableluz): its droid companion is made for single player. In multiplayer the droid exists only on the
-- owner's computer, the server never saves it, and after a while it no longer counts as the owner's. The mod marks the
-- trait as disabled in multiplayer, but the game's character screen ignores that mark and sells it anyway.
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

-- a droid item found or made in multiplayer stays an item, with the reason
function MZTDroidGuard.keepOff()
    local droid = SableLuz and SableLuz.Droide
    if not isClient() or not (droid and droid.activar) or droid.mztKeepOff then return end
    droid.mztKeepOff = true
    droid.activar = function(player)
        droid.halo(player, getText("IGUI_MZT_DroidSinglePlayer"))
        -- the trait starts its droid by itself and would try again a few times
        local data = player:getModData()
        if data.SL_DroideRasgo == "pendiente" then data.SL_DroideRasgo = "item" end
        return false
    end
end

MZTDroidGuard.hideTraits()
Events.OnGameStart.Add(MZTDroidGuard.keepOff)