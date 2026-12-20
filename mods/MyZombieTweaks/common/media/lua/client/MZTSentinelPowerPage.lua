-- MyZombieTweaks: Junkyard Sentinel Turrets & Defense Systems (SentinelTurrets) "Utilities" (power) tab, font-aware layout.
-- Upstream (client/SNT/SNT_PowerClient.lua, SNTPowerPanel) has two problems:
-- 1) It reads the panel width once in createChildren (rx/rw, the list size, the ON and "Show range" buttons), but
--    MZTSentinelTurretsFix resizes the panel every frame with the window: the page keeps its old width and the list
--    its old height while the boxes below stretch with the live height.
-- 2) Every offset is a constant for a 16 px Small font (tiles 92 px high with the lines at y+9/+36/h-22, part rows
--    centred for 15 px text, column x at 40 % / 53 % of the box, battery cells 18 px under the cabinet line, "today"
--    labels 17 px over their values, graph labels 18 px over the axis). With big font options the texts overlap.
-- Here the children follow the panel every frame (prerender) and the page is drawn again from the real font heights
-- and text widths (render, list rows, the name double-click area). Upstream data and helpers (SNT.PowerUI) are used
-- as they are; on any error the patched function falls back to upstream for good and logs once.
-- Chinese text lives in upstream's translation keys (IGUI_SNT_PW_*); no Chinese in this file.

if isServer and isServer() then
    return
end

local FIX_VERSION = "0.3.44"

local M = _G.MZTSentinelPowerPage or {}
_G.MZTSentinelPowerPage = M
M.VERSION = FIX_VERSION

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local BASE_CTL_H = 26                    -- upstream button height
local LIST_W_MIN, LIST_W_MAX = 300, 420
local BOX_GAP = 8
local ARROW_GAP = 40                     -- room between two tiles for the arrow (upstream)
local FIT_CACHE_MAX = 400

local C_SUN = { 1.0, 0.82, 0.25 }
local C_BAT = { 0.36, 0.82, 0.45 }
local C_RED = { 0.92, 0.33, 0.28 }
local C_USE = { 1.0, 0.56, 0.32 }
local C_BLUE = { 0.45, 0.65, 1.0 }
local C_NIGHT = { 0.62, 0.66, 0.85 }
local C_GREY = { 0.62, 0.62, 0.64 }
local C_HINT = { 0.98, 0.88, 0.55 }
local SEG = { { 0.9, 0.35, 0.24 }, { 0.92, 0.51, 0.2 }, { 0.94, 0.67, 0.16 }, { 0.9, 0.82, 0.12 }, { 0.75, 0.84, 0.16 },
              { 0.39, 0.82, 0.43 }, { 0.39, 0.82, 0.43 }, { 0.39, 0.82, 0.43 }, { 0.39, 0.82, 0.43 }, { 0.39, 0.82, 0.43 } }

local function fonts()
    local S = UIFont.Small
    local Md = UIFont.Medium or S
    return S, Md, UIFont.Large or Md
end

local function T(k, ...)
    if SNT and SNT.text then
        return SNT.text(k, ...)
    end
    return getText(k, ...)
end

local function fh(font)
    return getTextManager():getFontHeight(font)
end

local function tw(font, s)
    return getTextManager():MeasureStringX(font, s)
end

local function dim(c, f)
    return c[1] * f, c[2] * f, c[3] * f
end

local function lvlCol(f, PW)
    if f < ((PW and PW.LOW) or 0.2) then
        return C_RED
    end
    if f < 0.5 then
        return C_SUN
    end
    return C_BAT
end

local ICON = {}
local function ico(n)
    if ICON[n] == nil then
        ICON[n] = (getTexture and getTexture("media/textures/SNT_PwIco_" .. n .. ".png")) or false
    end
    return ICON[n] or nil
end

-- ---------------------------------------------------------------------------
-- text helpers
-- ---------------------------------------------------------------------------
-- drop the last UTF-8 character (never leaves half a CJK character behind)
local function dropLast(s)
    local i = #s
    while i > 1 do
        local b = s:byte(i)
        if b < 0x80 or b >= 0xC0 then
            break
        end
        i = i - 1
    end
    return s:sub(1, i - 1)
end

local fitCache, fitCount = {}, 0
function M.fit(font, s, w)
    s = tostring(s or "")
    w = floor(w)
    if s == "" or w <= 0 then
        return ""
    end
    if tw(font, s) <= w then
        return s
    end
    local key = tostring(font) .. "|" .. fh(font) .. "|" .. w .. "|" .. s
    local hit = fitCache[key]
    if hit then
        return hit
    end
    local out = ""
    if tw(font, "...") <= w then
        local t = s
        while #t > 0 and tw(font, t .. "...") > w do
            t = dropLast(t)
        end
        out = t .. "..."
    end
    if fitCount >= FIT_CACHE_MAX then
        fitCache, fitCount = {}, 0
    end
    fitCache[key] = out
    fitCount = fitCount + 1
    return out
end

-- at most two lines; the second one ends with "..." when the text needs more
function M.wrap2(font, s, w)
    s = tostring(s or "")
    if s == "" then
        return {}
    end
    if tw(font, s) <= w then
        return { s }
    end
    local F = _G.MZTSentinelTurretsFix
    local lines = (F and F.wrap) and F.wrap(font, s, w) or nil
    if type(lines) ~= "table" or #lines == 0 then
        return { M.fit(font, s, w) }
    end
    local out = { M.fit(font, lines[1], w) }
    if lines[2] then
        local second = lines[2]
        if lines[3] then
            second = second .. " " .. lines[3]
        end
        out[2] = M.fit(font, second, w)
    end
    return out
end

-- every text goes through here; M.onText (tests only) sees the text, its place and the box it belongs to
local curBox = nil
local function put(ui, s, x, y, r, g, b, a, font)
    if s == nil or s == "" then
        return
    end
    ui:drawText(s, x, y, r, g, b, a, font)
    local hook = M.onText
    if hook then
        hook(s, x, y, font, curBox)
    end
end

local function setBox(x, y, w, h, name)
    if M.onText then
        curBox = { x = x, y = y, w = w, h = h, name = name }
    end
end

