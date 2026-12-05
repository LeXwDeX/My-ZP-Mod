require "ISUI/ISButton"

VHSQueueControlPanel = ISPanel:derive("VHSQueueControlPanel")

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

local function currentId()
    if VHSQueue.currentTape then return itemId(VHSQueue.currentTape) end
    local remote = VHSQueue.remoteState
    return remote and remote.currentId and tostring(remote.currentId) or nil
end

local function currentName()
    if VHSQueue.currentTape then return itemName(VHSQueue.currentTape) end
    local remote = VHSQueue.remoteState
    return remote and remote.currentName or nil
end

function VHSQueueControlPanel:new(tv, player)
    local screenW = getCore():getScreenWidth()
    local screenH = getCore():getScreenHeight()
    local width = math.min(620, math.max(420, screenW - 40))
    local height = math.min(520, math.max(320, screenH - 40))
    local o = ISPanel:new(math.floor((screenW - width) / 2), math.floor((screenH - height) / 2), width, height)
    setmetatable(o, self)
    self.__index = self
    o.tv = tv
    o.player = player
    o.rows = {}
    o.page = 1
    o.pageSize = 1
    o.maxPage = 1
    o.lastRefresh = 0
    o.background = false
    o:initialise()
    o:instantiate()
    o:setWantMouseEvents(true)
    o:setAlwaysOnTop(true)
    o:addToUIManager()
    o:bringToTop()
    o:createButtons()
    return o
end

function VHSQueueControlPanel:createButtons()
    local fh = fontHeight()
    local buttonHeight = fh + 8
    local y = self:getHeight() - PAD - buttonHeight
    local buttonWidth = math.floor((self:getWidth() - PAD * 5) / 4)
    if buttonWidth < 88 then buttonWidth = 88 end
    local x = PAD

    local function button(label, callback)
        local b = ISButton:new(x, y, buttonWidth, buttonHeight, label, self, callback)
        b:initialise()
        b:instantiate()
        b:setDisplayBackground(true)
        b:setBackgroundRGBA(0.12, 0.16, 0.20, 0.95)
        b:setBackgroundColorMouseOverRGBA(0.26, 0.38, 0.48, 1)
        b:setBorderRGBA(0.52, 0.70, 0.80, 1)
        b:setFont(UIFont.Small)
        b:setEnable(true)
        self:addChild(b)
        x = x + buttonWidth + PAD
        return b
    end

    self.previousButton = button(T("IGUI_VHSQueue_ControlPrevious", "上一曲"), self.onPrevious)
    self.pauseButton = button(T("IGUI_VHSQueue_ControlPause", "暂停"), self.onPause)
    self.nextButton = button(T("IGUI_VHSQueue_ControlNext", "下一曲"), self.onNext)
    self.closeButton = button(T("IGUI_VHSQueue_ControlClose", "关闭"), self.onClose)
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

function VHSQueueControlPanel:onClose()
    VHSQueueControlPanel.instance = nil
    self:setVisible(false)
    self:removeFromUIManager()
end

function VHSQueueControlPanel:refresh()
    local now = getTimestampMs()
    if now - self.lastRefresh < REFRESH_MS then return end
    self.lastRefresh = now

    local rows = {}
    local seen = {}
    local active = VHSQueue.isActive()
    local activeId = currentId()
    local nextId = nil
    if VHSQueue.queue and VHSQueue.queue[1] then nextId = itemId(VHSQueue.queue[1]) end

    local function add(item, isCurrent)
        if not item and not isCurrent then return end
        local id = itemId(item)
        if id and seen[id] then return end
        if id then seen[id] = true end
        local kind = item and VHSQueueShared.mediaKind(item) or "other"
        local name = item and itemName(item) or currentName() or "VHS"
        local watched = item and VHSQueueShared.playerFinishedVHS(self.player, item) == true
        rows[#rows + 1] = {
            name = name,
            kind = kind,
            watched = watched,
            current = isCurrent == true,
            next = id ~= nil and nextId ~= nil and id == nextId,
        }
    end

    if active and activeId then
        if VHSQueue.currentTape then
            add(VHSQueue.currentTape, true)
        else
            local remote = VHSQueue.remoteState
            rows[#rows + 1] = {
                name = (remote and remote.currentName) or currentName() or "VHS",
                kind = (remote and remote.category) or "other",
                current = true,
                watched = false,
                next = false,
            }
        end
    end

    local storage = VHSQueue.selectedStorage or (self.tv and VHSQueueShared.linkedStorage(self.tv))
    local container = storage and VHSQueueShared.containerOf(storage)
    if container then
        for _, item in ipairs(VHSQueueShared.inventoryItems(container)) do
            if isVHS(item) then add(item, false) end
        end
    end

    if #rows == 0 then
        rows[#rows + 1] = {
            name = T("IGUI_VHSQueue_ControlNoTapes", "没有可显示的录像带"),
            kind = "other",
            watched = false,
            current = false,
            next = false,
        }
    end

    self.rows = rows
    self:updateButtons()
end

function VHSQueueControlPanel:updateButtons()
    local paused = VHSQueue.isPaused()
    -- The buttons are intentionally kept enabled: ISButton's disabled palette
    -- is almost black on this translucent panel. The action handlers validate
    -- whether an action is currently possible and provide feedback.
    if self.pauseButton then
        self.pauseButton.title = paused
            and T("IGUI_VHSQueue_ControlResume", "继续")
            or T("IGUI_VHSQueue_ControlPause", "暂停")
    end
end

function VHSQueueControlPanel:headerHeight()
    return fontHeight() + 12
