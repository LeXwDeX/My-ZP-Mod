-- Regression tests for the font-aware Junkyard Sentinel window frame (MZTSentinelTurretsFix) and the
-- "My objects" page layout (MZTSentinelMinePage): no overlap / nothing outside the panel for the Small font
-- heights 14/16 (normal), 26 and 38 (big font option). Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).

local origNext = _G.next
_G.next = nil

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local FIX_PATH = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelTurretsFix.lua"
local MINE_PATH = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelMinePage.lua"

-- ---- environment mocks -----------------------------------------------------
local fS, fM = 14, 20
local function setFont(s, m) fS, fM = s, m end
local function charCount(s)
    local n = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b < 0x80 or b >= 0xC0 then n = n + 1 end
    end
    return n
end
UIFont = { Small = "Small", Medium = "Medium" }
local function fh(f) return f == "Medium" and fM or fS end
function getTextManager()
    return {
        getFontHeight = function(_, f) return fh(f) end,
        -- every character is a full-width one (worst case for Latin text, right for CJK)
        MeasureStringX = function(_, f, s) return charCount(s) * fh(f) end,
    }
end
local screenW, screenH = 3840, 2019
function getCore() return { getScreenWidth = function() return screenW end, getScreenHeight = function() return screenH end } end
local TR = {
    IGUI_SNT_MineShow = "显示：", IGUI_SNT_MineSort = "排序：", IGUI_SNT_MineSearch = "搜索：", IGUI_SNT_MinePlayerLbl = "玩家：",
    IGUI_SNT_MineHint = "你自己的物体和网络。点击地点可展开或收起，右键点击物体查看更多选项。",
    IGUI_SNT_MineColKind = "类型", IGUI_SNT_MineColName = "名称", IGUI_SNT_MineColWhere = "位置", IGUI_SNT_MineColAmmo = "弹药",
    IGUI_SNT_MineColCond = "状况", IGUI_SNT_MineColKills = "击杀", IGUI_SNT_MineColStatus = "状态",
    IGUI_SNT_MineWait = "正在询问服务器...", IGUI_SNT_MineNone = "未找到任何内容。",
    IGUI_MZT_SNT_NoLineStart = "）",
}
function getText(k) return TR[k] or k end
function getTimestampMs() return 0 end
function getTexture() return nil end
function getSpecificPlayer() return {} end
Events = nil
local prints = {}
local realPrint = print
function print(s) prints[#prints + 1] = s end

-- generic UI element
local ALIAS = { w = "width", h = "height" }
local function mkCtl(x, y, w, h, extra)
    -- like ISUIElement: x, y, width, height are real fields (w / h are only short names for the test)
    local c = setmetatable({ x = x, y = y, width = w, height = h }, {
        __index = function(t, k) local a = ALIAS[k]; if a then return rawget(t, a) end end,
        __newindex = function(t, k, v) rawset(t, ALIAS[k] or k, v) end,
    })
    function c:getX() return self.x end
    function c:getY() return self.y end
    function c:getWidth() return self.width end
    function c:getHeight() return self.height end
    function c:setX(v) self.x = v end
    function c:setY(v) self.y = v end
    function c:setWidth(v) self.width = v end
    function c:setHeight(v) self.height = v end
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end
local function mkCombo(opts)
    local c = mkCtl(0, 0, 170, 22, { options = {} })
    for i, t in ipairs(opts) do c.options[i] = { text = t } end
    function c:getOptionText(i) return self.options[i].text end
    return c
end

local function overlap(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- ===========================================================================
-- 1) window frame (MZTSentinelTurretsFix)
-- ===========================================================================
ISPanel = { render = function() end, prerender = function() end }
ISCollapsableWindow = { render = function(self) self.baseRendered = (self.baseRendered or 0) + 1 end }
SNT = { Build = { RECIPES = {} }, BuildUI = {} }

local createdChildren, origRenders = 0, 0
local TABTITLES = { "网络", "基地", "建造", "设施", "我的物体", "管理员" }
local ADMIN = false
SNSNetWindow = {}
function SNSNetWindow.new(_, x, y)
    local o = mkCtl(x, y, 1060, 780, { resizable = false, tab = "nets", title = "T" })
    function o:titleBarHeight() return math.max(16, fS + 1) end
    function o:resizeWidgetHeight() return (fS + 6) / 2 + 2 end
    function o:createChildren() return SNSNetWindow.createChildren(self) end
    return o
end
function SNSNetWindow.createChildren(self)
    createdChildren = createdChildren + 1
    local th = self:titleBarHeight()
    local mkTab = function(x, t) return mkCtl(x, th + 6, 140, 30, { title = t }) end
    self.tabNets = mkTab(10, TABTITLES[1])
    self.tabBase = mkTab(158, TABTITLES[2])
    self.tabBuild = mkTab(306, TABTITLES[3])
    self.tabPower = mkTab(454, TABTITLES[4])
    self.tabMine = mkTab(602, TABTITLES[5])
    self.tabAdmin = mkTab(750, TABTITLES[6])
    local top = th + 10 + 36
    if ADMIN then
        -- like upstream: a box of the creation-time page size, 5 sub-tab buttons 24 px high and 5 sub-pages at y = 32
        local ah = 780 - top - 54
        local box = mkCtl(10, top, 1040, ah)
        box.h = ah
        box.bOv = mkCtl(0, 0, 170, 24, { title = "概览与玩家" })
        box.bObj = mkCtl(176, 0, 170, 24, { title = "所有物体" })
        box.bPriv = mkCtl(352, 0, 130, 24, { title = "权限" })
        box.bRoles = mkCtl(488, 0, 130, 24, { title = "角色" })
        box.bLog = mkCtl(624, 0, 130, 24, { title = "日志" })
        for _, k in ipairs({ "objs", "ov", "priv", "log", "roles" }) do box[k] = mkCtl(0, 32, 1040, ah - 32) end
        self.adminBox = box
    end
    self.sortBox = mkCtl(50, top, 130, 22)
    self.netChildren = { self.sortBox }
    self.listY, self.skY, self.detailY, self.mainY, self.alarmY, self.histY, self.netBtnY = top + 58, 200, 150, 400, 442, 488, 400
    self.minePanel = mkCtl(10, top, 1040, 650)
    self.buildPanel = mkCtl(10, top, 1040, 650)
    self.bClose = mkCtl(960, 742, 90, 24, { title = "关闭" })
end
function SNSNetWindow.prerender() end
function SNSNetWindow.render(self) origRenders = origRenders + 1 end
local closes = 0
function SNSNetWindow.close() closes = closes + 1 end

local F = dofile(FIX_PATH)
assertTrue(F and F.VERSION == "0.3.40", "fix module returned, version 0.3.40")

-- sizes per font
setFont(14, 20)
local u = F.chrome()
assertEq(u.ctlH, 24, "ctlH at 14"); assertEq(u.tabH, 30, "tabH at 14"); assertEq(u.tabExtra, 0, "no tab extra at 14")
assertEq(u.bottom, 56, "bottom margin at 14: resize strip 12 + button 24 + 20"); assertEq(u.scale, 1, "scale 1 at 14")
setFont(16, 23)
u = F.chrome()
assertEq(u.ctlH, 24, "ctlH at 16"); assertEq(u.tabH, 30, "tabH at 16: no taller than upstream"); assertEq(u.bottom, 57, "bottom at 16: strip 13 + button 24 + 20")
setFont(38, 45)
u = F.chrome()
assertEq(u.ctlH, 46, "ctlH at 38"); assertEq(u.tabH, 52, "tabH at 38"); assertEq(u.tabExtra, 22, "tab extra at 38")
assertEq(u.bottom, 90, "bottom at 38: strip 24 + button 46 + 20"); assertTrue(u.scale > 2.3 and u.scale < 2.4, "scale at 38")

-- tab layout: text wide, no overlap, squeezed when the bar is too narrow
local lay, natural = F.tabLayout({ 90, 90, 90, 90, 180, 135 }, 3000)
assertEq(#lay, 6, "six tabs")
assertEq(lay[1].x, 0, "first tab at 0")
assertEq(lay[1].w, 140, "short text keeps the upstream 140")
assertEq(lay[5].w, 208, "long text widens the tab")
for i = 2, #lay do assertTrue(lay[i].x >= lay[i - 1].x + lay[i - 1].w, "tabs do not overlap (wide bar)") end
assertEq(lay[6].x + lay[6].w, natural, "natural width = end of the last tab")
lay = F.tabLayout({ 90, 90, 90, 90, 180, 135 }, 900)
for i = 2, #lay do assertTrue(lay[i].x >= lay[i - 1].x + lay[i - 1].w, "tabs do not overlap (squeezed)") end
assertTrue(lay[#lay].x + lay[#lay].w <= 900, "squeezed tabs fit the bar")

-- default window size grows with the font; the last size wins; never bigger than the screen
setFont(14, 20)
local w = SNSNetWindow.new(SNSNetWindow, 100, 100)
assertEq(w.width, 1060, "normal font: upstream size")
assertEq(w.minimumWidth, 1060, "min width"); assertEq(w.minimumHeight, 780, "min height"); assertEq(w.resizable, true, "resizable")
setFont(38, 45)
w = SNSNetWindow.new(SNSNetWindow, 100, 100)
assertEq(w.width, math.floor(1060 * 38 / 16), "big font: wider default")
assertEq(w.height, math.floor(780 * 38 / 16), "big font: taller default")
assertTrue(w.width <= screenW - 20 and w.height <= screenH - 40, "default fits the screen")
assertEq(w.minimumWidth, 1060, "min width stays upstream")
assertEq(w.x, math.floor((screenW - w.width) / 2), "default centred (x)")
screenW, screenH = 1920, 1080
w = SNSNetWindow.new(SNSNetWindow, 100, 100)
assertTrue(w.width <= 1900 and w.height <= 1040, "default clamped on a 1080p screen")
screenW, screenH = 3840, 2019

-- children: tab bar shift only when tabs get taller
setFont(14, 20)
w = SNSNetWindow.new(SNSNetWindow, 100, 100)
w:createChildren()
local top0 = w.sortBox.y
assertEq(w.listY, top0 + 58, "no shift at normal font")
setFont(38, 45)
w = SNSNetWindow.new(SNSNetWindow, 100, 100)
w:createChildren()
local th = w:titleBarHeight()
local base = th + 10 + 36
assertEq(w.sortBox.y, base + 22, "net children shifted by the tab extra")
assertEq(w.minePanel.y, base + 22, "panel shifted by the tab extra")
assertEq(w.listY, base + 58 + 22, "layout fields shifted")
assertEq(w.netBtnY, 400 + 22, "netBtnY shifted")

-- prerender: tabs, panels, close button for several fonts and window sizes
local function checkFrame(fs, fm, ww, wh, tab, admin)
    setFont(fs, fm)
    ADMIN = admin or false
    local win = SNSNetWindow.new(SNSNetWindow, 0, 0)
    win:createChildren()
    win:setWidth(ww); win:setHeight(wh)
    win.tab = tab or "nets"
    SNSNetWindow.prerender(win)
    ADMIN = false
    local settledH, settledMinH = win.height, win.minimumHeight
    for _ = 1, 3 do SNSNetWindow.prerender(win) end
    assertEq(win.height, settledH, "font " .. fs .. ": the window height is stable over frames")
    assertEq(win.minimumHeight, settledMinH, "font " .. fs .. ": the minimum height is stable over frames")
    local label = "font " .. fs .. " window " .. ww .. "x" .. wh .. (admin and " admin" or "")
    if admin then
        assertTrue(win.height >= wh, label .. ": admin window never shrinks")
        wh = win.height
    else
        assertEq(win.height, wh, label .. ": a window without the admin page keeps its height")
    end
    local c = F.chrome()
    local thh = win:titleBarHeight()
    local tabs = { win.tabNets, win.tabBase, win.tabBuild, win.tabPower, win.tabMine, win.tabAdmin }
    for i, t in ipairs(tabs) do
        assertEq(t.y, thh + 6, label .. ": tab y")
        assertEq(t.h, c.tabH, label .. ": tab height")
        assertTrue(t.x >= 10 and t.x + t.w <= ww - 10, label .. ": tab " .. i .. " inside the window")
        if i > 1 then assertTrue(t.x >= tabs[i - 1].x + tabs[i - 1].w, label .. ": tabs do not overlap") end
    end
    assertTrue(tabs[1].y + tabs[1].h <= win.minePanel.y, label .. ": tab bar above the pages")
    local cb = win.bClose
    assertTrue(cb.x >= 0 and cb.x + cb.w <= ww and cb.y + cb.h <= wh, label .. ": close button inside the window")
    assertTrue(cb.h >= fs + 6, label .. ": close button tall enough for the text")
    local rw = win:resizeWidgetHeight()
    assertTrue(cb.y + cb.h <= wh - rw, label .. ": close button above the resize strip")
    assertTrue(not overlap({ x = cb.x, y = cb.y, w = cb.w, h = cb.h }, { x = ww - rw, y = wh - rw, w = rw, h = rw }),
        label .. ": close button clear of the resize widget")
    local p = win.minePanel
    assertEq(p.w, ww - 20, label .. ": page width")
    assertEq(p.h, wh - p.y - c.bottom, label .. ": page height = window height - page top - bottom margin")
    assertEq(win.buildPanel.h, wh - win.buildPanel.y - c.bottom, label .. ": build page height")
    assertEq(cb.x + cb.w, ww - 10, label .. ": close button at the right edge")
    assertTrue(p.y + p.h <= cb.y - 8, label .. ": page ends above the close button")
    assertTrue(win.minimumWidth >= 1060, label .. ": min width kept")
    if admin then
        local box = win.adminBox
        assertEq(box.h, wh - box.y - c.bottom, label .. ": admin page height")
        assertTrue(win.height >= win.minimumHeight, label .. ": window not below its minimum height")
        assertTrue(win.minimumHeight >= 780, label .. ": minimum height not lowered")
        local subY = math.max(32, c.ctlH + 8)
        local btns = { box.bOv, box.bObj, box.bPriv, box.bRoles, box.bLog }
        for i, b in ipairs(btns) do
            assertEq(b.h, c.ctlH, label .. ": sub-tab " .. i .. " height follows the font")
            assertTrue(b.x >= 0 and b.x + b.w <= box.w, label .. ": sub-tab " .. i .. " inside the page")
            assertTrue(b.y + b.h <= subY, label .. ": sub-tab " .. i .. " above the sub-pages")
            assertTrue(b.w >= charCount(b.title) * fs + 24, label .. ": sub-tab " .. i .. " text fits")
            if i > 1 then assertTrue(b.x >= btns[i - 1].x + btns[i - 1].w, label .. ": sub-tabs do not overlap") end
        end
        for _, k in ipairs({ "objs", "ov", "priv", "log", "roles" }) do
            local s = box[k]
            assertEq(s.y, subY, label .. ": " .. k .. " below the sub-tabs")
            assertTrue(s.x >= 0 and s.x + s.w <= box.w, label .. ": " .. k .. " inside the page width")
            assertTrue(s.y + s.h <= box.h, label .. ": " .. k .. " ends inside the admin page (" .. (s.y + s.h) .. " <= " .. box.h .. ")")
        end
        assertEq(box.objs.w, box.w, label .. ": objects list follows the page width")
        assertEq(box.objs.h, box.h - subY, label .. ": objects list follows the page height")
    end
    return win
end
checkFrame(14, 20, 1060, 780)
checkFrame(16, 23, 1060, 780)
checkFrame(26, 33, 1500, 1100)
checkFrame(38, 45, 2517, 1852)
checkFrame(38, 45, 1060, 780)        -- the real minimum window at the biggest font tier: nothing leaves the window
checkFrame(38, 45, 1900, 1040)       -- default window on a 1080p screen
-- admin page: the window is raised to what the built-size sub-pages need; sub-pages and sub-tabs stay inside
checkFrame(14, 20, 1060, 780, nil, true)
checkFrame(16, 23, 1060, 780, "mine", true)
checkFrame(26, 33, 1060, 780, nil, true)
checkFrame(38, 45, 1060, 780, nil, true)
checkFrame(38, 45, 2517, 1852, "mine", true)
-- exact minimum heights (page top + built page height + button rise + bottom margin, simulated title bar 16/17)
assertEq(checkFrame(14, 20, 1060, 780, nil, true).minimumHeight, 62 + 664 + 0 + 56, "admin minimum height at 14")
assertEq(checkFrame(16, 23, 1060, 780, nil, true).minimumHeight, 63 + 663 + 0 + 57, "admin minimum height at 16")
local adm = checkFrame(38, 45, 1060, 780, nil, true)
assertEq(adm.height, 107 + 641 + 22 + 90, "admin minimum height at 38: page top 107 + built page 641 + button rise 22 + bottom 90")

-- sub-tab buttons are squeezed when the page is narrower than they need
do
    setFont(38, 45)
    ADMIN = true
    local nar = SNSNetWindow.new(SNSNetWindow, 0, 0)
    nar:createChildren()
    nar:setWidth(600); nar:setHeight(1040)
    SNSNetWindow.prerender(nar)
    ADMIN = false
    local nb = nar.adminBox
    local nbtns = { nb.bOv, nb.bObj, nb.bPriv, nb.bRoles, nb.bLog }
    local sumW = 0
    for i, b in ipairs(nbtns) do
        sumW = sumW + b.w
        assertTrue(b.x >= 0 and b.x + b.w <= nb.w, "narrow admin page: sub-tab " .. i .. " inside the page")
        if i > 1 then assertTrue(b.x >= nbtns[i - 1].x + nbtns[i - 1].w, "narrow admin page: sub-tabs do not overlap") end
    end
    assertTrue(sumW + 4 * 6 <= nb.w, "narrow admin page: buttons and gaps fit the page width (" .. sumW + 24 .. " <= " .. nb.w .. ")")
    assertTrue(nb.bOv.w < 214, "narrow admin page: buttons are squeezed")
end

-- English tab names are wider than the Chinese ones: the minimum window grows and the tabs fit at that size
TABTITLES = { "Networks", "Base", "Build", "Power", "My objects", "Admin" }
setFont(38, 45)
local en = SNSNetWindow.new(SNSNetWindow, 0, 0)
en:createChildren()
en:setWidth(1060); en:setHeight(780)
SNSNetWindow.prerender(en)
assertTrue(en.minimumWidth > 1060, "English tab names raise the minimum width (" .. en.minimumWidth .. ")")
en:setWidth(en.minimumWidth)
SNSNetWindow.prerender(en)
local enTabs = { en.tabNets, en.tabBase, en.tabBuild, en.tabPower, en.tabMine, en.tabAdmin }
for i, t in ipairs(enTabs) do
    assertTrue(t.w >= charCount(t.title) * 45 + 28, "English tab " .. i .. " text fits at the minimum width")
    assertTrue(t.x + t.w <= en.width - 10, "English tab " .. i .. " inside the window")
    if i > 1 then assertTrue(t.x >= enTabs[i - 1].x + enTabs[i - 1].w, "English tabs do not overlap") end
end
TABTITLES = { "网络", "基地", "建造", "设施", "我的物体", "管理员" }

-- window render: other tabs get the footer line at the real bottom; the Networks tab runs upstream's render
setFont(38, 45)
local rw = checkFrame(38, 45, 2517, 1852, "mine")
local lines = {}
function rw:drawRect(x, y, ww2, hh) lines[#lines + 1] = { x = x, y = y, w = ww2, h = hh } end
SNSNetWindow.render(rw)
assertEq(#lines, 1, "one footer line")
assertEq(lines[1].y, 1852 - 28 - 46 - 8, "footer line follows the window height")
assertEq(origRenders, 0, "upstream render not used on other tabs")
rw.tab = "nets"
SNSNetWindow.render(rw)
assertEq(origRenders, 1, "upstream render used on the Networks tab")

-- last size kept after close
w = checkFrame(26, 33, 1500, 1100)
SNSNetWindow.close(w)
assertEq(closes, 1, "original close called")
setFont(26, 33)
w = SNSNetWindow.new(SNSNetWindow, 0, 0)
assertEq(w.width, 1500, "last width restored"); assertEq(w.height, 1100, "last height restored")

-- ===========================================================================
-- 2) My objects page (MZTSentinelMinePage)
-- ===========================================================================
local minePre, mineRender = 0, 0
SNTMinePanel = {}
function SNTMinePanel.prerender(self) minePre = minePre + 1 end
function SNTMinePanel.render(self) mineRender = mineRender + 1 end
SNS = { Client = { mineAt = 5, objectsAt = 5 } }
local P = dofile(MINE_PATH)
assertTrue(P and P.VERSION == "0.3.40", "mine page module returned")

local SUMMARY = "12 个物体  -  2 个警报  -  1 个已空  -  3 个弹药不足  -  1 个受损"
local function mkMine(pw, ph, admin)
    local p = mkCtl(0, 0, pw, ph, { admin = admin, ownersKey = "", items = nil })
    p.cShow = mkCombo({ "全部", "需要关注", "炮塔", "围栏、门、塔、路障", "安防", "特殊炮塔" })
    p.cSort = mkCombo({ "需要关注", "距离", "名称" })
    p.eSearch = mkCtl(540, 4, 170, 22)
    if admin then p.cOwner = mkCombo({ "所有玩家", "SomePlayerName", "AnotherPlayer" }) end
    p.list = mkCtl(0, 60, pw, ph - 100, { items = {}, itemheight = 24 })
    for i = 1, 5 do p.list.items[i] = { height = 24 } end
    p.bMap = mkCtl(0, ph - 30, 150, 24, { title = "在地图上显示" })
    if admin then p.bNext = mkCtl(160, ph - 30, 150, 24, { title = "前往下一个" }) end
    p.summaryText = function() return SUMMARY, { 1, 1, 1 } end
    p.texts = {}
    function p:drawText(s, x, y, r, g, b, a, f) self.texts[#self.texts + 1] = { s = s, x = x, y = y, f = f, w = charCount(s) * fh(f) } end
    function p:drawRect() end
    return p
end

local function checkMine(fs, fm, pw, ph, admin)
    setFont(fs, fm)
    local label = "mine font " .. fs .. " panel " .. pw .. "x" .. ph .. (admin and " admin" or "")
    local p = mkMine(pw, ph, admin)
    SNTMinePanel.prerender(p)
    assertEq(minePre > 0, true, label .. ": upstream prerender still runs")
    local L, m = p.mztL, p.mztM
    assertTrue(L ~= nil, label .. ": layout computed")
    -- top rows: labels and boxes
    local rects = {}
    for k, pos in pairs(L.top) do
        local lw = charCount(TR[({ show = "IGUI_SNT_MineShow", sort = "IGUI_SNT_MineSort", search = "IGUI_SNT_MineSearch", owner = "IGUI_SNT_MinePlayerLbl" })[k]]) * fs
        rects[#rects + 1] = { x = pos.lx, y = pos.ly, w = lw, h = fs, name = k .. "-label" }
        local box = ({ show = p.cShow, sort = p.cSort, search = p.eSearch, owner = p.cOwner })[k]
        assertEq(box.x, pos.bx, label .. ": " .. k .. " box x"); assertEq(box.y, pos.by, label .. ": " .. k .. " box y")
        assertEq(box.h, m.ctlH, label .. ": " .. k .. " box height")
        assertTrue(box.h >= fs + 6, label .. ": " .. k .. " box tall enough for the font")
        rects[#rects + 1] = { x = box.x, y = box.y, w = box.w, h = box.h, name = k .. "-box" }
        assertTrue(pos.lx + lw <= pos.bx, label .. ": " .. k .. " label ends before its box")
    end
    for i = 1, #rects do
        local a = rects[i]
        assertTrue(a.x >= 0 and a.x + a.w <= pw, label .. ": " .. a.name .. " inside the panel width")
        for j = i + 1, #rects do
            assertTrue(not overlap(a, rects[j]), label .. ": " .. a.name .. " overlaps " .. rects[j].name)
        end
    end
    local topBottom = 0
    for _, r in ipairs(rects) do topBottom = math.max(topBottom, r.y + r.h) end
    assertTrue(L.headY >= topBottom + 4, label .. ": column head below the filter rows")
    assertEq(L.listY, L.headY + m.rowH, label .. ": list under the head")
    assertEq(p.list.y, L.listY, label .. ": list y applied"); assertEq(p.list.w, pw, label .. ": list width follows the panel")
    assertEq(p.list.itemheight, m.rowH, label .. ": row height applied")
    assertTrue(m.rowH >= fs + 8, label .. ": rows tall enough for the font")
    for _, it in ipairs(p.list.items) do assertEq(it.height, m.rowH, label .. ": existing rows follow") end
    assertTrue(p.list.y + p.list.h <= L.footY, label .. ": list ends above the footer buttons")
    assertTrue(p.list.h >= m.rowH * 3 or ph < 400, label .. ": list keeps room for rows")
    -- footer buttons
    local mp = p.bMap
    assertTrue(mp.y + mp.h <= ph and mp.h >= fs + 6, label .. ": map button inside the panel and tall enough")
    assertTrue(mp.w >= charCount(p.bMap.title) * fs, label .. ": map button text fits")
    if admin then
        local nx = p.bNext
        assertTrue(nx.x >= mp.x + mp.w, label .. ": next button right of the map button")
        assertTrue(nx.x + nx.w <= pw, label .. ": next button inside the panel")
    end
    -- drawing
    SNTMinePanel.render(p)
    assertEq(mineRender, 0, label .. ": own render used, upstream's not")
    local footer = {}
    for _, t in ipairs(p.texts) do
        assertTrue(t.x >= 0 and t.x + t.w <= pw + 1, label .. ": text '" .. t.s .. "' inside the panel width (x=" .. t.x .. " w=" .. t.w .. ")")
        assertTrue(t.y >= 0 and t.y + fs <= ph, label .. ": text '" .. t.s .. "' inside the panel height")
        if t.y == L.footTextY then footer[#footer + 1] = t end
    end
    table.sort(footer, function(a, b) return a.x < b.x end)
    for i = 2, #footer do
        assertTrue(footer[i].x >= footer[i - 1].x + footer[i - 1].w, label .. ": footer texts do not overlap")
    end
    for _, t in ipairs(footer) do
        assertTrue(t.x >= L.textX, label .. ": footer text right of the buttons")
    end
    -- column head: texts in order, none over the next
    local heads = {}
    for _, t in ipairs(p.texts) do
        if math.abs(t.y - (L.headY + (m.rowH - fs) / 2)) < 0.01 then heads[#heads + 1] = t end
    end
    assertEq(#heads, 7, label .. ": seven column heads")
    for i = 2, #heads do
        assertTrue(heads[i].x >= heads[i - 1].x + heads[i - 1].w, label .. ": column heads do not overlap")
    end
    assertTrue(heads[1].y >= L.headY and heads[1].y + fs <= L.headY + m.rowH, label .. ": head text inside the head row")
    return p
end
checkMine(14, 20, 1040, 650, false)
checkMine(16, 23, 1040, 650, false)
checkMine(16, 23, 1040, 650, true)
checkMine(26, 33, 1480, 1000, false)
checkMine(26, 33, 1480, 1000, true)
checkMine(38, 45, 2497, 1700, false)
checkMine(38, 45, 2497, 1700, true)
local narrow = checkMine(38, 45, 1040, 583, false)     -- minimum window at the biggest font: filter row wraps
assertTrue(narrow.mztL.headY > 4 + narrow.mztM.ctlH + 8, "narrow panel wraps the filter row onto a second line")
checkMine(38, 45, 1040, 583, true)

-- the layout is not recomputed every frame, and follows a resize
setFont(38, 45)
local pr = mkMine(2497, 1700, false)
SNTMinePanel.prerender(pr)
local key1 = pr.mztLayoutKey
local Lt = pr.mztL
SNTMinePanel.prerender(pr)
assertEq(pr.mztL, Lt, "same layout table while nothing changes")
pr:setHeight(1500)
SNTMinePanel.prerender(pr)
assertTrue(pr.mztL ~= Lt, "layout recomputed after a resize")
assertEq(pr.bMap.y, 1500 - 46 - 6, "footer button follows the height")

-- empty list message sits under the head
local pe = mkMine(2497, 1700, false)
pe.list.items = {}
pe.askedAt = 10            -- asked after the last answer: still waiting
SNTMinePanel.prerender(pe)
SNTMinePanel.render(pe)
local found = false
for _, t in ipairs(pe.texts) do
    if t.s == TR.IGUI_SNT_MineWait then found = true; assertTrue(t.y >= pe.mztL.listY, "empty message below the head") end
end
assertTrue(found, "empty list shows a message")

-- failure fallback: a broken panel disables the fix and upstream draws
local broken = mkMine(1040, 650, false)
broken.cShow = nil
local before = minePre
SNTMinePanel.prerender(broken)
assertEq(minePre, before + 1, "upstream prerender still runs after a layout error")
assertEq(broken.mztL, nil, "no layout after an error")
local r0 = mineRender
SNTMinePanel.render(broken)
assertEq(mineRender, r0 + 1, "upstream render used after an error")
assertTrue(#prints >= 1 and tostring(prints[#prints]):find("layout fix disabled", 1, true) ~= nil, "failure is logged once")

print = realPrint
_G.next = origNext
print("sentinel UI font tests passed")