-- ---------------------------------------------------------------------------
-- metrics and the page frame (pure: numbers in, numbers out)
-- ---------------------------------------------------------------------------
function M.metrics()
    local FS, FM, FL = fonts()
    local fS, fM, fL = fh(FS), fh(FM), fh(FL)
    local m = { fS = fS, fM = fM, fL = fL }
    m.ctlH = max(BASE_CTL_H, fS + 10)
    m.hdrH = max(m.ctlH, fM + 6)
    m.pad = max(6, floor(fS / 3))
    m.ic = max(24, fS + 4)                 -- tile icon
    m.cardH = max(22, fS + 6)              -- title strip of a box
    m.pillH = fS + 4
    -- list rows: name line, then the charge bar (upstream: name at +7, bar at +30, 8 high, row 48)
    m.rowNameY = max(7, floor(fS / 4))
    m.rowBarY = max(30, m.rowNameY + fS + 6)
    m.rowH = max(48, m.rowBarY + 8 + m.rowNameY + 1)
    m.partRowH = max(30, fS + 12)
    m.useRowH = max(26, fS + 8)
    m.todayH = max(44, 2 * fS + 12, fM + 10)
    m.gap = max(10, floor(fS / 2))
    return m
end

-- frame: the list on the left, the detail column, the ON button (top right), "Show range" (bottom left of the detail)
-- btn = { onW, rangeW, renameW }
function M.frame(m, w, h, btn)
    local L = {}
    L.listW = max(LIST_W_MIN, min(LIST_W_MAX, floor(w * 0.26)))
    L.rx = L.listW + 16
    L.rw = max(0, w - L.rx)
    L.hdrH = m.hdrH
    L.onW = btn.onW
    L.onX = w - btn.onW
    L.onY = floor((m.hdrH - m.ctlH) / 2)
    L.rangeW = btn.rangeW
    L.rangeY = h - m.ctlH
    L.renameW = btn.renameW
    L.renameY = L.onY
    L.bottom = h - m.ctlH - 8              -- the boxes end here
    return L
end

function M.partsNeed(m)
    return m.cardH + 5 + 4 * (m.partRowH + 3) + 3
end

function M.batteriesNeed(m, nCabs)
    return m.cardH + 6 + max(1, nCabs) * (m.fS + 4 + m.fS + 6 + 6)
end

function M.lowerNeed(m)
    return m.cardH + 4 + (m.useRowH + 2) + 4 + m.todayH + 6
end

-- heights of the two box rows from the room left under the top part
function M.boxRows(m, avail, nCabs)
    local need1 = max(M.partsNeed(m), M.batteriesNeed(m, nCabs))
    local h1 = max(need1, min(floor(avail * 0.4), need1 + 2 * m.fS))
    local h2 = avail - h1 - BOX_GAP
    -- upper row only when it fits whole (a window too short for it shows the top part alone)
    return h1, h2, avail >= need1, h2 >= M.lowerNeed(m)
end

local function place(c, x, y, w, h)
    if not c then
        return
    end
    if x and c:getX() ~= x then
        c:setX(x)
    end
    if y and c:getY() ~= y then
        c:setY(y)
    end
    if w and c:getWidth() ~= w then
        c:setWidth(w)
    end
    if h and c:getHeight() ~= h then
        c:setHeight(h)
    end
end

local function buttonWidths(self)
    local FS = fonts()
    return {
        onW = max(90, max(tw(FS, "ON"), tw(FS, "OFF")) + 28),
        rangeW = max(150, tw(FS, T("IGUI_SNT_PW_ShowRange")) + 28),
        renameW = max(80, max(tw(FS, T("IGUI_SNT_PW_Rename")), tw(FS, T("IGUI_SNT_PW_Save"))) + 24),
    }
end

-- buttons = false once the page drawing fell back to upstream: upstream render draws its footer hint at fixed pixels,
-- so the buttons keep the place they had (the list and the rows still follow the panel)
local function relayout(self, P, buttons)
    local w, h = self:getWidth(), self:getHeight()
    local m = M.metrics()
    local key = w .. "|" .. h .. "|" .. m.fS .. "|" .. m.fM .. "|" .. m.fL .. "|" .. tostring(buttons)
    if self.mztKey == key and self.mztL then
        return
    end
    local L = M.frame(m, w, h, buttonWidths(self))
    self.mztKey, self.mztM, self.mztL = key, m, L
    self.rx, self.rw = L.rx, L.rw
    local list = self.list
    if list then
        place(list, 0, 0, L.listW, h)
        list.mztM = m
        if list.itemheight ~= m.rowH then
            list.itemheight = m.rowH
            for _, it in ipairs(list.items or {}) do
                it.height = m.rowH
            end
        end
        if P and P.drawRow and list.doDrawItem ~= P.drawRow then
            list.doDrawItem = P.drawRow
        end
    end
    if not buttons then
        return
    end
    place(self.bOn, L.onX, L.onY, L.onW, m.ctlH)
    place(self.bRange, L.rx, L.rangeY, L.rangeW, m.ctlH)
    place(self.bRename, nil, L.renameY, L.renameW, m.ctlH)
    -- the entry leaves room for the Save button and the widest state pill before the ON button
    local FS = fonts()
    local stateW = 0
    for _, k in ipairs({ "IGUI_SNT_PW_StateOff", "IGUI_SNT_PW_StateOn", "IGUI_SNT_PW_StateEmpty" }) do
        stateW = max(stateW, tw(FS, T(k)))
    end
    stateW = 8 + max(7, floor(m.fS / 3)) + 6 + stateW + 10
    local entryW = max(m.fM * 3, min(max(260, m.fM * 8), L.onX - 10 - L.rx - 10 - L.renameW - 10 - stateW))
    place(self.entry, L.rx, 0, entryW, m.hdrH)
end

-- ---------------------------------------------------------------------------
-- drawing pieces
-- ---------------------------------------------------------------------------
local function pill(ui, m, xr, y, text, col)
    local FS = fonts()
    local w = tw(FS, text) + 14
    ui:drawRect(xr - w, y, w, m.pillH, 0.95, dim(col, 0.25))
    put(ui, text, xr - w + 7, y + 2, col[1], col[2], col[3], 1, FS)
    return w
end

local function arrow(ui, x, y, col, on)
    local a = on and 1 or 0.3
    ui:drawRect(x, y - 3, 16, 6, a, col[1], col[2], col[3])
    for i = 0, 7 do
        ui:drawRect(x + 16 + i, y - 8 + i, 1, 16 - 2 * i, a, col[1], col[2], col[3])
    end
end

-- a box with a title strip; the right text is cut to the room next to the title (and left out when there is none)
local function card(ui, m, x, y, w, h, title, right, rc, name)
    local FS = fonts()
    ui:drawRect(x, y, w, h, 0.95, 0.086, 0.09, 0.105)
    ui:drawRectBorder(x, y, w, h, 1, 0.24, 0.25, 0.28)
    ui:drawRect(x + 1, y + 1, w - 2, m.cardH, 1, 0.133, 0.141, 0.165)
    setBox(x, y, w, h, name)
    local ty = y + 1 + floor((m.cardH - m.fS) / 2)
    local t = M.fit(FS, title, w - 20)
    put(ui, t, x + 10, ty, 0.92, 0.92, 0.92, 1, FS)
    if right then
        local room = w - 20 - tw(FS, t) - 16
        if room >= 2 * m.fS then
            local r = M.fit(FS, right, room)
            rc = rc or C_GREY
            put(ui, r, x + w - 10 - tw(FS, r), ty, rc[1], rc[2], rc[3], 1, FS)
        end
    end
