-- MyZombieTweaks: Junkyard Sentinel Turrets & Defense Systems (SentinelTurrets) Base > "Members" page, font-aware layout.
-- Upstream (SNS_Roles.lua, class SNTMembersPanel) places everything at fixed pixels drawn for a 16 px Small font:
-- title at y = 6, description at y = 34, the invite row at y = 59 (labels at x = 10 / 286), the column heads at
-- y = 98, columns at x = 0 / 170 / 380 / 520, buttons 24 px high, the explanation block 4 lines 17 px apart under the
-- list, the invitation rows 28 px apart at fixed offsets. With bigger font sizes the lines run into each other and
-- into the buttons. The page is also created once with the size the base page had at that moment and never resized,
-- although the main window resizes the base page every frame (MZTSentinelTurretsFix).
-- Everything is placed here from the real font heights, the real text widths and the current page size; long texts
-- wrap instead of being cut where the text matters (description, explanation). When the page is too low for the list
-- (3 rows) plus the explanation block, the explanation block is left out and the list keeps the room.
-- Only SNTMembersPanel's own methods are touched (prerender and rebuild are wrapped, render and the list rows are
-- replaced, the list's click on the "Builds in your base" box is redone with real row heights). The Chinese text lives
-- in the translation files; no Chinese in this file. Everything is wrapped: on an error the fix switches itself off
-- and upstream runs.

if isServer and isServer() then
    return
end

local FIX_VERSION = "0.3.41"

local M = _G.MZTSentinelMembersPage or {}
_G.MZTSentinelMembersPage = M
M.VERSION = FIX_VERSION

local floor, max, min = math.floor, math.max, math.min

local DESIGN_FONT = 16
local BASE_CTL_H, BASE_ROW_H = 24, 22
local PAD = 10                  -- left / right margin of the texts and buttons
local COL_PAD = 8               -- text inset of the list columns (upstream 8)
local TOP = 6
local GAP, ROW_GAP = 8, 6
local BOTTOM = 2
local BTN_PAD = 28              -- button text inset
local COMBO_PAD = 40            -- text inset 10 + gap + arrow + inset, with some air
local COMBO_MIN_W = 140
local MIN_LIST_ROWS = 3
local BAR = { 0.12, 0.12, 0.12 }
local ORANGE = { 0.96, 0.67, 0.16 }
local GREY = { 0.62, 0.62, 0.62 }
local WHITE = { 0.92, 0.92, 0.92 }
local YEL = { 0.95, 0.82, 0.27 }
local MODES = { "for", "own", "no" }
local MODE_EX = { ["for"] = "IGUI_SNT_BF_ExFor", own = "IGUI_SNT_BF_ExOwn", no = "IGUI_SNT_BF_ExNo" }
local HEAD_KEYS = { "IGUI_SNT_RoleColPlayer", "IGUI_SNT_RoleColGroup", "IGUI_SNT_BF_Col", "IGUI_SNT_RoleColMay" }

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
    if measure(font, "...") > w then
        return ""
    end
    while #s > 0 and measure(font, s .. "...") > w do
        s = s:sub(1, -2)
    end
    return s .. "..."
end

-- column heads: cut without dots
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

local function titleOf(c)
    local t = c and c.title
    if t == nil then
        return ""
    end
    return tostring(t)
end

local function needOf(...)
    local best = 0
    for _, t in ipairs({ ... }) do
        best = max(best, measure(UIFont.Small, tostring(t)) + BTN_PAD)
    end
    return best
end

-- ---------------------------------------------------------------------------
-- layout (pure: numbers in, rectangles out)
-- ---------------------------------------------------------------------------

