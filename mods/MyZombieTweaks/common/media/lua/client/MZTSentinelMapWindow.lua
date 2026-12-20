-- MyZombieTweaks: Junkyard Sentinel Turrets & Defense Systems (SentinelTurrets) "Base map" window (SNSMapWindow, upstream SNS_Map.lua),
-- font-aware layout.
-- Upstream places everything at fixed pixels drawn for a 16 px Small font: the seven top buttons are 24 px high, the help text and the
-- legend are one line at fixed offsets (the help text runs under the north arrow and into "no network", the legend leaves the window),
-- the bottom panel is 64 px high with two text lines 26 px apart and 24 px buttons on top of the second line.
-- Here the buttons, the canvas, the help text, the north arrow, the legend, the bottom panel and the hover box are placed from the real
-- font height and the real text widths: the toolbar and the legend wrap to more rows, the help text wraps, the panel grows.
-- The things drawn from the map data every frame (grid, networks, buildings, names, zombies, selection) are upstream's own methods and
-- are not replaced; only their font related positions (title boxes, labels, used rectangles) are. Methods copied to SNTBasePanel by
-- upstream (drawNames, drawInfo, drawBuildings ...) are NOT touched here: only SNSMapWindow.new / createChildren / prerender / render.
-- Chinese text lives in upstream's translation files; no Chinese in this file.

if isServer and isServer() then
    return
end

local FIX_VERSION = "0.3.36"

local M = _G.MZTSentinelMapWindow or {}
_G.MZTSentinelMapWindow = M
M.VERSION = FIX_VERSION

local floor, ceil, max, min, sqrt, abs = math.floor, math.ceil, math.max, math.min, math.sqrt, math.abs

local DESIGN_FONT = 16
local BASE_CTL_H = 24
local BASE_MIN_W = 640
local TOP_PAD_MIN, TOP_GAP, ROW_GAP = 18, 6, 6
local BTN_GAP, BTN_MIN_W = 8, 120
local PANEL_PAD, PANEL_BOTTOM, CANVAS_GAP = 8, 10, 10
local TEXT_X = 26
local SEP = "  -  "
local COMPASS_MARGIN = 6
local HELP_MAX_LINES = 3
local WRAP_CACHE_MAX = 200

local FONT = UIFont.Small
local FONT_M = UIFont.Medium

-- upstream colours (SNS_Map.lua)
local BLUE, RED, YEL, GREEN = { 0.35, 0.67, 1.0 }, { 1, 0.35, 0.3 }, { 1, 0.8, 0.25 }, { 0.45, 0.9, 0.45 }
local WOOD, GATEC, ATTACK = { 0.72, 0.5, 0.28 }, { 1.0, 0.62, 0.2 }, { 1.0, 0.15, 0.1 }
local DIRS = { "E", "SE", "S", "SW", "W", "NW", "N", "NE" }

-- the seven top buttons: field, titles the button can show (it is as wide as the widest), argument of the title
local TOP_SPECS = {
    { "bFit", { "IGUI_SNS_EdFit" } },
    { "bView", { "IGUI_SNS_ViewGame", "IGUI_SNS_ViewMap" } },
    { "bMe", { "IGUI_SNS_MapCenterMe" } },
    { "bBuild", { "IGUI_SNS_MapBuildOn", "IGUI_SNS_MapBuildOff" } },
    { "bLayers", { "IGUI_SNS_MapLayers" } },
    { "bRange", { "IGUI_SNS_MapRangeOff", "IGUI_SNS_MapRangeOn" } },
    { "bDamaged", { "IGUI_SNS_MapProblems" }, 888 },
}
local LEGEND = {
    { BLUE, "IGUI_SNS_EdLegLine" }, { { 1, 0.25, 0.2 }, "IGUI_SNS_MapLegCrossed" }, { { 0.78, 0.63, 1.0 }, "IGUI_SNS_MapLegBridge" },
    { RED, "IGUI_SNS_MapLegLampAlarm" }, { YEL, "IGUI_SNS_MapLegLampVia" }, { { 0.31, 0.86, 1.0 }, "IGUI_SNS_MapYou" },
    { WOOD, "IGUI_SNS_MapLegFence" }, { GATEC, "IGUI_SNS_MapLegGate" }, { { 0.4, 0.9, 0.5 }, "IGUI_SNS_MapLegTurret" },
    { ATTACK, "IGUI_SNS_MapLegAttack" },
}
-- controls the layout moves; upstream's own positions are kept to go back to them
local BOTTOM_FIELDS = { "bEdit", "bShow", "bMembers", "bClose" }
local REQUIRED = { "new", "createChildren", "prerender", "render", "updateBldButtons", "selected", "selectedBuilding", "statusOf",
                   "hitAt", "buildingAt", "drawGrid", "drawBuildings", "drawSelection", "drawNames", "attackCount", "problemList",
                   "syncMode", "viewMode", "toScreen", "inCanvas", "fit" }

local function T(k, ...)
    return getText(k, ...)
end

local function measure(font, text)
    return getTextManager():MeasureStringX(font, text)
end

