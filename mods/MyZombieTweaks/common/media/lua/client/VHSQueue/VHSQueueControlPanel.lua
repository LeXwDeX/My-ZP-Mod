require "ISUI/ISPanel"
require "ISUI/ISButton"
require "ISUI/ISCollapsableWindow"
require "ISUI/ISTabPanel"
require "ISUI/ISTickBox"
require "ISUI/ISScrollingListBox"

-- Built on the stock window widgets so the panel behaves like every other
-- game window: drag it by the title bar, collapse/resize it, scroll the list.
VHSQueueControlPanel = ISCollapsableWindow:derive("VHSQueueControlPanel")
VHSQueueTapeList = ISScrollingListBox:derive("VHSQueueTapeList")

local FONT = UIFont.Small
local PAD = 8
local REFRESH_MS = 500

local function T(key, fallback)
    if type(getText) ~= "function" then return fallback end
    local value = getText(key)
    if not value or value == "" or value == key then return fallback end
    return value
end

local function fontHeight()
    return getTextManager():getFontHeight(FONT)
end

local function fitText(text, maxWidth)
    local tm = getTextManager()
    if tm:MeasureStringX(FONT, text) <= maxWidth then return text end
    local chars = {}
    local i = 1
    while i <= #text do
        local b = text:byte(i)
        local n = 1
        if b >= 240 then n = 4 elseif b >= 224 then n = 3 elseif b >= 192 then n = 2 end
        chars[#chars + 1] = text:sub(i, i + n - 1)
        i = i + n
    end
    local out = ""
    for _, ch in ipairs(chars) do
        if tm:MeasureStringX(FONT, out .. ch .. "...") > maxWidth then break end
        out = out .. ch
    end
    return out .. "..."
end

local function itemId(item)
    if not item then return nil end
    local ok, id = pcall(function() return item:getID() end)
    if ok and id ~= nil then return tostring(id) end
    return nil
end

local function itemName(item)
    if not item then return "VHS" end
    local ok, name = pcall(function() return item:getName() end)
    if ok and type(name) == "string" and name ~= "" then return name end
    return "VHS"
end

local function isVHS(item)
    return VHSQueueShared and VHSQueueShared.isVHS(item) == true
end

-- Tape list ---------------------------------------------------------------

function VHSQueueTapeList:doDrawItem(y, item, alt)
    if not item.height then item.height = self.itemheight end
    if (y + self:getYScroll() + item.height < 0) or (y + self:getYScroll() >= self.height) then
        return y + item.height
    end
    local row = item.item or {}
    if self.mouseoverselected == item.index and self:isMouseOver() and not self:isMouseOverScrollBar() then
        self:drawMouseOverHighlight(0, y, self:getWidth(), item.height - 1)
    end
    self:drawRect(0, y + item.height - 1, self:getWidth(), 1, 0.25, 0.7, 0.7, 0.7)

    local r, g, b = 0.9, 0.9, 0.9
    if row.current then
        r, g, b = 1.0, 0.78, 0.30
    elseif row.next then
        r, g, b = 0.55, 1.0, 0.55
    elseif row.watched or row.dim then
        r, g, b = 0.5, 0.5, 0.5
    end
    local maxWidth = self:getWidth() - 12 - (self:isVScrollBarVisible() and 14 or 0)
    if item.fitWidth ~= maxWidth then
        item.fitWidth = maxWidth
        item.fitText = fitText(item.text, maxWidth)
    end
    self:drawText(item.fitText, 6, y + (item.height - self.fontHgt) / 2, r, g, b, 1, self.font)
    return y + item.height
end

-- Panel -------------------------------------------------------------------

function VHSQueueControlPanel:new(tv, player)
    local screenW = getCore():getScreenWidth()
    local screenH = getCore():getScreenHeight()
    local width = math.min(680, math.max(460, screenW - 40))
    local height = math.min(520, math.max(340, screenH - 40))
    local o = ISCollapsableWindow:new(math.floor((screenW - width) / 2), math.floor((screenH - height) / 2), width, height)
    setmetatable(o, self)
    self.__index = self
    o.tv = tv
    o.player = player
    o.title = T("IGUI_VHSQueue_ControlTitle", "VHS Batch Control Console")
    o.minimumWidth = 460
    o.minimumHeight = 340
    o.category = VHSQueueShared.CATEGORY_ALL
    o.tabCategories = {}
    o.tabSignature = nil
    o.rowSignature = nil
    o.lastRefresh = 0
    o.seenQueueCategory = nil
    o.statusText = ""
    o:initialise()
    o:addToUIManager()
    o:setVisible(true)
    o:bringToTop()
    return o
end

function VHSQueueControlPanel:createChildren()
    ISCollapsableWindow.createChildren(self)
    local fh = fontHeight()
    local th = self:titleBarHeight()
    local tabHeight = fh + 6
    self.tabTop = th
    self.listTop = th + tabHeight + 1 + 4 + fh + 4

    local rh = self:resizeWidgetHeight()
    local buttonHeight = fh + 8
    local buttonY = self.height - rh - PAD - buttonHeight
    local tickHeight = fh + 6
    local tickY = buttonY - 4 - tickHeight

    local list = VHSQueueTapeList:new(PAD, self.listTop, self.width - PAD * 2, tickY - 4 - self.listTop)
    list.anchorRight = true
    list.anchorBottom = true
    list:initialise()
    list:instantiate()
    list:setFont(FONT, 3)
    list.drawBorder = true
    list.selected = 0
    self:addChild(list)
    self.list = list

    local tick = ISTickBox:new(PAD, tickY, self.width - PAD * 2, tickHeight, "", self, VHSQueueControlPanel.onAutoPauseChanged)
    tick:initialise()
    tick.anchorTop = false
    tick.anchorBottom = true
    tick.choicesColor = { r = 0.9, g = 0.9, b = 0.9, a = 1 }
    tick:addOption(T("IGUI_VHSQueue_ControlAutoPause", "Auto-pause during playback when there is no book bonus"))
    tick:setWidthToFit()
    tick.tooltip = T("IGUI_VHSQueue_ControlAutoPauseTip",
        "Skill tapes are held back (or stopped mid-tape) while you have no skill book XP bonus for their skill. Resume to play the held tape anyway.")
    tick:setSelected(1, VHSQueue.autoPause == true)
    self:addChild(tick)
    self.tick = tick

    local count = 5
    local buttonWidth = math.floor((self.width - PAD * (count + 1)) / count)
    local x = PAD
    local function button(label, callback)
        local b = ISButton:new(x, buttonY, buttonWidth, buttonHeight, label, self, callback)
        b:initialise()
        b.anchorTop = false
        b.anchorBottom = true
        self:addChild(b)
        x = x + buttonWidth + PAD
        return b
    end
    self.startButton = button(T("IGUI_VHSQueue_ControlStart", "Play category"), self.onStart)
    self.previousButton = button(T("IGUI_VHSQueue_ControlPrevious", "Previous"), self.onPrevious)
    self.pauseButton = button(T("IGUI_VHSQueue_ControlPause", "Pause"), self.onPause)
    self.nextButton = button(T("IGUI_VHSQueue_ControlNext", "Next"), self.onNext)
    self.stopButton = button(T("IGUI_VHSQueue_ControlStop", "Stop"), self.onStop)

    self:refresh(true)
end

function VHSQueueControlPanel:onStart()
    VHSQueue.start(self.category)
end

function VHSQueueControlPanel:onStop()
    VHSQueue.stop()
end

function VHSQueueControlPanel:onPrevious()
    VHSQueue.previous()
end

function VHSQueueControlPanel:onNext()
    VHSQueue.next()
end

function VHSQueueControlPanel:onPause()
    if VHSQueue.isPaused() then
        VHSQueue.resume()
    else
        VHSQueue.pause()
    end
end

function VHSQueueControlPanel:onAutoPauseChanged(index, selected)
    VHSQueue.setAutoPause(selected == true)
end

function VHSQueueControlPanel:onTabActivated()
    local tabs = self.tabs
    local index = tabs and tabs:getActiveViewIndex()
    local category = index and self.tabCategories[index]
    if category and category ~= self.category then
        self.category = category
        self.rowSignature = nil
    end
end

function VHSQueueControlPanel:close()
    VHSQueueControlPanel.instance = nil
    self:setVisible(false)
    self:removeFromUIManager()
end

-- Data --------------------------------------------------------------------

function VHSQueueControlPanel:collectRows()
    local S = VHSQueueShared
    local rows = {}
    local seen = {}
    local nextId = VHSQueue.queue and VHSQueue.queue[1] and itemId(VHSQueue.queue[1]) or nil

    local function add(item, isCurrent)
        local id = itemId(item)
        if id and seen[id] then return end
        if id then seen[id] = true end
        rows[#rows + 1] = {
            id = id or tostring(#rows + 1),
            name = itemName(item),
            info = S.mediaInfo(item),
            watched = S.playerFinishedVHS(self.player, item) == true,
            current = isCurrent == true,
            next = id ~= nil and nextId ~= nil and id == nextId,
        }
    end

    if VHSQueue.currentTape then
        add(VHSQueue.currentTape, true)
    elseif VHSQueue.remoteState and VHSQueue.remoteState.currentName and VHSQueue.remoteState.currentName ~= "" then
        -- Multiplayer: the server moved the playing tape into the VCR, so it is no longer in storage.
        rows[#rows + 1] = {
            id = "remote:" .. tostring(VHSQueue.remoteState.currentId),
            name = VHSQueue.remoteState.currentName,
            info = { kind = S.MEDIA_KIND_OTHER, skills = {}, recipe = false },
            remoteCurrent = true,
            watched = false,
            current = true,
            next = false,
        }
    end
    local storage = VHSQueue.selectedStorage or (self.tv and S.linkedStorage(self.tv))
    local container = storage and S.containerOf(storage)
    if container then
        for _, item in ipairs(S.inventoryItems(container)) do
            if isVHS(item) then add(item, false) end
        end
    end
    return rows
end

function VHSQueueControlPanel:categoriesFor(rows)
    local S = VHSQueueShared
    local present = {}
    local hasRecipe = false
    for _, row in ipairs(rows) do
        for _, code in ipairs(row.info.skills) do present[code] = true end
        if row.info.recipe then hasRecipe = true end
    end
    local list = { S.CATEGORY_ALL, S.MEDIA_KIND_RELAX, S.MEDIA_KIND_LEARN }
    if hasRecipe then list[#list + 1] = S.CATEGORY_RECIPE end
    local active = VHSQueue.queueCategory
    local activeSkill = active and S.categorySkill(active)
    for _, spec in ipairs(S.SKILLS) do
        if present[spec.code] or spec.code == activeSkill then
            list[#list + 1] = S.skillCategory(spec.code)
        end
    end
    return list
end

function VHSQueueControlPanel:rebuildTabs(categories)
    local S = VHSQueueShared
    if self.tabs then self:removeChild(self.tabs) end
    local fh = fontHeight()
    local tabs = ISTabPanel:new(0, self.tabTop, self.width, fh + 7)
    tabs.anchorRight = true
    tabs:initialise()
    tabs:instantiate()
    tabs.tabPadX = 14
    tabs:setEqualTabWidth(false)
    tabs.target = self
    tabs.onActivateView = VHSQueueControlPanel.onTabActivated
    self:addChild(tabs)
    self.tabs = tabs
    self.tabCategories = categories
    for _, category in ipairs(categories) do
        local view = ISPanel:new(0, 0, 1, 1)
        view:initialise()
        view:instantiate()
        view:noBackground()
        tabs:addView(S.categoryLabel(category), view)
    end
    self:selectCategory(self.category)
end

function VHSQueueControlPanel:selectCategory(category)
    for index, value in ipairs(self.tabCategories) do
        if value == category then
            self.category = category
            self.tabs:activateViewById(index)
            return
        end
    end
    self.category = VHSQueueShared.CATEGORY_ALL
    self.tabs:activateViewById(1)
end

local function rowTag(row)
    local S = VHSQueueShared
    if row.remoteCurrent then return S.categoryLabel(VHSQueue.queueCategory) end
    local info = row.info
    if #info.skills > 0 then
        local names = {}
        for _, code in ipairs(info.skills) do names[#names + 1] = S.skillLabel(code) end
        return table.concat(names, "/")
    end
    if info.recipe then return S.categoryLabel(S.CATEGORY_RECIPE) end
    if info.kind == S.MEDIA_KIND_RELAX then return S.categoryLabel(S.MEDIA_KIND_RELAX) end
    return S.text("IGUI_VHSQueue_TabOther", "Other")
end

function VHSQueueControlPanel:rebuildList(rows)
    local S = VHSQueueShared
    local list = self.list
    local scroll = list:getYScroll()
    list:clear()
    local shown = 0
    for _, row in ipairs(rows) do
        if row.remoteCurrent or S.infoMatchesCategory(row.info, self.category) then
            shown = shown + 1
            local prefix = row.current and "> " or (row.next and "+ " or "  ")
            local tag = rowTag(row)
            local tip = tag
            if row.watched then tip = tip .. " - " .. T("IGUI_VHSQueue_ControlWatched", "already watched") end
            list:addItem(prefix .. "[" .. tag .. "] " .. row.name, row, tip)
        end
    end
    if shown == 0 then
        list:addItem(T("IGUI_VHSQueue_ControlNoTapes", "No tapes in this category."), { dim = true })
    end
    list.selected = 0
    list:setYScroll(scroll)
end

function VHSQueueControlPanel:buildStatus()
    local S = VHSQueueShared
    if not VHSQueue.isActive() then
        return T("IGUI_VHSQueue_ControlStatusIdle", "No batch running. Pick a tab and press Play.")
    end
    local name, index, total
    local remote = VHSQueue.remoteState
    if remote and (isClient and isClient()) then
        name = remote.currentName
        index = tonumber(remote.index) or 1
        total = tonumber(remote.total) or 0
    else
        local history = VHSQueue.history and #VHSQueue.history or 0
        local queued = VHSQueue.queue and #VHSQueue.queue or 0
        local current = VHSQueue.currentTape
        name = current and itemName(current) or (VHSQueue.queue and VHSQueue.queue[1] and itemName(VHSQueue.queue[1]))
        index = history + 1
        total = history + queued + (current and 1 or 0)
    end
    local template = VHSQueue.isPaused()
        and T("IGUI_VHSQueue_ControlStatusPaused", "Paused: %s (%d/%d) [%s]")
        or T("IGUI_VHSQueue_ControlStatusPlaying", "Playing: %s (%d/%d) [%s]")
    local ok, text = pcall(string.format, template, name and name ~= "" and name or "-", index, total,
        S.categoryLabel(VHSQueue.queueCategory))
    if not ok then text = tostring(name or "-") end
    local reason = (remote and remote.pauseReason) or VHSQueue.pauseReason
    if VHSQueue.isPaused() and reason == "noBonus" then
        text = text .. " - " .. T("IGUI_VHSQueue_ControlReasonNoBonus", "no book bonus; resume to play it anyway")
    end
    return text
end

function VHSQueueControlPanel:refresh(force)
    local now = getTimestampMs()
    if not force and now - self.lastRefresh < REFRESH_MS then return end
    self.lastRefresh = now

    local rows = self:collectRows()
    local categories = self:categoriesFor(rows)
    local tabSignature = table.concat(categories, "|")
    if tabSignature ~= self.tabSignature then
        self.tabSignature = tabSignature
        self:rebuildTabs(categories)
    end

    local active = VHSQueue.queueCategory
    if active ~= self.seenQueueCategory then
        self.seenQueueCategory = active
        if active then self:selectCategory(active) end
    end

    local parts = { self.category }
    for _, row in ipairs(rows) do
        parts[#parts + 1] = row.id .. (row.current and "c" or "") .. (row.next and "n" or "") .. (row.watched and "w" or "")
    end
    local rowSignature = table.concat(parts, ",")
    if rowSignature ~= self.rowSignature then
        self.rowSignature = rowSignature
        self:rebuildList(rows)
    end

    local status = self:buildStatus()
    if status ~= self.statusText then
        self.statusText = status
        self.statusFit = nil
    end
    if self.pauseButton then
        self.pauseButton.title = VHSQueue.isPaused()
            and T("IGUI_VHSQueue_ControlResume", "Resume")
            or T("IGUI_VHSQueue_ControlPause", "Pause")
    end
    if self.tick and self.tick:isSelected(1) ~= (VHSQueue.autoPause == true) then
        self.tick:setSelected(1, VHSQueue.autoPause == true)
    end
end

function VHSQueueControlPanel:prerender()
    ISCollapsableWindow.prerender(self)
    if not self.isCollapsed then self:refresh(false) end
end

function VHSQueueControlPanel:render()
    ISCollapsableWindow.render(self)
    if self.isCollapsed then return end
    local y = self.tabTop + fontHeight() + 6 + 1 + 4
    local maxWidth = self.width - PAD * 2
    if not self.statusFit or self.statusFitWidth ~= maxWidth then
        self.statusFitWidth = maxWidth
        self.statusFit = fitText(self.statusText or "", maxWidth)
    end
    self:drawText(self.statusFit, PAD, y, 0.95, 0.95, 0.95, 1, FONT)
end