end

function VHSQueueControlPanel:footerHeight()
    return fontHeight() + 8 + PAD * 2
end

function VHSQueueControlPanel:bodyRect()
    return PAD, self:headerHeight(), self:getWidth() - PAD * 2,
        self:getHeight() - self:headerHeight() - self:footerHeight()
end

function VHSQueueControlPanel:layoutPages()
    local fh = fontHeight()
    local _, _, _, bodyH = self:bodyRect()
    self.pageSize = math.max(1, math.floor(bodyH / (fh + 1)))
    self.maxPage = math.max(1, math.ceil(#self.rows / self.pageSize))
    if self.page > self.maxPage then self.page = self.maxPage end
    if self.page < 1 then self.page = 1 end
end

function VHSQueueControlPanel:prerender()
    self:drawRect(0, 0, self:getWidth(), self:getHeight(), 0.90, 0.055, 0.06, 0.07)
    self:drawRectBorder(0, 0, self:getWidth(), self:getHeight(), 0.7, 0.42, 0.44, 0.46)
    local footerTop = self:getHeight() - self:footerHeight()
    self:drawRect(0, footerTop, self:getWidth(), self:footerHeight(), 0.72, 0.035, 0.045, 0.055)
    self:drawRect(PAD, footerTop, self:getWidth() - PAD * 2, 1, 0.55, 0.52, 0.58, 0.62)
end

function VHSQueueControlPanel:render()
    self:refresh()
    self:layoutPages()

    local fh = fontHeight()
    local title = T("IGUI_VHSQueue_ControlTitle", "VHS 批量播放控制台")
    local category = VHSQueue.queueCategory
    if category then
        title = title .. "  " .. VHSQueueShared.mediaKindLabel(category)
    end

    local pageText = tostring(self.page) .. "/" .. tostring(self.maxPage)
    local pageWidth = getTextManager():MeasureStringX(FONT, pageText)
    local arrowW, arrowGap = 18, 6
    local pageTextX, prevX, nextX
    if self.maxPage > 1 then
        nextX = self:getWidth() - PAD - arrowW
        pageTextX = nextX - arrowGap - pageWidth
        prevX = pageTextX - arrowGap - arrowW
    else
        pageTextX = self:getWidth() - PAD - pageWidth
    end
    local titleMax = (prevX or pageTextX) - PAD - 8
    self:drawText(fitText(title, math.max(100, titleMax)), PAD, PAD - 2, 0.95, 0.95, 0.95, 1, FONT)
    self:drawText(pageText, pageTextX, PAD - 2, 0.78, 0.78, 0.78, 1, FONT)
    self.prevRect = nil
    self.nextRect = nil
    if self.maxPage > 1 then
        local arrowY = PAD - 2
        self.prevRect = { x = prevX, y = arrowY, w = arrowW, h = fh }
        self.nextRect = { x = nextX, y = arrowY, w = arrowW, h = fh }
        self:drawText("<", prevX + 4, arrowY, 0.85, 0.85, 0.85, 1, FONT)
        self:drawText(">", nextX + 4, arrowY, 0.85, 0.85, 0.85, 1, FONT)
    end

    local _, bodyY, bodyW, bodyH = self:bodyRect()
    self:drawRect(PAD, bodyY - 2, bodyW, 1, 0.35, 0.6, 0.62, 0.65)
    local rowHeight = fh + 1
    local first = (self.page - 1) * self.pageSize + 1
    local last = math.min(#self.rows, first + self.pageSize - 1)
    local y = bodyY + 4
    for index = first, last do
        local row = self.rows[index]
        local tag = VHSQueueShared.mediaKindLabel(row.kind)
        local prefix = ""
        if row.current then prefix = "> " elseif row.next then prefix = "+ " else prefix = "  " end
        local text = prefix .. tag .. " " .. row.name
        local r, g, b = 0.9, 0.9, 0.9
        if row.current then
            r, g, b = 1.0, 0.78, 0.30
        elseif row.next then
            r, g, b = 0.55, 1.0, 0.55
        elseif row.watched then
            r, g, b = 0.5, 0.5, 0.5
        elseif row.kind == VHSQueueShared.MEDIA_KIND_OTHER then
            r, g, b = 0.62, 0.62, 0.62
        end
        self:drawText(fitText(text, bodyW), PAD, y, r, g, b, 1, FONT)
        y = y + rowHeight
    end
end

function VHSQueueControlPanel:onMouseDown(x, y)
    if self.prevRect and x >= self.prevRect.x and x <= self.prevRect.x + self.prevRect.w
        and y >= self.prevRect.y and y <= self.prevRect.y + self.prevRect.h then
        if self.page > 1 then self.page = self.page - 1 end
        return true
    end
    if self.nextRect and x >= self.nextRect.x and x <= self.nextRect.x + self.nextRect.w
        and y >= self.nextRect.y and y <= self.nextRect.y + self.nextRect.h then
        if self.page < self.maxPage then self.page = self.page + 1 end
        return true
    end
    return false
end

function VHSQueueControlPanel:onMouseWheel(del)
    if not self.maxPage or self.maxPage <= 1 then return false end
    if del and del ~= 0 then
        -- The old mapping used page - del, which reversed the wheel
        -- direction in game. Use the inverse so the visible scroll direction
        -- matches the page movement.
        local step = del > 0 and 1 or -1
        self.page = self.page + step
        if self.page < 1 then self.page = 1 end
        if self.page > self.maxPage then self.page = self.maxPage end
        return true
    end
    return false
end

function VHSQueueControlPanel:close()
    self:onClose()
end