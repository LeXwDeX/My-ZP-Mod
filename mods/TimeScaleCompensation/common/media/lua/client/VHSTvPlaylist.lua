require "ISUI/ISPanel"

-- Right-side playback list for the vanilla TV window. The panel is only shown
-- for a television whose VHS Queue station marker is installed; it reads the
-- live batch queue plus the linked storage container and keeps watched tapes
-- at the bottom, with the next unwatched tape at the top.

VHSTvPlaylistPanel = ISPanel:derive("VHSTvPlaylistPanel")

local FONT = UIFont.Small
local PANEL_WIDTH = 190

local function fontHeight()
    return getTextManager():getFontHeight(FONT)
end

local function T(key, fallback)
    local value = getText(key)
    if not value or value == "" or value == key then return fallback end
    return value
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

local function tapeName(item)
    local ok, name = pcall(function() return item:getName() end)
    if ok and type(name) == "string" and name ~= "" then return name end
    return "VHS"
end

local function isVHSTape(item)
    if not item or not VHSQueueShared or not VHSQueueShared.isVHS then return false end
    local ok, value = pcall(VHSQueueShared.isVHS, item)
    return ok and value == true
end

local function storageTapes(tv, player)
    if not VHSQueueShared then return {}, {} end
    local storage = VHSQueueShared.linkedStorage(tv)
    local container = storage and VHSQueueShared.containerOf(storage)
    if not container then return {}, {} end
    local items = VHSQueueShared.inventoryItems(container)
    local unwatched, watched = {}, {}
    for _, item in ipairs(items) do
        if isVHSTape(item) then
            local ok, finished = pcall(VHSQueueShared.playerFinishedVHS, player, item)
            if ok and finished == true then
                watched[#watched + 1] = item
            else
                unwatched[#unwatched + 1] = item
            end
        end
    end
    return unwatched, watched
end

function VHSTvPlaylistPanel:new(window)
    local o = ISPanel:new(0, 0, PANEL_WIDTH, 300)
    setmetatable(o, self)
    self.__index = self
    o.window = window
    o.rows = {}
    o.lastRefresh = 0
    o.background = false
    return o
end

function VHSTvPlaylistPanel:refresh()
    local now = getTimestampMs()
    if now - self.lastRefresh < 500 then return end
    self.lastRefresh = now

    local rows = {}
    local tv = self.window and self.window.device
    local queue = (VHSQueue and VHSQueue.queue) or {}
    local current = VHSQueue and VHSQueue.currentTape or nil
    local unwatched, watched = storageTapes(tv, self.window and self.window.player)

    local seen = {}
    local function add(text, r, g, b)
        rows[#rows + 1] = { text = text, r = r, g = g, b = b }
    end

    if #queue > 0 then
        for index, item in ipairs(queue) do
            if item then
                local name = tapeName(item)
                if not seen[name] then
                    seen[name] = true
                    if index == 1 then
                        add("> " .. name, 0.55, 1.0, 0.55)
                    else
                        add("  " .. name, 0.9, 0.9, 0.9)
                    end
                end
            end
        end
    else
        for index, item in ipairs(unwatched) do
            local name = tapeName(item)
            if not seen[name] then
                seen[name] = true
                if index == 1 then
                    add("> " .. name, 0.55, 1.0, 0.55)
                else
                    add("  " .. name, 0.9, 0.9, 0.9)
                end
            end
        end
    end

    if current then
        local name = tapeName(current)
        if not seen[name] then
            seen[name] = true
            add("* " .. T("VHSQueue_PlaylistPlaying", "正在播放") .. ": " .. name, 1.0, 0.78, 0.3)
        end
    end

    if #watched > 0 then
        rows[#rows + 1] = { text = " ", r = 0.5, g = 0.5, b = 0.5 }
        add(T("VHSQueue_PlaylistPlayed", "已播放"), 0.55, 0.55, 0.55)
        local playedNames = {}
        for _, item in ipairs(watched) do
            local name = tapeName(item)
            if not playedNames[name] then
                playedNames[name] = true
                add("- " .. name, 0.5, 0.5, 0.5)
            end
        end
    end

    if #rows == 0 then
        add(T("VHSQueue_PlaylistEmpty", "暂无录像带"), 0.6, 0.6, 0.6)
    end
    self.rows = rows
end

function VHSTvPlaylistPanel:render()
    self:refresh()
    local fh = fontHeight()
    local maxWidth = self.width - 16
    self:drawRect(0, 0, self.width, self.height, 0.82, 0.07, 0.07, 0.07)
    self:drawRectBorder(0, 0, self.width, self.height, 0.55, 0.45, 0.45, 0.45)

    local y = 6
    self:drawText(T("VHSQueue_PlaylistTitle", "PLAYBACK LIST"), 8, y, 0.85, 0.85, 0.85, 1, FONT)
    y = y + fh + 2
    self:drawRect(8, y, self.width - 16, 1, 0.45, 0.5, 0.5, 0.5)
    y = y + 4

    for _, row in ipairs(self.rows) do
        if y + fh > self.height - 6 then break end
        self:drawText(fitText(row.text, maxWidth), 8, y, row.r or 0.9, row.g or 0.9, row.b or 0.9, 1, FONT)
        y = y + fh + 1
    end
end

local function installVhsPlaylist()
    if not ISRadioWindow or ISRadioWindow.vhsPlaylistInstalled then return end
    ISRadioWindow.vhsPlaylistInstalled = true

    local originalCreateChildren = ISRadioWindow.createChildren
    function ISRadioWindow:createChildren()
        originalCreateChildren(self)
        self.vhsPlaylistPanel = VHSTvPlaylistPanel:new(self)
        self.vhsPlaylistPanel:setVisible(false)
        self:addChild(self.vhsPlaylistPanel)
    end

    local originalPrerender = ISRadioWindow.prerender
    function ISRadioWindow:prerender()
        originalPrerender(self)
        local panel = self.vhsPlaylistPanel
        if not panel then return end

        local installed = false
        if self.deviceType == "IsoObject" and self.device and self.device.getModData then
            local ok, data = pcall(function() return self.device:getModData() end)
            installed = ok and data and data.vhsQueueInstalled == true
        end
        if not installed then
            panel:setVisible(false)
            if self.vhsBaseWidth then
                self:setWidth(self.vhsBaseWidth)
                self.vhsBaseWidth = nil
            end
            return
        end

        if not self.vhsBaseWidth then self.vhsBaseWidth = self:getWidth() end
        self:setWidth(self.vhsBaseWidth + PANEL_WIDTH)
        panel:setX(self.vhsBaseWidth)
        panel:setY(self:titleBarHeight())
        panel:setWidth(PANEL_WIDTH)
        panel:setHeight(self:getHeight() - self:titleBarHeight())
        panel:setVisible(true)
    end
end

Events.OnGameStart.Add(installVhsPlaylist)