--[[
MZTEngineNames - names the engine assembles from an item's default name plus a detail and bakes in English on the
server: ID cards and monograms ("ID Card: John Smith"), business cards ("...: Name (Job)"), flyers, photos, recipe
clippings and schematics ("...: <title>"), stock certificates ("... (Company)"), snow globes ("... of <place>"),
lockets, fishing rods with a lure, scratch tickets, key rings, letters (scripting/logic/ItemCodeOnCreate,
RecipeCodeOnCreate, IsoGameCharacter.createKeyRing, AIAttachLureAction).

The default name and every known detail are resolved by the Java agent from the game's own translation files, so there
is no word table here. People's names stay as they are, and so do names a player typed (isCustomName; among these
items the engine itself sets that flag only on stock certificates). Without the agent only key rings are handled.
Provider of the MZTL10n layer; the result depends only on the item type and the English name
(player-named items never get past match).
]]--

require "MZTL10n"

local L = MZTL10n

local function defaultName(item)
    local script = item:getScriptItem()
    local name = script and script:getDisplayName()
    if type(name) == "string" and name ~= "" then return name end
    return nil
end

-- "John Smith (Lawyer)" -> job translated, name kept; a title -> translated; anything else as it is.
local function detail(rest)
    local text = L.lookup(rest)
    if text then return text end
    local person, job = rest:match("^(.-) %((.+)%)$")
    local jobText = person and L.lookup(job)
    if jobText then return person .. " (" .. jobText .. ")" end
    return rest
end

-- What follows the English default name -> translated full name.
local function withDetail(own, rest, fullType)
    local text = rest:match("^: (.+)$")
    if text then return getText("IGUI_ItemWithDisplayName", own, detail(text)) end
    if rest == " - Loser" then return getText("IGUI_ScratchingTicketNameLoser", own) end
    text = rest:match("^ %- Winner (.+)$")
    if text then return getText("IGUI_ScratchingTicketNameWinner", own, text) end
    text = L.lookup(rest:match("^ with a Photo of (.+)$"))
    if text then return getText("IGUI_LocketText", own, text) end
    text = L.lookup(rest:match("^ of (.+)$"))
    if text then return getText(fullType:find("SnowGlobe", 1, true) and "IGUI_SnowGlobeOf" or "IGUI_PhotoOf", own, text) end
    text = L.lookup(rest:match("^ %((.+)%)$"))
    if text then return getText("IGUI_ItemWithDisplayNameNoQuote", own, text) end
    text = L.lookup(rest:match("^ with (.+)$"), true)
    if text then return own .. " " .. getText("UI_AttachLure_With") .. " " .. text end
    return nil
end

local function translate(item, name)
    local first, last = name:match("^(%S+) (.+)'s Key Ring$")
    if first then return getText("IGUI_KeyRingName", first, last) end
    local own = defaultName(item)
    if not own or not L.hasCJK(own) then return nil end
    local english = L.englishName(item)
    if english and #name > #english and name:sub(1, #english) == english then
        local text = withDetail(own, name:sub(#english + 1), item:getFullType())
        if text then return text end
    end
    -- Letters and documents carry only a title.
    if instanceof(item, "Literature") then return L.lookup(name) end
    return nil
end

L.register({
    id = "engine-names",
    allowCJK = true, -- a character with a Chinese name: "<name>'s Key Ring", "ID Card: <name>"
    source = "vanilla",
    priority = 40,
    cacheLimit = 4000,
    enabled = L.active,
    match = function(item, name)
        if name:find(": ", 1, true) or name:find(" (", 1, true) or name:find(" of ", 1, true)
            or name:find(" with ", 1, true) or name:find(" - ", 1, true) or name:find("'s Key Ring", 1, true)
            or instanceof(item, "Literature") then
            local full = item:getFullType()
            if item:isCustomName() and not full:find("StockCertificate", 1, true) then return nil end
            return full .. "\1" .. name
        end
        return nil
    end,
    translate = translate,
})
