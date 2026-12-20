-- MyZombieTweaks: Junkyard Sentinel Turrets & Defense Systems (SentinelTurrets) "Base" tab, font-aware layout.
-- Upstream (SNS_Base.lua, class SNTBasePanel) places everything at fixed pixels drawn for a 16 px Small font:
-- list 330 px wide, rows 22 px, buttons 24 px high at fixed rows, canvas = panel minus 76 px, two info lines 18 px
-- apart, north arrow 18 px long, a "Base:" label at x = 0 with the choice box at x = 46. With bigger font sizes the
-- label runs into the box, the rows cut the text, the buttons overlap the info lines and the north "N" sits beside
-- the arrow. The panel also keeps the canvas size of its creation: upstream never reads the width/height again,
-- but the main window resizes the panel every frame (MZTSentinelTurretsFix), so everything is placed from the
-- current panel size here.
-- Only SNTBasePanel's own methods are touched (prerender wrapper, render, drawRow, drawInfoLines, the list's
-- right-click row maths). The shared SNSMapWindow methods copied into the class (drawBuildings, drawNames, ...)
-- are not replaced here. Everything is wrapped: on an error the fix switches itself off and upstream runs.
-- Chinese text lives in upstream's translation files; no Chinese in this file.

if isServer and isServer() then
    return
end

local FIX_VERSION = "0.3.33"

local M = _G.MZTSentinelBasePage or {}
_G.MZTSentinelBasePage = M
M.VERSION = FIX_VERSION

local floor, max, min, ceil, sqrt = math.floor, math.max, math.min, math.ceil, math.sqrt

local DESIGN_FONT = 16
local BASE_CTL_H, BASE_ROW_H = 24, 22
local LIST_W0 = 330             -- upstream LIST_W, for a 16 px font
local LIST_MAX_FRAC = 0.45      -- the list never takes more than this share of the panel (the map keeps the rest)
local LIST_BTN_FRAC = 0.55      -- ... unless one button text needs more, then up to this share
local CANVAS_GAP = 12
local GAP, ROW_GAP = 8, 6       -- between buttons of a row / between button rows
local TOP_GAP, LIST_GAP = 6, 8  -- under the "Base" choice / above the button block
local BOTTOM = 2
local INFO_TOP = 6
local BTN_PAD = 28              -- button text inset
local BTN_MIN_W = 120           -- upstream width of the right-hand buttons
local COMBO_PAD = 40            -- text inset 10 + gap + arrow + inset, with some air
local COMBO_MIN_W = 120
local MIN_CANVAS_H = 80
local LEFT_G1 = { "members", "rename" }
local LEFT_G2 = { "new", "move", "remove" }
local LEFT_FIELD = { members = "bMembers", rename = "bRename", new = "bNew", move = "bMove", remove = "bRemove" }

local function T(k, ...)
    return getText(k, ...)
end

local function measure(font, text)
    return getTextManager():MeasureStringX(font, text)
end

local function fit(font, s, w)
    s = tostring(s or "")
    if measure(font, s) <= w then
        return s
    end
    if measure(font, "...") > w then
        return ""
    end
    while #s > 0 and measure(font, s .. "...") > w do
        s = s:sub(1, -2)
    end
    return s .. "..."
end

local function place(c, x, y, w, h)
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

-- ---------------------------------------------------------------------------
-- layout (pure: numbers in, rectangles out)
-- ---------------------------------------------------------------------------

