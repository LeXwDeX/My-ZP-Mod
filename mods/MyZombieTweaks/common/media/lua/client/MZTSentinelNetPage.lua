-- MyZombieTweaks: Junkyard Sentinel Turrets & Defense Systems (SentinelTurrets) "Networks" tab, font-aware layout.
-- Upstream (SNS_Window.lua) places this tab at fixed pixels drawn for a 16 px Small font in a 1060 x 780 window
-- (controls 22-24 px high, list rows 24 px, columns at 0/150/236, count text at x = 560, footer at H - 46 ...).
-- With bigger font sizes (and a window the player made bigger) the rows overlap, the buttons are cut, the footer
-- stays at the old height and the sketch legend / hint run into each other. Here the controls are placed from the real
-- font height and the real text widths, the list rows, the detail header, the sketch legend and the footer follow
-- the window, and the window gets a minimum size that holds the page (MZTSentinelTurretsFix reads mztNetMinW/H).
-- The data, the handlers and the sketch drawing logic are upstream's; only the geometry and the text placement change.
-- Chinese text lives in upstream's translation files; no Chinese in this file.

if isServer and isServer() then
    return
end

local FIX_VERSION = "0.3.33"

local M = _G.MZTSentinelNetPage or {}
_G.MZTSentinelNetPage = M
M.VERSION = FIX_VERSION

local floor, ceil, max, min, sqrt = math.floor, math.ceil, math.max, math.min, math.sqrt

local DESIGN_FONT = 16
local BASE_CTL_H, BASE_ROW_H, BASE_TAB_H = 24, 24, 36      -- BASE_TAB_H: tab bar band (upstream TAB_H)
local BASE_LIST_W = 330
local COMBO_PAD = 40         -- text inset 10 + gap 5 + arrow + inset, with some air
local BTN_PAD = 28
local PAD = 10
local COL_NET = { 0, 150, 236 }      -- same values as upstream COLS / LCOLS (fractions of the 330 px list)
local COL_LOOSE = { 0, 110, 230 }
local GREEN, GREY, RED, YEL, WHITE = { 0.45, 0.9, 0.45 }, { 0.62, 0.62, 0.62 }, { 0.95, 0.32, 0.27 }, { 0.95, 0.82, 0.27 }, { 0.92, 0.92, 0.92 }
local DIRS = { "E", "SE", "S", "SW", "W", "NW", "N", "NE" }

local function T(k, ...)
    return getText(k, ...)
end

local function fontH(font)
    return getTextManager():getFontHeight(font)
end

local function measure(font, text)
    return getTextManager():MeasureStringX(font, text)
end

local function fit(font, s, w)
    s = tostring(s or "")
    if measure(font, s) <= w then
        return s
    end
    while #s > 1 and measure(font, s .. "..") > w do
        s = s:sub(1, -2)
    end
    return s .. ".."
end

-- column heads: cut without dots, a column that is too narrow for the font shows less text instead of running into the next one
local function clip(font, s, w)
    s = tostring(s or "")
    while #s > 0 and measure(font, s) > w do
        s = s:sub(1, -2)
    end
    return s
end

local function wrapLines(font, text, w)
    local F = _G.MZTSentinelTurretsFix
    if F and F.wrap then
        return F.wrap(font, text, w)
    end
    return { fit(font, text, w) }
end

local function me()
    return getSpecificPlayer(0)
end

local function myName()
    local p = me()
    return p and p:getUsername() or nil
end

local function isAdmin()
    local p = me()
    return p ~= nil and SNT.isAdmin(p)
end

-- ---------------------------------------------------------------------------
-- upstream helpers (file-local there): same rules, see SNS_Window.lua
-- ---------------------------------------------------------------------------
local function whereText(x, y)
    local p = me()
    if not p then
        return ""
    end
    local dx, dy = x - p:getX(), y - p:getY()
    local d = sqrt(dx * dx + dy * dy)
    if d < 20 then
        return T("IGUI_SNS_WinHere", floor(d + 0.5))
    end
    local a = math.deg(math.atan2(dy, dx))
    local a2 = a + 22.5
    a2 = a2 - floor(a2 / 360) * 360
    local dir = DIRS[floor(a2 / 45) + 1] or ""
    if d < 1000 then
        return T("IGUI_SNS_WinTiles", floor(d + 0.5), dir)
    end
    return T("IGUI_SNS_WinKm", string.format("%.1f", d / 1000), dir)
end

