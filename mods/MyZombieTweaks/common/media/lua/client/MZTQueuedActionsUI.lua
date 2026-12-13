-- MyZombieTweaks: Queued Actions (workshop 3849813213, mod id QueuedActions) queue panel fix.
-- Upstream panel problems fixed here without editing the workshop files:
-- 1) fixed 260 px width: long (Chinese) row labels were cut off -> the width follows the longest row, with a cap;
-- 2) byte-wise "..." truncation could cut a multi-byte character in half -> truncate on UTF-8 character borders;
-- 3) fixed 20 px rows / 26 px header ignored the font height -> metrics come from the font; the frame and the
--    background are drawn with the height computed in the same frame;
-- 4) "Clear" button position/size were fixed numbers -> sized from its text and laid out inside the header;
-- 5) "x" click zone was 30 px wide -> a full-height slot at the right edge of each row;
-- 6) fixed English texts (Queue (n), Clear, +N more, Walk, Get up, Build X ...) -> translated through getText.
-- Chinese text lives in Translate/CN/IG_UI.json (IGUI_MZT_QA_*); no Chinese in this file.
-- The patch only touches the panel class and QueuedActions.describeAction; it does nothing when the
-- QueuedActions mod is not loaded, and backs off (leaves the upstream panel untouched) if its API changed.

if isServer and isServer() then
    return
end

local M = _G.MZTQueuedActionsUI or {}
_G.MZTQueuedActionsUI = M
M.VERSION = (_G.MZTCombatTuning and _G.MZTCombatTuning.VERSION) or "unknown"

local floor, max, min = math.floor, math.max, math.min

local PAD = 8
local GAP = 8
local MIN_W = 200
local MAX_W = 480
local MAX_SCREEN_FRAC = 0.45
local CACHE_MAX = 400
local RETRY_FRAMES = 300

-- ---------------------------------------------------------------------------
-- text helpers
-- ---------------------------------------------------------------------------
local function tr(key, fallback, arg)
    local text
    if arg ~= nil then
        text = getText(key, arg)
    else
        text = getText(key)
    end
    if text == nil or text == key then
        text = fallback
        if arg ~= nil then
            text = text:gsub("%%1", function()
                return tostring(arg)
            end)
        end
    end
    return text
end

local measureCache, measureCount = {}, 0
local function measure(font, text)
    local key = tostring(font) .. "|" .. getTextManager():getFontHeight(font) .. "|" .. text
    local width = measureCache[key]
    if width == nil then
        if measureCount >= CACHE_MAX then
            measureCache, measureCount = {}, 0
        end
        width = getTextManager():MeasureStringX(font, text)
        measureCache[key] = width
        measureCount = measureCount + 1
    end
    return width
end

-- Removes the last UTF-8 character (not the last byte).
local function dropLastChar(text)
    local i = #text
    while i > 1 do
        local b = text:byte(i)
        if b < 0x80 or b >= 0xC0 then
            break
        end
        i = i - 1
    end
    return text:sub(1, i - 1)
end

local fitCache, fitCount = {}, 0
local function fit(font, text, width)
    if measure(font, text) <= width then
        return text
    end
    local key = tostring(width) .. "|" .. getTextManager():getFontHeight(font) .. "|" .. text
    local hit = fitCache[key]
    if hit then
        return hit
    end
    local cut = text
    while #cut > 0 and measure(font, cut .. "...") > width do
        cut = dropLastChar(cut)
    end
    cut = cut .. "..."
    if fitCount >= CACHE_MAX then
        fitCache, fitCount = {}, 0
    end
    fitCache[key] = cut
    fitCount = fitCount + 1
    return cut
end
M.fit = fit
M.dropLastChar = dropLastChar

-- ---------------------------------------------------------------------------
-- fixed English labels produced by QueuedActions.describeAction
-- ---------------------------------------------------------------------------
local EXACT = {
    ["Walk"] = { "IGUI_MZT_QA_Walk", "Walk" },
    ["Get up"] = { "IGUI_MZT_QA_GetUp", "Get up" },
    ["Sit on ground"] = { "IGUI_MZT_QA_SitGround", "Sit on ground" },
    ["Sit and rest"] = { "IGUI_MZT_QA_SitRest", "Sit and rest" },
    ["Climb down ladder"] = { "IGUI_MZT_QA_LadderDown", "Climb down ladder" },
    ["Climb up ladder"] = { "IGUI_MZT_QA_LadderUp", "Climb up ladder" },
    ["Open or close door"] = { "IGUI_MZT_QA_Door", "Open or close door" },
}
local PREFIX = {
    { "Build ", "IGUI_MZT_QA_Build", "Build %1" },
    { "Read ", "IGUI_MZT_QA_Read", "Read %1" },
    { "Eat ", "IGUI_MZT_QA_Eat", "Eat %1" },
    { "Move ", "IGUI_MZT_QA_Move", "Move %1" },
}