-- list columns: player, group, "builds in your base" box, rights text
-- m = { scale, head = { 4 widths }, nameW, groupW, modeW }
function M.columns(m, w)
    local inner = w - 2 * COL_PAD
    local sc = m.scale
    local c1 = max(floor(150 * sc), m.head[1] + 14, min(m.nameW + 14, floor(inner * 0.3)))
    local c2 = max(floor(190 * sc), m.head[2] + 14, min(m.groupW + 14, floor(inner * 0.4)))
    local box = max(floor(112 * sc), m.modeW + 34)
    local c3 = max(box + 12, min(m.head[3] + 14, floor(inner * 0.3)))
    local min4 = max(floor(120 * sc), m.head[4] + 14)
    local over = c1 + c2 + c3 + min4 - inner
    if over > 0 then
        local f1, f2 = max(m.head[1] + 14, floor(90 * sc)), max(m.head[2] + 14, floor(110 * sc))
        local d = min(over, max(0, c2 - f2))
        c2, over = c2 - d, over - d
        d = min(over, max(0, c1 - f1))
        c1, over = c1 - d, over - d
    end
    local c4 = max(0, inner - c1 - c2 - c3)
    local x1 = COL_PAD
    local x2, x3 = x1 + c1, x1 + c1 + c2
    return { x = { x1, x2, x3, x3 + c3 }, w = { c1, c2, c3, c4 }, box = min(box, c3 - 8) }
end