end

-- one of the three tiles (making -> batteries -> base)
local function tileLines(m, w, line)
    local FS = fonts()
    return M.wrap2(FS, line or "", w - 24)
end

local function tileH(m, nLines)
    local row1 = max(m.ic, m.fM, m.pillH)
    return m.pad + row1 + 4 + m.fL + 4 + max(1, nLines) * (m.fS + 2) + m.pad
end

local function tile(ui, m, x, y, w, h, col, iconName, title, tag, big, lines)
    local FS, FM, FL = fonts()
    ui:drawRect(x, y, w, h, 0.95, dim(col, 0.16))
    ui:drawRectBorder(x, y, w, h, 1, col[1], col[2], col[3])
    ui:drawRectBorder(x + 1, y + 1, w - 2, h - 2, 0.6, col[1], col[2], col[3])
    setBox(x, y, w, h, "tile")
    local row1 = max(m.ic, m.fM, m.pillH)
    local t = iconName and ico(iconName)
    if t then
        ui:drawTextureScaled(t, x + 10, y + m.pad + floor((row1 - m.ic) / 2), m.ic, m.ic, 1, 1, 1, 1)
    end
    local tagW = 0
    if tag and tag ~= "" then
        tag = M.fit(FS, tag, floor((w - 24) / 2))
        tagW = pill(ui, m, x + w - 8, y + m.pad + floor((row1 - m.pillH) / 2), tag, col)
    end
    local tx = x + 16 + m.ic
    put(ui, M.fit(FM, title, x + w - 8 - tagW - 8 - tx), tx, y + m.pad + floor((row1 - m.fM) / 2), col[1], col[2], col[3], 1, FM)
    local by = y + m.pad + row1 + 4
    put(ui, M.fit(FL, big, w - 24), x + 12, by, col[1], col[2], col[3], 1, FL)
    local ly = by + m.fL + 4
    for i, ln in ipairs(lines or {}) do
        put(ui, ln, x + 12, ly + (i - 1) * (m.fS + 2), 0.88, 0.88, 0.88, 1, FS)
    end
end