-- ---------------------------------------------------------------------------
-- text helpers
-- ---------------------------------------------------------------------------
local function fit(font, text, w)
    text = tostring(text or "")
    if measure(font, text) <= w then
        return text
    end
    while #text > 1 and measure(font, text .. "..") > w do
        text = text:sub(1, #text - 1)
    end
    return text .. ".."
end

local noStart = nil
local function noStartSet()
    if noStart then
        return noStart
    end
    noStart = {}
    local list = T("IGUI_MZT_SNT_NoLineStart")
    if type(list) == "string" and list ~= "IGUI_MZT_SNT_NoLineStart" then
        for i = 1, #list do
            noStart[list:sub(i, i)] = true
        end
    end
    return noStart
end

-- units: an ASCII word stays whole, every other character (CJK) is its own unit
local function splitUnits(text)
    local units = {}
    local word, spaceBefore = nil, false
    local function flush()
        if word then
            units[#units + 1] = { s = word, sp = spaceBefore }
            word, spaceBefore = nil, false
        end
    end
    for i = 1, #text do
        local c = text:sub(i, i)
        if c:find("^%s") then
            flush()
            spaceBefore = true
        elseif c:find("^[%w%p]") then
            word = (word or "") .. c
        else
            flush()
            units[#units + 1] = { s = c, sp = spaceBefore }
            spaceBefore = false
        end
    end
    flush()
    return units
end

local wrapCache, wrapCount = {}, 0
-- lines of text no wider than w (a fresh table every call)
local function wrapText(font, text, w)
    text = tostring(text or "")
    local key = tostring(font) .. "|" .. tostring(w) .. "|" .. text
    local hit = wrapCache[key]
    if not hit then
        local lines, cur = {}, ""
        local ns = noStartSet()
        for _, u in ipairs(splitUnits(text)) do
            local try = cur
            if cur ~= "" and u.sp then
                try = try .. " "
            end
            try = try .. u.s
            if cur ~= "" and measure(font, try) > w and not ns[u.s] then
                lines[#lines + 1] = cur
                cur = u.s
            else
                cur = try
            end
        end
        if cur ~= "" then
            lines[#lines + 1] = cur
        end
        if wrapCount >= WRAP_CACHE_MAX then
            wrapCache, wrapCount = {}, 0
        end
        wrapCache[key] = lines
        wrapCount = wrapCount + 1
        hit = lines
    end
    local out = {}
    for i = 1, #hit do
        out[i] = hit[i]
    end
    return out
end

local function join(list, from, sep)
    local s = ""
    for i = from, #list do
        s = s .. (i > from and sep or "") .. list[i]
    end
    return s
end

local function splitParts(text)
    local parts, from, i, n = {}, 1, 1, #text
    local sl = #SEP
    while i <= n - sl + 1 do
        if text:sub(i, i + sl - 1) == SEP then
            parts[#parts + 1] = text:sub(from, i - 1)
            i = i + sl
            from = i
        else
            i = i + 1
        end
    end
    parts[#parts + 1] = text:sub(from)
    return parts
end

-- one text in two rows: the first as wide as w1, the rest (cut with "..") w2; breaks only between the "  -  " parts
local function flow2(font, text, w1, w2)
    if measure(font, text) <= w1 then
        return text, nil
    end
    local parts = splitParts(text)
    local head, n = parts[1], 1
    if measure(font, head) > w1 then
        head = fit(font, head, w1)
    else
        while n < #parts and measure(font, head .. SEP .. parts[n + 1]) <= w1 do
            head = head .. SEP .. parts[n + 1]
            n = n + 1
        end
    end
    if n >= #parts and measure(font, head) <= w1 then
        return head, nil
    end
    local rest = join(parts, n + 1, SEP)
    if w2 < 3 * measure(font, "M") then
        return head, nil
    end
    return head, fit(font, rest, w2)
end

-- ---------------------------------------------------------------------------
-- copies of upstream's file-local helpers (SNS_Map.lua)
-- ---------------------------------------------------------------------------
local function me()
    return getSpecificPlayer(0)
end

local function dirText(dx, dy)
    local a = math.deg(math.atan2(dy, dx))
    local a2 = a + 22.5
    a2 = a2 - floor(a2 / 360) * 360
    return DIRS[floor(a2 / 45) + 1] or ""
end

local function visibleNets()
    local out = {}
    local p = me()
    local admin = p ~= nil and SNT.isAdmin(p)
    for _, n in ipairs(SNS.Client.getNets()) do
        if #n.posts > 0 and (admin or (n.o ~= nil and n.r ~= nil)) then
            out[#out + 1] = n
        end
    end
    return out
end

local function centerOf(n)
    local sx, sy = 0, 0
    for _, p in ipairs(n.posts) do
        sx = sx + p[1] + 0.5
        sy = sy + p[2] + 0.5
    end
    return sx / #n.posts, sy / #n.posts
end

local function line(self, x1, y1, x2, y2, r, g, b, a, thick, dash)
    local dx, dy = x2 - x1, y2 - y1
    local len = sqrt(dx * dx + dy * dy)
    local steps = min(500, max(1, floor(len / 2)))
    thick = thick or 2
    for i = 0, steps do
        if not dash or (i % 6) < 3 then
            local f = i / steps
            self:drawRect(x1 + dx * f - thick / 2, y1 + dy * f - thick / 2, thick, thick, a, r, g, b)
        end
    end
end

local function condCol(c, base)
    c = tonumber(c)
    if c and c < 30 then
        return { 1, 0.35, 0.3 }
    end
    if c and c < 70 then
        return { 1, 0.85, 0.3 }
    end
    return base
end

-- ---------------------------------------------------------------------------
-- layout (pure: numbers in, rectangles out)
-- m = { W, H, th, fS, fM, ctlH, rowH, topW = {7 widths}, btnW, slotVis = {4 booleans}, minBand,
--       cbox = { x0, y0, x1, y1 }, cLen, helpLines, helpMaxW, noneW, attackW, legendW = {10 widths} }
-- ---------------------------------------------------------------------------
function M.layout(m)
    local W, H, th, fS = m.W, m.H, m.th, m.fS
    local ctlH, rowH = m.ctlH, m.rowH
    local L = { W = W, H = H, fS = fS, fM = m.fM, top = {}, slots = {} }

    -- top buttons: in a row, wrapped when the window is narrow
    local availTop = max(40, W - 28)
    local x, y, rows = 0, 0, 1
    for i, w0 in ipairs(m.topW) do
        local w = min(w0, availTop)
        if x > 0 and x + w > availTop then
            x, y, rows = 0, y + ctlH + ROW_GAP, rows + 1
        end
        L.top[i] = { x = 14 + x, y = th + 8 + y, w = w, h = ctlH }
        x = x + w + TOP_GAP
    end
    L.topRows = rows
    L.cx, L.cy, L.cw = 14, th + 8 + rows * ctlH + (rows - 1) * ROW_GAP + 8, W - 28

    -- bottom panel: buttons in 4 slots, right-aligned (one row, or stacked when the row does not fit)
    local inner = max(40, W - 48)                       -- x = 26 .. W - 22, like upstream
    local bw = min(m.btnW, inner)
    local perRow = max(1, floor((inner + BTN_GAP) / (bw + BTN_GAP)))
    local nrows = ceil(4 / perRow)
    local right = W - 22
    local band = right - 4 * bw - 3 * BTN_GAP - 10 - TEXT_X
    local side = (nrows == 1) and band >= m.minBand
    local btnRel, panelH
    if side then
        btnRel = PANEL_PAD + rowH
        panelH = btnRel + ctlH + PANEL_BOTTOM
    else
        btnRel = PANEL_PAD + 2 * rowH + 4
        panelH = btnRel + nrows * ctlH + (nrows - 1) * ROW_GAP + PANEL_BOTTOM
    end
    local panelY = H - m.bottom - panelH
    L.side, L.panelY, L.panelH, L.panelX, L.panelW = side, panelY, panelH, 14, W - 28
    L.btnW = bw
    for s = 1, 4 do
        if side then
            L.slots[s] = { x = right - (5 - s) * bw - (4 - s) * BTN_GAP, y = panelY + btnRel, w = bw, h = ctlH }
        else
            local k = 4 - s
            local ridx, cidx = floor(k / perRow), k % perRow
            L.slots[s] = { x = right - cidx * (bw + BTN_GAP) - bw, y = panelY + btnRel + (nrows - 1 - ridx) * (ctlH + ROW_GAP),
                           w = bw, h = ctlH }
        end
    end
    L.t1 = { x = TEXT_X, y = panelY + PANEL_PAD, w = inner }
    if side then
        local left = right
        for s = 1, 4 do
            if m.slotVis[s] then
                left = L.slots[s].x
                break
            end
        end
        L.t2 = { x = TEXT_X, y = panelY + btnRel + floor((ctlH - fS) / 2), w = max(0, left - 10 - TEXT_X) }
    else
        L.t2 = { x = TEXT_X, y = panelY + PANEL_PAD + rowH, w = inner }
    end

    -- canvas
    L.ch = panelY - CANVAS_GAP - L.cy
    local cx, cy, cw, ch = L.cx, L.cy, L.cw, L.ch

    -- north arrow: top right; the box covers both view modes, so it does not move when the view is switched
    local cb = m.cbox
    local ox, oy = cx + cw - COMPASS_MARGIN - cb[3], cy + COMPASS_MARGIN - cb[2]
    L.compass = { ox = ox, oy = oy, len = m.cLen, labelW = m.labelW, x = ox + cb[1], y = oy + cb[2], w = cb[3] - cb[1],
                  h = cb[4] - cb[2] }
    L.scale = m.scale

    -- help text (wrapped, left of the arrow), then the "no network" row and the attack row
    local hs = fS + 2
    L.helpLines = m.helpLines
    L.help = { x = cx + 8, y = cy + 6, step = hs, n = #m.helpLines, w = m.helpMaxW }
    local helpBottom = cy + 6 + L.help.n * hs
    L.noneY = helpBottom + 4
    local rowW = max(m.noneW + 20, m.attackW) + 8
    if cx + 8 + rowW > L.compass.x - 4 then
        L.noneY = max(L.noneY, L.compass.y + L.compass.h + 4)
    end
    L.attackY = L.noneY + fS + 4
    local attackBottom = L.attackY + m.fM

    -- legend: from the bottom of the canvas upwards, as many rows as the width needs
    local markW = 20
    local availLeg = max(40, cw - 20)
    local items, lrows, lx, widestItem = {}, 1, 0, 0
    for i, tw in ipairs(m.legendW) do
        local itemW = markW + 6 + tw
        widestItem = max(widestItem, itemW)
        if lx > 0 and lx + itemW > availLeg then
            lrows, lx = lrows + 1, 0
        end
        items[i] = { row = lrows, x = lx, w = itemW }
        lx = lx + itemW + 14
    end
    local lstep = fS + 4
    local legendTop = cy + ch - fS - 4 - (lrows - 1) * lstep
    L.legend = { items = items, rows = lrows, top = legendTop, step = lstep, x = cx + 10, w = availLeg, markW = markW,
                 thick = max(3, floor(fS / 10)) }

    -- rectangles the building names keep off (upstream: four fixed boxes)
    L.used = {
        { cx, cy, m.helpMaxW + 16, helpBottom - cy + 4 },
        { cx, L.noneY - 2, max(m.noneW, m.attackW) + 24, attackBottom - L.noneY + 4 },
        { L.compass.x - 4, L.compass.y - 4, L.compass.w + 8, L.compass.h + 8 },
        { cx, legendTop - 2, cw, cy + ch - legendTop + 2 },
    }
    L.helpBottom, L.attackBottom = helpBottom, attackBottom

    -- smallest window this layout is clean in: the canvas holds the help, "no network", attack and legend rows one under the other
    local legendBlock = (lrows - 1) * lstep + fS + 4
    L.minCh = (attackBottom - cy) + 6 + legendBlock + 6
    L.minH = (L.cy + L.minCh) + CANVAS_GAP + panelH + m.bottom
    local widestTop = 0
    for _, w0 in ipairs(m.topW) do
        widestTop = max(widestTop, w0)
    end
    L.minW = max(m.baseMinW, widestTop + 28, m.btnW + 48, widestItem + 48, 4 * fS + 50 + (m.cbox[3] - m.cbox[1]), m.titleW + 60)
    return L
end

-- direction of north in the drawing (Client.northDir of upstream, with its own numbers as the fallback)
local function northDir(mode)
    local Client = SNS.Client
    if Client and Client.northDir then
        local ok, a, b = pcall(Client.northDir, mode)
        if ok and type(a) == "number" and type(b) == "number" then
            return a, b
        end
    end
    if mode == "map" then
        return 0, -1
    end
    return 0.8944, -0.4472
end

-- Client.drawNorth of upstream with the label placed from the real text size and the arrow scaled with the font
-- (upstream puts the label 7 px above the arrow tip, which is on the arrow itself once the font is taller than 16 px)
local function labelPos(du, dv, ex, ey, lw, fS)
    local off = (abs(du) * lw + abs(dv) * fS) / 2
    return ex + du * off - lw / 2, ey + dv * off - fS / 2
end

local function drawCompass(ui, ox, oy, len, mode, fS, labelW, scale)
    local du, dv = northDir(mode)
    local ex, ey = ox + du * len, oy + dv * len
    local dot = max(2, floor(2 * scale))
    local function seg(x1, y1, x2, y2)
        local dx, dy = x2 - x1, y2 - y1
        local steps = max(1, floor(sqrt(dx * dx + dy * dy) / (dot * 0.75)))
        for i = 0, steps do
            local f = i / steps
            ui:drawRect(x1 + dx * f - dot / 2, y1 + dy * f - dot / 2, dot, dot, 0.95, 0.9, 0.9, 0.9)
        end
    end
    seg(ox, oy, ex, ey)
    local px, py = -dv, du
    local back, wing = 6 * scale, 4 * scale
    seg(ex, ey, ex - du * back + px * wing, ey - dv * back + py * wing)
    seg(ex, ey, ex - du * back - px * wing, ey - dv * back - py * wing)
    local lx, ly = labelPos(du, dv, ex, ey, labelW, fS)
    ui:drawText(T("IGUI_SNS_North"), lx, ly, 1, 1, 1, 1, FONT)
end

-- box around everything drawCompass draws in both view modes, relative to the arrow's start point
local function compassBox(len, labelW, fS, scale)
    local x0, y0, x1, y1 = -2, -2, 2, 2
    local pad = ceil(8 * scale)
    for _, mode in ipairs({ "map", "iso" }) do
        local du, dv = northDir(mode)
        local ex, ey = du * len, dv * len
        x0, x1 = min(x0, ex - pad), max(x1, ex + pad)
        y0, y1 = min(y0, ey - pad), max(y1, ey + pad)
        local lx, ly = labelPos(du, dv, ex, ey, labelW, fS)
        x0, x1 = min(x0, lx), max(x1, lx + labelW)
        y0, y1 = min(y0, ly), max(y1, ly + fS)
    end
    return { floor(x0), floor(y0), ceil(x1), ceil(y1) }
end

local function metrics(self, W, H)
    local tm = getTextManager()
    local fS, fM = tm:getFontHeight(FONT), tm:getFontHeight(FONT_M)
    local m = { W = W, H = H, th = self:titleBarHeight(), fS = fS, fM = fM, scale = max(1, fS / DESIGN_FONT) }
    m.ctlH = max(BASE_CTL_H, fS + 8)
    m.rowH = max(22, fS + 6)
    m.rh = self.resizable and self:resizeWidgetHeight() or 0
    m.bottom = max(PANEL_BOTTOM, m.rh + 4)
    m.baseMinW = floor(BASE_MIN_W * (1 + (m.scale - 1) * 0.5))
    m.titleW = self:minTitleBarWidth()
    local pad = max(TOP_PAD_MIN, fS + 2)
    m.topW = {}
    for i, spec in ipairs(TOP_SPECS) do
        local wmax = 40
        for _, k in ipairs(spec[2]) do
            wmax = max(wmax, measure(FONT, T(k, spec[3])) + pad)
        end
        m.topW[i] = wmax
    end
    -- bottom buttons: all as wide as the widest title (the network buttons, the shown building buttons)
    local titles = { T("IGUI_SNS_MapEdit"), T("IGUI_SNS_MapShow"), T("IGUI_SNS_WinMembers", 999), T("IGUI_SNS_WinClose") }
    for i = 1, 3 do
        local b = self.bBld[i]
        if b:isVisible() and b.title then
            titles[#titles + 1] = b.title
        end
    end
    local wmax = 0
    for _, t in ipairs(titles) do
        wmax = max(wmax, measure(FONT, t))
    end
    m.btnW = max(BTN_MIN_W, wmax + m.ctlH)
    m.slotVis = { self.bEdit:isVisible() or self.bBld[1]:isVisible(), self.bShow:isVisible() or self.bBld[2]:isVisible(),
                  self.bMembers:isVisible() or self.bBld[3]:isVisible(), true }
    m.minBand = max(160, 10 * fS)
    -- north arrow and help text
    m.cLen = max(22, floor(22 * m.scale))
    m.labelW = measure(FONT, T("IGUI_SNS_North"))
    m.cbox = compassBox(m.cLen, m.labelW, fS, m.scale)
    local helpW = max(4 * fS, (W - 28) - 22 - (m.cbox[3] - m.cbox[1]))
    local lines = wrapText(FONT, T("IGUI_SNS_MapHelp"), helpW)
    if #lines > HELP_MAX_LINES then
        local tail = lines[HELP_MAX_LINES]
        for i = HELP_MAX_LINES + 1, #lines do
            local gap = (tail:find("[%w%p]$") and lines[i]:find("^[%w%p]")) and " " or ""
            tail = tail .. gap .. lines[i]
        end
        local last = fit(FONT, tail, helpW)
        for i = #lines, HELP_MAX_LINES + 1, -1 do
            lines[i] = nil
        end
        lines[HELP_MAX_LINES] = last
    end
    m.helpLines, m.helpMaxW = lines, 0
    for _, l in ipairs(lines) do
        m.helpMaxW = max(m.helpMaxW, measure(FONT, l))
    end
    m.noneW = measure(FONT, T("IGUI_SNS_WinNone"))
    m.attackW = measure(FONT_M, T("IGUI_SNS_MapAttack", 99))
    m.legendW = {}
    for i, it in ipairs(LEGEND) do
        m.legendW[i] = measure(FONT, T(it[2]))
    end
    return m
end

local function layoutKey(self, W, H)
    local tm = getTextManager()
    local parts = { W, H, tm:getFontHeight(FONT), tm:getFontHeight(FONT_M), self:titleBarHeight(), self.resizable and "r" or "f",
                    self.bEdit:isVisible() and "n" or "b" }
    for i = 1, 3 do
        local b = self.bBld[i]
        parts[#parts + 1] = b:isVisible() and tostring(b.title) or "-"
    end
    return table.concat(parts, "|")
end

local function place(c, x, y, w, h)
    if c:getX() ~= x then
        c:setX(x)
    end
    if c:getY() ~= y then
        c:setY(y)
    end
    if w and c:getWidth() ~= w then
        c:setWidth(w)
    end
    if h and c:getHeight() ~= h then
        c:setHeight(h)
    end
end

local function everyControl(self)
    local list = {}
    for _, spec in ipairs(TOP_SPECS) do
        list[#list + 1] = self[spec[1]]
    end
    for _, f in ipairs(BOTTOM_FIELDS) do
        list[#list + 1] = self[f]
    end
    for i = 1, 3 do
        list[#list + 1] = self.bBld[i]
    end
    return list
end

-- upstream's own positions, taken right after its createChildren: the way back when the fix is switched off
local function snapshot(self)
    local snap = { cx = self.cx, cy = self.cy, cw = self.cw, ch = self.ch, panelY = self.panelY, rects = {} }
    for i, c in ipairs(everyControl(self)) do
        snap.rects[i] = { c:getX(), c:getY(), c:getWidth(), c:getHeight() }
    end
    self.mztUp = snap
end

local function restoreUpstream(self)
    local snap = self.mztUp
    if not snap then
        return
    end
    self.cx, self.cy, self.cw, self.ch, self.panelY = snap.cx, snap.cy, snap.cw, snap.ch, snap.panelY
    for i, c in ipairs(everyControl(self)) do
        local r = snap.rects[i]
        place(c, r[1], r[2], r[3], r[4])
    end
end

local function applyLayout(self, L)
    self.cx, self.cy, self.cw, self.ch = L.cx, L.cy, L.cw, L.ch
    self.panelY = L.panelY
    for i, spec in ipairs(TOP_SPECS) do
        local r = L.top[i]
        place(self[spec[1]], r.x, r.y, r.w, r.h)
    end
    for s, f in ipairs(BOTTOM_FIELDS) do
        local r = L.slots[s]
        place(self[f], r.x, r.y, r.w, r.h)
    end
    for i = 1, 3 do
        local r = L.slots[i]
        place(self.bBld[i], r.x, r.y, r.w, r.h)
    end
end

local function relayout(self)
    for pass = 1, 3 do
        local W, H = self:getWidth(), self:getHeight()
        local key = layoutKey(self, W, H)
        if self.mztLayoutKey == key and self.mztL then
            return
        end
        local m = metrics(self, W, H)
        local L = M.layout(m)
        applyLayout(self, L)
        self.mztLayoutKey, self.mztM, self.mztL = key, m, L
        -- the window never stays below what the layout needs (as far as the screen allows), and the resize widget cannot shrink it
        local core = getCore()
        local sw, sh = core:getScreenWidth(), core:getScreenHeight()
        local needW, needH = min(L.minW, sw - 20), min(L.minH, sh - 40)
        self.minimumWidth, self.minimumHeight = needW, needH
        if W >= needW and H >= needH then
            return
        end
        local nw, nh = max(W, needW), max(H, needH)
        self:setWidth(nw)
        self:setHeight(nh)
        self:setX(max(0, min(self:getX(), sw - nw)))
        self:setY(max(0, min(self:getY(), sh - nh)))
    end
end

-- ---------------------------------------------------------------------------
-- default window size grows with the font (never bigger than the screen)
-- ---------------------------------------------------------------------------
function M.chrome()
    local fS = getTextManager():getFontHeight(FONT)
    return { fS = fS, scale = max(1, fS / DESIGN_FONT), ctlH = max(BASE_CTL_H, fS + 8) }
end

-- the window becomes resizable (upstream: fixed size), its first size grows with the font; relayout raises it to what the layout needs
local function adaptSize(o)
    o.resizable = true
    local scale = M.chrome().scale
    o.minimumWidth, o.minimumHeight = floor(BASE_MIN_W * scale), floor(400 * scale)
    if scale <= 1 then
        return
    end
    local core = getCore()
    local sw, sh = core:getScreenWidth(), core:getScreenHeight()
    local lw = min(floor(o.width * scale), sw - 20)
    local lh = min(floor(o.height * scale), sh - 40)
    o:setWidth(lw)
    o:setHeight(lh)
    o:setX(max(0, floor((sw - lw) / 2)))
    o:setY(max(0, floor((sh - lh) / 2)))
end

-- ---------------------------------------------------------------------------
-- buttons that depend on the selection (upstream does this at the end of render; here before the layout of the frame)
-- ---------------------------------------------------------------------------
local function updateButtons(self, sel, selB)
    local Client = SNS.Client
    self:updateBldButtons(selB)
    for _, b in ipairs({ self.bEdit, self.bShow, self.bMembers }) do
        b:setVisible(selB == nil)
    end
    self.bEdit:setEnable(sel ~= nil)
    self.bShow:setEnable(sel ~= nil)
    self.bMembers:setEnable(sel ~= nil and Client.can(sel, "view"))
    self.bMembers:setTitle(T("IGUI_SNS_WinMembers",
        sel and (Client.netMemberCount and Client.netMemberCount(sel) or (#(sel.mb or {}) + #(sel.bq or {}))) or 0))
end

local function prepare(self)
    local sel = self:selected()
    local selB = (not sel) and self:selectedBuilding() or nil
    updateButtons(self, sel, selB)
    relayout(self)
end

-- ---------------------------------------------------------------------------
-- drawing
-- ---------------------------------------------------------------------------
-- hover box of a building (upstream SNSMapWindow:drawInfo with the line height from the font)
local function drawInfoBox(self, h, mx, my, L)
    local STATUS_KEY, TURRETC = SNSMapWindow.STATUS_KEY, SNSMapWindow.TURRETC
    local fS = L.fS
    local lines = {}
    local function add(txt, r, g, b)
        lines[#lines + 1] = { txt, r or 0.85, g or 0.85, b or 0.85 }
    end
    local t = h.turret
    local title = T(h.kind)
    if type(h.name) == "string" and h.name ~= "" then
        title = title .. " \"" .. h.name .. "\""
    end
    add(title, 1, 0.9, 0.6)
    if h.sk == "w" and t then
        add(T("IGUI_SNS_MapTipTurretOn", type(t[5]) == "string" and t[5] or T("IGUI_SNS_MapKindTurret")), 0.85, 0.85, 0.85)
    end
    if h.sk == "t" and h.tower and type(h.tower[8]) == "string" then
        add(T("IGUI_SNS_MapTipTowerName", h.tower[8]))
    end
    if h.o and h.o ~= false then
        add(T("IGUI_SNS_MapTipOwner", tostring(h.o)))
    end
    if h.open ~= nil then
        add(T(h.open == true and "IGUI_SNS_MapTipOpen" or "IGUI_SNS_MapTipClosed"))
    end
    if t then
        local c = TURRETC[t[4]] or TURRETC.ok
        add(T(STATUS_KEY[t[4]] or "IGUI_SNT_Status_Ready"), c[1], c[2], c[3])
        if t[13] == true then
            add(T("IGUI_SNS_MapTipAmmoU"))
        elseif t[7] and t[8] then
            add(T("IGUI_SNS_MapTipAmmo", t[7], t[8]))
        elseif t[7] then
            add(T("IGUI_SNS_MapTipAmmoN", t[7]))
        end
        if t[9] then
            add(T("IGUI_SNS_MapTipRange", t[9]))
        end
    end
    if h.tower and h.sk == "t" then
        add(T("IGUI_SNS_MapTipOnTower"))
    end
    if h.hit and h.hit ~= false then
        add(T("IGUI_SNS_MapTipHit"), 1, 0.35, 0.3)
    end
    local cond = tonumber(h.c)
    if h.tower and tonumber(h.tower[5]) then
        cond = cond and min(cond, tonumber(h.tower[5])) or tonumber(h.tower[5])
    end
    local lh = max(16, fS + 2)
    local condLabel, condW = T("IGUI_SNS_MapTipCond"), 0
    -- the box never grows past the canvas: long lines are cut, lines that do not fit in the height are left out
    local maxW, maxH = max(60, self.cw - 4), max(lh + 10, self.ch - 4)
    local w = 150
    for _, l in ipairs(lines) do
        w = max(w, measure(FONT, l[1]) + 16)
    end
    if cond then
        condW = measure(FONT, condLabel) + 6
        w = max(w, condW + 16 + 60)
    end
    w = min(w, maxW)
    for _, l in ipairs(lines) do
        l[1] = fit(FONT, l[1], w - 16)
    end
    if cond and condW + 16 + 20 > w then
        cond = nil
    end
    while #lines > 1 and #lines * lh + (cond and (lh + 6) or 0) + 10 > maxH do
        if cond then
            cond = nil
        else
            lines[#lines] = nil
        end
    end
    local hgt = #lines * lh + (cond and (lh + 6) or 0) + 10
    local x, y = mx + 16, my + 12
    if x + w > self.cx + self.cw then
        x = mx - w - 10
    end
    if y + hgt > self.cy + self.ch then
        y = my - hgt - 6
    end
    x = max(self.cx + 2, min(x, self.cx + self.cw - w - 2))
    y = max(self.cy + 2, min(y, self.cy + self.ch - hgt - 2))
    self:drawRect(x, y, w, hgt, 0.92, 0.08, 0.08, 0.08)
    self:drawRectBorder(x, y, w, hgt, 0.9, 0.45, 0.45, 0.45)
    local yy = y + 5
    for _, l in ipairs(lines) do
        self:drawText(l[1], x + 8, yy, l[2], l[3], l[4], 1, FONT)
        yy = yy + lh
    end
    if cond then
        local bw = w - 16
        local col = condCol(cond, { 0.45, 0.9, 0.45 })
        local barH = max(9, floor(fS * 0.6))
        local by = yy + floor((fS - barH) / 2) + 1
        self:drawText(condLabel, x + 8, yy, 0.7, 0.7, 0.7, 1, FONT)
        self:drawRect(x + 8 + condW, by, bw - condW, barH, 1, 0.2, 0.2, 0.2)
        self:drawRect(x + 8 + condW, by, (bw - condW) * max(0, min(100, cond)) / 100, barH, 1, col[1], col[2], col[3])
    end
end

-- bottom panel of a selected building (upstream SNSMapWindow:drawBldPanel at the rows of the layout)
local function drawBuildingPanel(self, h, p, L)
    local nameOrKind, STATUS_KEY, TURRETC = SNSMapWindow.nameOrKind, SNSMapWindow.STATUS_KEY, SNSMapWindow.TURRETC
    local parts = { nameOrKind(h) }
    if h.o and h.o ~= false then
        parts[#parts + 1] = T("IGUI_SNS_MapTipOwner", tostring(h.o))
    end
    if tonumber(h.c) then
        parts[#parts + 1] = T("IGUI_SNS_MapCondOf", tonumber(h.c))
    end
    if h.open ~= nil then
        parts[#parts + 1] = T(h.open == true and "IGUI_SNS_MapTipOpen" or "IGUI_SNS_MapTipClosed")
    end
    local e = h.e
    if p then
        local d = SNS.dist(p:getX(), p:getY(), e[1] + 0.5, e[2] + 0.5)
        parts[#parts + 1] = floor(d + 0.5) .. " " .. T("IGUI_SNS_MapTiles") .. " " .. dirText(e[1] + 0.5 - p:getX(), e[2] + 0.5 - p:getY())
    end
    local t1, t2 = L.t1, L.t2
    local attacked = h.hit ~= nil and h.hit ~= false
    local line1 = table.concat(parts, SEP)
    if attacked then
        local at = SEP .. T("IGUI_SNS_MapTipHit")
        line1 = fit(FONT, line1, t1.w - measure(FONT, at))
        self:drawText(line1, t1.x, t1.y, 1, 1, 1, 1, FONT)
        self:drawText(at, t1.x + measure(FONT, line1), t1.y, 1, 0.35, 0.3, 1, FONT)
    else
        self:drawText(fit(FONT, line1, t1.w), t1.x, t1.y, 1, 1, 1, 1, FONT)
    end
    local t = h.turret
    local l2 = nil
    if t then
        local bits = {}
        if h.sk == "w" then
            bits[#bits + 1] = T("IGUI_SNS_MapTipTurretOn", type(t[5]) == "string" and t[5] or T("IGUI_SNS_MapKindTurret"))
        end
        bits[#bits + 1] = T(STATUS_KEY[t[4]] or "IGUI_SNT_Status_Ready")
        if t[13] == true then
            bits[#bits + 1] = T("IGUI_SNS_MapTipAmmoU")
        elseif t[7] and t[8] then
            bits[#bits + 1] = T("IGUI_SNS_MapTipAmmo", t[7], t[8])
        elseif t[7] then
            bits[#bits + 1] = T("IGUI_SNS_MapTipAmmoN", t[7])
        end
        if t[9] then
            bits[#bits + 1] = T("IGUI_SNS_MapTipRange", t[9])
        end
        l2 = table.concat(bits, SEP)
    elseif h.sk == "w" then
        l2 = T("IGUI_SNS_MapTipNoTurret")
    end
    if l2 then
        local c = t and (TURRETC[t[4]] or TURRETC.ok) or { 0.7, 0.7, 0.7 }
        self:drawText(fit(FONT, l2, t2.w), t2.x, t2.y, c[1], c[2], c[3], 1, FONT)
    end
end

-- upstream SNSMapWindow:render, with the font related positions taken from the layout
local function drawMap(self)
    local Client = SNS.Client
    local L = self.mztL
    local fS = L.fS
    ISCollapsableWindow.render(self)
    self:syncMode()
    local mode = self:viewMode()
    self.bView:setTitle(T(mode == "map" and "IGUI_SNS_ViewMap" or "IGUI_SNS_ViewGame"))
    self:drawRect(self.cx, self.cy, self.cw, self.ch, 0.95, 0.03, 0.03, 0.03)
    self:drawRectBorder(self.cx, self.cy, self.cw, self.ch, 0.9, 0.35, 0.35, 0.35)
    if not self.scale then
        self:fit()
    end
    local nets = visibleNets()
    self:setStencilRect(self.cx, self.cy, self.cw, self.ch)
    self:drawGrid(mode)
    local byId, centers = {}, {}
    for _, n in ipairs(nets) do
        byId[n.id] = n
        local ncx, ncy = centerOf(n)
        centers[n.id] = { self:toScreen(ncx, ncy) }
    end
    for _, n in ipairs(nets) do
        for _, b in ipairs(n.br or {}) do
            local o = byId[b[1]]
            if o and n.id < o.id then
                local a, c = centers[n.id], centers[o.id]
                line(self, a[1], a[2], c[1], c[2], 0.78, 0.63, 1.0, 0.8, 2, true)
            end
        end
    end
    self:drawBuildings()
    self.bBuild:setTitle(T(Client.mapBuild ~= false and "IGUI_SNS_MapBuildOn" or "IGUI_SNS_MapBuildOff"))
    self.bRange:setTitle(T(Client.mapRange and "IGUI_SNS_MapRangeOn" or "IGUI_SNS_MapRangeOff"))
    self.bDamaged:setTitle(T("IGUI_SNS_MapProblems", #self:problemList()))
    local sel = self:selected()
    if sel then
        for _, z in ipairs(Client.zedsOf(sel.id) or {}) do
            local sx, sy = self:toScreen(z[1], z[2])
            local r, g, b = Client.zedColor(z[3] or 0)
            self:drawRect(sx - 2, sy - 2, 4, 4, 1, r, g, b)
        end
    end
    local mx, my = self:getMouseX(), self:getMouseY()
    local hov = self:hitAt(mx, my)
    local used = {}
    for i, r in ipairs(L.used) do
        used[i] = r
    end
    local boxH = max(18, fS + 2)
    local boxPad = floor((boxH - fS) / 2)
    for _, n in ipairs(nets) do
        local status, col, alarm = self:statusOf(n)
        local S = {}
        local top, left, right, bottom = 1e9, 1e9, -1e9, -1e9
        for i, p in ipairs(n.posts) do
            local sx, sy = self:toScreen(p[1] + 0.5, p[2] + 0.5)
            S[i] = { sx, sy }
            top = min(top, sy)
            bottom = max(bottom, sy)
            left = min(left, sx)
            right = max(right, sx)
        end
        local selected = sel and sel.id == n.id
        local thick = selected and 3 or 2
        for _, l in ipairs(n.links or {}) do
            local a, b = S[l[1]], S[l[2]]
            if a and b then
                local crossed = alarm and not alarm.via and alarm.ln == (min(l[1], l[2]) .. "-" .. max(l[1], l[2]))
                if crossed then
                    line(self, a[1], a[2], b[1], b[2], 1, 0.25, 0.2, 1, 5)
                elseif l.broken then
                    line(self, a[1], a[2], b[1], b[2], 0.86, 0.27, 0.24, 0.9, thick, true)
                elseif n.off then
                    line(self, a[1], a[2], b[1], b[2], 0.5, 0.5, 0.5, 0.8, thick)
                else
                    line(self, a[1], a[2], b[1], b[2], BLUE[1], BLUE[2], BLUE[3], 1, thick)
                end
            end
        end
        for _, q in ipairs(S) do
            self:drawRect(q[1] - 3, q[2] - 3, 7, 7, 1, 0.86, 0.86, 0.86)
        end
        for _, l in ipairs(n.lamps or {}) do
            local sx, sy = self:toScreen(l[1] + 0.5, l[2] + 0.5)
            local r, g, b = 0.6, 0.2, 0.18
            if alarm and alarm.via then
                r, g, b = YEL[1], YEL[2], YEL[3]
            elseif alarm then
                r, g, b = RED[1], RED[2], RED[3]
            end
            if hov and hov.lamp == SNS.key(l[1], l[2], l[3]) then
                self:drawRect(sx - 5, sy - 9, 10, 18, 1, 1, 0.75, 0.5)
            end
            self:drawRect(sx - 3, sy - 7, 6, 14, 1, r, g, b)
        end
        local title = (n.lbl or SNS.label(n.id, n.nm)) .. SEP .. status
        local tw = measure(FONT, title)
        local cxs = (left + right) / 2
        local ty = top - 12 - boxH
        if selected then
            self:drawRect(cxs - tw / 2 - 4, ty, tw + 8, boxH, 0.7, 0.2, 0.25, 0.35)
        end
        self:drawText(title, cxs - tw / 2, ty + boxPad, col[1], col[2], col[3], 1, FONT)
        used[#used + 1] = { cxs - tw / 2 - 4, ty, tw + 8, boxH }
        if self.scale >= 1.5 or selected then
            local role = n.r and n.r ~= "o" and ("  (" .. T("IGUI_SNS_WinYourRole", T(SNS.ROLE_KEYS[n.r] or "IGUI_SNS_RoleMember")) .. ")") or ""
            local info = T("IGUI_SNS_MapInfo", #n.posts .. "/" .. SNS.MAX_POSTS, #(n.lamps or {})) .. role
            local iw = measure(FONT, info)
            self:drawText(info, cxs - iw / 2, bottom + 10, 0.55, 0.55, 0.55, 1, FONT)
            used[#used + 1] = { cxs - iw / 2, bottom + 10, iw, fS }
        end
    end
    local selB = (not sel) and self:selectedBuilding() or nil
    if not sel and self.selb and not selB and Client.bmap and Client.mapBuild ~= false then
        self.selb = nil
    end
    self:drawSelection(selB)
    self:drawNames(used)
    local p = me()
    if p then
        local px, py = self:toScreen(p:getX(), p:getY())
        if sel then
            local ncx, ncy = centerOf(sel)
            local c = centers[sel.id]
            line(self, px, py, c[1], c[2], 0.31, 0.86, 1.0, 0.6, 1)
            local d = SNS.dist(p:getX(), p:getY(), ncx, ncy)
            local txt = T("IGUI_SNS_MapDist", sel.lbl or SNS.label(sel.id, sel.nm), floor(d + 0.5), dirText(ncx - p:getX(), ncy - p:getY()))
            self:drawText(txt, (px + c[1]) / 2 + 8, (py + c[2]) / 2, 0.31, 0.86, 1.0, 1, FONT)
        end
        self:drawRect(px - 5, py - 5, 11, 11, 1, 0.31, 0.86, 1.0)
        pcall(function()
            local v = p:getForwardDirection()
            local u0, v0 = Client.project(p:getX(), p:getY(), mode)
            local u1, v1 = Client.project(p:getX() + v:getX(), p:getY() + v:getY(), mode)
            local du, dv = u1 - u0, v1 - v0
            local l = sqrt(du * du + dv * dv)
            if l > 0 then
                line(self, px, py, px + du / l * 16, py + dv / l * 16, 0.31, 0.86, 1.0, 1, 3)
            end
        end)
        self:drawText(T("IGUI_SNS_MapYou"), px + 10, py - floor(fS / 2), 0.31, 0.86, 1.0, 1, FONT)
    end
    local mk = self.mark
    if mk then
        local sx, sy = self:toScreen(mk.x, mk.y)
        local blink = floor(getTimestampMs() / 400) % 2 == 0
        local a = blink and 1 or 0.55
        self:drawRectBorder(sx - 9, sy - 9, 19, 19, a, 1, 0.85, 0.2)
        self:drawRectBorder(sx - 8, sy - 8, 17, 17, a, 1, 0.85, 0.2)
        self:drawRect(sx - 2, sy - 2, 5, 5, 1, 1, 0.85, 0.2)
        local lbl = tostring(mk.label or "")
        local lw = measure(FONT, lbl)
        self:drawRect(sx - lw / 2 - 4, sy - 14 - boxH, lw + 8, boxH, 0.75, 0.1, 0.1, 0.1)
        self:drawText(lbl, sx - lw / 2, sy - 14 - boxH + boxPad, 1, 0.85, 0.2, 1, FONT)
        if p and not sel then
            local px, py = self:toScreen(p:getX(), p:getY())
            line(self, px, py, sx, sy, 1, 0.85, 0.2, 0.5, 1)
            local d = SNS.dist(p:getX(), p:getY(), mk.x, mk.y)
            local txt = floor(d + 0.5) .. " " .. T("IGUI_SNS_MapTiles") .. " " .. dirText(mk.x - p:getX(), mk.y - p:getY())
            self:drawText(txt, (px + sx) / 2 + 8, (py + sy) / 2, 1, 0.85, 0.2, 1, FONT)
        end
    end
    drawCompass(self, L.compass.ox, L.compass.oy, L.compass.len, mode, fS, L.compass.labelW, L.scale)
    for i, ln in ipairs(L.helpLines) do
        self:drawText(ln, L.help.x, L.help.y + (i - 1) * L.help.step, 0.55, 0.55, 0.55, 1, FONT)
    end
    local nAtt = self:attackCount()
    if nAtt > 0 and floor(getTimestampMs() / 500) % 2 == 0 then
        self:drawText(T("IGUI_SNS_MapAttack", nAtt), self.cx + 8, L.attackY, 1, 0.3, 0.25, 1, FONT_M)
    end
    if hov and hov.lamp then
        local hint = T("IGUI_SNS_SkLampHint")
        local hx = max(self.cx + 2, min(mx + 14, self.cx + self.cw - measure(FONT, hint) - 4))
        local hy = max(self.cy + 2, min(my + 8, self.cy + self.ch - fS - 2))
        self:drawText(hint, hx, hy, 1, 1, 1, 1, FONT)
    elseif self:inCanvas(mx, my) then
        local hb = self:buildingAt(mx, my)
        if hb then
            drawInfoBox(self, hb, mx, my, L)
        end
    end
    if #nets == 0 then
        self:drawText(T("IGUI_SNS_WinNone"), self.cx + 20, L.noneY, 0.6, 0.6, 0.6, 1, FONT)
    end
    self:clearStencilRect()
    -- legend (outside the stencil, as upstream)
    local lg = L.legend
    for i, it in ipairs(LEGEND) do
        local pos = lg.items[i]
        local lx, ly = lg.x + pos.x, lg.top + (pos.row - 1) * lg.step
        self:drawRect(lx, ly + floor(fS / 2) - 1, lg.markW, lg.thick, 1, it[1][1], it[1][2], it[1][3])
        self:drawText(fit(FONT, T(it[2]), lg.w - lg.markW - 6), lx + lg.markW + 6, ly, 0.6, 0.6, 0.6, 1, FONT)
    end
    -- selection panel (the buttons were updated in prerender)
    if selB then
        drawBuildingPanel(self, selB, p, L)
    elseif sel then
        local status = self:statusOf(sel)
        local txt = (sel.lbl or SNS.label(sel.id, sel.nm)) .. SEP .. status .. SEP .. T("IGUI_SNS_WinColOwner") .. ": " .. (sel.o or "-")
        if p then
            local ncx, ncy = centerOf(sel)
            txt = txt .. SEP .. floor(SNS.dist(p:getX(), p:getY(), ncx, ncy) + 0.5) .. " " .. T("IGUI_SNS_MapTiles") .. " " .. dirText(ncx - p:getX(), ncy - p:getY())
        end
        local a, b = flow2(FONT, txt, L.t1.w, L.t2.w)
        self:drawText(a, L.t1.x, L.t1.y, 1, 1, 1, 1, FONT)
        if b then
            self:drawText(b, L.t2.x, L.t2.y, 1, 1, 1, 1, FONT)
        end
    else
        self:drawText(fit(FONT, T("IGUI_SNS_MapPick"), L.t1.w), L.t1.x, L.t1.y, 0.6, 0.6, 0.6, 1, FONT)
    end
end

local function drawPanelBox(self)
    local L = self.mztL
    self:drawRect(L.panelX, L.panelY, L.panelW, L.panelH, 0.9, 0.1, 0.1, 0.1)
    self:drawRectBorder(L.panelX, L.panelY, L.panelW, L.panelH, 0.8, 0.4, 0.4, 0.4)
end

-- ---------------------------------------------------------------------------
-- patch
-- ---------------------------------------------------------------------------
local function patchClass()
    local P = SNSMapWindow
    if not P or P._mztMapWindowApplied or not ISCollapsableWindow or not SNS or not SNS.Client then
        return
    end
    for _, k in ipairs(REQUIRED) do
        if type(P[k]) ~= "function" then
            print("[MZT] SentinelTurrets Map window fix not applied: SNSMapWindow." .. k .. " missing")
            return
        end
    end
    P._mztMapWindowApplied = true
    local origNew, origCreate, origPre, origRender = P.new, P.createChildren, P.prerender, P.render
    local failed = false

    local function fail(self, what, err)
        failed = true
        pcall(restoreUpstream, self)
        pcall(self.setResizable, self, false)
        self.mztL = nil
        print("[MZT] SentinelTurrets Map window " .. what .. " fix disabled: " .. tostring(err))
    end

    P.new = function(self, x, y, w, h)
        local o = origNew(self, x, y, w, h)
        if failed then
            return o
        end
        local ok, err = pcall(adaptSize, o)
        if not ok then
            print("[MZT] SentinelTurrets Map window size adaptation failed: " .. tostring(err))
        end
        return o
    end

    P.createChildren = function(self)
        origCreate(self)
        if failed then
            return
        end
        local ok, err = pcall(function()
            snapshot(self)
            relayout(self)
        end)
        if not ok then
            fail(self, "layout", err)
        end
    end

    P.prerender = function(self)
        if failed and self.mztL then
            pcall(restoreUpstream, self)
            self.mztL = nil
        end
        if not failed then
            local ok, err = pcall(prepare, self)
            if not ok then
                fail(self, "layout", err)
            end
        end
        if failed or not self.mztL then
            return origPre(self)
        end
        -- upstream's prerender also draws its fixed 64 px panel at panelY: hide that field while it runs, draw the panel here
        local py = self.panelY
        self.panelY = nil
        local ok, err = pcall(origPre, self)
        self.panelY = py
        if not ok then
            error(err, 0)
        end
        drawPanelBox(self)
    end

    P.render = function(self)
        if failed and self.mztL then
            pcall(restoreUpstream, self)
            self.mztL = nil
        end
        if not failed and self.mztL then
            local ok, err = pcall(drawMap, self)
            if ok then
                return
            end
            pcall(self.clearStencilRect, self)
            fail(self, "drawing", err)
        end
        return origRender(self)
    end
end

function M.install()
    patchClass()
end

M.install()

if Events and not M._eventsRegistered then
    M._eventsRegistered = true
    if Events.OnGameBoot then
        Events.OnGameBoot.Add(M.install)
    end
    if Events.OnGameStart then
        Events.OnGameStart.Add(M.install)
    end
end

return M
