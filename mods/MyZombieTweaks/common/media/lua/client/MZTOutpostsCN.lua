-- Chinese for Dynamic Outposts (Workshop 3791152383) where its translation files cannot reach: the texts written into the
-- code of its panel, the names of outposts and infected locations, and what the server says (a server only speaks English).
-- Everything here is display only and on this player's side; nothing saved or sent is changed. Without a text in the
-- player's language (IGUI_CO_CN_...) the mod's own English stays. The admin's debug menu is left alone.
if isServer() or not getActivatedMods():contains("claimableoutposts_dynamic_hordes") then return end
if not (ClaimableOutposts and ClaimableOutposts.Client and ClaimableOutposts.Config) then return end

local K = "IGUI_CO_CN_"
local function own(key, ...)
    if not getTextOrNull(K .. key) then return nil end
    return getText(K .. key, ...)
end

-- names ---------------------------------------------------------------------------------------------------------------
local function known(name) return own("N_" .. string.gsub(name, "[^A-Za-z0-9]+", "_")) end
local TYPES = { Food = true, Fuel = true, Medical = true, Ammo = true, Industrial = true, Agricultural = true,
    Crafting = true, Mechanic = true, Construction = true, Bar = true }
local function nameText(name)
    if type(name) ~= "string" then return name end
    local region, kind, rest = string.match(name, "^(.+) (%a+) Outpost(.*)$")
    if region and TYPES[kind] and known(region) then
        local text = own("Outpost", known(region), getText("IGUI_CO_Type" .. kind))
        return text and text .. rest or name
    end
    return known(name) or name
end

-- in single player the same tables serve the server's side, so they stay as they are there
if isClient() then
    Events.OnGameStart.Add(function()
        for _, outpost in ipairs(ClaimableOutposts.Config.AllOutposts or ClaimableOutposts.Config.Outposts or {}) do
            outpost.name = nameText(outpost.name)
            for _, point in ipairs(outpost.infestationPoints or {}) do point.name = nameText(point.name) end
        end
        for _, city in ipairs(ClaimableOutposts.Config.CityProfiles or {}) do city.name = nameText(city.name) end
    end)
end

local setMoodle = ClaimableOutposts.Client.SetHordeAttackMoodleOverride
if setMoodle then
    ClaimableOutposts.Client.SetHordeAttackMoodleOverride = function(id, name, active) return setMoodle(id, nameText(name), active) end
end

-- the panel -----------------------------------------------------------------------------------------------------------
local FIXED = { ["No claimed outposts"] = "NoClaimed", ["Infested locations:"] = "Infested", ["Outposts"] = "Title",
    ["Status:"] = "LStatus", ["Resupply:"] = "LResupply", ["Infested:"] = "LInfested", ["Power:"] = "LPower", ["Crate:"] = "LCrate",
    ["Ready"] = "Ready", ["Ready (Inactive)"] = "ReadyInactive", ["Inactive"] = "Inactive", ["inactive"] = "Inactive",
    ["Paused (Horde)"] = "PausedHorde", ["Paused (Bandits)"] = "PausedBandits", ["Bandits: unknown"] = "BanditsUnknown",
    ["Bandits remaining: unknown"] = "BanditsUnknown", ["Zombies: spawning..."] = "Spawning", ["Horde: spawning..."] = "Spawning",
    ["Zombies: count unverified"] = "ZUnknown", ["Horde: count unavailable"] = "ZUnknown", ["Generator"] = "Generator",
    ["Power: Online"] = "PowerOn", ["Power: Offline"] = "PowerOff", ["Power: Unavailable"] = "PowerNone",
    abandoned = "S_abandoned", bandit = "S_bandit", clear = "S_clear", infested = "S_infested", pending = "S_pending", unavailable = "S_unavailable" }
