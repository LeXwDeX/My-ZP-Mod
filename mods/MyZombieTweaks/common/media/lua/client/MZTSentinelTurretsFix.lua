-- MyZombieTweaks: Junkyard Sentinel Turrets & Defense Systems (SentinelTurrets) client compatibility fix.
-- 1) The main window (SNSNetWindow) becomes drag-resizable (grow only: the Networks tab uses fixed layout);
--    the other tab panels and the close button follow the window size; the last size is kept for the session.
--    Window frame is font-aware (upstream draws it for a 16 px font): the default size grows with the font,
--    the tab bar gets text-width buttons and a height from the Medium font, the close button and the
--    bottom margin follow the button height. Page layouts: MZTSentinelNetPage.lua (Networks, installed on top of this
--    fix by install() below because its layout must run after the frame layout), MZTSentinelMinePage.lua (My objects).
--    The window grows to the minimum size a page reports (mztNetMinW / mztNetMinH).
-- 2) Build tab: the list was drawing (and running B.check, which scans the whole inventory) for EVERY recipe
--    on EVERY frame -> severe FPS drop. Row checks are now cached, budgeted per frame and skipped off-screen.
-- 3) Build tab: font-aware row/detail layout (no overlap with big fonts) and a wrap that also breaks CJK text
--    (upstream wraps only at spaces, so Chinese descriptions ran out of the panel).
-- Chinese text lives in Translate/CN/IG_UI.json (IGUI_MZT_SNT_*); no Chinese in this file.

if isServer and isServer() then
    return
end

local FIX_VERSION = "0.3.33"

local M = _G.MZTSentinelTurretsFix or {}
_G.MZTSentinelTurretsFix = M
M.VERSION = FIX_VERSION

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local CHECK_TTL_MS = 1500
local CHECK_BUDGET = 2
local WRAP_CACHE_MAX = 300
local LIST_W_MIN, LIST_W_MAX = 300, 440
local DESIGN_FONT = 16
local BASE_CTL_H, BASE_TAB_H = 24, 30
local TAB_GAP, TAB_PAD, TAB_MIN_W = 8, 28, 140

local function T(k, ...)
    return getText(k, ...)
end

local function fontH(font)
    local tm = getTextManager()
    return tm:getFontHeight(font)
end

local function measure(font, text)
    return getTextManager():MeasureStringX(font, text)
end

-- ---------------------------------------------------------------------------
-- text helpers
-- ---------------------------------------------------------------------------
local wrapCache, wrapCount = {}, 0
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

function M.wrap(font, text, w)
    text = tostring(text)
    -- the font height and the whole text's width stand for the font itself: a changed font option must not hit old lines
    local key = tostring(font) .. "|" .. fontH(font) .. "|" .. measure(font, text) .. "|" .. tostring(w) .. "|" .. text
    local hit = wrapCache[key]
    if hit then
        return hit
    end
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
    return lines
end

