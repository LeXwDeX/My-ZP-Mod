-- MyZombieTweaks: Junkyard Sentinel Turrets & Defense Systems (SentinelTurrets) "My objects" tab, font-aware layout.
-- Upstream (SNS_Mine.lua) places the filter row, the column head, the list and the footer at fixed pixels drawn for
-- a 16 px Small font (controls 22-24 px high, labels at x = 0/240/476/726). With bigger font sizes the labels run into
-- the boxes, the column head sits on the row above and the buttons are cut. Here everything is placed from the real
-- font height and the real text widths, and wraps to a second row when the window is narrow.
-- The list rows themselves are upstream's (their height comes from list.itemheight, text is cut with "...").
-- Chinese text lives in upstream's translation files; no Chinese in this file.

if isServer and isServer() then
    return
end

local FIX_VERSION = "0.3.41"

local M = _G.MZTSentinelMinePage or {}
_G.MZTSentinelMinePage = M
M.VERSION = FIX_VERSION

local floor, max = math.floor, math.max

local DESIGN_FONT = 16
local BASE_CTL_H, BASE_ROW_H = 24, 24
local LBL_GAP, BOX_GAP, ROW_GAP = 8, 16, 6
local COMBO_PAD = 40         -- text inset 10 + gap 5 + arrow + inset, with some air
-- column fractions of the list width: same values as upstream SNS_Mine.lua COLS (used for the head only)
local COLS = { 0, 0.15, 0.36, 0.60, 0.70, 0.78, 0.84 }
local HEAD_KEYS = { "IGUI_SNT_MineColKind", "IGUI_SNT_MineColName", "IGUI_SNT_MineColWhere", "IGUI_SNT_MineColAmmo",
                    "IGUI_SNT_MineColCond", "IGUI_SNT_MineColKills", "IGUI_SNT_MineColStatus" }
local LABEL_KEYS = { show = "IGUI_SNT_MineShow", sort = "IGUI_SNT_MineSort", search = "IGUI_SNT_MineSearch", owner = "IGUI_SNT_MinePlayerLbl" }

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
    while #s > 1 and measure(font, s .. "...") > w do
        s = s:sub(1, -2)
    end
    return s .. "..."
end

-- column heads: cut without dots, a column that is too narrow for the font shows less text instead of running into the next one
local function clip(font, s, w)
    s = tostring(s or "")
    while #s > 0 and measure(font, s) > w do
        s = s:sub(1, -2)
    end
    return s
end

