-- A ladder without a picture, for ladders that are only painted on other tiles (server/MZTWaterTowers.lua puts it there).
-- The tile is an empty one of the game that no map uses; the game climbs whatever carries a ladder property.
-- Has to run on the server and on every player's computer.

MZT_HIDDEN_LADDER = "invisible_01_37"

Events.OnLoadedTileDefinitions.Add(function(manager)
    local properties = manager:getSprite(MZT_HIDDEN_LADDER):getProperties()
    properties:set("ladderW", "")
    properties:CreateKeySet()
end)