function M.fit(font, text, w)
    text = tostring(text)
    if measure(font, text) <= w then
        return text
    end
    while #text > 1 and measure(font, text .. "..") > w do
        text = text:sub(1, #text - 1)
    end
    return text .. ".."
end

-- ---------------------------------------------------------------------------
-- Build tab
-- ---------------------------------------------------------------------------
local GREEN, RED, GREY = { 0.45, 0.9, 0.45 }, { 0.95, 0.35, 0.3 }, { 0.6, 0.6, 0.6 }

local checkCache, budget = {}, CHECK_BUDGET

local function canBuild(B, rec)
    local now = getTimestampMs()
    local e = checkCache[rec]
    if e and now - e.t < CHECK_TTL_MS then
        return e.ok
    end
    if budget <= 0 then
        return e and e.ok or false
    end
    budget = budget - 1
    local pl = getSpecificPlayer(0)
    local ok = pl ~= nil and B.check(pl, rec).ok == true
    checkCache[rec] = { ok = ok, t = now }
    return ok
end

local kidCache, kidCount = {}, -1

local function hasKids(B, rec)
    if kidCount ~= #B.RECIPES then
        kidCache, kidCount = {}, #B.RECIPES
    end
    local v = kidCache[rec.id]
    if v == nil then
        v = #B.childrenOf(rec.id) > 0
        kidCache[rec.id] = v
    end
    return v
end

local function metrics()
    local fS, fM = fontH(UIFont.Small), fontH(UIFont.Medium)
    local m = {
        fS = fS,
        fM = fM,
        lh = fS + 3,
        headH = max(26, fS + 12),
    }
    m.rowH = max(56, 5 + fM + 3 + fS + 7)
    return m
end

local function listWidth(panelWidth)
    return max(LIST_W_MIN, min(LIST_W_MAX, floor(panelWidth * 0.3)))
end

local function textures(rec)
    rec.tex = rec.tex or (rec.icon and getTexture(rec.icon)) or false
    return rec.tex or nil
end

local function makeDrawRow(B)
    return function(list, y, item, alt)
        local rec = item.item
        local w = list:getWidth()
        local L = metrics()
        if rec.header then
            local hgt = L.headH
            list:drawRect(0, y, w, hgt, 0.95, 0.16, 0.14, 0.1)
            list:drawText(item.text or "", 10, y + floor((hgt - L.fS) / 2), 0.95, 0.75, 0.35, 1, UIFont.Small)
            return y + hgt
        end
        local hgt = L.rowH
        local sy = list:getYScroll()
        if y + hgt < -sy or y > -sy + list:getHeight() then
            return y + hgt
        end
        local can = canBuild(B, rec)
        if list.items[list.selected] == item then
            list:drawRect(0, y, w, hgt, 0.85, 0.36, 0.28, 0.12)
            list:drawRectBorder(0, y, w, hgt, 1, 0.85, 0.65, 0.25)
        elseif alt then
            list:drawRect(0, y, w, hgt, 0.35, 0.16, 0.16, 0.16)
        end
        local ix = rec.parent and 26 or 0
        if rec.parent then
            list:drawRect(14, y, 2, hgt, 0.8, 0.85, 0.65, 0.25)
        end
        local iy = y + floor((hgt - 44) / 2)
        list:drawRectBorder(6 + ix, iy, 44, 44, 1, 0.4, 0.4, 0.4)
        local tex = textures(rec)
        if tex then
            list:drawTextureScaled(tex, 8 + ix, iy + 2, 40, 40, 1, 1, 1, 1)
        end
        local kids = hasKids(B, rec)
        local nameW = w - 70 - ix - (kids and 34 or 0)
        local betaTxt = rec.beta and T("IGUI_SNT_B_Beta") or nil
        if betaTxt then
            nameW = nameW - measure(UIFont.Small, betaTxt) - 10
        end
        local nameY = y + 5
        local shown = M.fit(UIFont.Medium, B.recipeName(rec), nameW)
        list:drawText(shown, 60 + ix, nameY, 1, 1, 1, 1, UIFont.Medium)
        if betaTxt then
            list:drawText(betaTxt, 60 + ix + measure(UIFont.Medium, shown) + 8, nameY + floor((L.fM - L.fS) / 2), 0.95, 0.75, 0.35, 1, UIFont.Small)
        end
        if kids then
            local open = list.sntPanel and list.sntPanel.openParent == rec.id
            list:drawText(open and "[-]" or "[+]", w - 34, nameY, 0.95, 0.75, 0.35, 1, UIFont.Medium)
        end
        local catTxt = rec.parent and T(rec.forKey or "IGUI_SNT_B_ForTower")
            or T(B.CAT_LABEL[rec.cat] or "IGUI_SNT_B_CatDefense")
        local catY = nameY + L.fM + 3
        local textW = w - 66 - ix
        if can then
            local line = catTxt .. "  -  " .. T("IGUI_SNT_B_CanBuild")
            list:drawText(M.fit(UIFont.Small, line, textW), 60 + ix, catY, GREEN[1], GREEN[2], GREEN[3], 1, UIFont.Small)
            list:drawRect(0, y, 4, hgt, 1, GREEN[1], GREEN[2], GREEN[3])
        else
            list:drawText(M.fit(UIFont.Small, catTxt, textW), 60 + ix, catY, 0.65, 0.65, 0.65, 1, UIFont.Small)
        end
        return y + hgt
    end
end

local function makeRender(B, ISPanelBase)
    return function(self)
        ISPanelBase.render(self)
        local rec, chk = self.sel, self.chk
        local L = metrics()
        local lw = self.mztListW or listWidth(self.width)
        local dx, dw = lw + 16, self.width - lw - 16
        if not rec or not chk then
            return
        end
        local x, y = dx + 14, 12
        local name = B.recipeName(rec)
        self:drawText(name, x, y, 1, 1, 1, 1, UIFont.Medium)
        if chk.cheat then
            self:drawText(T("IGUI_SNT_B_Cheat"), x + measure(UIFont.Medium, name) + 16, y + floor((L.fM - L.fS) / 2), GREEN[1], GREEN[2], GREEN[3], 1, UIFont.Small)
        end
        y = y + L.fM + 8
        self:drawRect(x, y, 100, 100, 1, 0.16, 0.16, 0.16)
        self:drawRectBorder(x, y, 100, 100, 1, 0.45, 0.45, 0.45)
        local tex = textures(rec)
        if tex then
            self:drawTextureScaled(tex, x + 2, y + 2, 96, 96, 1, 1, 1, 1)
        end
        local ty = y
        local desc = rec.desc and T(rec.desc) or T("IGUI_SNT_B_Desc_" .. tostring(rec.kind))
        for _, ln in ipairs(M.wrap(UIFont.Small, desc, dw - 150)) do
            self:drawText(ln, x + 114, ty, 0.8, 0.8, 0.8, 1, UIFont.Small)
            ty = ty + L.lh
        end
        y = max(y + 112, ty + 6)
        local colW = floor((dw - 40) * 0.6)
        local x2 = x + colW + 16
        local w2 = dw - colW - 44
        local headStep = L.fM + 6
        local function head(key, hx, hy)
            self:drawText(T(key), hx, hy, 1, 1, 1, 1, UIFont.Medium)
            return hy + headStep
        end
        local ly = head("IGUI_SNT_B_Materials", x, y)
        for i, m in ipairs(rec.mats) do
            local have = chk.mats[i] and chk.mats[i].have or 0
            local need = B.matNeed(m)
            local col = have >= need and GREEN or RED
            local cnt = min(have, need) .. "/" .. need
            local cntW = measure(UIFont.Small, cnt) + 12
            self:drawText(M.fit(UIFont.Small, need .. "x " .. B.matText(m), colW - cntW - 10), x + 10, ly, col[1], col[2], col[3], 1, UIFont.Small)
            self:drawText(cnt, x + colW - cntW, ly, col[1], col[2], col[3], 1, UIFont.Small)
            ly = ly + L.lh
        end
        local ry = head("IGUI_SNT_B_Tools", x2, y)
        for i, t in ipairs(rec.tools or {}) do
            local col = chk.tools[i] and GREEN or RED
            self:drawText(M.fit(UIFont.Small, B.toolText(t), w2), x2 + 10, ry, col[1], col[2], col[3], 1, UIFont.Small)
            ry = ry + L.lh
        end
        ry = head("IGUI_SNT_B_Skills", x2, ry + 8)
        for _, sk in ipairs(chk.skills) do
            local col = sk.have >= sk.need and GREEN or RED
            local line = T("IGUI_SNT_B_SkillLine", B.perkText(sk.perk), sk.need) .. "  (" .. T("IGUI_SNT_B_SkillYou", sk.have) .. ")"
            self:drawText(M.fit(UIFont.Small, line, w2), x2 + 10, ry, col[1], col[2], col[3], 1, UIFont.Small)
            ry = ry + L.lh
        end
        y = max(ly, ry) + 10
        if #chk.missing > 0 then
            local parts = {}
            for _, m in ipairs(chk.missing) do
                parts[#parts + 1] = B.missingText(m)
            end
            for k, ln in ipairs(M.wrap(UIFont.Small, T("IGUI_SNT_B_Missing", table.concat(parts, ", ")), dw - 40)) do
                if k > 3 then
                    break
                end
                self:drawText(ln, x, y, RED[1], RED[2], RED[3], 1, UIFont.Small)
                y = y + L.lh
            end
        end
        local helpLines = M.wrap(UIFont.Small, T("IGUI_SNT_B_Help"), dw - 40)
        local hy = self.height - #helpLines * L.lh - 8
        if self.bBuild and self.bBuild.setY then
            local bx = lw + 30
            if self.bBuild:getX() ~= bx then
                self.bBuild:setX(bx)
            end
            local by = max(8, min(y + 12, hy - 58))
            if self.bBuild:getY() ~= by then
                self.bBuild:setY(by)
            end
        end
        self:placeQty()
        if B.ITEM_KINDS[rec.kind] and self.bBuild and self.bBuild.getX then
            local can = 0
            if chk.ok then
                can = 99
                if not chk.cheat then
                    for _, m in ipairs(chk.mats) do
                        if m.need > 0 then
                            can = min(can, floor(m.have / m.need))
                        end
                    end
                end
            end
            self:drawText(T("IGUI_SNT_B_CanMake", can), self.bBuild:getX() + self.bBuild:getWidth() + 10, self.bBuild:getY() - L.lh, GREY[1], GREY[2], GREY[3], 1, UIFont.Small)
        end
        for _, ln in ipairs(helpLines) do
            self:drawText(ln, x, hy, GREY[1], GREY[2], GREY[3], 1, UIFont.Small)
            hy = hy + L.lh
        end
    end
end

local function makePrerender(ISPanelBase)
    return function(self)
        ISPanelBase.prerender(self)
        budget = CHECK_BUDGET
        self:refresh(false)
        local lw = listWidth(self.width)
        self.mztListW = lw
        local list = self.list
        if list then
            if list:getWidth() ~= lw then
                list:setWidth(lw)
            end
            if list:getHeight() ~= self.height then
                list:setHeight(self.height)
            end
        end
        local dx, dw = lw + 16, self.width - lw - 16
        self:drawRect(dx, 0, dw, self.height, 0.85, 0.11, 0.11, 0.11)
        self:drawRectBorder(dx, 0, dw, self.height, 0.8, 0.4, 0.4, 0.4)
    end
end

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
        print("[MZT] SentinelTurrets " .. name .. " fix disabled: " .. tostring(res))
        return orig(...)
    end
end

local function patchPanelClass()
    local UI = SNT and SNT.BuildUI
    local P = UI and UI.Panel
    if not P or P._mztSentinelFixApplied or not SNT.Build or not ISPanel then
        return
    end
    P._mztSentinelFixApplied = true
    local B = SNT.Build
    local origDraw, origRender, origPre = P.drawRow, P.render, P.prerender
    if type(origDraw) == "function" then
        P.drawRow = guarded("drawRow", makeDrawRow(B), origDraw)
    end
    if type(origRender) == "function" then
        P.render = guarded("render", makeRender(B, ISPanel), origRender)
    end
    if type(origPre) == "function" then
        P.prerender = guarded("prerender", makePrerender(ISPanel), origPre)
    end
end

local function patchNewPanel()
    local UI = SNT and SNT.BuildUI
    if not UI or UI._mztNewPanelPatched or type(UI.newPanel) ~= "function" then
        return
    end
    UI._mztNewPanelPatched = true
    local orig = UI.newPanel
    UI.newPanel = function(...)
        local panel = orig(...)
        patchPanelClass()
        if panel and panel.list and UI.Panel and UI.Panel.drawRow then
            panel.list.doDrawItem = UI.Panel.drawRow
        end
        return panel
    end
end

-- ---------------------------------------------------------------------------
-- main window: resizable, font-aware frame
-- ---------------------------------------------------------------------------
local PANEL_FIELDS = { "buildPanel", "basePanel", "minePanel", "powerPanel", "adminBox" }
local TAB_FIELDS = { "tabNets", "tabBase", "tabBuild", "tabPower", "tabMine", "tabAdmin" }
local SHIFT_FIELDS = { "listY", "skY", "detailY", "mainY", "alarmY", "histY", "netBtnY" }
-- Admin page: five sub-tab buttons (upstream: 24 px high at y = 0, widths 170/170/130/130/130) and five sub-pages at y = 32
local ADMIN_BTNS = { { "bOv", 170 }, { "bObj", 170 }, { "bPriv", 130 }, { "bRoles", 130 }, { "bLog", 130 } }
local ADMIN_SUBS = { "objs", "ov", "priv", "log", "roles" }
local ADMIN_SUB_Y, ADMIN_BTN_GAP, ADMIN_BTN_PAD = 32, 6, 24

-- sizes the frame needs for the current font; upstream pixels are right for a 16 px Small font
-- (button 24, tab 30) and grow from there. From the window's bottom edge: the resize strip (rh), a gap, the
-- close button, 8 px, the footer line, 8 px, the page (bottom = distance from the page's lower edge to the bottom)
function M.chrome(win)
    local fS, fM = fontH(UIFont.Small), fontH(UIFont.Medium)
    local ctlH = max(BASE_CTL_H, fS + 8)
    local tabH = max(BASE_TAB_H, fM + 7)
    local rh = (win and win.resizeWidgetHeight) and win:resizeWidgetHeight() or ((fS + 6) / 2 + 2)
    rh = ceil(rh)
    return {
        fS = fS,
        fM = fM,
        scale = max(1, fS / DESIGN_FONT),
        ctlH = ctlH,
        tabH = tabH,
        tabExtra = tabH - BASE_TAB_H,
        rh = rh,
        btnGap = rh + 4,
        bottom = rh + ctlH + 20,
    }
end

-- tab buttons side by side: width from the text (at least the upstream 140), squeezed to fit availW.
-- Returns { {x=, w=}, ... } and the natural total width.
function M.tabLayout(textW, availW)
    local n = #textW
    local ws, sum = {}, 0
    for i = 1, n do
        ws[i] = max(TAB_MIN_W, textW[i] + TAB_PAD)
        sum = sum + ws[i]
    end
    local gaps = TAB_GAP * max(0, n - 1)
    local natural = sum + gaps
    if natural > availW and sum > 0 then
        local f = max(0, availW - gaps) / sum
        for i = 1, n do
            ws[i] = floor(ws[i] * f)
        end
    end
    local out, x = {}, 0
    for i = 1, n do
        out[i] = { x = x, w = ws[i] }
        x = x + ws[i] + TAB_GAP
    end
    return out, natural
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

local function layoutTabs(self, u)
    local tabs = {}
    for _, f in ipairs(TAB_FIELDS) do
        if self[f] then
            tabs[#tabs + 1] = self[f]
        end
    end
    if #tabs == 0 then
        return
    end
    local netW = (self.tab == "nets" and self.mztNetMinW) or 0
    local key = self.width .. "|" .. u.fM .. "|" .. u.tabH .. "|" .. #tabs .. "|" .. netW
    if self.mztTabKey ~= key then
        self.mztTabKey = key
        local tw = {}
        for i, b in ipairs(tabs) do
            tw[i] = measure(UIFont.Medium, b.title or "")
        end
        local lay, natural = M.tabLayout(tw, self.width - 20)
        self.mztTabLay = lay
        self.minimumWidth = max(self.mztMinW or 0, natural + 20, netW)
    end
    local th = self.titleBarHeight and self:titleBarHeight() or 0
    for i, b in ipairs(tabs) do
        local l = self.mztTabLay[i]
        place(b, 10 + l.x, th + 6, l.w, u.tabH)
    end
end

local function adminSubY(u)
    return max(ADMIN_SUB_Y, u.ctlH + 8)
end

-- Admin page: sub-tab buttons grow with the font; the objects list follows the page (its own layout is font-aware);
-- the other sub-pages (overview, privileges, log, roles) keep the size they were built with (their layouts are fixed
-- pixels), so they only move down with the taller buttons
local function layoutAdminBox(box, u)
    local bw = box:getWidth()
    local widths, sumW, n = {}, 0, 0
    for i, spec in ipairs(ADMIN_BTNS) do
        local b = box[spec[1]]
        if b then
            widths[i] = max(spec[2], measure(UIFont.Small, b.title or "") + ADMIN_BTN_PAD)
            sumW = sumW + widths[i]
            n = n + 1
        end
    end
    local gaps = max(0, n - 1) * ADMIN_BTN_GAP
    local f = 1
    if sumW > 0 and sumW + gaps > bw then
        f = max(0.3, (bw - gaps) / sumW)
    end
    local x = 0
    for i, spec in ipairs(ADMIN_BTNS) do
        local b = box[spec[1]]
        if b then
            local w = floor(widths[i] * f)
            place(b, x, 0, w, u.ctlH)
            x = x + w + ADMIN_BTN_GAP
        end
    end
    local subY = adminSubY(u)
    for _, k in ipairs(ADMIN_SUBS) do
        local c = box[k]
        if c then
            if k == "objs" then
                place(c, 0, subY, bw, max(60, box:getHeight() - subY))
            else
                place(c, nil, subY)
            end
        end
    end
end

-- panels, tab bar and close button follow the window and the font
local function layoutChrome(self)
    if self.isCollapsed then
        return
    end
    local u = M.chrome(self)
    local box = self.adminBox
    -- the built-size admin sub-pages must fit under the sub-tab buttons, the Networks page under its own rows: the
    -- window cannot be smaller than that (the Networks page never pushes a window past the screen)
    local netW, netH = 0, 0
    if self.tab == "nets" then
        netW, netH = self.mztNetMinW or 0, self.mztNetMinH or 0
    end
    local adminNeed = 0
    if box and self.mztAdminH then
        adminNeed = max(self.mztMinH or 0, box:getY() + self.mztAdminH + (adminSubY(u) - ADMIN_SUB_Y) + u.bottom)
    end
    if adminNeed > 0 or netH > 0 or (self.mztMinH and self.minimumHeight ~= self.mztMinH) then
        self.minimumHeight = max(self.mztMinH or 0, adminNeed, netH)
        local core = getCore()
        local wantH = max(adminNeed, min(netH, core:getScreenHeight() - 40))
        if wantH > 0 and self.height < wantH then
            self:setHeight(wantH)
        end
        local wantW = min(netW, core:getScreenWidth() - 20)
        if wantW > 0 and self.width < wantW then
            self:setWidth(wantW)
        end
    end
    layoutTabs(self, u)
    local pw = self.width - 20
    for _, f in ipairs(PANEL_FIELDS) do
        local p = self[f]
        if p then
            local ph = self.height - p:getY() - u.bottom
            if p:getWidth() ~= pw then
                p:setWidth(pw)
            end
            if p:getHeight() ~= ph then
                p:setHeight(ph)
            end
        end
    end
    if box then
        layoutAdminBox(box, u)
    end
    local b = self.bClose
    if b then
        local bw = max(90, (b.title and measure(UIFont.Small, b.title) or 0) + 28)
        place(b, self.width - 10 - bw, self.height - u.btnGap - u.ctlH, bw, u.ctlH)
    end
end

-- tabs taller than upstream's 30 px push everything below them down
local function shiftContent(self)
    local dy = M.chrome().tabExtra
    if dy <= 0 then
        return
    end
    for _, c in ipairs(self.netChildren or {}) do
        c:setY(c:getY() + dy)
    end
    for _, f in ipairs(PANEL_FIELDS) do
        local p = self[f]
        if p then
            p:setY(p:getY() + dy)
        end
    end
    for _, f in ipairs(SHIFT_FIELDS) do
        if self[f] then
            self[f] = self[f] + dy
        end
    end
end

-- default size grows with the font; the last size of this session wins; never bigger than the screen
local function adaptSize(o)
    local core = getCore()
    local sw, sh = core:getScreenWidth(), core:getScreenHeight()
    local lw, lh = M.lastW, M.lastH
    if lw and lh then
        lw = min(max(lw, o.width), sw)
        lh = min(max(lh, o.height), sh)
        o:setWidth(lw)
        o:setHeight(lh)
        o:setX(max(0, min(o.x, sw - lw)))
        o:setY(max(0, min(o.y, sh - lh)))
    else
        local scale = M.chrome().scale
        if scale > 1 then
            lw = min(max(floor(o.width * scale), o.width), sw - 20)
            lh = min(max(floor(o.height * scale), o.height), sh - 40)
            o:setWidth(lw)
            o:setHeight(lh)
            o:setX(max(0, floor((sw - lw) / 2)))
            o:setY(max(0, floor((sh - lh) / 2)))
        end
    end
end

local function patchWindow()
    local C = SNSNetWindow
    if not C or C._mztSentinelFixApplied then
        return
    end
    C._mztSentinelFixApplied = true

    local origNew = C.new
    C.new = function(self, x, y)
        local o = origNew(self, x, y)
        o.mztMinW, o.mztMinH = o.width, o.height
        o.minimumWidth, o.minimumHeight = o.width, o.height
        o.resizable = true
        local ok, err = pcall(adaptSize, o)
        if not ok then
            print("[MZT] SentinelTurrets window size adaptation failed: " .. tostring(err))
        end
        return o
    end

    local origCreate = C.createChildren
    if type(origCreate) == "function" then
        C.createChildren = function(self)
            origCreate(self)
            if self.adminBox then
                self.mztAdminH = self.adminBox.h
            end
            local ok, err = pcall(shiftContent, self)
            if not ok then
                print("[MZT] SentinelTurrets tab bar shift failed: " .. tostring(err))
            end
        end
    end

    local origPre = C.prerender
    local chromeFailed = false
    C.prerender = function(self)
        origPre(self)
        if not chromeFailed then
            local ok, err = pcall(layoutChrome, self)
            if not ok then
                chromeFailed = true
                print("[MZT] SentinelTurrets window layout disabled: " .. tostring(err))
            end
        end
    end

    -- upstream draws the footer line of the other tabs at its creation-time height H - 46; here it follows the window
    local origRender = C.render
    if type(origRender) == "function" then
        local renderFailed = false
        local function otherTabRender(self)
            ISCollapsableWindow.render(self)
            local u = M.chrome(self)
            self:drawRect(10, self.height - u.btnGap - u.ctlH - 8, self.width - 20, 1, 0.8, 0.4, 0.4, 0.4)
        end
        C.render = function(self)
            if self.tab ~= "nets" and not renderFailed and ISCollapsableWindow and ISCollapsableWindow.render then
                local ok, err = pcall(otherTabRender, self)
                if ok then
                    return
                end
                renderFailed = true
                print("[MZT] SentinelTurrets window render fix disabled: " .. tostring(err))
            end
            return origRender(self)
        end
    end

    local origClose = C.close
    C.close = function(self)
        M.lastW, M.lastH = self.width, self.height
        return origClose(self)
    end
end

function M.install()
    patchWindow()
    patchNewPanel()
    patchPanelClass()
    -- pages that must sit on top of the frame layout above (their file may load before this one)
    for _, name in ipairs({ "MZTSentinelNetPage", "MZTSentinelBasePage", "MZTSentinelMembersPage", "MZTSentinelMapWindow" }) do
        local page = _G[name]
        if page and page.install then
            page.install()
        end
    end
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