-- ---------------------------------------------------------------------------
-- layout (pure: numbers in, rectangles out)
-- m = { fS, ctlH, rowH, lblW = {show, sort, search, owner}, boxW = {show, sort, search, owner} }
-- ---------------------------------------------------------------------------
function M.layout(m, w, h, admin)
    local order = { "show", "sort", "search" }
    if admin then
        order[#order + 1] = "owner"
    end
    local L = { top = {} }
    local x, y = 0, 4
    for _, k in ipairs(order) do
        local need = m.lblW[k] + LBL_GAP + m.boxW[k]
        if x > 0 and x + need > w then
            x, y = 0, y + m.ctlH + ROW_GAP
        end
        L.top[k] = {
            lx = x, ly = y + floor((m.ctlH - m.fS) / 2),
            bx = x + m.lblW[k] + LBL_GAP, by = y, bw = m.boxW[k],
        }
        x = x + need + BOX_GAP
    end
    L.headY = y + m.ctlH + 8
    L.listY = L.headY + m.rowH
    L.footY = h - m.ctlH - 6
    L.listH = max(m.rowH, L.footY - 10 - L.listY)
    L.footTextY = L.footY + floor((m.ctlH - m.fS) / 2)
    L.mapW = m.mapW
    L.nextX = m.mapW + 10
    L.nextW = m.nextW
    L.textX = (admin and (L.nextX + (m.nextW or 0)) or m.mapW) + 14
    return L
end

local function metrics(self)
    local tm = getTextManager()
    local fS = tm:getFontHeight(UIFont.Small)
    local scale = max(1, fS / DESIGN_FONT)
    local m = {
        fS = fS,
        ctlH = max(BASE_CTL_H, fS + 8),
        rowH = max(BASE_ROW_H, fS + 8),
        lblW = {}, boxW = {},
    }
    for k, key in pairs(LABEL_KEYS) do
        m.lblW[k] = measure(UIFont.Small, T(key))
    end
    local function comboNeed(c, minW)
        local best = 0
        for i = 1, #(c.options or {}) do
            local ok, txt = pcall(c.getOptionText, c, i)
            if ok and txt then
                best = max(best, measure(UIFont.Small, txt))
            end
        end
        return max(minW, best + COMBO_PAD)
    end
    m.boxW.show = comboNeed(self.cShow, 170)
    m.boxW.sort = comboNeed(self.cSort, 170)
    m.boxW.search = floor(170 * scale)
    if self.cOwner then
        m.boxW.owner = comboNeed(self.cOwner, floor(200 * scale))
    end
    m.mapW = max(150, measure(UIFont.Small, self.bMap.title or "") + 28)
    if self.bNext then
        m.nextW = max(150, measure(UIFont.Small, self.bNext.title or "") + 28)
    end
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

local function relayout(self)
    local w, h = self:getWidth(), self:getHeight()
    local tm = getTextManager()
    local key = w .. "|" .. h .. "|" .. tm:getFontHeight(UIFont.Small) .. "|" .. tostring(self.ownersKey) .. "|"
        .. #(self.cShow.options or {}) .. "|" .. #(self.cSort.options or {})
    if self.mztLayoutKey == key and self.mztL then
        return
    end
    self.mztLayoutKey = key
    local m = metrics(self)
    local L = M.layout(m, w, h, self.admin)
    self.mztM, self.mztL = m, L
    for k, c in pairs({ show = self.cShow, sort = self.cSort, search = self.eSearch, owner = self.cOwner }) do
        local p = L.top[k]
        if p then
            place(c, p.bx, p.by, p.bw, m.ctlH)
            c.baseHeight = m.ctlH
        end
    end
    self.listY = L.listY
    local list = self.list
    place(list, 0, L.listY, w, L.listH)
    if list.itemheight ~= m.rowH then
        list.itemheight = m.rowH
        for _, it in ipairs(list.items or {}) do
            it.height = m.rowH
        end
    end
    place(self.bMap, 0, L.footY, L.mapW, m.ctlH)
    if self.bNext then
        place(self.bNext, L.nextX, L.footY, L.nextW, m.ctlH)
    end
end

-- ---------------------------------------------------------------------------
-- drawing (replaces SNTMinePanel:render: labels, head, summary and hint follow the layout)
-- ---------------------------------------------------------------------------
local function drawLayout(self)
    local L, m = self.mztL, self.mztM
    local w = self:getWidth()
    local FONT = UIFont.Small
    for k, p in pairs(L.top) do
        self:drawText(T(LABEL_KEYS[k]), p.lx, p.ly, 0.92, 0.92, 0.92, 1, FONT)
    end
    local txt, att = self:summaryText()
    local sumX = w
    if txt then
        txt = fit(FONT, txt, w - L.textX - 4)
        sumX = self.admin and L.textX or max(L.textX, w - measure(FONT, txt) - 4)
        self:drawText(txt, sumX, L.footTextY, att[1], att[2], att[3], 1, FONT)
    end
    local lw = w - 16
    self:drawRect(0, L.headY, w, m.rowH, 0.9, 0.16, 0.16, 0.16)
    local fy = L.headY + (m.rowH - m.fS) / 2
    for i, k in ipairs(HEAD_KEYS) do
        local x = (i == 1 and 24 or 8) + lw * COLS[i]
        local nextX = COLS[i + 1] and (8 + lw * COLS[i + 1]) or w
        self:drawText(clip(FONT, T(k), nextX - x - 6), x, fy, 1, 1, 1, 1, FONT)
    end
    if #(self.list.items or {}) == 0 then
        local Client = SNS and SNS.Client
        local at = Client and (self.admin and Client.objectsAt or Client.mineAt)
        local msg = (not at or at < (self.askedAt or 0)) and T("IGUI_SNT_MineWait") or T("IGUI_SNT_MineNone")
        self:drawText(msg, 12, L.listY + 10, 0.6, 0.6, 0.6, 1, FONT)
    end
    if not self.admin then
        local room = sumX - 16 - L.textX
        if room > 60 then
            self:drawText(fit(FONT, T("IGUI_SNT_MineHint"), room), L.textX, L.footTextY, 0.55, 0.55, 0.55, 1, FONT)
        end
    end
end

local function patchClass()
    local P = SNTMinePanel
    if not P or P._mztMinePageApplied or not ISPanel then
        return
    end
    if type(P.prerender) ~= "function" or type(P.render) ~= "function" then
        return
    end
    P._mztMinePageApplied = true
    local origPre, origRender = P.prerender, P.render
    local layoutFailed, drawFailed = false, false

    P.prerender = function(self)
        if not layoutFailed then
            local ok, err = pcall(relayout, self)
            if not ok then
                layoutFailed = true
                self.mztL = nil
                print("[MZT] SentinelTurrets My objects layout fix disabled: " .. tostring(err))
            end
        end
        return origPre(self)
    end

    P.render = function(self)
        if self.mztL and not layoutFailed and not drawFailed then
            ISPanel.render(self)
            local ok, err = pcall(drawLayout, self)
            if ok then
                return
            end
            drawFailed = true
            print("[MZT] SentinelTurrets My objects drawing fix disabled: " .. tostring(err))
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