local PATTERNS = {
    { "^(%d+)d (%d+)h$", "DH" }, { "^(%d+) days?$", "D" }, { "^(%d+) hours?$", "H" }, { "^%.%.%. %+(%d+) more$", "More" },
    { "^Bandits: (%d+) left$", "BanditsLeft" }, { "^Bandits remaining: (%d+)$", "BanditsLeft" },
    { "^Zombies: (%d+) left %((%d+) killed%)$", "ZLeft" }, { "^Horde: (%d+) left / (%d+) killed$", "ZLeft" },
    { "^Generator: Fuel (%S+) | Cond (%S+)$", "Fuel" },
}
local WRAPPED = { { "^Paused %(Horde: (.+)%)$", "PausedHordeT" }, { "^Paused %(Bandits: (.+)%)$", "PausedBanditsT" }, { "^Inactive %((.+)%)$", "InactiveT" } }
local panelText
local function lookUp(text)
    if FIXED[text] then return own(FIXED[text]) end
    for _, p in ipairs(PATTERNS) do
        local a, b = string.match(text, p[1])
        if a then return own(p[2], a, b or "") end
    end
    for _, p in ipairs(WRAPPED) do
        local inner = string.match(text, p[1])
        if inner then return own(p[2], panelText(inner)) end
    end
    local powered = string.match(text, "^(Generator.*) %(Offline%)$")
    if powered and own("Offline") then return panelText(powered) .. own("Offline") end
end
local cache, cached = {}, 0
function panelText(text)
    if type(text) ~= "string" then return text end
    if not cache[text] then
        if cached > 500 then cache, cached = {}, 0 end
        cache[text], cached = lookUp(text) or text, cached + 1
    end
    return cache[text]
end
MZTOutpostsText = panelText -- for MZTOutpostPanel.lua

local function dress(class)
    local drawInfoLine, drawText, drawTextCentre, syncStatusStrip = class.drawInfoLine, class.drawText, class.drawTextCentre, class.syncStatusStrip
    if not (drawInfoLine and drawText and drawTextCentre and syncStatusStrip) then return end
    function class:drawInfoLine(label, value, ...) return drawInfoLine(self, panelText(label), panelText(value), ...) end
    function class:drawText(text, ...) return drawText(self, panelText(text), ...) end
    function class:drawTextCentre(text, ...) return drawTextCentre(self, panelText(text), ...) end
    function class:syncStatusStrip(...)
        syncStatusStrip(self, ...)
        self.title = panelText(self.title)
        local strip = self.statusStrip
        if strip then strip.attackDetail, strip.secondAttackDetail = panelText(strip.attackDetail), panelText(strip.secondAttackDetail) end
    end
end
-- the class is local to the mod; it is reached through the first panel made
local function findPanel()
    for _, panel in pairs(ClaimableOutposts.Client.OutpostHUDInstances or {}) do
        Events.OnTick.Remove(findPanel)
        dress(getmetatable(panel))
        return
    end
end
Events.OnTick.Add(findPanel)

