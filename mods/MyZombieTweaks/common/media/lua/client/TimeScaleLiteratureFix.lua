--[[
TimeScaleLiteratureFix - rebuild baked literature names in Chinese (client only).

B42 generates magazines/books/comics with a title baked into InventoryItem.name
at creation time (e.g. "GameZ: August 1987"). The server creates items in
English, the name is stored in the save, and the client keeps showing it even
when every translation key exists. The same thing happens to items generated
before a translation pack was installed.

The item modData still carries the translation key (`literatureTitle`), so this
wrapper rebuilds the display name from that key on the client:

  IGUI_MagazineTitle_GameZ_8_1987   -> "僵尸游戏: 八月 1987"
  IGUI_BookTitle_AllQuiet...        -> "平装书: 《西线无战事》..."
  IGUI_ComicTitle_X#3               -> "漫画: <刊名> #3"

Only the local display name is touched; modData, item data and the server are
untouched. Items without a literatureTitle (player-renamed books) are skipped.
Output text is built from the same getText keys the translation pack uses, so
this stays consistent with CatLangFor42 instead of fighting it.

0.3.16: now a provider of the MZTL10n layer (shared/MZTL10n.lua). The layer runs it
before ISInventoryPane builds its rows, memoises the result per (item type, title key,
issue) and the preload below warms month names and name formats at game start.
]]--

require "MZTL10n"

local L = MZTL10n
local tr = L.tr

local function fmt(key, ...)
    -- getText performs the %1/%2 substitution itself; string.format cannot
    -- handle PZ's positional patterns under Lua 5.1.
    local text = getText(key, ...)
    if text and text ~= "" and text ~= key then return text end
    return nil
end

local MONTHS_EN = {
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December",
}

local function monthName(month)
    return tr("Sandbox_StartMonth_option" .. month) or MONTHS_EN[month]
end

local function baseDisplayName(item)
    local ok, scriptItem = pcall(function() return item:getScriptItem() end)
    if not ok or not scriptItem then return nil end
    local ok2, name = pcall(function() return scriptItem:getDisplayName() end)
    if ok2 and name and name ~= "" then return name end
    return nil
end

-- Returns the rebuilt name, or nil when this item is not handled.
local function rebuildName(item, currentName)
    local ok, md = pcall(function() return item:getModData() end)
    if not ok or not md then return nil end
    local lt = md.literatureTitle
    if type(lt) ~= "string" or lt == "" then return nil end

    -- New newspapers / flyers are handled by TimeScaleNameFix (Base.Newspaper).
    if lt:find("^Print_Media_") then return nil end

    local base = baseDisplayName(item)

    -- Comic: IGUI_ComicTitle_* or IGUI_ComicTitle_*#N
    local comicKey, issue = lt:match("^(IGUI_ComicTitle_[^#]+)#(%d+)$")
    if comicKey then
        local title = tr(comicKey)
        if not title then return nil end
        local issueToken = currentName and currentName:match("(#%d+)%s*$") or ("#" .. issue)
        local name = base and fmt("IGUI_MagazineName", base, title, issueToken) or nil
        return name or (title .. " " .. issueToken)
    end
    if lt:find("^IGUI_ComicTitle_") then
        local title = tr(lt)
        if not title then return nil end
        return (base and fmt("IGUI_MagazineNameNoIssue", base, title)) or title
    end

    -- Book: IGUI_BookTitle_*
    if lt:find("^IGUI_BookTitle_") then
        local title = tr(lt)
        if not title then return nil end
        return (base and fmt("IGUI_MagazineNameNoIssue", base, title)) or title
    end

    -- Magazine: <IGUI_MagazineTitle_*>_<month>_<year>
    local magazineKey, month, year = lt:match("^(IGUI_MagazineTitle_.+)_(%d%d?)_(%d%d%d%d)$")
    if magazineKey then
        local monthNumber = tonumber(month)
        if monthNumber and monthNumber >= 1 and monthNumber <= 12 then
            local titleText
            if magazineKey == "IGUI_MagazineTitle_HunkZ" then
                titleText = tr("IGUI_MagazineTitle_HunkZ")
            elseif magazineKey == "IGUI_MagazineTitle_HottieZ" or magazineKey == "IGUI_MagazineTitle_TVMagazine" then
                titleText = base
            else
                titleText = tr(magazineKey)
            end
            local mName = monthName(monthNumber)
            if titleText and mName then
                return fmt("IGUI_MagazineName", titleText, mName, year)
                    or (titleText .. ": " .. mName .. " " .. year)
            end
        end
    end

    return nil
end

L.register({
    id = "literature",
    source = "vanilla",
    priority = 10,
    enabled = L.active,
    -- Same title key + item type + comic issue always rebuilds to the same name.
    match = function(item, name)
        local md = item:getModData()
        local lt = md and md.literatureTitle
        if type(lt) ~= "string" or lt == "" then return nil end
        return item:getFullType() .. "\1" .. lt .. "\1" .. (name:match("(#%d+)%s*$") or "")
    end,
    translate = function(item, name)
        return rebuildName(item, name)
    end,
    preload = function()
        for month = 1, 12 do monthName(month) end
        -- Both formats take %1..%3; warming them without arguments made the game log a
        -- MissingFormatArgumentException per client start.
        fmt("IGUI_MagazineName", "a", "b", "c")
        fmt("IGUI_MagazineNameNoIssue", "a", "b")
    end,
})