local locCache, locCount = {}, 0
-- labelOnly: the text is a label upstream built from a menu choice ("Build > Floor"); only the fixed
-- English labels are translated there, never the "Build <name>" style prefixes.
local function localize(text, labelOnly)
    if type(text) ~= "string" then
        return text
    end
    local cacheKey = labelOnly and ("L|" .. text) or text
    local hit = locCache[cacheKey]
    if hit ~= nil then
        return hit
    end
    local out = text
    local exact = EXACT[text]
    if exact then
        out = tr(exact[1], exact[2])
    elseif not labelOnly then
        for i = 1, #PREFIX do
            local p = PREFIX[i]
            if #text > #p[1] and text:sub(1, #p[1]) == p[1] then
                out = tr(p[2], p[3], text:sub(#p[1] + 1))
                break
            end
        end
    end
    if locCount >= CACHE_MAX then
        locCache, locCount = {}, 0
    end
    locCache[cacheKey] = out
    locCount = locCount + 1
    return out
end
M.localize = localize

-- every translation key this patch reads (the regression test checks them against the CN / EN JSON files)
M.KEYS = { "IGUI_MZT_QA_Queue", "IGUI_MZT_QA_Clear", "IGUI_MZT_QA_More" }
for _, entry in pairs(EXACT) do
    M.KEYS[#M.KEYS + 1] = entry[1]
end
for i = 1, #PREFIX do
    M.KEYS[#M.KEYS + 1] = PREFIX[i][2]
end

-- ---------------------------------------------------------------------------
-- layout budget (all numbers come from the font; nothing is a fixed pixel size)
--   rowH    = fontH + 4            btnH    = fontH + 4        headerH = btnH + 6
--   xSlot   = max(24, width("x") + 16)
--   width   = clamp(max(header need, longest row need, "more" need), MIN_W, min(MAX_W, 45% of screen))
--             header need = PAD + title + GAP + btnW + PAD; row need = PAD + label + GAP + xSlot
--   height  = headerH + shown * rowH + (more line ? rowH : 0) + 4
-- ---------------------------------------------------------------------------
local function computeLayout(panel, QA, rows)
    local font = UIFont.Small
    local fh = getTextManager():getFontHeight(font)
    local rowH = fh + 4
    local btnH = fh + 4
    local headerH = btnH + 6

    local title = tr("IGUI_MZT_QA_Queue", "Queue (%1)", tostring(#rows))
    local clearText = tr("IGUI_MZT_QA_Clear", "Clear")
    local btnW = measure(font, clearText) + 16
    local xSlot = max(24, measure(font, "x") + 16)

    local shown = min(#rows, QA.maxRows or 10)
    local extra = #rows > shown and 1 or 0
    local moreText = extra > 0 and tr("IGUI_MZT_QA_More", "+%1 more", tostring(#rows - shown)) or nil

    local need = PAD + measure(font, title) + GAP + btnW + PAD
    for i = 1, shown do
        local label = (i == 1 and "> " or "") .. tostring(rows[i].label)
        need = max(need, PAD + measure(font, label) + GAP + xSlot)
    end
    if moreText then
        need = max(need, PAD + measure(font, moreText) + PAD)
    end

    local screenW = getCore():getScreenWidth()
    local maxW = max(MIN_W, min(MAX_W, floor(screenW * MAX_SCREEN_FRAC)))
    local width = min(maxW, max(MIN_W, need))

    -- grow-only while the queue stays visible, so the panel does not jump as rows finish
    local frame = QA.frame or 0
    if (panel.mztSeen or -100) < frame - 3 then
        panel.mztW = nil
    end
    panel.mztSeen = frame
    width = max(width, min(panel.mztW or 0, maxW))
    panel.mztW = width

    return {
        font = font,
        fh = fh,
        rowH = rowH,
        btnH = btnH,
        btnW = btnW,
        headerH = headerH,
        xSlot = xSlot,
        shown = shown,
        extra = extra,
        width = width,
        height = headerH + shown * rowH + (extra > 0 and rowH or 0) + 4,
        labelW = width - PAD - GAP - xSlot,
        title = title,
        clearText = clearText,
        moreText = moreText,
    }
end
M.computeLayout = computeLayout

local function applyGeometry(panel, L)
    if panel.width ~= L.width then
        panel:setWidth(L.width)
    end
    if panel.height ~= L.height then
        panel:setHeight(L.height)
    end
    local btn = panel.clearButton
    if btn then
        if btn.title ~= L.clearText then
            btn:setTitle(L.clearText)
        end
        if btn.width ~= L.btnW then
            btn:setWidth(L.btnW)
        end
        if btn.height ~= L.btnH then
            btn:setHeight(L.btnH)
        end
        local bx = L.width - PAD - L.btnW
        local by = floor((L.headerH - L.btnH) / 2)
        if btn.x ~= bx then
            btn:setX(bx)
        end
        if btn.y ~= by then
            btn:setY(by)
        end
    end
    if not panel.moving then
        local screenW = getCore():getScreenWidth()
        if panel:getX() + L.width > screenW then
            panel:setX(max(0, screenW - L.width))
        end
    end
end

-- ---------------------------------------------------------------------------
-- replacement panel methods
-- ---------------------------------------------------------------------------
local function panelPrerender(self)
    local QA = _G.QueuedActions
    local player = getSpecificPlayer(self.playerNum)
    if player and QA.highlightBuilds then
        QA.highlightBuilds(self.playerNum, player)
    end
    local rows = QA.groupRows(QA.allPending(player))
    self.rows = rows
    if #rows == 0 then
        self.mztL = nil
        self.mztW = nil
        return
    end

    local L = computeLayout(self, QA, rows)
    self.mztL = L
    applyGeometry(self, L)

    local font, fh = L.font, L.fh
    local width, height = L.width, L.height
    local bg, bd = self.backgroundColor, self.borderColor
    self:drawRectStatic(0, 0, width, height, bg.a, bg.r, bg.g, bg.b)
    self:drawRectBorderStatic(0, 0, width, height, bd.a, bd.r, bd.g, bd.b)
    self:drawRectStatic(1, L.headerH - 1, width - 2, 1, 0.35, 0.8, 0.8, 0.8)
    self:drawText(L.title, PAD, floor((L.headerH - fh) / 2), 1, 1, 1, 1, font)

    local textDy = floor((L.rowH - fh) / 2)
    for i = 1, L.shown do
        local y = L.headerH + (i - 1) * L.rowH + textDy
        local current = i == 1
        local label = fit(font, (current and "> " or "") .. tostring(rows[i].label), L.labelW)
        local c = current and 1 or 0.85
        self:drawText(label, PAD, y, c, c, current and 0.6 or c, 1, font)
        if not current then
            self:drawTextCentre("x", width - floor(L.xSlot / 2), y, 1, 0.45, 0.4, 1, font)
        end
    end
    if L.moreText then
        self:drawText(L.moreText, PAD, L.headerH + L.shown * L.rowH + textDy, 0.7, 0.7, 0.7, 1, font)
    end
end

local function panelMouseDown(self, x, y)
    local QA = _G.QueuedActions
    local L = self.mztL
    if L and y >= L.headerH and x >= self.width - L.xSlot then
        local index = floor((y - L.headerH) / L.rowH) + 1
        if index > 1 and index <= min(#self.rows, L.shown) then
            QA.removeRow(getSpecificPlayer(self.playerNum), self.rows[index])
            return true
        end
    end
    -- not on an x slot: only dragging. The upstream handler is not called, it would run its own
    -- delete test with the old fixed geometry and could remove the wrong row.
    ISPanel.onMouseDown(self, x, y)
    return true
end

-- ---------------------------------------------------------------------------
-- install
-- ---------------------------------------------------------------------------
local function firstPanel(QA)
    if type(QA.panels) ~= "table" then
        return nil
    end
    for _, panel in pairs(QA.panels) do
        return panel
    end
    return nil
end

local function install()
    if M.installed then
        return true
    end
    local QA = _G.QueuedActions
    if type(QA) ~= "table" then
        return false
    end
    local sample = firstPanel(QA)
    if not sample then
        return false
    end

    local class = getmetatable(sample)
    local ok = type(class) == "table"
        and class.Type == "QueuedActionsPanel"
        and type(class.prerender) == "function"
        and type(class.onMouseDown) == "function"
        and type(ISPanel) == "table"
        and type(ISPanel.onMouseDown) == "function"
        and type(QA.groupRows) == "function"
        and type(QA.allPending) == "function"
        and type(QA.removeRow) == "function"
        and type(QA.describeAction) == "function"
    M.installed = true
    if not ok then
        M.incompatible = true
        print("[MyZombieTweaks:QueuedActionsUI] QueuedActions API changed, panel patch skipped")
        return true
    end

    class.prerender = panelPrerender
    class.onMouseDown = panelMouseDown

    local originalDescribe = QA.describeAction
    QA.describeAction = function(action)
        local text = originalDescribe(action)
        return localize(text, action ~= nil and action._qaLabel ~= nil)
    end

    print("[MyZombieTweaks:QueuedActionsUI] queue panel patch active")
    return true
end
M.install = install

local retryLeft = 0
local function onTick()
    if M.installed or retryLeft <= 0 then
        if Events and Events.OnTick and Events.OnTick.Remove then
            Events.OnTick.Remove(onTick)
        end
        return
    end
    retryLeft = retryLeft - 1
    install()
end

local function onGameStart()
    if type(_G.QueuedActions) ~= "table" then
        return
    end
    if install() then
        return
    end
    retryLeft = RETRY_FRAMES
    Events.OnTick.Add(onTick)
end

if Events and Events.OnGameStart and Events.OnGameStart.Add then
    Events.OnGameStart.Add(onGameStart)
end

return M