-- the top: name, state, ON / OFF, hints, the three tiles, the sum, the charge bar; returns y below it
local function drawTop(self, s, m, L, x0, w)
    local FS, FM, FL = fonts()
    local UI, PW = SNT.PowerUI, SNT.Power
    local pl = getSpecificPlayer(0)
    local may = pl and SNT.mayOwner(pl, s.o, "turret")
    local canRename = pl ~= nil and SNT.mayOwner(pl, s.o, "rename")
    local right = L.onX - 10
    local state, sc
    if not s.on then
        state, sc = T("IGUI_SNT_PW_StateOff"), C_GREY
    elseif s.ac then
        state, sc = T("IGUI_SNT_PW_StateOn"), C_BAT
    else
        state, sc = T("IGUI_SNT_PW_StateEmpty"), C_USE
    end
    local dot = max(7, floor(m.fS / 3))
    local renW = canRename and (L.renameW + 10) or 0
    local editing = self.entry:isVisible()
    -- the name keeps at least three characters (or the entry its width); the state text gives way first
    local nameMin = editing and (self.entry:getWidth() + 10) or (min(tw(FM, PW.nameOf(s)), m.fM * 3) + 14)
    state = M.fit(FS, state, right - x0 - nameMin - renW - (8 + dot + 6 + 10))
    local pillW = 8 + dot + 6 + tw(FS, state) + 10
    setBox(x0, 0, max(0, right - x0), L.hdrH, "header")
    local nw
    if editing then
        nw = self.entry:getWidth() + 10
    else
        local nameMax = right - x0 - renW - pillW - 10 - 14
        local nm = M.fit(FM, PW.nameOf(s), nameMax)
        put(self, nm, x0, floor((L.hdrH - m.fM) / 2), 1, 1, 1, 1, FM)
        nw = tw(FM, nm) + 14
    end
    self.mztNameW = nw
    self.bRename:setVisible(canRename == true)
    if canRename then
        self.bRename:setX(x0 + nw)
        self.bRename.title = self.entry:isVisible() and T("IGUI_SNT_PW_Save") or T("IGUI_SNT_PW_Rename")
        nw = nw + renW
    end
    local sx = x0 + nw
    local ph = m.fS + 6
    local py = floor((L.hdrH - ph) / 2)
    self:drawRect(sx, py, pillW, ph, 0.9, dim(sc, 0.25))
    self:drawRect(sx + 8, py + floor((ph - dot) / 2), dot, dot, 1, sc[1], sc[2], sc[3])
    put(self, state, sx + 8 + dot + 6, py + 3, sc[1], sc[2], sc[3], 1, FS)
    if s.ld == nil then
        local nx = sx + pillW + 10
        local room = right - nx
        if room >= 2 * m.fS then
            put(self, M.fit(FS, T("IGUI_SNT_PW_NotLoaded"), room), nx, floor((L.hdrH - m.fS) / 2), 0.6, 0.7, 0.85, 1, FS)
        end
    end
    self.bOn.title = s.on and "ON" or "OFF"
    self.bOn.backgroundColor = s.on and { r = 0.18, g = 0.54, b = 0.27, a = 1 } or { r = 0.25, g = 0.25, b = 0.25, a = 1 }
    self.bOn:setEnable(may == true)
    -- hints (the row is always kept, so the tiles do not jump)
    local hy = L.hdrH + 4
    local hintH = m.fS + 6
    local hints = UI.hints(s)
    if #hints > 0 then
        self:drawRect(x0, hy, w, hintH, 0.95, 0.24, 0.2, 0.08)
        self:drawRectBorder(x0, hy, w, hintH, 1, 0.5, 0.43, 0.16)
        setBox(x0, hy, w, hintH, "hints")
        local bang = tw(FS, "!")
        put(self, "!", x0 + 8, hy + 3, C_SUN[1], C_SUN[2], C_SUN[3], 1, FS)
        put(self, M.fit(FS, table.concat(hints, "  -  "), w - 8 - bang - 8 - 8), x0 + 8 + bang + 8, hy + 3, C_HINT[1], C_HINT[2], C_HINT[3], 1, FS)
    end
    -- tiles
    local ty = hy + hintH + 6
    local tw3 = floor((w - 2 * ARROW_GAP) / 3)
    local prod, use = tonumber(s.prod) or 0, tonumber(s.use) or 0
    local cap = tonumber(s.cap) or 0
    local net = UI.net(s)
    local day = (tonumber(s.sun) or 0) > 0.02
    local kwh = UI.kwh
    local l1 = tileLines(m, tw3, T("IGUI_SNT_PW_SunWind", floor((tonumber(s.sun) or 0) * 100 + 0.5) .. "%", tonumber(s.kph) or 0))
    local bc, btag, bbig
    if cap <= 0 then
        bc, btag, bbig = C_GREY, T("IGUI_SNT_PW_TagNone"), "--"
    elseif net > 0.0005 and UI.pct(s) < 100 then
        bc, btag, bbig = C_BAT, T("IGUI_SNT_PW_TagCharging"), UI.kw(net)
    elseif net < -0.0005 then
        bc, btag, bbig = C_RED, T("IGUI_SNT_PW_TagDraining"), UI.kw(-net)
    else
        bc, btag, bbig = C_BAT, T(UI.pct(s) >= 100 and "IGUI_SNT_PW_TagFull" or "IGUI_SNT_PW_TagIdle"), UI.kw(0)
    end
    local bline = (cap > 0) and (T("IGUI_SNT_PW_Stored", kwh(s.e), kwh(cap)) .. "  -  " .. UI.timeText(s)) or T("IGUI_SNT_PW_NoBatteries")
    local l2 = tileLines(m, tw3, bline)
    local things = 0
    for _, g in ipairs(s.dv or {}) do
        things = things + (tonumber(g.n) or 0)
    end
    local l3 = tileLines(m, tw3, T("IGUI_SNT_PW_ThingsOn", things))
    local th = tileH(m, max(#l1, #l2, #l3))
    local mc = day and C_SUN or C_NIGHT
    tile(self, m, x0, ty, tw3, th, mc, day and "sun" or "moon", T("IGUI_SNT_PW_TileMaking"),
         UI.sunText(s.sun) .. ", " .. UI.windText(s.wind), UI.kw(prod), l1)
    arrow(self, x0 + tw3 + 8, ty + floor(th / 2), C_SUN, prod > 0.0005)
    tile(self, m, x0 + tw3 + ARROW_GAP, ty, tw3, th, bc, "battery", T("IGUI_SNT_PW_TileBatteries"), btag, bbig, l2)
    local feed = s.ac == true
    arrow(self, x0 + 2 * tw3 + ARROW_GAP + 8, ty + floor(th / 2), (net < -0.0005) and C_RED or C_USE, feed)
    local utag = (not s.on) and T("IGUI_SNT_PW_TagOff") or (s.ac and T("IGUI_SNT_PW_TagUsing") or T("IGUI_SNT_PW_TagNoPower"))
    tile(self, m, x0 + 2 * tw3 + 2 * ARROW_GAP, ty, tw3, th, C_USE, "house", T("IGUI_SNT_PW_TileBase"), utag, UI.kw(use), l3)
    -- the sum
    local sy = ty + th + 6
    local sum
    if not feed then
        sum = T("IGUI_SNT_PW_SumOff", string.format("%.2f", prod))
    elseif net >= 0 then
        sum = T("IGUI_SNT_PW_SumIn", string.format("%.2f", prod), string.format("%.2f", use), string.format("%.2f", net))
    else
        sum = T("IGUI_SNT_PW_SumOut", string.format("%.2f", prod), string.format("%.2f", use), string.format("%.2f", -net))
    end
    setBox(x0, sy, w, m.fS, "sum")
    sum = M.fit(FS, sum, w)
    put(self, sum, x0 + floor((w - tw(FS, sum)) / 2), sy, 0.8, 0.8, 0.8, 1, FS)
    -- the charge bar
    local by, bh = sy + m.fS + 6, max(30, m.fL + 8)
    local pc = UI.pct(s)
    local pt = pc .. " %"
    local pw = tw(FL, pt) + 16
    self:drawRect(x0, by, w, bh, 1, 0.04, 0.04, 0.05)
    self:drawRectBorder(x0, by, w, bh, 1, 0.4, 0.4, 0.42)
    setBox(x0, by, w, bh, "bar")
    local segW = (w - pw - 8 - 9 * 4) / 10
    local lit = floor(pc / 10 + 0.5)
    for i = 1, 10 do
        local c = SEG[i]
        if i <= lit then
            self:drawRect(x0 + 4 + (i - 1) * (segW + 4), by + 4, segW, bh - 8, 1, c[1], c[2], c[3])
        else
            self:drawRect(x0 + 4 + (i - 1) * (segW + 4), by + 4, segW, bh - 8, 1, 0.17, 0.17, 0.18)
        end
    end
    local pcol = lvlCol(pc / 100, PW)
    put(self, pt, x0 + w - pw + 6, by + floor((bh - m.fL) / 2), pcol[1], pcol[2], pcol[3], 1, FL)
    return by + bh + 8
end

-- box "Parts": single outputs, a click lights them up
local function drawParts(self, s, m, x, y, w, h)
    local FS = fonts()
    local UI, PW = SNT.PowerUI, SNT.Power
    card(self, m, x, y, w, h, T("IGUI_SNT_PW_Parts"), T("IGUI_SNT_PW_PartsHint"), nil, "parts")
    local net = UI.net(s)
    local ps, pwn = tonumber(s.ps) or 0, tonumber(s.pw) or 0
    local sk, wk = tonumber(s.sk) or 0, tonumber(s.wk) or 0
    local cabCol = (net < -0.0005) and C_RED or C_BAT
    local cabWord = (tonumber(s.cap) or 0) <= 0 and T("IGUI_SNT_PW_TagNone")
        or ((net > 0.0005) and T("IGUI_SNT_PW_TagCharging") or ((net < -0.0005) and T("IGUI_SNT_PW_TagDraining") or T("IGUI_SNT_PW_TagIdle")))
    local rows = {
        { k = "s", icon = "panel", name = T("IGUI_SNT_PW_Solars"), n = ps .. " / " .. PW.LIMIT.s,
          det = ps .. " x " .. string.format("%.2f", sk), kw = UI.kw(ps * sk), col = C_SUN },
        { k = "w", icon = "wind", name = T("IGUI_SNT_PW_Winds"), n = pwn .. " / " .. PW.LIMIT.w,
          det = pwn .. " x " .. string.format("%.2f", wk), kw = UI.kw(pwn * wk), col = C_BLUE },
        { k = "b", icon = "cabinet", name = T("IGUI_SNT_PW_Cabs"), n = (tonumber(s.pb) or 0) .. " / " .. PW.LIMIT.b,
          det = cabWord, kw = UI.kw(math.abs(net)), col = cabCol },
        { k = "i", icon = "inverter", name = T("IGUI_SNT_PW_Inv"), n = T(s.on and "IGUI_SNT_PW_On" or "IGUI_SNT_PW_Off"),
          det = T("IGUI_SNT_PW_Powers", PW.GEN_R), kw = nil, col = C_USE },
    }
    local rh = max(m.fS + 4, min(m.partRowH, floor((h - m.cardH - 8) / 4) - 3))
    local icS = max(12, min(rh - 6, max(20, m.fS)))
    local nameX = x + 12 + icS + 8
    local rightX = x + w - 16
    local gap = m.gap
    local nameMax, nMax, kwMax, detMax = 0, 0, 0, 0
    for _, r in ipairs(rows) do
        nameMax = max(nameMax, tw(FS, r.name))
        nMax = max(nMax, tw(FS, r.n))
        detMax = max(detMax, tw(FS, r.det))
        if r.kw then
            kwMax = max(kwMax, tw(FS, r.kw))
        end
    end
    local detMin = min(detMax, 4 * m.fS)
    local nameCol = nameMax
    local need = nameCol + gap + nMax + gap + detMin + gap + kwMax
    local avail = rightX - nameX
    if need > avail then
        nameCol = max(2 * m.fS, nameCol - (need - avail))
    end
    local nX = nameX + nameCol + gap
    local dX = nX + nMax + gap
    -- upstream's columns (40 % / 53 % of the box) when the texts fit there
    local nXu, dXu = x + floor(w * 0.40), x + floor(w * 0.53)
    if nXu >= nX and dXu >= nXu + nMax + gap and dXu + detMin + gap + kwMax <= rightX then
        nX, dX = nXu, dXu
    end
    local now = getTimestampMs()
    local ry = y + m.cardH + 5
    for _, r in ipairs(rows) do
        local hot = self.partSel == r.k and self.partSelAt and now - self.partSelAt < 5000
        self:drawRect(x + 6, ry, w - 12, rh, 0.95, hot and 0.17 or 0.118, hot and 0.23 or 0.125, hot and 0.33 or 0.145)
        if hot then
            self:drawRectBorder(x + 6, ry, w - 12, rh, 1, C_BLUE[1], C_BLUE[2], C_BLUE[3])
        end
        local t = ico(r.icon)
        if t then
            self:drawTextureScaled(t, x + 12, ry + floor((rh - icS) / 2), icS, icS, 1, 1, 1, 1)
        end
        local ty = ry + floor((rh - m.fS) / 2)
        local kwL = rightX
        if r.kw then
            kwL = rightX - tw(FS, r.kw)
            put(self, r.kw, kwL, ty, r.col[1], r.col[2], r.col[3], 1, FS)
        end
        put(self, M.fit(FS, r.name, min(nameCol, kwL - gap - nameX)), nameX, ty, 0.92, 0.92, 0.92, 1, FS)
        put(self, M.fit(FS, r.n, min(nMax, kwL - gap - nX)), nX, ty, 0.65, 0.65, 0.65, 1, FS)
        local det = hot and T("IGUI_SNT_PW_Shown") or r.det
        put(self, M.fit(FS, det, kwL - gap - dX), dX, ty, 0.78, 0.78, 0.78, 1, FS)
        self.partRows[#self.partRows + 1] = { k = r.k, x = x, y = ry, w = w, h = rh }
        ry = ry + rh + 3
    end
end

-- box "Batteries": every cabinet, every battery
local function drawBatteries(self, s, m, x, y, w, h)
    local FS = fonts()
    local PW, UI = SNT.Power, SNT.PowerUI
    card(self, m, x, y, w, h, T("IGUI_SNT_PW_TileBatteries"), T("IGUI_SNT_PW_DragHint"), nil, "batteries")
    local cabs = s.cb or {}
    if #cabs == 0 then
        put(self, M.fit(FS, T("IGUI_SNT_PW_NoCabs"), w - 24), x + 12, y + m.cardH + 8, 0.6, 0.6, 0.6, 1, FS)
        return
    end
    local blockH = floor((h - m.cardH - 6) / #cabs)
    local cellMaxH = max(40, 2 * m.fS + 12)
    local sw = (w - 20) / PW.BAT_MAX
    local icS = max(16, min(m.fS, 24))
    for ci, fl in ipairs(cabs) do
        local cy = y + m.cardH + 4 + (ci - 1) * blockH
        local t = ico("cabinet")
        if t then
            self:drawTextureScaled(t, x + 10, cy + floor((m.fS - icS) / 2), icS, icS, 1, 1, 1, 1)
        end
        local cn = T("IGUI_SNT_PW_CabN", ci)
        local cnX = x + 14 + icS
        put(self, M.fit(FS, cn, w - 12 - (cnX - x)), cnX, cy, 0.86, 0.86, 0.86, 1, FS)
        local ce = 0
        for _, f in ipairs(fl) do
            ce = ce + (tonumber(f) or 0) * PW.BAT_KWH
        end
        local room = (x + w - 12) - (cnX + tw(FS, cn) + m.gap)
        if room >= 2 * m.fS then
            local nt = M.fit(FS, #fl .. " / " .. PW.BAT_MAX .. "  -  " .. T("IGUI_SNT_PW_KWh", UI.kwh(ce)), room)
            put(self, nt, x + w - 12 - tw(FS, nt), cy, 0.62, 0.62, 0.62, 1, FS)
        end
        local sy = cy + m.fS + 4
        local sh = max(m.fS + 6, min(cellMaxH, blockH - m.fS - 10))
        for k = 1, PW.BAT_MAX do
            local sx = x + 10 + (k - 1) * sw
            local cw = sw - 6
            self:drawRect(sx, sy, cw, sh, 1, 0.14, 0.15, 0.17)
            self:drawRectBorder(sx, sy, cw, sh, 1, 0.24, 0.25, 0.28)
            local f = fl[k]
            local ty = sy + floor((sh - m.fS) / 2)
            if f == nil then
                if tw(FS, "-") <= cw - 4 then
                    put(self, "-", sx + floor((cw - tw(FS, "-")) / 2), ty, 0.35, 0.35, 0.37, 1, FS)
                end
            else
                local c = lvlCol(f, PW)
                local fhh = max(2, floor((sh - 4) * f))
                self:drawRect(sx + 2, sy + sh - 2 - fhh, cw - 4, fhh, 1, dim(c, 0.6))
                local n = floor(f * 100 + 0.5)
                local pt = n .. "%"
                if tw(FS, pt) > cw - 4 then
                    pt = tostring(n)
                end
                if tw(FS, pt) <= cw - 4 then
                    put(self, pt, sx + floor((cw - tw(FS, pt)) / 2), ty, 1, 1, 1, 1, FS)
                end
            end
        end
    end
end

-- box "Using power now" + today
local function drawUse(self, s, m, x, y, w, h)
    local FS, FM = fonts()
    local PW, UI = SNT.Power, SNT.PowerUI
    card(self, m, x, y, w, h, T("IGUI_SNT_PW_UsingNow"), UI.kw(s.use), C_USE, "use")
    local list = s.dv or {}
    local ty = y + h - m.todayH - 6
    local rh = m.useRowH
    local top = y + m.cardH + 4
    local maxRows = max(1, floor((ty - 4 - top) / (rh + 2)))
    local most = 0
    for _, g in ipairs(list) do
        most = max(most, tonumber(g.kw) or 0)
    end
    if #list == 0 then
        put(self, M.fit(FS, T("IGUI_SNT_PW_NothingUses"), w - 24), x + 12, top + 6, 0.6, 0.6, 0.6, 1, FS)
    end
    local dot = max(8, floor(m.fS / 3))
    for i, g in ipairs(list) do
        if i > maxRows then
            break
        end
        local ry = top + (i - 1) * (rh + 2)
        self:drawRect(x + 6, ry, w - 12, rh, 0.95, 0.118, 0.125, 0.145)
        self:drawRect(x + 14, ry + floor((rh - dot) / 2), dot, dot, 1, C_USE[1], C_USE[2], C_USE[3])
        local nm = T(PW.USE_NAME[g.t] or "IGUI_SNT_PW_UseLight")
        if (tonumber(g.n) or 1) > 1 then
            nm = nm .. " x" .. g.n
        end
        local kt = UI.kw(g.kw)
        local ktX = x + w - 16 - tw(FS, kt)
        local nameX = x + 22 + dot
        local bx = x + floor(w * 0.45)
        local bw = min(floor(w * 0.3), ktX - 10 - bx)
        local nameRoom
        if bw >= 20 then
            nameRoom = bx - 8 - nameX
        else
            nameRoom = ktX - 10 - nameX
        end
        local tyy = ry + floor((rh - m.fS) / 2)
        put(self, M.fit(FS, nm, nameRoom), nameX, tyy, 0.9, 0.9, 0.9, 1, FS)
        if bw >= 20 and most > 0 then
            local barH = max(8, floor(m.fS / 3))
            self:drawRect(bx, ry + floor((rh - barH) / 2), max(2, floor(bw * (tonumber(g.kw) or 0) / most)), barH, 1, 0.5, 0.29, 0.16)
        end
        put(self, kt, ktX, tyy, C_USE[1], C_USE[2], C_USE[3], 1, FS)
    end
    -- today
    self:drawRect(x + 6, ty, w - 12, m.todayH, 0.95, 0.118, 0.125, 0.145)
    local today = M.fit(FM, T("IGUI_SNT_PW_Today"), floor(w * 0.3))
    put(self, today, x + 14, ty + floor((m.todayH - m.fM) / 2), 0.92, 0.92, 0.92, 1, FM)
    local mk, us = tonumber(s.mk) or 0, tonumber(s.us) or 0
    local cols = { { T("IGUI_SNT_PW_Made"), mk, C_SUN }, { T("IGUI_SNT_PW_Used"), us, C_USE }, { T("IGUI_SNT_PW_LeftOver"), mk - us, C_BAT } }
    local cx0 = max(x + 100, x + 14 + tw(FM, today) + 16)
    local cw = floor((x + w - 10 - cx0) / 3)
    local ly = ty + floor((m.todayH - (2 * m.fS + 2)) / 2)
    for i, c in ipairs(cols) do
        local cx = cx0 + (i - 1) * cw
        put(self, M.fit(FS, c[1], cw - 6), cx, ly, 0.6, 0.6, 0.6, 1, FS)
        put(self, M.fit(FS, string.format("%.1f kWh", c[2]), cw - 6), cx, ly + m.fS + 2, c[3][1], c[3][2], c[3][3], 1, FS)
    end
end

-- graph geometry (pure): where the axes, the labels and the legend go
function M.graphLayout(m, x, y, w, h, legendW, titleW, labW, rightW)
    local G = {}
    G.legendInStrip = (x + 10 + titleW + 16 + legendW) <= (x + w - 10)
    local top0 = y + m.cardH + 2
    if not G.legendInStrip then
        G.legendY = top0
        top0 = top0 + m.fS + 4
    end
    G.kwY = top0
    G.gx0 = x + 10 + labW + 6
    G.gy0 = top0 + m.fS + 2 + ceil(m.fS / 2)
    G.gw = (x + w - 8 - rightW - 5) - G.gx0
    G.gh = (y + h - 4 - m.fS - 3) - G.gy0
    return G
end

-- box "Last 24 hours": charge (%), made and used (kW), a point every half hour
local function drawGraph(self, s, m, x, y, w, h)
    local FS = fonts()
    local PW, UI = SNT.Power, SNT.PowerUI
    local title = T("IGUI_SNT_PW_Last24")
    card(self, m, x, y, w, h, title, nil, nil, "graph")
    local legend = { { T("IGUI_SNT_PW_Charge"), C_BAT }, { T("IGUI_SNT_PW_Made"), C_SUN }, { T("IGUI_SNT_PW_Used"), C_USE } }
    local legendW = 0
    for _, l in ipairs(legend) do
        legendW = legendW + tw(FS, l[1]) + 24
    end
    local pts = s.h or {}
    local kmax = 0.5
    for _, p in ipairs(pts) do
        kmax = max(kmax, tonumber(p[3]) or 0, tonumber(p[4]) or 0)
    end
    kmax = ceil(kmax * 2) / 2
    local labW = tw(FS, "kW")
    for k = 0, 4 do
        labW = max(labW, tw(FS, string.format("%.1f", kmax * k / 4)))
    end
    local rightW = tw(FS, "100%")
    local G = M.graphLayout(m, x, y, w, h, legendW, tw(FS, M.fit(FS, title, w - 20)), labW, rightW)
    -- the legend: in the title strip, or in its own row under it
    local lx = x + w - 10
    local ly = G.legendInStrip and (y + 1 + floor((m.cardH - m.fS) / 2)) or G.legendY
    if G.legendInStrip or legendW <= w - 20 then
        for i = #legend, 1, -1 do
            local l = legend[i]
            lx = lx - tw(FS, l[1])
            put(self, l[1], lx, ly, 0.8, 0.8, 0.8, 1, FS)
            lx = lx - 14
            self:drawRect(lx, ly + floor((m.fS - 5) / 2), 10, 5, 1, l[2][1], l[2][2], l[2][3])
            lx = lx - 10
        end
    end
    local gx0, gy0, gw, gh = G.gx0, G.gy0, G.gw, G.gh
    if gw < 40 or gh < 2 * m.fS then
        return
    end
    self:drawRect(gx0, gy0, gw, gh, 1, 0.07, 0.075, 0.085)
    self:drawRectBorder(gx0, gy0, gw, gh, 1, 0.22, 0.23, 0.25)
    local half = floor(m.fS / 2)
    -- scale labels on every quarter when a quarter holds a line of text, else on every half, else at the ends
    local yStep = (gh / 4 >= m.fS + 2) and 1 or ((gh / 2 >= m.fS + 2) and 2 or 4)
    for k = 0, 4 do
        local yy = gy0 + gh - floor(gh * k / 4)
        if k > 0 and k < 4 then
            self:drawRect(gx0 + 1, yy, gw - 2, 1, 1, 0.15, 0.16, 0.18)
        end
        if k % yStep == 0 then
            local kl = string.format("%.1f", kmax * k / 4)
            put(self, kl, gx0 - 6 - tw(FS, kl), yy - half, C_SUN[1] * 0.8, C_SUN[2] * 0.8, C_SUN[3] * 0.8, 1, FS)
            put(self, (k * 25) .. "%", gx0 + gw + 5, yy - half, C_BAT[1] * 0.8, C_BAT[2] * 0.8, C_BAT[3] * 0.8, 1, FS)
        end
    end
    put(self, "kW", gx0 - 6 - tw(FS, "kW"), G.kwY, 0.55, 0.55, 0.55, 1, FS)
    local gt = getGameTime and getGameTime()
    local tod = gt and gt:getTimeOfDay() or 0
    local labs, labMax = {}, 0
    for k = 0, 4 do
        labs[k] = (k == 4) and T("IGUI_SNT_PW_Now") or UI.clock(tod - 24 + k * 6)
        labMax = max(labMax, tw(FS, labs[k]))
    end
    -- the first label starts at the axis, the last one ends there, the others are centred: a quarter of the axis must
    -- hold one and a half labels plus a gap; otherwise every second label, or only the two ends
    local need = ceil(labMax * 1.5) + 8
    local step = 1
    if gw / 4 < need then
        step = (gw / 2 >= need) and 2 or 4
    end
    local first = (step == 4 and gw < 2 * labMax + 8) and 4 or 0
    for k = first, 4, step do
        local lab = labs[k]
        local lx2 = gx0 + floor(gw * k / 4)
        if k == 4 then
            lx2 = lx2 - tw(FS, lab)
        elseif k > 0 then
            lx2 = lx2 - floor(tw(FS, lab) / 2)
        end
        if lx2 >= gx0 and lx2 + tw(FS, lab) <= gx0 + gw then
            put(self, lab, lx2, gy0 + gh + 3, 0.55, 0.55, 0.55, 1, FS)
        end
    end
    if #pts < 2 then
        local t = M.fit(FS, T("IGUI_SNT_PW_NoHistory"), gw - 8)
        put(self, t, gx0 + floor((gw - tw(FS, t)) / 2), gy0 + floor(gh / 2) - half, 0.5, 0.5, 0.5, 1, FS)
        return
    end
    local nowSlot = floor((UI.nowH or 0) * 2)
    local slots = PW.HIST_SLOTS
    local function px(slot)
        return gx0 + gw * (slot - (nowSlot - slots)) / slots
    end
    -- the line is drawn in 2 px steps; every step also covers the height to the step before (no gaps on steep parts)
    local function line(idx, scale, col, thick)
        for i = 2, #pts do
            local a, b = pts[i - 1], pts[i]
            local x1, x2 = px(a[1]), px(b[1])
            if x2 >= gx0 and x1 <= gx0 + gw and b[1] - a[1] <= 2 then
                local y1 = gy0 + gh - gh * min(1, (tonumber(a[idx]) or 0) / scale)
                local y2 = gy0 + gh - gh * min(1, (tonumber(b[idx]) or 0) / scale)
                local steps = max(1, floor((x2 - x1) / 2))
                local prevY = y1
                for k2 = 0, steps do
                    local f = k2 / steps
                    local xx, yy = x1 + (x2 - x1) * f, y1 + (y2 - y1) * f
                    if xx >= gx0 and xx <= gx0 + gw - 2 then
                        local t0 = max(gy0, min(prevY, yy) - thick / 2)
                        local t1 = min(gy0 + gh, max(prevY, yy) + thick / 2)
                        if t1 > t0 then
                            self:drawRect(xx, t0, 2, t1 - t0, 1, col[1], col[2], col[3])
                        end
                    end
                    prevY = yy
                end
            end
        end
    end
    line(4, kmax, C_USE, 2)
    line(3, kmax, C_SUN, 2)
    line(2, 100, C_BAT, 3)
end

local function render(self)
    ISPanel.render(self)
    local FS, FM = fonts()
    local UI = SNT.PowerUI
    local m, L = self.mztM, self.mztL
    local s = self.sel
    local x0, w = L.rx, L.rw
    local h = self:getHeight()
    self.partRows = {}
    self.bOn:setVisible(s ~= nil)
    if not s then
        self.bRename:setVisible(false)
    end
    self.bRange:setVisible(s ~= nil)
    if not s then
        setBox(x0, 0, w, L.hdrH, "empty")
        put(self, M.fit(FM, T(#UI.list == 0 and "IGUI_SNT_PW_NoSystems" or "IGUI_SNT_PW_PickOne"), w), x0,
            floor((L.hdrH - m.fM) / 2), 0.75, 0.75, 0.75, 1, FM)
        return
    end
    local y = drawTop(self, s, m, L, x0, w)
    local h1, h2, upper, lower = M.boxRows(m, L.bottom - y, #(s.cb or {}))
    local cw = floor((w - BOX_GAP) / 2)
    if upper then
        drawParts(self, s, m, x0, y, cw, h1)
        drawBatteries(self, s, m, x0 + cw + BOX_GAP, y, w - cw - BOX_GAP, h1)
    end
    if upper and lower then
        drawUse(self, s, m, x0, y + h1 + BOX_GAP, cw, h2)
        drawGraph(self, s, m, x0 + cw + BOX_GAP, y + h1 + BOX_GAP, w - cw - BOX_GAP, h2)
    end
    local hx = x0 + L.rangeW + 10
    setBox(hx, L.rangeY, max(0, x0 + w - hx), m.ctlH, "footer")
    put(self, M.fit(FS, T("IGUI_SNT_PW_RenameHint"), x0 + w - hx), hx, L.rangeY + floor((m.ctlH - m.fS) / 2), 0.62, 0.7, 0.82, 1, FS)
end

-- list rows: the height comes from list.itemheight (set by relayout)
local function drawRow(list, y, item, alt)
    local FS = fonts()
    local UI, PW = SNT.PowerUI, SNT.Power
    local m = list.mztM or M.metrics()
    local rowH = list.itemheight or m.rowH
    local s = item.item
    local w = list:getWidth()
    local sel = list.selected == item.index
    local low = s.low or ((tonumber(s.cap) or 0) > 0 and UI.pct(s) < PW.LOW * 100)
    if low and floor(getTimestampMs() / 500) % 2 == 0 then
        list:drawRect(0, y, w, rowH - 1, 0.55, 0.35, 0.09, 0.07)
    end
    if sel then
        list:drawRect(0, y, w, rowH - 1, 0.9, 0.15, 0.19, 0.25)
        list:drawRectBorder(0, y, w, rowH - 1, 0.9, 0.5, 0.69, 1.0)
    end
    setBox(0, y, w, rowH, "row")
    local ny = y + m.rowNameY
    local icS = max(16, min(m.fS + 4, m.rowBarY - m.rowNameY - 2))
    local day = (tonumber(s.sun) or 0) > 0.02
    local t = ico(day and "sun" or "moon")
    if t then
        list:drawTextureScaled(t, 8, ny + floor((m.fS - icS) / 2), icS, icS, 1, 1, 1, 1)
    end
    local nr, ng, nb = 1, 1, 1
    if low then
        nr, ng, nb = 1, 0.75, 0.68
    end
    local pl = getSpecificPlayer(0)
    local where = ""
    if pl then
        local dx, dy = s.x + 0.5 - pl:getX(), s.y + 0.5 - pl:getY()
        local d = floor(math.sqrt(dx * dx + dy * dy) + 0.5)
        where = (d <= 2) and T("IGUI_SNT_PW_Here") or T("IGUI_SNT_PW_Away", d)
    end
    local nameX = 14 + icS
    local whereW = where ~= "" and tw(FS, where) or 0
    local nameRoom = w - 10 - whereW - 10 - nameX
    if nameRoom < 3 * m.fS and whereW > 0 then
        -- a narrow list: the name keeps three characters, the distance gives way
        where = M.fit(FS, where, max(0, w - 10 - nameX - 3 * m.fS - 10))
        whereW = where ~= "" and tw(FS, where) or 0
        nameRoom = w - 10 - whereW - 10 - nameX
    end
    put(list, M.fit(FS, PW.nameOf(s), nameRoom), nameX, ny, nr, ng, nb, 1, FS)
    put(list, where, w - 10 - whereW, ny, 0.62, 0.7, 0.82, 1, FS)
    local pc = UI.pct(s)
    local by = y + m.rowBarY
    list:drawRect(10, by, w - 20, 8, 1, 0.18, 0.18, 0.19)
    local c = lvlCol(pc / 100, PW)
    if pc > 0 then
        list:drawRect(10, by, floor((w - 20) * pc / 100), 8, 1, c[1], c[2], c[3])
    end
    return y + rowH
end

-- a double-click on the name: rename; a click on a part line: light it up in the game (upstream, real name area)
local function mouseDown(self, x, y)
    local s = self.sel
    if not s then
        return ISPanel.onMouseDown(self, x, y)
    end
    local UI = SNT.PowerUI
    local now = getTimestampMs()
    local L = self.mztL
    local nameW = max(60, self.mztNameW or 260)
    if x >= self.rx and x <= self.rx + nameW and y >= 0 and y <= L.hdrH then
        if self.lastNameClick and now - self.lastNameClick < 400 then
            self:startRename()
            self.lastNameClick = nil
        else
            self.lastNameClick = now
        end
        return true
    end
    for _, r in ipairs(self.partRows or {}) do
        if y >= r.y and y <= r.y + r.h and x >= r.x and x <= r.x + r.w then
            self.partSel = r.k
            if r.k == "i" then
                UI.flash({ { s.x, s.y, s.z, "i" } }, "i")
            else
                UI.flash(s.pts, r.k)
            end
            self.partSelAt = now
            return true
        end
    end
    return ISPanel.onMouseDown(self, x, y)
end

-- ---------------------------------------------------------------------------
-- install
-- ---------------------------------------------------------------------------
local function patchClass()
    local P = SNTPowerPanel
    if not P or P._mztPowerPageApplied or not ISPanel or not (SNT and SNT.PowerUI and SNT.Power) then
        return
    end
    for _, f in ipairs({ "prerender", "render", "drawRow", "onMouseDown" }) do
        if type(P[f]) ~= "function" then
            return
        end
    end
    P._mztPowerPageApplied = true
    local origPre, origRender, origRow, origDown = P.prerender, P.render, P.drawRow, P.onMouseDown
    local layoutFailed, drawFailed, rowFailed, downFailed = false, false, false, false
    M._orig = { prerender = origPre, render = origRender, drawRow = origRow, onMouseDown = origDown }

    P.prerender = function(self)
        if not layoutFailed then
            local ok, err = pcall(relayout, self, P, not drawFailed)
            if not ok then
                layoutFailed = true
                self.mztL = nil
                print("[MZT] SentinelTurrets Power page layout fix disabled: " .. tostring(err))
            end
        end
        return origPre(self)
    end

    P.render = function(self)
        if self.mztL and not layoutFailed and not drawFailed then
            local ok, err = pcall(render, self)
            curBox = nil
            if ok then
                return
            end
            drawFailed = true
            print("[MZT] SentinelTurrets Power page drawing fix disabled: " .. tostring(err))
        end
        return origRender(self)
    end

    P.drawRow = function(list, y, item, alt)
        if not rowFailed and not layoutFailed then
            local ok, res = pcall(drawRow, list, y, item, alt)
            curBox = nil
            if ok then
                return res
            end
            rowFailed = true
            print("[MZT] SentinelTurrets Power page list row fix disabled: " .. tostring(res))
        end
        return origRow(list, y, item, alt)
    end

    P.onMouseDown = function(self, x, y)
        if self.mztL and not layoutFailed and not downFailed then
            local ok, res = pcall(mouseDown, self, x, y)
            if ok then
                return res
            end
            downFailed = true
            print("[MZT] SentinelTurrets Power page click fix disabled: " .. tostring(res))
        end
        return origDown(self, x, y)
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
