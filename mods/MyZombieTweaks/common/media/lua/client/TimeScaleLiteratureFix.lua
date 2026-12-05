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
]]--

local function tr(key)
    if not key or key == "" then return nil end
    local text
    if getTextOrNull then
        text = getTextOrNull(key)
    else
        text = getText(key)
    end
    if text and text ~= "" and text ~= key then return text end
    return nil
end

local function fmt(key, ...)
    -- getText performs the %1/%2 substitution itself; string.format cannot
    -- handle PZ's positional patterns under Lua 5.1.
    local text = getText(key, ...)
    if text and text ~= "" and text ~= key then return text end
    return nil
end

local function hasCJK(text)
    return type(text) == "string" and text:find("[\228-\233]") ~= nil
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

local function fixItem(item)
    if not item then return 0 end
    local okName, current = pcall(function() return item:getName() end)
    if not okName or type(current) ~= "string" or current == "" then return 0 end
    -- Already localized, or renamed by the player: never overwrite.
    if hasCJK(current) then return 0 end
    local ok, newName = pcall(rebuildName, item, current)
    if not ok or type(newName) ~= "string" or newName == "" or newName == current then
        return 0
    end
    local okSet = pcall(function() item:setName(newName) end)
    if okSet then return 1 end
    return 0
end

local function scanContainer(container, depth, budget)
    if not container or (depth or 0) > 4 or budget.left <= 0 then return 0 end
    local ok, items = pcall(function() return container:getItems() end)
    if not ok or not items then return 0 end
    local fixed = 0
    local count = items:size()
    for i = 0, count - 1 do
        if budget.left <= 0 then return fixed end
        budget.left = budget.left - 1
        local item = items:get(i)
        fixed = fixed + fixItem(item)
        if item then
            local okBag, isBag = pcall(function() return item:IsInventoryContainer() end)
            if okBag and isBag then
                local okInv, inv = pcall(function() return item:getInventory() end)
                if okInv and inv then
                    fixed = fixed + scanContainer(inv, (depth or 0) + 1, budget)
                end
            end
        end
    end
    return fixed
end

local function scanPlayer(playerObj)
    if not playerObj then return end
    scanContainer(playerObj:getInventory(), 0, { left = 800 })
end

local function scanOpenLoot()
    if not getPlayerLoot then return end
    local budget = { left = 800 }
    for playerIndex = 0, 3 do
        if getSpecificPlayer(playerIndex) then
            local page = getPlayerLoot(playerIndex)
            if page and page.inventory then
                scanContainer(page.inventory, 0, budget)
            end
        end
    end
end

local function clientOnly()
    return not (isServer() and not isClient())
end

local function onStart()
    if not clientOnly() then return end
    scanPlayer(getSpecificPlayer(0) or getPlayer())
end

Events.OnCreatePlayer.Add(function(_, playerObj)
    if not clientOnly() then return end
    scanPlayer(playerObj)
end)
Events.OnGameStart.Add(onStart)

local lastScanMs = 0
local function throttledScan()
    local now = getTimestampMs and getTimestampMs() or 0
    if now - lastScanMs < 2000 then
        return
    end
    lastScanMs = now
    scanOpenLoot()
    scanPlayer(getSpecificPlayer(0) or getPlayer())
end

Events.OnRefreshInventoryWindowContainers.Add(function(_, state)
    if not clientOnly() or state ~= "end" then return end
    throttledScan()
end)