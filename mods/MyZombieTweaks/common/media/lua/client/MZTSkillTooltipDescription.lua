--[[
MZTSkillTooltipDescription - the skill bar tooltip never shows a raw
"IGUI_perks_..._Description" key.

The vanilla ISSkillProgressBar:updateTooltip appends
getText("IGUI_perks_" .. perk:getId() .. "_Description"). The Chinese
translation mod B42Trans_CN (Workshop 3556544454, ISSkillProgressBar_Fix.lua)
replaces that function and maps the perk to its own key names first
(Sprinting -> "Running", Husbandry -> "Animal Care", Doctor -> "First Aid",
Woodwork -> "Carpentry", Lightfoot -> "Lightfooted", ...), so it can show its
per-level texts ("IGUI_perks_Running_Description2"). Those mapped names have no
"_Description" entry, and getText returns the key itself, so the tooltip shows
e.g. "IGUI_perks_Running_Description". Perks added by mods without a
description hit the same path even in vanilla.

This patch wraps whatever updateTooltip is installed last and repairs the built
message only: a missing description key is replaced by the vanilla description
of the perk's real id (IGUI_perks_<getId()>_Description); when that does not
exist either, the empty paragraph is dropped. Everything else in the message,
including the translation mod's per-level text, is kept as built.
]]--

if isServer and isServer() and not (isClient and isClient()) then
    return
end

local MARK = "mztSkillTooltipDescriptionWrapper"
local KEY_PATTERN = "IGUI_perks_[^<]-_Description"
local PARAGRAPH = " <LINE><LINE> "

local M = {}

local function perkDescription(bar)
    local perk = bar and bar.perk
    if not perk or type(perk.getId) ~= "function" then return nil end
    local ok, id = pcall(perk.getId, perk)
    if not ok or id == nil then return nil end
    local text = getTextOrNull("IGUI_perks_" .. tostring(id) .. "_Description")
    if text == nil or text == "" then return nil end
    return text
end

-- Returns the repaired message, or the original string when nothing is missing.
function M.repair(bar, message)
    if type(message) ~= "string" then return message end
    local s, e = string.find(message, KEY_PATTERN)
    if not s then return message end
    -- Only repair a key that really is missing (getText echoed it back).
    local key = string.sub(message, s, e)
    local existing = getTextOrNull(key)
    if existing ~= nil and existing ~= key then return message end
    local replacement = perkDescription(bar)
    if replacement then
        return string.sub(message, 1, s - 1) .. replacement .. string.sub(message, e + 1)
    end
    local cut = s
    local p = #PARAGRAPH
    if s > p and string.sub(message, s - p, s - 1) == PARAGRAPH then
        cut = s - p
    end
    return string.sub(message, 1, cut - 1) .. string.sub(message, e + 1)
end

local warned = false

function M.install()
    local cls = ISSkillProgressBar
    if type(cls) ~= "table" then return false end
    local current = cls.updateTooltip
    if type(current) ~= "function" then return false end
    if current == cls[MARK] then return true end
    local original = current
    local wrapper
    wrapper = function(self, lvlSelected)
        original(self, lvlSelected)
        local ok, fixed = pcall(M.repair, self, self and self.message)
        if ok then
            self.message = fixed
        elseif not warned then
            warned = true
            print("[MZT] skill tooltip description fix failed: " .. tostring(fixed))
        end
    end
    cls.updateTooltip = wrapper
    cls[MARK] = wrapper
    return true
end

MZTSkillTooltipDescription = M

M.install()
if Events then
    -- The translation mod may replace updateTooltip after this file loads:
    -- wrap again (idempotent) once every Lua file is in.
    if Events.OnGameBoot and Events.OnGameBoot.Add then Events.OnGameBoot.Add(M.install) end
    if Events.OnGameStart and Events.OnGameStart.Add then Events.OnGameStart.Add(M.install) end
end