-- what the server and the mod let the player say ----------------------------------------------------------------------
local SAID = {
    ["Outpost territory: access denied"] = "Denied", ["Invalid satellite point."] = "SatInvalid",
    ["Defence reward put into the supply crate."] = "DefenceReward",
    ["This satellite is disabled. Re-enable it before clearing its infestation."] = "SatIsOff",
    ["[Outpost] Multiple supply crates found; leave one eligible crate and retry reconnect."] = "ManyCrates",
    ["[Outpost] Replacement supply crate identification failed."] = "CrateFail",
}
-- the mod's own English texts (Translate/EN)
local MESSAGES = {
    IGUI_CO_MsgNoPlayer = "No player found.",
    IGUI_CO_MsgNoOutpost = "No outpost found.",
    IGUI_CO_MsgOutpostNotFound = "Outpost not found.",
    IGUI_CO_MsgAlreadyActive = "Already active.",
    IGUI_CO_MsgAlreadyClaimedInactive = "Already claimed but inactive. Restore generator/fuel.",
    IGUI_CO_MsgAlreadySecured = "Already secured.",
    IGUI_CO_MsgOutpostSecured = "Outpost secured.",
    IGUI_CO_MsgOutpostAbandoned = "Outpost abandoned.",
    IGUI_CO_MsgAbandonFailed = "Abandon failed.",
    IGUI_CO_MsgOutpostNotClaimed = "Outpost not claimed.",
    IGUI_CO_MsgOutpostAlreadyActive = "Outpost already active.",
    IGUI_CO_MsgNotInsideOutpostArea = "You are not inside the outpost area.",
    IGUI_CO_MsgTooFarFromOutpost = "You are too far from the outpost.",
    IGUI_CO_MsgAreaNotClear = "Area is not clear. Zombies nearby: %1",
    IGUI_CO_MsgBanditsRemain = "Outpost is still occupied by hostile NPCs. Hostiles remaining: %1",
    IGUI_CO_MsgClaimLimitReached = "Outpost claim limit reached: %1/%2",
    IGUI_CO_MsgNoGenerator = "Supply crate needs electricity (public grid, generator, or compatible power source).",
    IGUI_CO_MsgGeneratorNoFuel = "Generator has no fuel.",
    IGUI_CO_MsgNoCrate = "No wooden/metal crate nearby.",
    IGUI_CO_MsgSupplyCrateMissingAbandon = "Supply crate missing. Abandon and claim again.",
    IGUI_CO_MsgCannotReadGeneratorPosition = "Cannot read generator position.",
    IGUI_CO_MsgReadyToClaim = "Ready to claim.",
    IGUI_CO_MsgReadyToReconnect = "Ready to reconnect.",
    IGUI_CO_MsgReadyToRequestClaim = "Ready to request claim.",
    IGUI_CO_MsgReadyToRequestReconnect = "Ready to request reconnect.",
    IGUI_CO_MsgReconnectFailed = "Reconnect failed.",
    IGUI_CO_MsgGeneratorReconnected = "Outpost power restored.",
    IGUI_CO_MsgSuppliesDelivered = "Outpost supplies delivered.",
    IGUI_CO_MsgInfestationPointNotFound = "Infestation point not found.",
    IGUI_CO_MsgInvalidInfestationPoint = "Invalid infestation point.",
    IGUI_CO_MsgTooFarFromInfestedLocation = "You are too far from the infested location.",
    IGUI_CO_MsgInfestedLocationNotClear = "Infested location is not clear. Zombies nearby: %1",
    IGUI_CO_MsgInfestedLocationCleared = "Infested location cleared. Threat Level: %1",
    IGUI_CO_MsgLocationAlreadyClear = "This location is already clear.",
    IGUI_CO_MsgInfestationSpreading = "Infestation spreading near %1. Threat Level: %2",
    IGUI_CO_MsgHordeAttacking = "Horde attacking %1.",
    IGUI_CO_MsgHordeArrivedNear = "A horde arrived near %1.",
    IGUI_CO_MsgHordeSpottedNear = "Horde spotted near %1.",
    IGUI_CO_MsgOutpostLostToHorde = "Outpost lost to horde.",
    IGUI_CO_MsgOutpostLostToHordeAbandon = "Outpost lost to horde. Abandon and claim again.",
    IGUI_CO_MsgHordeDispersed = "%1 horde dispersed.",
    IGUI_CO_MsgHordeCleared = "Outpost horde cleared.",
    IGUI_CO_MsgOutpostUnderAttack = "%1 under attack.",
    IGUI_CO_MsgOutpostAccessDenied = "You do not have permission to manage this outpost.",
}
local compiled
local function compile()
    compiled = {}
    for key, english in pairs(MESSAGES) do
        local pattern = string.gsub(english, "[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
        compiled[#compiled + 1] = { key = key, pattern = "^" .. string.gsub(pattern, "%%%d", "(.+)") .. "$" }
    end
end
local function saidText(text)
    if type(text) ~= "string" then return text end
    if SAID[text] then return own(SAID[text]) or text end
    if text == "IGUI_CO_MsgBanditRaidCleared" or text == "Outpost bandit raid cleared." then return getText("IGUI_CO_MsgBanditRaidCleared") end
    local index, change = string.match(text, "^Satellite (%d+) (%a+)d%.$")
    if index then return own(change == "enable" and "SatEnabled" or "SatDisabled", index) or text end
    local reason = string.match(text, "^Satellite control: (.+)$")
    if reason then return own("SatFail", own("R_" .. string.gsub(reason, "%-", "_")) or reason) or text end
    if not compiled then compile() end
    for _, m in ipairs(compiled) do
        local a, b = string.match(text, m.pattern)
        if a then
            if a == text then return getText(m.key) end
            return getText(m.key, nameText(a), b or "")
        end
    end
    return text
end
local player = __classmetatables[IsoPlayer.class].__index
local say = player.Say
if say then player.Say = function(self, text, ...) return say(self, saidText(text), ...) end end