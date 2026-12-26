--[[
MZTAutoLearnSync - the server learns the same recipes by skill (AutoLearnAny / AutoLearnAll) as the client does.

The engine (42.23.0) checks those rules in two places: on a level up (XpUpdate.lua) and at the end of
IsoWorld.init, for IsoPlayer.getInstance(). A multiplayer client passes through the second one every time it loads the
world; a dedicated server never does. So when a mod adds such a recipe and a character already has the level, only
the client learns it. The craft menu then offers the recipe and the action runs to its end, but the server, which does
the craft, finds the recipe unknown (CraftRecipeData.perform -> CraftRecipeManager.isValidRecipeForCharacter) and
silently makes nothing: ingredients and result stay as they were. Reported for MadCrafter's electric machete.

Here the server runs the engine's own two calls of IsoWorld.init once for every character that comes online (a new
login or a new character is a new player object), and sends the recipe list when something was learned. The rules
stay the recipes' own; nothing is learned that the client does not already learn when it loads the world.
]]--

if not isServer() then return end

local M = _G.MZTAutoLearnSync or {}
_G.MZTAutoLearnSync = M

M.VERSION = "0.3.69"
M.PF_RECIPES = 1 -- SyncPlayerFieldsPacket.PF_Recipes, as ISResearchRecipe.lua sends it

local LOG = "[MyZombieTweaks] AutoLearnSync: "

-- player objects already checked, by online id; an id is reused, so the object is compared too
local checked = {}
local warned = false

-- returns how many recipes the character learned
function M.learn(player)
    local scripts = getScriptManager()
    local known = player:getKnownRecipes()
    local before = known:size()
    scripts:checkAutoLearn(player)
    scripts:checkMetaRecipes(player)
    local learned = known:size() - before
    if learned > 0 then
        sendSyncPlayerFields(player, M.PF_RECIPES)
        print(LOG .. tostring(player:getUsername()) .. " learned " .. learned .. " recipes by skill")
    end
    return learned
end

function M.checkOnline()
    local online = getOnlinePlayers()
    local still = {}
    for i = 0, (online and online:size() or 0) - 1 do
        local player = online:get(i)
        if player and not player:isDead() then
            local id = player:getOnlineID()
            if checked[id] ~= player then
                local ok, err = pcall(M.learn, player)
                if not ok and not warned then
                    warned = true
                    print(LOG .. "check failed: " .. tostring(err))
                end
            end
            still[id] = player
        end
    end
    checked = still
end

if not M.installed then
    M.installed = true
    Events.EveryOneMinute.Add(function() M.checkOnline() end)
    print(LOG .. "installed")
end