-- the explanation block under the buttons: heading + the three "For you / Own / No" lines, wrapped to the width
local function explainBlock(m, w)
    local lineH = m.lineH
    local inW = max(40, w - 2 * PAD)
    local items, y = {}, 0
    local hw = measure(UIFont.Small, m.t.explain)
    local sw = measure(UIFont.Small, m.t.strangers)
    if hw + 12 + sw <= inW then
        items[#items + 1] = { t = m.t.explain, x = PAD, y = 0, c = ORANGE }
        items[#items + 1] = { t = m.t.strangers, x = PAD + hw + 12, y = 0, c = GREY }
        y = lineH
    else
        for _, ln in ipairs(m.wrap(m.t.explain, inW)) do
            items[#items + 1] = { t = ln, x = PAD, y = y, c = ORANGE }
            y = y + lineH
        end
        for _, ln in ipairs(m.wrap(m.t.strangers, inW)) do
            items[#items + 1] = { t = ln, x = PAD, y = y, c = GREY }
            y = y + lineH
        end
    end
    y = y + 2
    local labW = 0
    for _, k in ipairs(MODES) do
        labW = max(labW, m.modeText[k] and measure(UIFont.Small, m.modeText[k]) or 0)
    end
    local textX = PAD + labW + 12
    for _, k in ipairs(MODES) do
        items[#items + 1] = { t = m.modeText[k], x = PAD, y = y, c = m.modeCol[k] or WHITE }
        for _, ln in ipairs(m.wrap(m.t.ex[k], max(40, w - textX - PAD))) do
            items[#items + 1] = { t = ln, x = textX, y = y, c = WHITE }
            y = y + lineH
        end
        y = y + 2
    end
    return { items = items, h = y }
end

-- m = { fS, fM, scale, ctlH, rowH, lineH, comboNeed, baseVisible, groupNeed, lblPlayerW, lblInviteW, nMine, notYours,
--       need = { invite, group, remove, back, accept, decline }, t = { desc, explain, strangers, note, ex = {} },
--       modeText, modeCol, head, nameW, groupW, modeW, wrap = function(text, width) }
function M.layout(m, w, h, compact)
    local L = { compact = compact == true }
    local ctlH, rowH, lineH, fS = m.ctlH, m.rowH, m.lineH, m.fS
    local inW = max(40, w - 2 * PAD)

    -- title (Medium) with the base choice at its right end, then the description (wrapped)
    local comboW = min(max(COMBO_MIN_W, m.comboNeed), floor(w * 0.4))
    local headH = max(m.fM, m.baseVisible and ctlH or 0)
    L.base = { x = w - PAD - comboW, y = TOP + floor((headH - ctlH) / 2), w = comboW }
    L.titleY = TOP + floor((headH - m.fM) / 2)
    L.titleW = inW - (m.baseVisible and (comboW + GAP) or 0)
    L.descLines = m.wrap(m.t.desc, inW)
    L.descY = TOP + headH + 6
    local y = L.descY + #L.descLines * lineH + 8

    -- invite row: Player [field]  Invite as [group] [Invite]; two rows when it does not fit
    local lP, lI = m.lblPlayerW, m.lblInviteW
    local grpW = max(COMBO_MIN_W, m.groupNeed)
    local invW = max(120, m.need.invite)
    local whoW = max(floor(200 * m.scale), 160)
    local function oneRowW(wh)
        return PAD + lP + GAP + wh + 16 + lI + GAP + grpW + 12 + invW + PAD
    end
    local rows = 1
    if oneRowW(whoW) > w then
        local wh = max(120, whoW - (oneRowW(whoW) - w))
        if oneRowW(wh) <= w then
            whoW = wh
        else
            rows = 2
        end
    end
    local ly = floor((ctlH - fS) / 2)
    if rows == 1 then
        local x = PAD
        L.lblP = { x = x, y = y + ly }
        x = x + lP + GAP
        L.who = { x = x, y = y, w = whoW }
        x = x + whoW + 16
        L.lblI = { x = x, y = y + ly }
        x = x + lI + GAP
        L.grp = { x = x, y = y, w = grpW }
        x = x + grpW + 12
        L.inv = { x = x, y = y, w = invW }
        y = y + ctlH
    else
        L.lblP = { x = PAD, y = y + ly }
        L.who = { x = PAD + lP + GAP, y = y, w = max(60, min(whoW, w - PAD - (PAD + lP + GAP))) }
        local y2 = y + ctlH + ROW_GAP
        local gW = max(60, min(grpW, w - PAD - (PAD + lI + GAP) - 12 - invW))
        L.lblI = { x = PAD, y = y2 + ly }
        L.grp = { x = PAD + lI + GAP, y = y2, w = gW }
        L.inv = { x = PAD + lI + GAP + gW + 12, y = y2, w = invW }
        y = y2 + ctlH
    end
    L.inviteRows = rows
    y = y + 10
    L.headY = y
    L.listY = y + rowH
    L.cols = M.columns(m, w)

    -- from the bottom up: back button, invitations / memberships, explanation, buttons under the list
    L.back = { x = PAD, y = h - BOTTOM - ctlH, w = max(180, m.need.back) }
    local nMine, pitch = m.nMine, ctlH + ROW_GAP
    local bodyH = nMine == 0 and lineH or ((nMine - 1) * pitch + ctlH + 4)
    L.mineY = L.back.y - 8 - (lineH + 6 + bodyH)
    local bw = max(110, m.need.decline)
    local aw = max(110, m.need.accept)
    L.mine = {}
    for i = 1, 3 do
        local k = max(1, min(i, nMine))
        local bgY = L.mineY + lineH + 6 + (k - 1) * pitch
        local bx = w - PAD - bw
        L.mine[i] = { bgY = bgY, bgH = ctlH + 4, y = bgY + 2, b = { x = bx, w = bw }, a = { x = bx - GAP - aw, w = aw } }
        L.mine[i].textMaxInv = L.mine[i].a.x - 16 - 12
        L.mine[i].textMaxIn = L.mine[i].b.x - 16 - 12
    end
    L.noneY = L.mineY + lineH + 6
    local top = L.mineY - 10
    if not compact then
        L.expl = explainBlock(m, w)
        L.explY = top - L.expl.h
        top = L.explY - 10
    end
    local gW = min(max(150, m.need.group), floor((inW - GAP) / 2))
    local rW = min(max(120, m.need.remove), floor((inW - GAP) / 2))
    L.bGroup = { x = PAD, w = gW }
    L.bRemove = { x = PAD + gW + GAP, w = rW }
    local noteX = L.bRemove.x + rW + 16
    L.note = nil
    local btnY
    if m.notYours then
        if measure(UIFont.Small, m.t.note) <= w - PAD - noteX then
            btnY = top - ctlH
            L.note = { lines = { m.t.note }, x = noteX, y = btnY + ly }
        else
            local lines = m.wrap(m.t.note, inW)
            btnY = top - ctlH - 4 - #lines * lineH
            L.note = { lines = lines, x = PAD, y = btnY + ctlH + 4 }
        end
    else
        btnY = top - ctlH
    end
    L.btnY = btnY
    local listH = btnY - 8 - L.listY
    if listH < rowH * MIN_LIST_ROWS and not compact then
        return M.layout(m, w, h, true)
    end
    L.listH = max(rowH * 2, listH)
    L.overflow = listH < rowH * 2
    L.emptyY = L.listY + 8
    return L
end

-- ---------------------------------------------------------------------------
-- metrics and placing the controls
-- ---------------------------------------------------------------------------
local function myName()
    local p = getSpecificPlayer(0)
    return p and p:getUsername() or nil
end

local function metrics(self, w)
    local P = SNTMembersPanel
    local Roles = SNT.Roles
    local small = UIFont.Small
    local fS = fontH(small)
    local m = {
        fS = fS,
        fM = fontH(UIFont.Medium),
        scale = max(1, fS / DESIGN_FONT),
        ctlH = max(BASE_CTL_H, fS + 8),
        rowH = max(BASE_ROW_H, fS + 8),
        lineH = fS + 3,
        need = {},
        t = { ex = {} },
        modeText = {},
        modeCol = {},
        head = {},
    }
    m.wrap = function(text, width)
        return wrapLines(small, text, width)
    end
    m.t.desc = T("IGUI_SNT_RoleDesc")
    m.t.explain = T("IGUI_SNT_BF_Explain")
    m.t.strangers = T("IGUI_SNT_BF_ExStrangers")
    m.t.note = T("IGUI_SNT_RoleNotYours")
    for _, k in ipairs(MODES) do
        m.t.ex[k] = T(MODE_EX[k])
        m.modeText[k] = T(P.MODE_KEY[k])
        m.modeCol[k] = P.MODE_COL[k]
    end
    m.lblPlayerW = measure(small, T("IGUI_SNT_RolePlayer"))
    m.lblInviteW = measure(small, T("IGUI_SNT_RoleInviteAs"))
    local best = 0
    local c = self.cBase
    for i = 1, #(c.options or {}) do
        local ok, txt = pcall(c.getOptionText, c, i)
        if ok and txt then
            best = max(best, measure(small, txt))
        end
    end
    m.comboNeed = best + COMBO_PAD
    m.baseVisible = c:isVisible() == true
    local g = 0
    local gc = self.cGroup
    for i = 1, #(gc.options or {}) do
        local ok, txt = pcall(gc.getOptionText, gc, i)
        if ok and txt then
            g = max(g, measure(small, txt))
        end
    end
    m.groupNeed = g + COMBO_PAD
    m.need.invite = needOf(T("IGUI_SNT_RoleInvite"))
    m.need.group = needOf(T("IGUI_SNT_RoleChange"))
    m.need.remove = needOf(T("IGUI_SNT_RoleRemove"), T("IGUI_SNT_RoleCancel"))
    m.need.back = needOf(T("IGUI_SNT_RoleBack"))
    m.need.accept = needOf(T("IGUI_SNT_RoleAccept"))
    m.need.decline = needOf(T("IGUI_SNT_RoleDecline"), T("IGUI_SNT_RoleLeave"))
    m.nMine = min(3, #(self.mineRows or {}))
    m.notYours = not self:canManage()
    for i, k in ipairs(HEAD_KEYS) do
        m.head[i] = measure(small, T(k))
    end
    local nameW, groupW, modeW = 0, 0, 0
    for _, it in ipairs(self.list.items or {}) do
        local r = it.item
        if r then
            nameW = max(nameW, measure(small, r.name or ""))
            local gt = P.groupLine(r)
            groupW = max(groupW, measure(small, gt))
        end
    end
    for _, k in ipairs(MODES) do
        modeW = max(modeW, measure(small, m.modeText[k]))
    end
    m.nameW, m.groupW, m.modeW = nameW, groupW, modeW
    return m
end

local function ready(self)
    return self.cBase and self.cGroup and self.bWho and self.bInvite and self.list and self.bGroup and self.bRemove
        and self.bBack and self.rowsMine and self.rowsMine[1] and self.rowsMine[2] and self.rowsMine[3]
end

local function layoutKey(self, w, h, fS, fM)
    return table.concat({ w, h, fS, fM, tostring(self.mztRev), tostring(self.cBase:isVisible()),
        tostring(self:canManage()), #(self.mineRows or {}), tostring(self:owner()) }, "|")
end

local function syncRows(list, rowH)
    if list.itemheight == rowH then
        local same = true
        for _, it in ipairs(list.items or {}) do
            if it.height ~= rowH then
                same = false
                break
            end
        end
        if same then
            return
        end
    end
    list.itemheight = rowH
    local total = 0
    for _, it in ipairs(list.items or {}) do
        it.height = rowH
        total = total + rowH
    end
    if list.setScrollHeight then
        list:setScrollHeight(total)
    end
end

local function relayout(self)
    if not ready(self) then
        return
    end
    local par = self.getParent and self:getParent() or self.parent
    if par then
        place(self, 0, 0, par:getWidth(), par:getHeight())
    end
    local w, h = self:getWidth(), self:getHeight()
    local fS, fM = fontH(UIFont.Small), fontH(UIFont.Medium)
    local key = layoutKey(self, w, h, fS, fM)
    if self.mztLayoutKey == key and self.mztL then
        return
    end
    local m = metrics(self, w)
    local L = M.layout(m, w, h)
    local ctlH = m.ctlH
    place(self.cBase, L.base.x, L.base.y, L.base.w, ctlH)
    self.cBase.baseHeight = ctlH
    place(self.bWho, L.who.x, L.who.y, L.who.w, ctlH)
    place(self.cGroup, L.grp.x, L.grp.y, L.grp.w, ctlH)
    self.cGroup.baseHeight = ctlH
    place(self.bInvite, L.inv.x, L.inv.y, L.inv.w, ctlH)
    place(self.list, 0, L.listY, w, L.listH)
    syncRows(self.list, m.rowH)
    place(self.bGroup, L.bGroup.x, L.btnY, L.bGroup.w, ctlH)
    place(self.bRemove, L.bRemove.x, L.btnY, L.bRemove.w, ctlH)
    place(self.bBack, L.back.x, L.back.y, L.back.w, ctlH)
    for i, row in ipairs(self.rowsMine) do
        local p = L.mine[i]
        if p then
            row.y = p.y
            place(row.a, p.a.x, p.y, p.a.w, ctlH)
            place(row.b, p.b.x, p.y, p.b.w, ctlH)
        end
    end
    self.mztM, self.mztL = m, L
    self.mztLayoutKey = key
    self.listY = L.listY
end

-- ---------------------------------------------------------------------------
-- list: rows with the real row height, the box "Builds in your base" with a real size, the click on it
-- ---------------------------------------------------------------------------
local function drawMode(list, panel, r, x, y, rowH, w, fh)
    local P = SNTMembersPanel
    local mode = panel:modeOf(r)
    if not mode then
        return
    end
    local FONT = UIFont.Small
    local live = r.st == "m" and panel:mayTickBf()
    local a = live and 1 or 0.45
    local c = P.MODE_COL[mode] or P.MODE_COL.no
    local bh = min(rowH - 2, fh + 6)
    local fy = y + floor((rowH - bh) / 2)
    list:drawRect(x, fy, w, bh, 1, 0.03, 0.03, 0.03)
    list:drawRectBorder(x, fy, w, bh, a, c[1], c[2], c[3])
    local half = max(4, floor(fh / 4))
    local arrowW = live and (2 * half + 10) or 8
    list:drawText(fit(FONT, T(P.MODE_KEY[mode]), w - arrowW - 8), x + 7, fy + floor((bh - fh) / 2), c[1], c[2], c[3], a, FONT)
    if live then
        local ax, ay = x + w - 2 * half - 5, fy + floor((bh - half) / 2)
        for i = 0, half - 1 do
            list:drawRect(ax + i, ay + i, 2 * (half - i), 1, 1, c[1], c[2], c[3])
        end
    end
end

local function drawRowFont(list, y, item, alt)
    local panel = list.panel
    local L = panel and panel.mztL
    if not L or not L.cols then
        return nil
    end
    local FONT = UIFont.Small
    local r = item.item
    local w = list:getWidth()
    local fh = fontH(FONT)
    local rowH = item.height or list.itemheight or BASE_ROW_H
    if list.items[list.selected] == item then
        list:drawRect(0, y, w, rowH, 0.85, 0.28, 0.36, 0.48)
    elseif alt then
        list:drawRect(0, y, w, rowH, 0.35, 0.16, 0.16, 0.16)
    end
    local ty = y + floor((rowH - fh) / 2)
    local cols = L.cols
    local gt, c = SNTMembersPanel.groupLine(r)
    list:drawText(fit(FONT, r.name, cols.w[1] - 10), cols.x[1], ty, WHITE[1], WHITE[2], WHITE[3], 1, FONT)
    list:drawText(fit(FONT, gt, cols.w[2] - 10), cols.x[2], ty, c[1], c[2], c[3], 1, FONT)
    drawMode(list, panel, r, cols.x[3], y, rowH, cols.box, fh)
    list:drawText(fit(FONT, SNT.Roles.mayText(r.g), w - cols.x[4] - 14), cols.x[4], ty, 0.75, 0.75, 0.75, 1, FONT)
    return y + rowH
end

-- the data row under a click at list y (content coordinates = y - scroll)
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
-- drawing (replaces SNTMembersPanel:render)
-- ---------------------------------------------------------------------------
local function drawLayout(self)
    local L, m = self.mztL, self.mztM
    local FONT = UIFont.Small
    local w = self:getWidth()
    ISPanel.render(self)
    local owner = self:owner()
    local title = (owner == myName()) and T("IGUI_SNT_RoleTitle") or T("IGUI_SNT_RoleTitleOf", owner or "-")
    self:drawText(fit(UIFont.Medium, title, L.titleW), PAD, L.titleY, 1, 1, 1, 1, UIFont.Medium)
    for i, ln in ipairs(L.descLines) do
        self:drawText(ln, PAD, L.descY + (i - 1) * m.lineH, GREY[1], GREY[2], GREY[3], 1, FONT)
    end
    self:drawText(T("IGUI_SNT_RolePlayer"), L.lblP.x, L.lblP.y, 1, 1, 1, 1, FONT)
    self:drawText(T("IGUI_SNT_RoleInviteAs"), L.lblI.x, L.lblI.y, 1, 1, 1, 1, FONT)
    -- column heads
    local cols = L.cols
    self:drawRect(0, L.headY, w, m.rowH, 0.9, 0.16, 0.16, 0.16)
    local fy = L.headY + floor((m.rowH - m.fS) / 2)
    for i, k in ipairs(HEAD_KEYS) do
        local c = (i == 3) and ORANGE or { 1, 1, 1 }
        self:drawText(clip(FONT, T(k), cols.w[i] - 10), cols.x[i], fy, c[1], c[2], c[3], 1, FONT)
    end
    if #(self.list.items or {}) == 0 then
        self:drawText(fit(FONT, T("IGUI_SNT_RoleNone"), w - 2 * PAD - 2), PAD + 2, L.emptyY, GREY[1], GREY[2], GREY[3], 1, FONT)
    end
    if L.note then
        for i, ln in ipairs(L.note.lines) do
            self:drawText(ln, L.note.x, L.note.y + (i - 1) * m.lineH, GREY[1], GREY[2], GREY[3], 1, FONT)
        end
    end
    if L.expl then
        for _, it in ipairs(L.expl.items) do
            self:drawText(it.t, it.x, L.explY + it.y, it.c[1], it.c[2], it.c[3], 1, FONT)
        end
    end
    -- invitations / memberships
    self:drawText(fit(FONT, T("IGUI_SNT_RoleMineHead"), w - 2 * PAD), PAD, L.mineY, 1, 1, 1, 1, FONT)
    local rows = self.mineRows or {}
    if #rows == 0 then
        self:drawText(T("IGUI_SNT_RoleMineNone"), PAD + 10, L.noneY, GREY[1], GREY[2], GREY[3], 1, FONT)
    end
    local ty = floor((m.ctlH - m.fS) / 2)
    for i = 1, 3 do
        local row = rows[i]
        local p = L.mine[i]
        if row and p then
            local inv = row.kind == "inv"
            local txt = inv and T("IGUI_SNT_RoleInvitesYou", row.owner, SNT.Roles.groupText(row.g))
                or T("IGUI_SNT_RoleYouAreIn", SNT.Roles.groupText(row.g), row.owner)
            local c = inv and YEL or WHITE
            self:drawText(fit(FONT, txt, inv and p.textMaxInv or p.textMaxIn), 16, p.y + ty, c[1], c[2], c[3], 1, FONT)
        end
    end
    if #rows > 3 then
        local bx = L.back.x + L.back.w + 16
        self:drawText(fit(FONT, T("IGUI_SNT_RoleMore", #rows - 3), w - bx - PAD), bx, L.back.y + ty, GREY[1], GREY[2], GREY[3], 1, FONT)
    end
end

local function drawBars(self)
    local L = self.mztL
    local w = self:getWidth()
    for i = 1, min(3, #(self.mineRows or {})) do
        local p = L.mine[i]
        self:drawRect(0, p.bgY, w, p.bgH, 0.6, BAR[1], BAR[2], BAR[3])
    end
end

-- ---------------------------------------------------------------------------
-- class patch
-- ---------------------------------------------------------------------------
local function patchClass()
    local P = SNTMembersPanel
    if not P or P._mztMembersApplied or not ISPanel or not SNT or not SNT.Roles then
        return
    end
    if type(P.prerender) ~= "function" or type(P.render) ~= "function" or type(P.drawRow) ~= "function"
        or type(P.rebuild) ~= "function" or not P.MODE_KEY or not P.MODE_COL or type(P.groupLine) ~= "function" then
        return
    end
    P._mztMembersApplied = true
    local origPre, origRender, origRow, origRebuild = P.prerender, P.render, P.drawRow, P.rebuild
    local layoutFailed, drawFailed, rowFailed, clickFailed = false, false, false, false

    local function hookInstance(self)
        local list = self.list
        if not list or list.mztHooked then
            return
        end
        list.mztHooked = true
        local panel, prev = self, list.onMouseDown
        list.onMouseDown = function(l, x, y)
            if clickFailed then
                if prev then
                    return prev(l, x, y)
                end
                return true
            end
            local ok, res = pcall(function()
                local c = panel.mztL and panel.mztL.cols
                if c and x >= c.x[3] and x < c.x[3] + c.w[3] then
                    local row = itemAt(l, y)
                    if row and panel:toggleBuildsFor(row) then
                        return true
                    end
                end
                return false
            end)
            if not ok then
                clickFailed = true
                print("[MZT] SentinelTurrets Members page click fix disabled: " .. tostring(res))
                if prev then
                    return prev(l, x, y)
                end
                return true
            end
            if res then
                return true
            end
            local base = ISScrollingListBox and ISScrollingListBox.onMouseDown
            if base then
                return base(l, x, y)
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
            print("[MZT] SentinelTurrets Members page layout fix disabled: " .. tostring(err))
        end
    end

    P.rebuild = function(self)
        origRebuild(self)
        self.mztRev = (self.mztRev or 0) + 1
    end

    P.prerender = function(self)
        safeLayout(self)
        if self.mztL and not layoutFailed then
            -- upstream paints its own 26 px bars for the invitation rows in prerender: keep it from seeing the rows,
            -- the bars are painted here from the layout (render() comes after the buttons)
            local saved = self.mineRows
            self.mineRows = nil
            origPre(self)
            if self.mineRows == nil then
                self.mineRows = saved
            end
            if self:isVisible() then
                local ok, err = pcall(drawBars, self)
                if not ok then
                    layoutFailed = true
                    print("[MZT] SentinelTurrets Members page layout fix disabled: " .. tostring(err))
                end
            end
        else
            origPre(self)
        end
        safeLayout(self)
    end

    P.render = function(self)
        if self.mztL and not layoutFailed and not drawFailed then
            local ok, err = pcall(drawLayout, self)
            if ok then
                return
            end
            drawFailed = true
            print("[MZT] SentinelTurrets Members page drawing fix disabled: " .. tostring(err))
        end
        return origRender(self)
    end

    P.drawRow = function(list, y, item, alt)
        if not rowFailed and not layoutFailed then
            local ok, ret = pcall(drawRowFont, list, y, item, alt)
            if ok and type(ret) == "number" then
                return ret
            end
            if not ok then
                rowFailed = true
                print("[MZT] SentinelTurrets Members page list rows fix disabled: " .. tostring(ret))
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