local function centerOf(posts)
    local sx, sy = 0, 0
    for _, p in ipairs(posts) do
        sx = sx + p[1] + 0.5
        sy = sy + p[2] + 0.5
    end
    local n = max(1, #posts)
    return sx / n, sy / n
end

local function isOpen(n)
    if n.fieldN == nil then
        local ok, polys = pcall(SNS.fieldPolys, n.posts, n.links or {})
        n.fieldN = ok and #polys or 0
    end
    return n.fieldN == 0
end

local function statusParts(Client, n)
    local parts = {}
    if n.off then
        parts[#parts + 1] = { T("IGUI_SNS_WinOff"), GREY }
    elseif Client.alarmOn(n.id) then
        parts[#parts + 1] = { T("IGUI_SNS_WinAlarm"), RED }
    else
        parts[#parts + 1] = { T("IGUI_SNS_WinOn"), GREEN }
    end
    local ins = Client.insideOf(n.id)
    if not n.off and ins > 0 then
        parts[#parts + 1] = { " - " .. T("IGUI_SNS_Inside2", ins), YEL }
    end
    if Client.mutedLeft(n.id) > 0 then
        parts[#parts + 1] = { " - " .. T("IGUI_SNS_WinMuted"), GREY }
    end
    if Client.testLeft and Client.testLeft(n.id) > 0 then
        parts[#parts + 1] = { " - " .. T("IGUI_SNS_WinTestMode"), YEL }
    end
    local br = 0
    for _, l in ipairs(n.links or {}) do
        if l.broken then
            br = br + 1
        end
    end
    if br > 0 then
        parts[#parts + 1] = { " - " .. T("IGUI_SNS_WinBroken", br), RED }
    end
    if not n.off and isOpen(n) then
        parts[#parts + 1] = { " - " .. T("IGUI_SNS_WinOpenRing"), GREY }
    end
    return parts
end

local function shortStatus(Client, n)
    if n.off then
        return T("IGUI_SNS_WinOff"), GREY
    end
    if Client.alarmOn(n.id) then
        return T("IGUI_SNS_WinAlarm"), RED
    end
    if Client.insideOf(n.id) > 0 then
        return T("IGUI_SNS_WinOn"), YEL
    end
    return T("IGUI_SNS_WinOn"), GREEN
end

local function gameTimeText(e)
    local h = tonumber(e.h) or 0
    local tod = tonumber(e.tod) or 0
    local hh = floor(tod)
    local mm = floor((tod - hh) * 60 + 0.5)
    if mm >= 60 then
        hh, mm = hh + 1, 0
    end
    return T("IGUI_SNS_WinDay", floor(h / 24) + 1, string.format("%02d:%02d", hh % 24, mm))
end

local function alarmLine(e)
    local what = e.w == "n" and T("IGUI_SNS_WinNpc") or T("IGUI_SNS_WinZombie")
    local line = gameTimeText(e) .. "   " .. what
    if e.a and e.b then
        line = line .. "   " .. T("IGUI_SNS_WinPosts", e.a .. "-" .. e.b)
    end
    if e.v then
        line = line .. "   " .. T("IGUI_SNS_WinVia", e.v)
    end
    if (e.c or 1) > 1 then
        line = line .. "   (x" .. e.c .. ")"
    end
    return line
end

local function uiLine(self, x1, y1, x2, y2, r, g, b, a)
    local dx, dy = x2 - x1, y2 - y1
    local len = sqrt(dx * dx + dy * dy)
    local steps = max(1, floor(len / 2))
    for i = 0, steps do
        local f = i / steps
        self:drawRect(x1 + dx * f - 1, y1 + dy * f - 1, 2, 2, a, r, g, b)
    end
end

-- ---------------------------------------------------------------------------
-- layout (pure: numbers in, rectangles out)
-- m = metrics (see metrics()), w / h = the window size
-- ---------------------------------------------------------------------------
local function colOffsets(listW, base)
    return { 0, floor(listW * base[2] / BASE_LIST_W), floor(listW * base[3] / BASE_LIST_W) }
end
M.colOffsets = colOffsets

local function rect(x, y, w, h)
    return { x = x, y = y, w = w, h = h }
end

function M.layout(m, w, h)
    local fS, fM, ctlH, rowH = m.fS, m.fM, m.ctlH, m.rowH
    local L = {}
    local top = m.th + 10 + m.tabH
    L.top = top
    -- sort row: label, sort box, loose / networks switch, invitations (the red counter sticks out at the right)
    L.sortLbl = { x = PAD, y = top + floor((ctlH - fS) / 2) }
    L.sortX = PAD + m.lblSortW + 8
    L.sortW = max(100, m.sortOptW + COMBO_PAD)
    L.modeX = L.sortX + L.sortW + 16
    L.modeW = max(150, m.modeW + BTN_PAD)
    L.invX = L.modeX + L.modeW + 14
    L.invW = max(130, m.invW + BTN_PAD)
    L.badge = max(18, fS + 2)
    L.badgeW = max(L.badge, m.badgeTextW + 8)
    L.badgeX = L.invX + L.invW - floor(L.badge / 3)
    L.badgeY = top - 4
    L.rowEnd = L.badgeX + L.badgeW
    L.countX = (m.invVis and L.rowEnd or (L.modeX + L.modeW)) + 14
    -- list with its head row
    L.hy = top + ctlH + 8
    L.listX = PAD
    L.listY = L.hy + rowH
    local listNat = floor(BASE_LIST_W * m.scale)
    L.listW = max(220, min(listNat, floor(w * 0.45)))
    -- footer: line, hint above it, the close button row below it
    L.footY = h - m.btnGap - ctlH - 8
    L.hintY = L.footY - 8 - fS
    L.contentBot = L.hintY - 8
    L.closeRowY = h - m.btnGap - ctlH
    -- detail header: name + status + switch, one info line
    L.dx = L.listX + L.listW + 12
    L.dw = w - L.dx - PAD
    L.dy = L.hy
    L.titleH = max(fM, ctlH) + 6
    L.titleY = L.dy + floor((L.titleH - fM) / 2)
    L.statY = L.dy + floor((L.titleH - fS) / 2)
    L.dot = max(10, floor(fS / 3) + 2)
    L.dotY = L.dy + floor((L.titleH - L.dot) / 2)
    L.infoY = L.dy + L.titleH + 2
    L.onOffW = max(110, m.onOffW + BTN_PAD)
    L.onOff = rect(L.dx + L.dw - L.onOffW, L.dy + floor((L.titleH - ctlH) / 2), L.onOffW, ctlH)
    -- sketch, main buttons, alarm bar, history
    L.skY = L.infoY + fS + 8
    L.fh = fS + 3
    L.alarmH = ctlH + 12
    L.histH = 5 * L.fh - 6                    -- test mode: countdown, checked, 3 crossings (the longest block)
    L.belowH = 10 + ctlH + 8 + L.alarmH + 10 + L.histH
    L.skMin = max(2 * fS + 98, 3 * fS + max(16, floor(fS * 0.6)) + 34)     -- legend row, north arrow under the view button, hint
    L.skH = max(L.skMin, L.contentBot - L.skY - L.belowH)
    L.mainY = L.skY + L.skH + 10
    L.alarmY = L.mainY + ctlH + 8
    L.histY = L.alarmY + L.alarmH + 10
    L.viewW = max(124, m.viewW + BTN_PAD)
    L.view = rect(L.dx + L.dw - 10 - L.viewW, L.skY + 4, L.viewW, ctlH)
    -- four main buttons share the row: text width first, the rest is spread evenly (upstream: equal widths)
    local nat, sum = {}, 0
    for i = 1, 4 do
        nat[i] = m.mainW[i] + BTN_PAD
        sum = sum + nat[i]
    end
    local avail = L.dw - 3 * 8
    local ws = {}
    if sum <= avail then
        local extra = floor((avail - sum) / 4)
        for i = 1, 4 do
            ws[i] = nat[i] + extra
        end
    else
        for i = 1, 4 do
            ws[i] = floor(nat[i] * avail / sum)
        end
    end
    ws[4] = max(1, avail - ws[1] - ws[2] - ws[3])
    L.main = {}
    local x = L.dx
    for i = 1, 4 do
        L.main[i] = rect(x, L.mainY, ws[i], ctlH)
        x = x + ws[i] + 8
    end
    -- alarm bar buttons, right aligned inside the bar
    local barBtnY = L.alarmY + floor((L.alarmH - ctlH) / 2)
    local muteW = max(112, m.muteW + BTN_PAD)
    local stopW = max(124, m.stopW + BTN_PAD)
    L.mute = rect(L.dx + L.dw - 8 - muteW, barBtnY, muteW, ctlH)
    L.stop = rect(L.mute.x - 8 - stopW, barBtnY, stopW, ctlH)
    local allW = max(100, m.allW + 20)
    L.all = rect(L.dx + L.dw - allW, L.histY, allW, L.fh)       -- right end of the history title row, one text row high
    -- loose objects: build button over the two admin buttons
    L.teleW = max(150, m.teleW + BTN_PAD)
    L.rmW = max(190, m.rmW + BTN_PAD)
    L.buildW = max(m.buildW + BTN_PAD, L.teleW + 8 + L.rmW)
    L.build = rect(L.dx, L.mainY, L.buildW, ctlH)
    L.looseTele = rect(L.dx, L.alarmY, L.teleW, ctlH)
    L.looseRm = rect(L.dx + L.teleW + 8, L.alarmY, L.rmW, ctlH)
    L.looseVx = L.dx + 12 + max(98, m.looseLblW + 10)
    -- the smallest window that holds all of it
    local needMain = PAD + listNat + 12 + (sum + 24) + PAD
    local needHist = m.histTitleW + 12 + allW
    L.minW = max(needMain, L.rowEnd + PAD, PAD + listNat + 12 + max(L.buildW, needHist) + PAD)
    local cb = L.skY + L.skMin + L.belowH
    L.minH = cb + 8 + 8 + fS + 8 + ctlH + m.btnGap
    return L
end

-- ---------------------------------------------------------------------------
-- metrics and placing
-- ---------------------------------------------------------------------------
local function maxOf2(font, k1, k2, a)
    return max(measure(font, T(k1, a)), measure(font, T(k2, a)))
end

local function metrics(self)
    local S = UIFont.Small
    local fS, fM = fontH(S), fontH(UIFont.Medium)
    local rh = self.resizeWidgetHeight and self:resizeWidgetHeight() or ((fS + 6) / 2 + 2)
    local m = {
        fS = fS,
        fM = fM,
        scale = max(1, fS / DESIGN_FONT),
        ctlH = max(BASE_CTL_H, fS + 8),
        rowH = max(BASE_ROW_H, fS + 8),
        tabH = max(BASE_TAB_H, fM + 13),                  -- same as the tab bar of MZTSentinelTurretsFix (tab fM + 7, 6 px air)
        th = self.titleBarHeight and self:titleBarHeight() or 0,
        btnGap = ceil(rh) + 4,
        invVis = self.bInvites:isVisible() and true or false,
    }
    m.lblSortW = measure(S, T("IGUI_SNS_WinSort"))
    local best = 0
    local opts = self.sortBox.options or {}
    for i = 1, #opts do
        local ok, txt = pcall(self.sortBox.getOptionText, self.sortBox, i)
        if ok and txt then
            best = max(best, measure(S, txt))
        end
    end
    m.sortOptW = best
    m.modeW = maxOf2(S, "IGUI_SNS_WinNetsBtn", "IGUI_SNS_WinLooseBtn", 888)
    m.invW = measure(S, T("IGUI_SNS_WinInvitesBtn"))
    m.badgeTextW = measure(S, "88")
    m.onOffW = maxOf2(S, "IGUI_SNS_WinSwitchOn", "IGUI_SNS_WinSwitchOff")
    m.viewW = maxOf2(S, "IGUI_SNS_ViewMap", "IGUI_SNS_ViewGame")
    m.mainW = {
        measure(S, T("IGUI_SNS_WinEditLines")),
        measure(S, T("IGUI_SNS_WinMap")),
        measure(S, T("IGUI_SNS_WinMembers", 888)),
        measure(S, T("IGUI_SNS_WinSettings")),
    }
    m.stopW = measure(S, T("IGUI_SNS_WinStop"))
    m.muteW = maxOf2(S, "IGUI_SNS_WinMute", "IGUI_SNS_WinUnmute")
    m.histTitleW = measure(S, T("IGUI_SNS_WinLastAlarms"))
    m.allW = maxOf2(S, "IGUI_SNS_WinShowAll", "IGUI_SNS_WinShowLess")
    m.buildW = measure(S, T("IGUI_SNS_WinBuild"))
    m.teleW = measure(S, T("IGUI_SNS_WinTeleport"))
    m.rmW = maxOf2(S, "IGUI_SNS_WinKeep", "IGUI_SNS_WinRemoveLoaded")
    local lbl = 0
    for _, k in ipairs({ "IGUI_SNS_WinColOwner", "IGUI_SNS_WinLocation", "IGUI_SNS_WinColWhere", "IGUI_SNS_WinColStatus" }) do
        lbl = max(lbl, measure(S, T(k) .. ":"))
    end
    m.looseLblW = lbl
    return m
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

local function placeRect(c, r)
    if c then
        place(c, r.x, r.y, r.w, r.h)
    end
end

local drawRow
local origRowFn, newRowFn = nil, nil

local function relayout(self)
    if self.isCollapsed or not self.list or not self.sortBox or not self.bInvites then
        return
    end
    local w, h = self.width, self.height
    local fS, fM = fontH(UIFont.Small), fontH(UIFont.Medium)
    local th = self.titleBarHeight and self:titleBarHeight() or 0
    local rh = self.resizeWidgetHeight and self:resizeWidgetHeight() or 0
    local key = w .. "|" .. h .. "|" .. fS .. "|" .. fM .. "|" .. th .. "|" .. rh .. "|" .. tostring(self.bInvites:isVisible())
        .. "|" .. #(self.sortBox.options or {}) .. "|" .. T("IGUI_SNS_WinSort") .. "|" .. tostring(isAdmin())
    if self.mztNLKey == key and self.mztNL then
        return
    end
    self.mztNLKey = key
    local m = metrics(self)
    local L = M.layout(m, w, h)
    self.mztNM, self.mztNL = m, L
    self.mztNetMinW, self.mztNetMinH = L.minW, L.minH
    local ctlH = m.ctlH
    place(self.sortBox, L.sortX, L.top, L.sortW, ctlH)
    self.sortBox.baseHeight = ctlH
    place(self.modeBtn, L.modeX, L.top, L.modeW, ctlH)
    place(self.bInvites, L.invX, L.top, L.invW, ctlH)
    local list = self.list
    place(list, L.listX, L.listY, L.listW, max(m.rowH, L.contentBot - L.listY))
    if list.itemheight ~= m.rowH then
        list.itemheight = m.rowH
        for _, it in ipairs(list.items or {}) do
            it.height = m.rowH
        end
    end
    if origRowFn and newRowFn and list.doDrawItem == origRowFn then
        list.doDrawItem = newRowFn                        -- a window created before this patch
    end
    placeRect(self.bOnOff, L.onOff)
    placeRect(self.bView, L.view)
    placeRect(self.bEdit, L.main[1])
    placeRect(self.bMap, L.main[2])
    placeRect(self.bMembers, L.main[3])
    placeRect(self.bSettings, L.main[4])
    placeRect(self.bStop, L.stop)
    placeRect(self.bMute, L.mute)
    placeRect(self.bAllAlarms, L.all)
    placeRect(self.bBuild, L.build)
    placeRect(self.bLooseTele, L.looseTele)
    placeRect(self.bLooseRm, L.looseRm)
    self.listY, self.skY, self.skH = L.listY, L.skY, L.skH
    self.detailX, self.detailY, self.detailW = L.dx, L.dy, L.dw
    self.mainY, self.netBtnY, self.alarmY, self.alarmH, self.histY = L.mainY, L.mainY, L.alarmY, L.alarmH, L.histY
end

-- ---------------------------------------------------------------------------
-- list rows (replace SNSNetWindow.drawRow: row height, dots and column widths follow the font)
-- ---------------------------------------------------------------------------
drawRow = function(list, y, item, alt)
    local Client = SNS.Client
    local FONT = UIFont.Small
    local fS = fontH(FONT)
    local r = item.item
    local w = list:getWidth()
    local rowH = list.itemheight or BASE_ROW_H
    if list.items[list.selected] == item then
        list:drawRect(0, y, w, rowH, 0.85, 0.28, 0.36, 0.48)
    elseif alt then
        list:drawRect(0, y, w, rowH, 0.35, 0.16, 0.16, 0.16)
    end
    local ty = y + floor((rowH - fS) / 2)
    local dot = max(8, floor(fS / 3))
    local right = w - 16                                   -- the scroll bar sits over the last 13 px
    if r.loose then
        local e = r.loose
        local c = colOffsets(w, COL_LOOSE)
        list:drawText(fit(FONT, r.name, c[2] - 12), 8 + c[1], ty, 0.92, 0.92, 0.92, 1, FONT)
        list:drawText(fit(FONT, r.owner, c[3] - c[2] - 10), 8 + c[2], ty, 0.92, 0.92, 0.92, 1, FONT)
        local wt = whereText(e[1] + 0.5, e[2] + 0.5)
        if e[6] then
            wt = T("IGUI_SNS_WinPending")
        end
        list:drawText(fit(FONT, wt, right - 8 - c[3]), 8 + c[3], ty, e[6] and RED[1] or 0.92, e[6] and RED[2] or 0.92, e[6] and RED[3] or 0.92, 1, FONT)
        return y + rowH
    end
    local n = r.net
    local c = colOffsets(w, COL_NET)
    local attacked = (isAdmin() or n.o == nil or n.o == myName()) and Client.netBuildings and SNSNetWindow.underAttack(Client.netBuildings(n))
    local ad = dot + 1
    list:drawText(fit(FONT, r.name, c[2] - 10 - (attacked and (ad + 6) or 0)), 8 + c[1], ty, 0.92, 0.92, 0.92, 1, FONT)
    if attacked then
        local bright = floor(getTimestampMs() / 500) % 2 == 0
        list:drawRect(8 + c[2] - ad - 5, y + floor((rowH - ad) / 2), ad, ad, 1, bright and 1 or 1, bright and 0.3 or 0.7, bright and 0.25 or 0.17)
    end
    local st, col = shortStatus(Client, n)
    list:drawRect(8 + c[2], y + floor((rowH - dot) / 2), dot, dot, 1, col[1], col[2], col[3])
    list:drawText(fit(FONT, st, c[3] - c[2] - dot - 11), 8 + c[2] + dot + 5, ty, col[1], col[2], col[3], 1, FONT)
    list:drawText(fit(FONT, whereText(r.cx or 0, r.cy or 0), right - 8 - c[3]), 8 + c[3], ty, 0.92, 0.92, 0.92, 1, FONT)
    return y + rowH
end

-- ---------------------------------------------------------------------------
-- sketch (replaces SNSNetWindow:drawSketch: legend wraps, north arrow and hint follow the font)
-- ---------------------------------------------------------------------------
local function drawNorth(Client, ui, cx, cy, len, mode, fS)
    local FONT = UIFont.Small
    local du, dv = Client.northDir(mode)
    local ex, ey = cx + du * len, cy + dv * len
    local function seg(x1, y1, x2, y2)
        local dx, dy = x2 - x1, y2 - y1
        local steps = max(1, floor(sqrt(dx * dx + dy * dy) / 1.5))
        for i = 0, steps do
            local f = i / steps
            ui:drawRect(x1 + dx * f - 1, y1 + dy * f - 1, 2, 2, 0.95, 0.9, 0.9, 0.9)
        end
    end
    seg(cx, cy, ex, ey)
    local px, py = -dv, du
    local head, half = max(6, floor(len * 0.4)), max(4, floor(len * 0.25))
    seg(ex, ey, ex - du * head + px * half, ey - dv * head + py * half)
    seg(ex, ey, ex - du * head - px * half, ey - dv * head - py * half)
    local txt = T("IGUI_SNS_North")
    local tw = measure(FONT, txt)
    ui:drawText(txt, floor(ex + du * (tw / 2 + 4) - tw / 2), floor(ey + dv * (fS / 2 + 4) - fS / 2), 1, 1, 1, 1, FONT)
end

local function drawSketch(self, n, x, y, w, h)
    local Client = SNS.Client
    local FONT = UIFont.Small
    local fS = fontH(FONT)
    self:drawRect(x, y, w, h, 0.85, 0.05, 0.05, 0.05)
    self:drawRectBorder(x, y, w, h, 0.8, 0.35, 0.35, 0.35)
    self.skRect = { x, y, w, h }
    self.skLamps = {}
    self.skHover = nil
    local pts = n.posts
    if #pts == 0 then
        return
    end
    local mode = Client.viewMode()
    local u0, v0, u1, v1 = 1e9, 1e9, -1e9, -1e9
    local function grow(wx, wy)
        local u, v = Client.project(wx, wy, mode)
        u0 = min(u0, u)
        v0 = min(v0, v)
        u1 = max(u1, u)
        v1 = max(v1, v)
    end
    for _, p in ipairs(pts) do
        grow(p[1] + 0.5, p[2] + 0.5)
    end
    for _, l in ipairs(n.lamps or {}) do
        grow(l[1] + 0.5, l[2] + 0.5)
    end
    -- legend: wraps below the view button's left edge, the plot starts under it
    local NL = self.mztNL
    local viewRes = (NL and NL.view) and (NL.view.w + 14) or 0
    local rowStep = fS + 2
    local lx0 = x + 8
    local lx, ly = lx0, y + 1
    local limit = x + w - 8 - viewRes
    local function legend(r, g, b, wd, ht, key)
        local txt = T(key)
        local need = wd + 4 + measure(FONT, txt)
        if lx > lx0 and lx + need > limit then
            lx, ly = lx0, ly + rowStep
        end
        self:drawRect(lx, ly + floor(fS / 2 - ht / 2), wd, ht, 1, r, g, b)
        self:drawText(txt, lx + wd + 4, ly, 0.6, 0.6, 0.6, 1, FONT)
        lx = lx + need + 10
    end
    legend(0.8, 0.8, 0.8, 6, 6, "IGUI_SNS_WinLegPost")
    legend(0.8, 0.25, 0.2, 5, 10, "IGUI_SNS_WinLegLamp")
    local zr, zg, zb = Client.zedColor(1)
    legend(zr, zg, zb, 5, 5, "IGUI_SNS_WinLegZedIn")
    zr, zg, zb = Client.zedColor(0)
    legend(zr, zg, zb, 5, 5, "IGUI_SNS_WinLegZed")
    zr, zg, zb = Client.zedColor(2)
    legend(zr, zg, zb, 5, 5, "IGUI_SNS_WinLegNpc")
    local areaTop = ly + rowStep + 4
    local areaBot = y + h - fS - 8
    local area = areaBot - areaTop
    local pad = max(22, fS + 8)                       -- room for the post numbers above the points
    local sw, sh = max(1, u1 - u0), max(1, v1 - v0)
    local sc = max(0.05, min((w - 2 * pad) / sw, (area - 2 * pad) / sh, 12))
    local ox = x + (w - sw * sc) / 2
    local oy = areaTop + (area - sh * sc) / 2
    local function P(wx, wy)
        local u, v = Client.project(wx, wy, mode)
        return ox + (u - u0) * sc, oy + (v - v0) * sc
    end
    local function inRect(px, py)
        return px >= x + 2 and px <= x + w - 2 and py >= y + 2 and py <= y + h - 2
    end
    for _, z in ipairs(Client.zedsOf(n.id) or {}) do
        local px, py = P(z[1], z[2])
        if inRect(px, py) then
            local r, g, b, ins = Client.zedColor(z[3] or 0)
            if ins and (z[3] or 0) >= 2 then
                self:drawRect(px - 3, py - 3, 6, 6, 1, 0.95, 0.25, 0.2)
            end
            self:drawRect(px - 2, py - 2, 4, 4, 1, r, g, b)
        end
    end
    local S = {}
    for i, p in ipairs(pts) do
        local sx, sy = P(p[1] + 0.5, p[2] + 0.5)
        S[i] = { sx, sy }
    end
    local mx, my = self:getMouseX(), self:getMouseY()
    local testing = Client.testLeft(n.id) > 0
    local checked = {}
    local tc = Client.testInfo(n.id)
    for _, k in ipairs(tc or {}) do
        checked[k] = true
    end
    for _, l in ipairs(n.links or {}) do
        local a, b = S[l[1]], S[l[2]]
        if a and b then
            local id = (l[1] < l[2]) and (l[1] .. "-" .. l[2]) or (l[2] .. "-" .. l[1])
            if l.broken then
                uiLine(self, a[1], a[2], b[1], b[2], 0.85, 0.25, 0.22, 0.9)
            elseif testing and checked[id] then
                uiLine(self, a[1], a[2], b[1], b[2], 0.35, 0.95, 0.4, 1)
            elseif testing then
                uiLine(self, a[1], a[2], b[1], b[2], 0.55, 0.55, 0.55, 0.9)
            else
                uiLine(self, a[1], a[2], b[1], b[2], 0.35, 0.67, 1.0, 0.95)
            end
        end
    end
    for k in pairs(n.cutSet or {}) do
        local i, j = k:match("^(%d+)|(%d+)$")
        local a, b = S[tonumber(i)], S[tonumber(j)]
        if a and b then
            local dx, dy = b[1] - a[1], b[2] - a[2]
            local len = sqrt(dx * dx + dy * dy)
            local steps = max(1, floor(len / 3))
            for s2 = 0, steps do
                if s2 % 4 < 2 then
                    local f = s2 / steps
                    self:drawRect(a[1] + dx * f - 1, a[2] + dy * f - 1, 2, 2, 0.9, 0.45, 0.45, 0.45)
                end
            end
        end
    end
    for i, q in ipairs(S) do
        self:drawRect(q[1] - 3, q[2] - 3, 7, 7, 1, 0.85, 0.85, 0.85)
        self:drawText(tostring(i), q[1] + 5, q[2] - fS + 1, 0.65, 0.65, 0.65, 1, FONT)
    end
    for _, l in ipairs(n.lamps or {}) do
        local px, py = P(l[1] + 0.5, l[2] + 0.5)
        local key = SNS.key(l[1], l[2], l[3])
        local hov = (mx - px) ^ 2 + (my - py) ^ 2 <= 81
        if hov then
            self.skHover = key
            self:drawRect(px - 5, py - 8, 10, 16, 1, 1, 0.75, 0.5)
        end
        self:drawRect(px - 3, py - 6, 6, 12, 1, 0.8, 0.25, 0.2)
        self.skLamps[#self.skLamps + 1] = { px, py, key }
    end
    -- north arrow: under the view button, the letter beside the tip
    local len = max(16, floor(fS * 0.6))
    local tw = measure(FONT, T("IGUI_SNS_North"))
    local viewH = (NL and NL.view) and NL.view.h or (fS + 8)
    drawNorth(Client, self, x + w - 14 - len - tw, y + 4 + viewH + 8 + len + fS + 4, len, mode, fS)
    local hint = self.skHover and T("IGUI_SNS_SkLampHint") or T("IGUI_SNS_SkOpen")
    self:drawText(fit(FONT, hint, w - 16), x + 8, y + h - fS - 4, 0.75, 0.75, 0.75, 1, FONT)
end

-- ---------------------------------------------------------------------------
-- window drawing (replaces the Networks part of SNSNetWindow:render)
-- ---------------------------------------------------------------------------
local function drawLoose(self, L, m)
    local FONT = UIFont.Small
    local fS = m.fS
    local dx, dy, dw = L.dx, L.dy, L.dw
    local bh = L.mainY - 10 - dy
    self:drawRect(dx, dy, dw, bh, 0.85, 0.11, 0.11, 0.11)
    self:drawRectBorder(dx, dy, dw, bh, 0.8, 0.4, 0.4, 0.4)
    local e = self:selectedLoose()
    if not e then
        return
    end
    local title = e[4] == "l" and T("IGUI_SNS_WinLamp") or T("IGUI_SNS_WinPost")
    self:drawText(fit(UIFont.Medium, title, dw - 20), dx + 10, dy + 8, 1, 1, 1, 1, UIFont.Medium)
    local y = dy + 8 + m.fM + 8
    local lines = {
        { T("IGUI_SNS_WinColOwner"), e[5] or "-" },
        { T("IGUI_SNS_WinLocation"), string.format("%d, %d, %d", e[1], e[2], e[3]) },
        { T("IGUI_SNS_WinColWhere"), whereText(e[1] + 0.5, e[2] + 0.5) },
        { T("IGUI_SNS_WinColStatus"), e[6] and T("IGUI_SNS_WinPending") or T("IGUI_SNS_WinLooseInfo") },
    }
    for _, l in ipairs(lines) do
        self:drawText(fit(FONT, l[1] .. ":", L.looseVx - dx - 16), dx + 12, y, 0.6, 0.6, 0.6, 1, FONT)
        self:drawText(fit(FONT, l[2], dx + dw - 10 - L.looseVx), L.looseVx, y, 0.92, 0.92, 0.92, 1, FONT)
        y = y + L.fh
    end
    y = y + 8
    for _, ln in ipairs(wrapLines(FONT, T("IGUI_SNS_WinLooseHelp"), dw - 24)) do
        if y + fS > dy + bh - 4 then
            break
        end
        self:drawText(ln, dx + 12, y, 0.55, 0.55, 0.55, 1, FONT)
        y = y + fS + 2
    end
end

local function drawHistory(self, L, m, n)
    local Client = SNS.Client
    local FONT = UIFont.Small
    local fh = L.fh
    local dx, dw = L.dx, L.dw
    local lim = L.contentBot
    local y = L.histY
    local head = dw
    if self.bAllAlarms and self.bAllAlarms:isVisible() then
        head = max(40, L.all.x - dx - 8)
    end
    local left = Client.testLeft(n.id)
    if left > 0 then
        local secs = ceil(left / 1000)
        self:drawText(fit(FONT, T("IGUI_SNS_WinTestLeft", string.format("%d:%02d", floor(secs / 60), secs % 60)), head), dx, y, 0.95, 0.82, 0.27, 1, FONT)
        y = y + fh
        local tc, tl, tlAt = Client.testInfo(n.id)
        local total, done = 0, 0
        local set = {}
        for _, k in ipairs(tc or {}) do
            set[k] = true
        end
        for _, l in ipairs(n.links or {}) do
            if not l.broken then
                total = total + 1
                local id = (l[1] < l[2]) and (l[1] .. "-" .. l[2]) or (l[2] .. "-" .. l[1])
                if set[id] then
                    done = done + 1
                end
            end
        end
        local c2 = (done >= total and total > 0) and GREEN or WHITE
        self:drawText(fit(FONT, T("IGUI_SNS_WinChecked", done, total), dw - 10), dx + 10, y, c2[1], c2[2], c2[3], 1, FONT)
        y = y + fh
        for i = 1, min(3, #(tl or {})) do
            if y + m.fS > lim then
                break
            end
            local e = tl[i]
            local ago = floor(((e[4] or 0) + (getTimestampMs() - (tlAt or getTimestampMs()))) / 1000)
            self:drawText(fit(FONT, T("IGUI_SNS_WinCrossAgo", e[1] .. "-" .. e[2], tostring(e[3] or "?"), ago), dw - 10), dx + 10, y, 0.8, 0.8, 0.8, 1, FONT)
            y = y + fh - 2
        end
        return
    end
    self:drawText(fit(FONT, T("IGUI_SNS_WinLastAlarms"), head), dx, y, 0.92, 0.92, 0.92, 1, FONT)
    y = y + fh
    local la = n.la or {}
    if #la == 0 then
        self:drawText(fit(FONT, T("IGUI_SNS_WinNoAlarms"), dw - 10), dx + 10, y, 0.5, 0.5, 0.5, 1, FONT)
    end
    local room = max(1, floor((lim - y) / (fh - 2)))
    local nShow = self.allAlarms and min(#la, room) or min(3, #la)
    for i = 1, nShow do
        if y + m.fS > lim then
            break
        end
        self:drawText(fit(FONT, alarmLine(la[i]), dw - 10), dx + 10, y, 0.85, 0.85, 0.85, 1, FONT)
        y = y + fh - 2
    end
end

local function drawNet(self, L, m, n)
    local Client = SNS.Client
    local FONT = UIFont.Small
    local fS = m.fS
    local dx, dy, dw = L.dx, L.dy, L.dw
    local onOffW = self.bOnOff:isVisible() and L.onOffW or 0
    local rowEnd = dx + dw - onOffW - 8
    local title = n.lbl or SNS.label(n.id, n.nm)
    title = fit(UIFont.Medium, title, max(60, floor((rowEnd - dx) * 0.5)))
    self:drawText(title, dx, L.titleY, 1, 1, 1, 1, UIFont.Medium)
    local sx = dx + measure(UIFont.Medium, title) + 14
    local st, col = shortStatus(Client, n)
    self:drawRect(sx, L.dotY, L.dot, L.dot, 1, col[1], col[2], col[3])
    local stat = ""
    for _, part in ipairs(statusParts(Client, n)) do
        stat = stat .. part[1]
    end
    if not n.off and not Client.alarmOn(n.id) and Client.insideOf(n.id) == 0 and stat == T("IGUI_SNS_WinOn") then
        stat = T("IGUI_SNS_WinAllQuiet")
    end
    local ownNet = isAdmin() or n.o == nil or n.o == myName()
    local NB = ownNet and Client.netBuildings and Client.netBuildings(n) or nil
    local attacked = NB and SNSNetWindow.underAttack(NB)
    local statX = sx + L.dot + 6
    local room = max(30, rowEnd - statX)
    if attacked then
        local at = "  -  " .. T("IGUI_SNS_WinUnderAttack")
        if measure(FONT, stat) + measure(FONT, at) > room then
            -- both together do not fit: the status keeps what it needs up to half the room, the warning gets the rest
            stat = fit(FONT, stat, min(measure(FONT, stat), max(floor(room / 2), room - measure(FONT, at))))
            at = fit(FONT, at, room - measure(FONT, stat))
        end
        self:drawText(stat, statX, L.statY, col[1], col[2], col[3], 1, FONT)
        self:drawText(at, statX + measure(FONT, stat), L.statY, 1, 0.3, 0.25, 1, FONT)
    else
        self:drawText(fit(FONT, stat, room), statX, L.statY, col[1], col[2], col[3], 1, FONT)
    end
    local det = (n.det == "z" and T("IGUI_SNS_DetectZombies")) or (n.det == "n" and T("IGUI_SNS_DetectNpcs")) or T("IGUI_SNS_DetectAll")
    local cx, cy = centerOf(n.posts)
    local owner = T("IGUI_SNS_WinInfoOwner", n.o or "-")
    if n.r and n.r ~= "o" then
        owner = owner .. " (" .. T("IGUI_SNS_WinYourRole", T(SNS.ROLE_KEYS[n.r] or "IGUI_SNS_RoleMember")) .. ")"
    end
    local info = owner .. "  -  " .. T("IGUI_SNS_WinInfoPosts", #n.posts, SNS.MAX_POSTS, isOpen(n) and T("IGUI_SNS_WinOpenRing") or T("IGUI_SNS_WinClosed"))
        .. "  -  " .. T("IGUI_SNS_WinInfoLamps", #(n.lamps or {})) .. "  -  " .. det .. "  -  " .. whereText(cx, cy)
    self:drawText(fit(FONT, info, dw), dx, L.infoY, 0.62, 0.62, 0.62, 1, FONT)
    self:drawSketch(n, dx, L.skY, dw, L.skH)
    if Client.alarmOn(n.id) then
        local ay = L.alarmY
        self:drawRect(dx, ay, dw, L.alarmH, 0.9, 0.24, 0.08, 0.07)
        self:drawRectBorder(dx, ay, dw, L.alarmH, 1, 0.6, 0.24, 0.2)
        local e = (n.la or {})[1]
        local txt = T("IGUI_SNS_WinAlarmBar")
        if e then
            if e.a and e.b then
                txt = txt .. "  " .. T("IGUI_SNS_WinPosts", e.a .. "-" .. e.b)
            end
            if e.v then
                txt = txt .. "  " .. T("IGUI_SNS_WinVia", e.v)
            end
            txt = txt .. "  (" .. gameTimeText(e) .. ")"
        end
        self:drawText(fit(FONT, txt, L.stop.x - dx - 20), dx + 10, ay + floor((L.alarmH - fS) / 2), 1, 0.42, 0.36, 1, FONT)
    end
    drawHistory(self, L, m, n)
end

local function drawPage(self)
    local Client = SNS.Client
    local L, m = self.mztNL, self.mztNM
    local w = self.width
    local FONT = UIFont.Small
    local fS = m.fS
    self:drawText(T("IGUI_SNS_WinSort"), L.sortLbl.x, L.sortLbl.y, 0.92, 0.92, 0.92, 1, FONT)
    if self.bInvites:isVisible() and (self.inviteN or 0) > 0 then
        local txt = tostring(self.inviteN)
        self:drawRect(L.badgeX, L.badgeY, L.badgeW, L.badge, 1, 0.78, 0.22, 0.18)
        self:drawText(txt, L.badgeX + floor((L.badgeW - measure(FONT, txt)) / 2), L.badgeY + floor((L.badge - fS) / 2), 1, 1, 1, 1, FONT)
    end
    local room = w - PAD - L.countX
    if room >= 40 then
        local cnt = T(self.mode == "loose" and "IGUI_SNS_WinCountLoose" or "IGUI_SNS_WinCount", self.count or 0)
        self:drawText(fit(FONT, cnt, room), L.countX, L.sortLbl.y, 0.6, 0.6, 0.6, 1, FONT)
    end
    local hy = L.hy
    self:drawRect(L.listX, hy, L.listW, m.rowH, 0.9, 0.16, 0.16, 0.16)
    self:drawRectBorder(L.listX, hy, L.listW, m.rowH, 0.8, 0.4, 0.4, 0.4)
    local fy = hy + floor((m.rowH - fS) / 2)
    local loose = self.mode == "loose"
    local cols = colOffsets(L.listW, loose and COL_LOOSE or COL_NET)
    local heads = loose and { "IGUI_SNS_WinColKind", "IGUI_SNS_WinColOwner", "IGUI_SNS_WinColWhere" }
        or { "IGUI_SNS_WinColName", "IGUI_SNS_WinColStatus", "IGUI_SNS_WinColWhere" }
    for i, k in ipairs(heads) do
        local hx = L.listX + 8 + cols[i]
        local nextX = cols[i + 1] and (L.listX + 8 + cols[i + 1]) or (L.listX + L.listW)
        self:drawText(clip(FONT, T(k), nextX - hx - 6), hx, fy, 1, 1, 1, 1, FONT)
    end
    self:drawText(fit(FONT, T("IGUI_SNS_WinHintShort"), w - 2 * PAD), PAD, L.hintY, 0.55, 0.55, 0.55, 1, FONT)
    self:drawRect(PAD, L.footY, w - 2 * PAD, 1, 0.8, 0.4, 0.4, 0.4)
    local who = isAdmin() and self:ownerFilter()
    if who then
        local closeX = self.bClose and self.bClose:getX() or (w - 100)
        self:drawText(fit(FONT, T("IGUI_SNT_AdminFilterOn", who), closeX - PAD - 12), PAD, L.closeRowY + floor((m.ctlH - fS) / 2), 0.95, 0.47, 0.43, 1, FONT)
    end
    if loose then
        drawLoose(self, L, m)
        return
    end
    local n = self:selectedNet()
    if not n then
        self:drawText(fit(FONT, T("IGUI_SNS_WinNone"), L.dw - 12), L.dx + 12, L.dy + 12, 0.6, 0.6, 0.6, 1, FONT)
        return
    end
    drawNet(self, L, m, n)
end

-- ---------------------------------------------------------------------------
-- install
-- ---------------------------------------------------------------------------
local function guarded(name, mine, orig)
    local failed = false
    return function(...)
        if failed then
            return orig(...)
        end
        local ok, res = pcall(mine, ...)
        if ok then
            return res
        end
        failed = true
        print("[MZT] SentinelTurrets Networks page " .. name .. " fix disabled: " .. tostring(res))
        return orig(...)
    end
end

local function patchClass()
    local C = SNSNetWindow
    if not C or C._mztNetPageApplied or not ISCollapsableWindow or not SNS or not SNS.Client then
        return
    end
    -- the window frame fix (MZTSentinelTurretsFix) wraps prerender first: its tab bar / page / close button layout must
    -- run before this page is placed, so this patch goes on top of it (the fix calls install() once it is in place)
    if not C._mztSentinelFixApplied then
        return
    end
    if type(C.prerender) ~= "function" or type(C.render) ~= "function" then
        return
    end
    C._mztNetPageApplied = true
    local origPre, origRender, origSketch, origRow = C.prerender, C.render, C.drawSketch, C.drawRow
    local layoutFailed, drawFailed = false, false

    C.prerender = function(self)
        origPre(self)
        if not layoutFailed then
            local ok, err = pcall(relayout, self)
            if not ok then
                layoutFailed = true
                self.mztNL = nil
                print("[MZT] SentinelTurrets Networks page layout fix disabled: " .. tostring(err))
            end
        end
    end

    C.render = function(self)
        if self.tab == "nets" and self.mztNL and not layoutFailed and not drawFailed then
            ISCollapsableWindow.render(self)
            local ok, err = pcall(drawPage, self)
            if ok then
                return
            end
            drawFailed = true
            print("[MZT] SentinelTurrets Networks page drawing fix disabled: " .. tostring(err))
        end
        return origRender(self)
    end

    if type(origSketch) == "function" then
        C.drawSketch = guarded("sketch", drawSketch, origSketch)
    end
    if type(origRow) == "function" then
        origRowFn = origRow
        newRowFn = guarded("row", drawRow, origRow)
        C.drawRow = newRowFn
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