-- buttons side by side: one row of equal widths when the longest text fits (like upstream), else wrapped rows
-- stretched to the full width. needs = text widths (with inset); returns rows of { i = index, w = width }
local function flow(needs, avail)
    local n = #needs
    local maxNeed = 0
    for i = 1, n do
        maxNeed = max(maxNeed, needs[i])
    end
    local rows = {}
    local e = floor((avail - (n - 1) * GAP) / n)
    if e >= maxNeed then
        local row = {}
        for i = 1, n do
            row[i] = { i = i, w = e }
        end
        row[n].w = avail - (n - 1) * (e + GAP)
        rows[1] = row
        return rows
    end
    local row, sum = {}, 0
    for i = 1, n do
        local nd = min(needs[i], avail)
        if #row > 0 and sum + GAP + nd > avail then
            rows[#rows + 1] = row
            row, sum = {}, 0
        end
        row[#row + 1] = { i = i, w = nd }
        sum = sum + (#row > 1 and GAP or 0) + nd
    end
    rows[#rows + 1] = row
    for _, r in ipairs(rows) do
        local used = (#r - 1) * GAP
        for _, c in ipairs(r) do
            used = used + c.w
        end
        local extra = max(0, avail - used)
        local each = floor(extra / #r)
        for _, c in ipairs(r) do
            c.w = c.w + each
        end
        r[#r].w = r[#r].w + (extra - each * #r)
    end
    return rows
end

-- m = { fS, scale, ctlH, rowH, lineH, lblW, northW, comboNeed,
--       need = { members, rename, new, move, remove }, slot = { [1..4] } }
-- slots of the right-hand buttons, counted from the left: 1 = Building button 1, 2 = Building button 2,
-- 3 = Building button 3 / Save, 4 = Base map / Cancel (the same places upstream gives them)
function M.layout(m, w, h)
    local ctlH = m.ctlH
    local L = {}
    -- left column: width follows the font, but never takes more than its share of the panel
    local lblX = m.lblW + GAP
    local singleMax = 0
    for _, k in ipairs(LEFT_G1) do
        singleMax = max(singleMax, m.need[k])
    end
    for _, k in ipairs(LEFT_G2) do
        singleMax = max(singleMax, m.need[k])
    end
    local listW = max(floor(LIST_W0 * m.scale), lblX + m.comboNeed)
    listW = min(listW, max(LIST_W0, floor(w * LIST_MAX_FRAC)))
    listW = max(listW, min(singleMax, floor(w * LIST_BTN_FRAC)))
    L.listW = listW
    L.lblY = floor((ctlH - m.fS) / 2)
    L.cBase = { x = lblX, y = 0, w = max(40, listW - lblX) }
    L.listY = ctlH + TOP_GAP
    -- the two button groups (Members | Rename, New | Move | Remove) at the bottom of the column
    local n1 = {}
    for i, k in ipairs(LEFT_G1) do
        n1[i] = m.need[k]
    end
    local n2 = {}
    for i, k in ipairs(LEFT_G2) do
        n2[i] = m.need[k]
    end
    local rows1, rows2 = flow(n1, listW), flow(n2, listW)
    local nRows = #rows1 + #rows2
    local blockH = nRows * ctlH + (nRows - 1) * ROW_GAP
    local rowY = h - BOTTOM - blockH
    L.left = {}
    local function put(rows, names)
        for _, r in ipairs(rows) do
            local x = 0
            for _, c in ipairs(r) do
                L.left[names[c.i]] = { x = x, y = rowY, w = c.w }
                x = x + c.w + GAP
            end
            rowY = rowY + ctlH + ROW_GAP
        end
    end
    put(rows1, LEFT_G1)
    put(rows2, LEFT_G2)
    L.leftTop = h - BOTTOM - blockH
    L.listH = max(m.rowH * 2, L.leftTop - LIST_GAP - L.listY)
    -- right side: the canvas, two info lines and the buttons under them
    L.cx, L.cy = listW + CANVAS_GAP, 0
    L.cw = max(1, w - L.cx)
    local slots = {}
    for k = 4, 1, -1 do
        slots[#slots + 1] = { k = k, w = min(m.slot[k], L.cw) }
    end
    local rrows, cur, sum = {}, {}, 0
    for _, s in ipairs(slots) do
        if #cur > 0 and sum + GAP + s.w > L.cw then
            rrows[#rrows + 1] = cur
            cur, sum = {}, 0
        end
        cur[#cur + 1] = s
        sum = sum + (#cur > 1 and GAP or 0) + s.w
    end
    rrows[#rrows + 1] = cur
    local rn = #rrows
    L.right = {}
    for r, row in ipairs(rrows) do
        local x = w
        local y = h - BOTTOM - r * ctlH - (r - 1) * ROW_GAP
        for _, s in ipairs(row) do
            x = x - s.w
            L.right[s.k] = { x = x, y = y, w = s.w }
            x = x - GAP
        end
    end
    L.rightRows = rn
    L.infoH = INFO_TOP + 2 * m.lineH + 6 + rn * ctlH + (rn - 1) * ROW_GAP + BOTTOM
    L.ch = max(MIN_CANVAS_H, h - L.infoH)
    L.infoY = L.ch + INFO_TOP
    -- inside the canvas: north arrow (own box, top right), help text left of it, message under the help
    local len = max(18, floor(m.fS * 1.1))
    local lr = max(m.northW, m.fS) / 2
    local R = ceil(len + 4 + 2 * lr)
    L.north = { len = len, lr = lr, R = R, x = L.cx + L.cw - 6 - R, y = L.cy + 6 + R }
    L.helpMax = max(40, L.cw - 8 - (2 * R + 6) - 8)
    L.msgY = L.cy + m.fS + 24
    return L
end

local function titleOf(c)
    local t = c and c.title
    if t == nil then
        return ""
    end
    return tostring(t)
end

local function needOf(c)
    return measure(UIFont.Small, titleOf(c)) + BTN_PAD
end

local function metrics(self, fS)
    local font = UIFont.Small
    local m = {
        fS = fS,
        scale = max(1, fS / DESIGN_FONT),
        ctlH = max(BASE_CTL_H, fS + 8),
        rowH = max(BASE_ROW_H, fS + 8),
        lineH = fS + 3,
        need = {},
        slot = {},
    }
    m.lblW = measure(font, T("IGUI_SNT_BaseLabel"))
    m.northW = measure(font, T("IGUI_SNS_North"))
    local best = 0
    local c = self.cBase
    for i = 1, #(c.options or {}) do
        local ok, txt = pcall(c.getOptionText, c, i)
        if ok and txt then
            best = max(best, measure(font, txt))
        end
    end
    m.comboNeed = max(COMBO_MIN_W, best + COMBO_PAD)
    m.need.members = needOf(self.bMembers)
    m.need.rename = needOf(self.bRename)
    m.need.new = needOf(self.bNew)
    m.need.move = needOf(self.bMove)
    m.need.remove = needOf(self.bRemove)
    local b = self.bBld
    m.slot[1] = max(BTN_MIN_W, needOf(b[1]))
    m.slot[2] = max(BTN_MIN_W, needOf(b[2]))
    m.slot[3] = max(BTN_MIN_W, needOf(b[3]), needOf(self.bSave))
    m.slot[4] = max(BTN_MIN_W, needOf(self.bOpenMap), needOf(self.bCancel))
    return m
end

local function ready(self)
    return self.cBase and self.list and self.bMembers and self.bRename and self.bNew and self.bMove and self.bRemove
        and self.bSave and self.bCancel and self.bOpenMap and self.bBld and self.bBld[1] and self.bBld[2] and self.bBld[3]
end

local TITLE_FIELDS = { "bMembers", "bRename", "bNew", "bMove", "bRemove", "bSave", "bCancel", "bOpenMap" }

local function layoutKey(self, w, h, fS)
    local parts = { w, h, fS, tostring(self.baseKey) }
    for _, f in ipairs(TITLE_FIELDS) do
        parts[#parts + 1] = titleOf(self[f])
    end
    for i = 1, 3 do
        parts[#parts + 1] = titleOf(self.bBld[i])
    end
    return table.concat(parts, "|")
end

local function relayout(self)
    if not ready(self) then
        return
    end
    local w, h = self:getWidth(), self:getHeight()
    local fS = getTextManager():getFontHeight(UIFont.Small)
    local key = layoutKey(self, w, h, fS)
    if self.mztLayoutKey == key and self.mztL then
        return
    end
    local m = metrics(self, fS)
    local L = M.layout(m, w, h)
    local ctlH = m.ctlH
    local cb = self.cBase
    place(cb, L.cBase.x, L.cBase.y, L.cBase.w, ctlH)
    cb.baseHeight = ctlH
    local list = self.list
    place(list, 0, L.listY, L.listW, L.listH)
    if list.itemheight ~= m.rowH then
        list.itemheight = m.rowH
        local total = 0
        for _, it in ipairs(list.items or {}) do
            it.height = m.rowH
            total = total + m.rowH
        end
        if list.setScrollHeight then
            list:setScrollHeight(total)
        end
    end
    for name, field in pairs(LEFT_FIELD) do
        local p = L.left[name]
        place(self[field], p.x, p.y, p.w, ctlH)
    end
    for k = 1, 3 do
        local p = L.right[k]
        place(self.bBld[k], p.x, p.y, p.w, ctlH)
    end
    local p3, p4 = L.right[3], L.right[4]
    place(self.bSave, p3.x, p3.y, p3.w, ctlH)
    place(self.bCancel, p4.x, p4.y, p4.w, ctlH)
    place(self.bOpenMap, p4.x, p4.y, p4.w, ctlH)
    -- the fields upstream's shared map methods (inCanvas, toScreen, fitGroup, ...) and render read
    self.cx, self.cy, self.cw, self.ch, self.infoY = L.cx, L.cy, L.cw, L.ch, L.infoY
    self.mztM, self.mztL = m, L
    self.mztLayoutKey = key
end

-- ---------------------------------------------------------------------------
-- list: rows with the real row height; the right-click row comes from the real heights as well
-- ---------------------------------------------------------------------------
local function drawRowFont(list, y, item, alt)
    local BL = SNS.Client.BaseLogic
    local RANK_COL = BL.RANK_COL
    local FONT = UIFont.Small
    local r = item.item
    local w = list:getWidth()
    local fh = getTextManager():getFontHeight(FONT)
    local rowH = item.height or list.itemheight or BASE_ROW_H
    local ty = y + (rowH - fh) / 2
    local sc = max(1, fh / DESIGN_FONT)
    local sel = list.items[list.selected] == item
    local kindMax, stateMax = floor(w * 0.45), floor(w * 0.4)
    if r.k then
        local k = r.k
        if alt then
            list:drawRect(0, y, w, rowH, 0.35, 0.16, 0.16, 0.16)
        end
        local c = RANK_COL[k.rank] or RANK_COL[9]
        local right = BL.kindState(k)
        local rw = min(measure(FONT, right), kindMax)
        list:drawText(fit(FONT, right, kindMax), w - 20 - rw, ty, c[1], c[2], c[3], 1, FONT)
        local left = (k.open and "- " or "+ ") .. T(BL.KIND_PLURAL[k.sk] or "IGUI_SNT_BaseKBars", #k.items)
        list:drawText(fit(FONT, left, w - 44 - rw), 12, ty, 0.95, 0.95, 0.95, 1, FONT)
        return y + rowH
    end
    if r.net then
        local nt = r.net
        if alt then
            list:drawRect(0, y, w, rowH, 0.35, 0.16, 0.16, 0.16)
        end
        local right = T("IGUI_SNT_BaseNetPosts", #(nt.posts or {}))
        local rw = measure(FONT, right)
        list:drawText(right, w - 20 - rw, ty, 0.48, 0.72, 1, 1, FONT)
        list:drawText(fit(FONT, T("IGUI_SNT_BaseNet", nt.lbl or SNS.label(nt.id, nt.nm)), w - 44 - rw), 12, ty, 0.95, 0.95, 0.95, 1, FONT)
        return y + rowH
    end
    if r.g and not r.it then
        local g = r.g
        list:drawRect(0, y, w, rowH, 0.9, 0.17, 0.17, 0.19)
        if sel then
            list:drawRect(0, y, w, rowH, 0.6, 0.28, 0.36, 0.48)
        end
        local c = RANK_COL[g.rank] or RANK_COL[9]
        local right = (g.nProb > 0) and T("IGUI_SNT_BaseProblems", g.nProb) or T("IGUI_SNT_BaseAllOk")
        local rw = measure(FONT, right)
        list:drawText(right, w - 20 - rw, ty, c[1], c[2], c[3], 1, FONT)
        local left = (g.open and "- " or "+ ") .. g.name
        if g.area then
            left = left .. "  (" .. g.area.s .. " x " .. g.area.s .. ")"
        end
        list:drawText(fit(FONT, left, w - 34 - rw), 6, ty, 1, 0.9, 0.6, 1, FONT)
        return y + rowH
    end
    local it = r.it
    if sel then
        list:drawRect(0, y, w, rowH, 0.85, 0.28, 0.36, 0.48)
    elseif alt then
        list:drawRect(0, y, w, rowH, 0.35, 0.16, 0.16, 0.16)
    end
    local c = RANK_COL[it.rank] or RANK_COL[9]
    local ind = floor((it.sub and 40 or 24) * sc)
    local dot = max(8, floor(fh / 2))
    local dotY = y + floor((rowH - dot) / 2)
    if it.why == "attack" and floor(getTimestampMs() / 500) % 2 == 0 then
        list:drawRect(ind, dotY, dot, dot, 1, 1, 0.3, 0.25)
    else
        list:drawRect(ind, dotY, dot, dot, 1, c[1], c[2], c[3])
    end
    local st = BL.stateText(it)
    local sw = min(measure(FONT, st), stateMax)
    list:drawText(fit(FONT, st, stateMax), w - 20 - sw, ty, c[1], c[2], c[3], 1, FONT)
    local txt
    if it.sub then
        txt = T("IGUI_SNS_MapKindFence") .. "  " .. it.e[1] .. ", " .. it.e[2]
    elseif it.sk == "f" then
        txt = (r.secOpen and "- " or "+ ") .. BL.itemText(it)
    else
        txt = BL.itemText(it)
    end
    local tx = ind + dot + 6
    list:drawText(fit(FONT, txt, w - 20 - sw - tx - 10), tx, ty, 0.92, 0.92, 0.92, 1, FONT)
    return y + rowH
end

-- the list item under a click at list y (content coordinates = y - scroll)
local function itemAt(list, y)
    local sy = list.getYScroll and list:getYScroll() or 0
    local cy = y - sy
    local top = 0
    for _, row in ipairs(list.items or {}) do
        local rh = row.height or list.itemheight or BASE_ROW_H
        if cy < top + rh then
            return cy >= top and row.item or nil
        end
        top = top + rh
    end
    return nil
end

-- ---------------------------------------------------------------------------
-- info lines under the map (replaces SNTBasePanel:drawInfoLines): same texts, line pitch from the font
-- ---------------------------------------------------------------------------
local function drawInfoFont(self, h, it)
    local Client = SNS.Client
    local BL = Client.BaseLogic
    local FONT = UIFont.Small
    local lineH = self.mztM and self.mztM.lineH or 18
    local x0, y0 = self.cx, self.infoY
    local y1 = y0 + lineH
    local wmax = self.cw - 4
    if not self.move then
        local rl, rc = self:resultLine()
        if rl and not h then
            self:drawText(fit(FONT, rl, wmax), x0, y1, rc[1], rc[2], rc[3], 1, FONT)
            local g = self:groupByKey(self.selGroup)
            if g then
                self:drawText(fit(FONT, g.name, wmax), x0, y0, 1, 1, 1, 1, FONT)
            end
            return
        end
    end
    if self.move then
        local why, inside, outside, q = self:moveCheck()
        local l1 = T(self.move.id and "IGUI_SNT_BaseMoving" or "IGUI_SNT_BaseSetting", q.s .. " x " .. q.s, inside, outside)
        self:drawText(fit(FONT, l1, wmax), x0, y0, 1, 1, 1, 1, FONT)
        local rl, rc = self:resultLine()
        if rl then
            self:drawText(fit(FONT, rl, wmax), x0, y1, rc[1], rc[2], rc[3], 1, FONT)
        elseif why then
            self:drawText(fit(FONT, T(why), wmax), x0, y1, 1, 0.35, 0.3, 1, FONT)
        elseif self.move.big then
            self:drawText(fit(FONT, T("IGUI_SNT_BaseBigSafehouse", q.s .. " x " .. q.s), wmax), x0, y1, 0.95, 0.82, 0.27, 1, FONT)
        else
            self:drawText(fit(FONT, T("IGUI_SNT_BaseDragHint"), wmax), x0, y1, 0.6, 0.6, 0.6, 1, FONT)
        end
        return
    end
    if not h then
        local g = self:groupByKey(self.selGroup)
        local txt = g and (g.name .. "  -  " .. T("IGUI_SNT_BaseCount", #g.items)) or ""
        self:drawText(fit(FONT, txt, wmax), x0, y0, 1, 1, 1, 1, FONT)
        self:drawText(fit(FONT, T("IGUI_SNT_BasePick"), wmax), x0, y1, 0.6, 0.6, 0.6, 1, FONT)
        return
    end
    local parts = { SNSMapWindow.nameOrKind(h) }
    local c, open = h.c, h.open
    if it and it.sk == "g" then
        parts[1], c, open = BL.itemText(it), it.c, it.open == true
    end
    if tonumber(c) then
        parts[#parts + 1] = T("IGUI_SNS_MapCondOf", tonumber(c))
    end
    if open ~= nil then
        parts[#parts + 1] = T(open == true and "IGUI_SNS_MapTipOpen" or "IGUI_SNS_MapTipClosed")
    end
    local p = getSpecificPlayer(0)
    if p then
        local d = SNS.dist(p:getX(), p:getY(), h.e[1] + 0.5, h.e[2] + 0.5)
        parts[#parts + 1] = floor(d + 0.5) .. " " .. T("IGUI_SNS_MapTiles")
    end
    local line1 = table.concat(parts, "  -  ")
    if h.hit ~= nil and h.hit ~= false then
        local at = fit(FONT, "  -  " .. T("IGUI_SNS_MapTipHit"), wmax / 2)
        local aw = measure(FONT, at)
        line1 = fit(FONT, line1, wmax - aw)
        self:drawText(line1, x0, y0, 1, 1, 1, 1, FONT)
        self:drawText(at, x0 + measure(FONT, line1), y0, 1, 0.35, 0.3, 1, FONT)
    else
        self:drawText(fit(FONT, line1, wmax), x0, y0, 1, 1, 1, 1, FONT)
    end
    local t = h.turret
    local l2, c2 = nil, { 0.7, 0.7, 0.7 }
    if t then
        local bits = {}
        if h.sk == "w" then
            bits[#bits + 1] = T("IGUI_SNS_MapTipTurretOn", type(t[5]) == "string" and t[5] or T("IGUI_SNS_MapKindTurret"))
        end
        bits[#bits + 1] = T(SNSMapWindow.STATUS_KEY[t[4]] or "IGUI_SNT_Status_Ready")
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
        l2 = table.concat(bits, "  -  ")
        c2 = SNSMapWindow.TURRETC[t[4]] or c2
    elseif h.sk == "w" then
        l2 = T("IGUI_SNS_MapTipNoTurret")
    elseif h.sk == "f" and it then
        l2 = T("IGUI_SNT_BaseFenceInfo", it.n, tonumber(it.c) or 0)
    elseif h.sk == "g" and it and (it.n or 1) > 1 then
        l2 = T("IGUI_SNT_BaseGateInfo", it.n)
    end
    if l2 then
        self:drawText(fit(FONT, l2, wmax), x0, y1, c2[1], c2[2], c2[3], 1, FONT)
    end
end

-- ---------------------------------------------------------------------------
-- drawing (replaces SNTBasePanel:render after ISPanel.render: label, help, north arrow, message follow the layout)
-- ---------------------------------------------------------------------------
-- the north arrow: upstream's Client.drawNorth has a 18 px arrow and a label offset by fixed pixels (-4, -7 from the
-- tip), which lands beside the arrow with a big font. Same shape here, sized from the font, label centred behind the tip.
local function drawNorth(self, L, m, mode)
    local Client = SNS.Client
    local N = L.north
    local FONT = UIFont.Small
    local ok = pcall(function()
        local du, dv = Client.northDir(mode)
        local ex, ey = N.x + du * N.len, N.y + dv * N.len
        local th = max(2, floor(m.fS / 8))
        local function seg(x1, y1, x2, y2)
            local dx, dy = x2 - x1, y2 - y1
            local steps = max(1, floor(sqrt(dx * dx + dy * dy) / (th * 0.75)))
            for i = 0, steps do
                local f = i / steps
                self:drawRect(x1 + dx * f - th / 2, y1 + dy * f - th / 2, th, th, 0.95, 0.9, 0.9, 0.9)
            end
        end
        seg(N.x, N.y, ex, ey)
        local px, py = -dv, du
        local hl, hw = max(6, floor(N.len / 3)), max(4, floor(N.len * 2 / 9))
        seg(ex, ey, ex - du * hl + px * hw, ey - dv * hl + py * hw)
        seg(ex, ey, ex - du * hl - px * hw, ey - dv * hl - py * hw)
        local lbl = T("IGUI_SNS_North")
        local d = 4 + N.lr
        self:drawText(lbl, ex + du * d - measure(FONT, lbl) / 2, ey + dv * d - m.fS / 2, 1, 1, 1, 1, FONT)
    end)
    if not ok then
        Client.drawNorth(self, N.x, N.y, N.len, mode)
    end
end

local function drawLayout(self)
    local Client = SNS.Client
    local withAll = Client.BaseLogic.withAll
    local L, m = self.mztL, self.mztM
    local FONT = UIFont.Small
    if self:membersShown() then
        return
    end
    self:drawText(T("IGUI_SNT_BaseLabel"), 0, L.lblY, 1, 1, 1, 1, FONT)
    self:syncMode()
    if not self.scale then
        self.scale = 4
    end
    self:drawRect(self.cx, self.cy, self.cw, self.ch, 0.95, 0.03, 0.03, 0.03)
    self:drawRectBorder(self.cx, self.cy, self.cw, self.ch, 0.9, 0.35, 0.35, 0.35)
    self:setStencilRect(self.cx, self.cy, self.cw, self.ch)
    self.clip = { self.cx, self.cy, self.cx + self.cw, self.cy + self.ch }
    self:drawGrid(self:viewMode())
    self:drawAreas()
    self:drawNets()
    withAll(self.drawBuildings, self)
    local h = withAll(self.selectedBuilding, self)
    if self.selb and not h and Client.bmap then
        self.selb = nil
    end
    local selIt = self:selectedItem()
    if selIt and selIt.sk == "g" and (selIt.n or 1) > 1 then
        self:drawGateFrame(selIt)
    else
        withAll(self.drawSelection, self, h)
    end
    local help = fit(FONT, T("IGUI_SNT_BaseHelp"), L.helpMax)
    local N = L.north
    local used = { { self.cx, self.cy, measure(FONT, help) + 16, m.fS + 10 }, { N.x - N.R, N.y - N.R, 2 * N.R, 2 * N.R } }
    withAll(self.drawNames, self, used)
    local p = getSpecificPlayer(0)
    if p then
        local px, py = self:toScreen(p:getX(), p:getY())
        self:drawRect(px - 4, py - 4, 9, 9, 1, 0.31, 0.86, 1.0)
    end
    drawNorth(self, L, m, self:viewMode())
    self:drawText(help, self.cx + 8, self.cy + 6, 0.55, 0.55, 0.55, 1, FONT)
    local mx, my = self:getMouseX(), self:getMouseY()
    if self:inCanvas(mx, my) and not self.lpress then
        local hb = withAll(self.buildingAt, self, mx, my)
        if hb then
            self:drawInfo(hb, mx, my)
        end
    end
    if #(self.groups or {}) == 0 then
        local msg = Client.bmap and T("IGUI_SNT_BaseNone") or T("IGUI_SNT_MineWait")
        self:drawText(fit(FONT, msg, self.cw - 40), self.cx + 20, L.msgY, 0.6, 0.6, 0.6, 1, FONT)
    end
    self.clip = nil
    self:clearStencilRect()
    self:drawInfoLines(h, selIt)
    if self.move then
        self:updateButtons(nil)
    else
        self:updateButtons(h)
    end
end

-- ---------------------------------------------------------------------------
-- class patch
-- ---------------------------------------------------------------------------
local function patchClass()
    local P = SNTBasePanel
    local Client = SNS and SNS.Client
    if not P or P._mztBasePageApplied or not ISPanel or not Client or not Client.BaseLogic then
        return
    end
    if type(P.prerender) ~= "function" or type(P.render) ~= "function" or type(P.drawInfoLines) ~= "function"
        or type(P.drawRow) ~= "function" then
        return
    end
    P._mztBasePageApplied = true
    local origPre, origRender, origInfo, origRow = P.prerender, P.render, P.drawInfoLines, P.drawRow
    local layoutFailed, drawFailed, infoFailed, rowFailed, clickFailed = false, false, false, false, false

    -- one-time hooks on the panel instance: the list's row drawing and its right-click row
    local function hookInstance(self)
        local list = self.list
        if not list or list.mztHooked then
            return
        end
        list.mztHooked = true
        if list.doDrawItem == origRow then
            list.doDrawItem = P.drawRow
        end
        local panel, prev = self, list.onRightMouseUp
        list.onRightMouseUp = function(l, x, y)
            if clickFailed then
                if prev then
                    return prev(l, x, y)
                end
                return true
            end
            local ok, row = pcall(itemAt, l, y)
            if not ok then
                clickFailed = true
                print("[MZT] SentinelTurrets Base page list click fix disabled: " .. tostring(row))
                if prev then
                    return prev(l, x, y)
                end
                return true
            end
            if row and row.it then
                panel:onPick(row)
                panel:openMenu()
            end
            return true
        end
    end

    local function safeLayout(self)
        if layoutFailed then
            return
        end
        local ok, err = pcall(function()
            hookInstance(self)
            relayout(self)
        end)
        if not ok then
            layoutFailed = true
            self.mztL = nil
            print("[MZT] SentinelTurrets Base page layout fix disabled: " .. tostring(err))
        end
    end

    P.prerender = function(self)
        safeLayout(self)
        origPre(self)
        safeLayout(self)         -- the base choice may have got new options in upstream's prerender
    end

    P.render = function(self)
        if self.mztL and not layoutFailed and not drawFailed then
            ISPanel.render(self)
            local ok, err = pcall(drawLayout, self)
            if ok then
                return
            end
            drawFailed = true
            self.clip = nil
            pcall(self.clearStencilRect, self)
            print("[MZT] SentinelTurrets Base page drawing fix disabled: " .. tostring(err))
        end
        return origRender(self)
    end

    P.drawInfoLines = function(self, h, it)
        if self.mztL and not layoutFailed and not infoFailed then
            local ok, err = pcall(drawInfoFont, self, h, it)
            if ok then
                return
            end
            infoFailed = true
            print("[MZT] SentinelTurrets Base page info lines fix disabled: " .. tostring(err))
        end
        return origInfo(self, h, it)
    end

    P.drawRow = function(list, y, item, alt)
        if not rowFailed and not layoutFailed then
            local ok, ret = pcall(drawRowFont, list, y, item, alt)
            if ok and type(ret) == "number" then
                return ret
            end
            if not ok then
                rowFailed = true
                print("[MZT] SentinelTurrets Base page list rows fix disabled: " .. tostring(ret))
            end
        end
        origRow(list, y, item, alt)
        return y + (item.height or list.itemheight or BASE_ROW_H)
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
