-- Regression tests for the font-aware Junkyard Sentinel "Base" page (MZTSentinelBasePage): no overlap / nothing outside
-- the panel for the Small font heights 14/16 (normal), 26 and 38 (big font option) and several panel sizes, rows and
-- right-click row from the real row height, stable layout over frames, resize, failure fallback.
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).
-- MZT_BUDGET=1 prints the layout numbers used for the CHANGELOG budget.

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

local BASE_PATH = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelBasePage.lua"

-- ---- environment mocks -----------------------------------------------------
local fS, fM = 14, 20
local function setFont(s, m) fS, fM = s, m end
local ASCII_F = 1.0
local function units(s)
    local n = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b < 0x80 then n = n + ASCII_F elseif b >= 0xC0 then n = n + 1 end
    end
    return n
end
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
        -- CJK characters are full-width; ASCII characters take ASCII_F of the height (1.0 = worst case for Latin text)
        MeasureStringX = function(_, f, s) return units(s) * fh(f) end,
    }
end
function isServer() return false end
local TRS = {}
TRS.cn = {
    IGUI_SNT_BaseLabel = "基地：", IGUI_SNT_BaseMembers = "成员 (%1)", IGUI_SNT_BaseMembersInv = "成员 (%1) - 邀请: %2",
    IGUI_SNT_BaseRename = "重命名基地", IGUI_SNT_BaseNew = "新建基地", IGUI_SNT_BaseMove = "移动基地", IGUI_SNT_BaseRemove = "移除基地",
    IGUI_SNT_BaseSave = "保存", IGUI_SNT_BaseCancel = "取消", IGUI_SNT_BaseOpenMap = "基地地图",
    IGUI_SNT_BaseHelp = "滚轮: 缩放 - 拖动: 移动 - 点击: 选择 - 右键: 菜单",
    IGUI_SNT_BaseNone = "暂无建筑。你建造的围栏、门、瞭望塔、炮塔和路障会显示在这里。",
    IGUI_SNT_MineWait = "正在询问服务器...", IGUI_SNT_MineOk = "正常",
    IGUI_SNT_BaseCount = "%1 座建筑", IGUI_SNT_BasePick = "请在列表或地图中点击一座建筑",
    IGUI_SNT_BaseProblems = "问题: %1", IGUI_SNT_BaseAllOk = "一切正常",
    IGUI_SNT_BaseKTurrets = "炮塔 (%1)", IGUI_SNT_BaseKBars = "路障 (%1)", IGUI_SNT_BaseKLow = "%1 弹药不足",
    IGUI_SNT_BaseNet = "传感器网络“%1”", IGUI_SNT_BaseNetPosts = "%1 个桩",
    IGUI_SNT_BaseMoving = "移动基地：拖动方框 (%1)——内部 %2 座建筑，外部 %3 座",
    IGUI_SNT_BaseSetting = "新建基地：拖动方框 (%1)——内部 %2 座建筑",
    IGUI_SNT_BaseBigSafehouse = "你的安全屋比基地 (%1) 更大——部分区域在基地之外。",
    IGUI_SNT_BaseDragHint = "绿色：可放置于此。保存则生效，取消则一切恢复原状。",
    IGUI_SNT_BaseFenceInfo = "围栏段: %1 格 - 最弱 %2/100", IGUI_SNT_BaseGateInfo = "围栏门, 宽 %1 格",
    IGUI_SNT_BaseTooFar = "离得太远了，无法放置基地",
    IGUI_SNS_North = "北", IGUI_SNS_MapTiles = "格", IGUI_SNS_MapCondOf = "耐久 %1/100", IGUI_SNS_MapTipOpen = "开启",
    IGUI_SNS_MapTipClosed = "关闭", IGUI_SNS_MapTipHit = "遇袭中!", IGUI_SNS_MapKindFence = "栅栏",
    IGUI_SNS_MapTipAmmo = "弹药: %1 / %2", IGUI_SNS_MapTipRange = "射程: %1 格", IGUI_SNS_MapProbAttack = "遇袭",
    IGUI_SNS_MapTipTurretOn = "其上炮塔: %1", IGUI_SNT_Status_Ready = "就绪",
}
-- upstream English texts (IG_UI.json EN)
TRS.en = {
    IGUI_SNT_BaseLabel = "Base:", IGUI_SNT_BaseMembers = "Members (%1)", IGUI_SNT_BaseMembersInv = "Members (%1) - invitations: %2",
    IGUI_SNT_BaseRename = "Rename base", IGUI_SNT_BaseNew = "New base", IGUI_SNT_BaseMove = "Move base", IGUI_SNT_BaseRemove = "Remove base",
    IGUI_SNT_BaseSave = "Save", IGUI_SNT_BaseCancel = "Cancel", IGUI_SNT_BaseOpenMap = "Base map",
    IGUI_SNT_BaseHelp = "Wheel: zoom - drag: move - click: select - right-click: menu",
    IGUI_SNT_BaseNone = "No buildings yet. Fences, gates, watchtowers, turrets and barricades you build show up here.",
    IGUI_SNT_MineWait = "Asking the server...", IGUI_SNT_MineOk = "OK",
    IGUI_SNT_BaseCount = "%1 buildings", IGUI_SNT_BasePick = "Click a building in the list or on the map",
    IGUI_SNT_BaseProblems = "problems: %1", IGUI_SNT_BaseAllOk = "all OK",
    IGUI_SNT_BaseKTurrets = "Turrets (%1)", IGUI_SNT_BaseKBars = "Barricades (%1)", IGUI_SNT_BaseKLow = "%1 low on ammo",
    IGUI_SNT_BaseNet = "Sensor network \"%1\"", IGUI_SNT_BaseNetPosts = "%1 posts",
    IGUI_SNT_BaseMoving = "Move the base: drag the square (%1) - %2 buildings inside, %3 left outside",
    IGUI_SNT_BaseSetting = "New base: drag the square (%1) - %2 buildings inside",
    IGUI_SNT_BaseBigSafehouse = "Your safehouse is bigger than a base (%1) - part of it is outside.",
    IGUI_SNT_BaseDragHint = "Green: it can go there. Save keeps it, Cancel leaves everything as it was.",
    IGUI_SNT_BaseFenceInfo = "Fence section: %1 squares - weakest %2/100", IGUI_SNT_BaseGateInfo = "Fence gate, %1 tiles wide",
    IGUI_SNT_BaseTooFar = "Too far away to place a base",
    IGUI_SNS_North = "N", IGUI_SNS_MapTiles = "tiles", IGUI_SNS_MapCondOf = "Condition %1/100", IGUI_SNS_MapTipOpen = "Open",
    IGUI_SNS_MapTipClosed = "Closed", IGUI_SNS_MapTipHit = "Under attack!", IGUI_SNS_MapKindFence = "Fence",
    IGUI_SNS_MapTipAmmo = "Ammo: %1 / %2", IGUI_SNS_MapTipRange = "Range: %1 tiles", IGUI_SNS_MapProbAttack = "under attack",
    IGUI_SNS_MapTipTurretOn = "Turret on it: %1", IGUI_SNT_Status_Ready = "Ready",
}
-- test literals that differ per language
local LXS = {
    cn = { turret = "炮塔", fence = "栅栏", base = "我的基地", outside = "你的基地之外", saved = "基地已保存。", turretName = "炮塔甲",
        gate = "北门炮塔", net = "东区网络", longName = "很长很长很长很长的炮塔名称用来测试截断",
        t1 = "关门", t2 = "重命名", t3 = "在世界中显示", longBtn = "在世界中显示这座建筑的位置和更多信息",
        longOpt = "一个名字非常非常长的基地名称用来测试下拉宽度" },
    en = { turret = "Turret", fence = "Fence", base = "My base", outside = "Outside your bases", saved = "Base saved.", turretName = "Turret A",
        gate = "North gate turret", net = "East side network", longName = "A very very very long turret name used to test the truncation",
        t1 = "Close gate", t2 = "Rename", t3 = "Show in the world", longBtn = "Show the position of this building in the world and more",
        longOpt = "A base name that is extremely long to test the width of the choice" },
}
local TR, LX = TRS.cn, LXS.cn
function getText(k, ...)
    local s = TR[k] or k
    local args = { ... }
    for i = 1, #args do
        s = s:gsub("%%" .. i, function() return tostring(args[i]) end)
    end
    return s
end
function getTimestampMs() return 0 end
Events = nil
local prints = {}
local realPrint = print
function print(s) prints[#prints + 1] = s end

local PLAYER = { getX = function() return 10 end, getY = function() return 10 end, getUsername = function() return "me" end }
function getSpecificPlayer() return PLAYER end

-- generic UI element: x, y, width, height are real fields (w / h are only short names for the test)
local ALIAS = { w = "width", h = "height" }
local function mkCtl(x, y, w, h, extra)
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
    local c = mkCtl(46, 0, 284, 22, { options = {} })
    for i, t in ipairs(opts) do c.options[i] = { text = t } end
    function c:getOptionText(i) return self.options[i].text end
    return c
end
local function rectOf(c, name) return { x = c.x, y = c.y, w = c.width, h = c.height, name = name } end
local function overlap(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- ---- upstream stand-ins (SNS_Base.lua / SNS_Map.lua) ---------------------------
ISPanel = { render = function() end, prerender = function() end }
local function T(k, ...) return getText(k, ...) end
local BL = {
    withAll = function(fn, ...) return fn(...) end,
    RANK_COL = { [1] = { 1, 0.35, 0.3 }, [4] = { 1, 0.82, 0.3 }, [5] = { 1, 0.82, 0.3 }, [9] = { 0.5, 0.88, 0.5 } },
    KIND_PLURAL = { t = "IGUI_SNT_BaseKTurrets" },
}
function BL.kindState(k) return k.worst and T("IGUI_SNT_BaseKLow", k.worstN) or T("IGUI_SNT_MineOk") end
function BL.itemText(it)
    local s = it.sk == "t" and LX.turret or LX.fence
    if it.name then s = s .. " \"" .. it.name .. "\"" end
    return s
end
function BL.stateText(it)
    if it.why == "attack" then return T("IGUI_SNS_MapProbAttack") end
    if it.why then return T("IGUI_SNS_MapCondOf", tonumber(it.c) or 0) end
    return T("IGUI_SNT_MineOk")
end
local NORTH = { 0, -1 }
SNS = {
    Client = {
        BaseLogic = BL, bmap = true,
        northDir = function() return NORTH[1], NORTH[2] end,
        drawNorth = function() SNS.Client.upstreamNorth = (SNS.Client.upstreamNorth or 0) + 1 end,
    },
    label = function(id, nm) return nm or "net" end,
    dist = function() return 12.4 end,
}
SNSMapWindow = {
    nameOrKind = function(h) return h.sk == "t" and LX.turret or LX.fence end,
    STATUS_KEY = { ok = "IGUI_SNT_Status_Ready" }, TURRETC = { ok = { 0.5, 0.9, 0.5 } },
}

local calls
local origRowFn
local function newClass()
    calls = { pre = 0, render = 0, info = 0, row = 0 }
    SNTBasePanel = {}
    function SNTBasePanel.prerender(self) calls.pre = calls.pre + 1 end
    function SNTBasePanel.render(self) calls.render = calls.render + 1 end
    function SNTBasePanel.drawInfoLines(self) calls.info = calls.info + 1 end
    function SNTBasePanel.drawRow(list, y, item) calls.row = calls.row + 1; return y + 22 end
    origRowFn = SNTBasePanel.drawRow
    return dofile(BASE_PATH)
end

local M = newClass()
assertTrue(M and M.VERSION == "0.3.37", "base page module returned, version 0.3.37")
local patchedPre = SNTBasePanel.prerender
M.install(); M.install()
assertEq(SNTBasePanel.prerender, patchedPre, "install is idempotent")
assertTrue(SNTBasePanel.prerender ~= nil and SNTBasePanel._mztBasePageApplied == true, "class patched")

-- a panel as upstream's createChildren builds it (330 px list, 22 px rows, 24 px buttons at fixed pixels)
local TITLES = {}
local function mkPanel(pw, ph, opts)
    opts = opts or {}
    local p = mkCtl(0, 0, pw, ph, { groups = {}, selGroup = "g1", baseKey = "|g1=" .. LX.base })
    for k, v in pairs(SNTBasePanel) do p[k] = v end
    p.cx, p.cy, p.cw, p.ch, p.infoY = 342, 0, 1040 - 342, 650 - 76, 650 - 76 + 6
    p.cBase = mkCombo({ LX.base, LX.outside })
    p.list = mkCtl(0, 28, 330, ph - 92, { items = {}, itemheight = opts.itemheight or 22, selected = 0, yscroll = 0 })
    p.list.getYScroll = function(self) return self.yscroll end
    p.list.setScrollHeight = function(self, v) self.scrollHeight = v end
    p.list.doDrawItem = origRowFn
    p.list.basePanel = p
    p.oldRightCalls = 0
    p.list.onRightMouseUp = function() p.oldRightCalls = p.oldRightCalls + 1; return true end
    p.bMembers = mkCtl(0, ph - 56, 161, 24, { title = T("IGUI_SNT_BaseMembers", 0) })
    p.bRename = mkCtl(169, ph - 56, 161, 24, { title = T("IGUI_SNT_BaseRename") })
    p.bNew = mkCtl(0, ph - 26, 104, 24, { title = T("IGUI_SNT_BaseNew") })
    p.bMove = mkCtl(112, ph - 26, 104, 24, { title = T("IGUI_SNT_BaseMove") })
    p.bRemove = mkCtl(224, ph - 26, 106, 24, { title = T("IGUI_SNT_BaseRemove") })
    p.bSave = mkCtl(pw - 256, ph - 26, 120, 24, { title = T("IGUI_SNT_BaseSave") })
    p.bCancel = mkCtl(pw - 120, ph - 26, 120, 24, { title = T("IGUI_SNT_BaseCancel") })
    p.bOpenMap = mkCtl(pw - 120, ph - 26, 120, 24, { title = T("IGUI_SNT_BaseOpenMap") })
    p.bBld = {}
    for i = 1, 3 do p.bBld[i] = mkCtl(pw - (5 - i) * 128, ph - 26, 120, 24, { title = TITLES[i] }) end
    -- drawing environment
    p.texts, p.rects = {}, {}
    function p:drawText(s, x, y, r, g, b, a, f)
        local c = self.clip
        local dropped = c ~= nil and (x < c[1] - 2 or y < c[2] - 2 or x > c[3] - 4 or y > c[4] - 12)
        self.texts[#self.texts + 1] = { s = s, x = x, y = y, f = f, w = units(s) * fh(f), dropped = dropped, clipped = c ~= nil }
    end
    function p:drawRect(x, y, w, h) self.rects[#self.rects + 1] = { x = x, y = y, w = w, h = h } end
    function p:drawRectBorder() end
    function p:setStencilRect() self.stencil = true end
    function p:clearStencilRect() self.stencil = false end
    function p:membersShown() return false end
    function p:syncMode() end
    function p:viewMode() return "map" end
    function p:drawGrid() end
    function p:drawAreas() end
    function p:drawNets() end
    function p:drawBuildings() end
    function p:selectedBuilding() return nil end
    function p:selectedItem() return nil end
    function p:drawGateFrame() end
    function p:drawSelection() end
    function p:drawNames(used) self.usedRects = used end
    function p:toScreen() return self.cx + self.cw / 2, self.cy + self.ch / 2 end
    function p:getMouseX() return -1000 end
    function p:getMouseY() return -1000 end
    function p:inCanvas(x, y) return x >= self.cx and x <= self.cx + self.cw and y >= self.cy and y <= self.cy + self.ch end
    function p:buildingAt() return nil end
    function p:drawInfo() end
    function p:groupByKey(key) return { name = LX.base, items = { 1, 2, 3 }, key = key } end
    function p:resultLine() return nil end
    function p:moveCheck() return "IGUI_SNT_BaseTooFar", 3, 1, { s = 40 } end
    function p:updateButtons() end
    function p:onPick(r) self.picked = r end
    function p:openMenu() self.menus = (self.menus or 0) + 1 end
    return p
end

local ITEMS = {}
local langName, langF = "cn", 1.0
local function setLang(lang, asciiF)
    langName, langF = lang, asciiF
    TR, LX = TRS[lang], LXS[lang]
    ASCII_F = asciiF
    TITLES[1], TITLES[2], TITLES[3] = LX.t1, LX.t2, LX.t3
    local src = {
        { item = { g = { name = LX.base, open = true, nProb = 2, rank = 1, area = { s = 40 } } } },
        { item = { k = { sk = "t", open = true, items = { 1, 2, 3, 4 }, rank = 4, worst = "low", worstN = 2 }, g = {} } },
        { item = { it = { sk = "t", e = { 1234, 5678, 0 }, rank = 9, name = LX.gate, c = 100 }, g = {} } },
        { item = { it = { sk = "f", sub = true, e = { 1234, 5678, 0 }, rank = 5, why = "cond", c = 85 }, g = {} } },
        { item = { it = { sk = "t", e = { 1, 2, 0 }, rank = 1, why = "attack", c = 90 }, g = {} } },
        { item = { net = { posts = { 1, 2, 3 }, lbl = LX.net }, g = {} } },
        { item = { g = { name = LX.outside, open = false, nProb = 0, rank = 9 } } },
        { item = { it = { sk = "t", e = { 9, 9, 0 }, rank = 9, name = LX.longName }, g = {} } },
    }
    for i = 1, #src do ITEMS[i] = src[i] end
end
setLang("cn", 1.0)

-- ===========================================================================
-- layout, drawing, rows and right click for font heights x panel sizes
-- ===========================================================================
local CASES = 0
local function checkPage(fs, fm, pw, ph, invite, tag)
    CASES = CASES + 1
    setFont(fs, fm)
    NORTH = { 0, -1 }
    local label = "base [" .. langName .. " ascii " .. langF .. "] font " .. fs .. " panel " .. pw .. "x" .. ph .. (tag and (" (" .. tag .. ")") or "") .. (invite and " invites" or "")
    calls.pre = 0
    local p = mkPanel(pw, ph)
    if invite then p.bMembers.title = T("IGUI_SNT_BaseMembersInv", 12, 3) end
    SNTBasePanel.prerender(p)
    assertEq(calls.pre, 1, label .. ": upstream prerender runs once per frame")
    local L, m = p.mztL, p.mztM
    assertTrue(L ~= nil and m ~= nil, label .. ": layout computed")
    assertEq(m.ctlH, math.max(24, fs + 8), label .. ": control height")
    assertEq(m.rowH, math.max(22, fs + 8), label .. ": row height")
    assertEq(m.lineH, fs + 3, label .. ": info line pitch")
    local lblW = units(TR.IGUI_SNT_BaseLabel) * fs

    -- 1) normal state: label, choice, list, five buttons, canvas, info lines, building buttons + base map
    local rects = {
        { x = 0, y = L.lblY, w = lblW, h = fs, name = "label" },
        rectOf(p.cBase, "cBase"), rectOf(p.list, "list"),
        rectOf(p.bMembers, "bMembers"), rectOf(p.bRename, "bRename"), rectOf(p.bNew, "bNew"), rectOf(p.bMove, "bMove"), rectOf(p.bRemove, "bRemove"),
        { x = p.cx, y = p.cy, w = p.cw, h = p.ch, name = "canvas" },
        { x = p.cx, y = p.infoY, w = p.cw, h = 2 * m.lineH, name = "info lines" },
        rectOf(p.bBld[1], "bBld1"), rectOf(p.bBld[2], "bBld2"), rectOf(p.bBld[3], "bBld3"), rectOf(p.bOpenMap, "bOpenMap"),
    }
    local function checkSet(set, tag)
        for i = 1, #set do
            local a = set[i]
            assertTrue(a.x >= 0 and a.y >= 0 and a.x + a.w <= pw and a.y + a.h <= ph,
                label .. ": " .. tag .. " " .. a.name .. " inside the panel (" .. a.x .. "," .. a.y .. "," .. a.w .. "," .. a.h .. ")")
            for j = i + 1, #set do
                assertTrue(not overlap(a, set[j]), label .. ": " .. tag .. " " .. a.name .. " overlaps " .. set[j].name)
            end
        end
    end
    checkSet(rects, "normal")
    -- 2) moving state: Save / Cancel instead of the building buttons and the base map
    local moving = {
        rects[1], rects[2], rects[3], rects[4], rects[5], rects[6], rects[7], rects[8], rects[9], rects[10],
        rectOf(p.bSave, "bSave"), rectOf(p.bCancel, "bCancel"),
    }
    checkSet(moving, "moving")
    -- controls tall enough and text fits (worst-case widths)
    for _, c in ipairs({ p.cBase, p.bMembers, p.bRename, p.bNew, p.bMove, p.bRemove, p.bSave, p.bCancel, p.bOpenMap, p.bBld[1], p.bBld[2], p.bBld[3] }) do
        assertEq(c.height, m.ctlH, label .. ": control height follows the font")
        assertTrue(c.height >= fs + 6, label .. ": control tall enough for the text")
        if c.title then
            -- worst-case mock width; a text that needs more than the column / map share can use is clipped by the button
            local cap = (c.x < p.cx) and math.floor(pw * 0.55) or p.cw
            local need = math.min(units(c.title) * fs + 24, cap)
            assertTrue(c.width >= need, label .. ": button text '" .. c.title .. "' fits (" .. c.width .. ", needs " .. need .. ")")
        end
    end
    assertTrue(p.cBase.x >= lblW + 8, label .. ": the choice starts after the label")
    assertEq(p.cBase.baseHeight, m.ctlH, label .. ": combo arrow height follows")
    assertEq(p.cBase.x + p.cBase.width, L.listW, label .. ": the choice fills the column")
    -- list: rows from the font, between the choice and the buttons
    assertEq(p.list.itemheight, m.rowH, label .. ": row height applied")
    assertEq(p.list.y, L.listY, label .. ": list under the choice")
    assertTrue(p.list.y >= p.cBase.y + p.cBase.height, label .. ": list below the choice")
    assertTrue(p.list.y + p.list.height < p.bMembers.y, label .. ": list ends above the button block")
    assertTrue(p.list.height >= m.rowH * 3, label .. ": list keeps room for rows")
    assertTrue(L.listW <= math.max(330, math.floor(pw * 0.45)) or invite, label .. ": the list does not take over the panel")
    assertTrue(p.cw >= pw * 0.4, label .. ": the map keeps its share (" .. p.cw .. ")")
    assertTrue(p.ch >= 2 * L.north.R + 12 + 2 * m.lineH or ph < 500, label .. ": the map is tall enough for the north arrow")
    assertTrue(p.ch >= 2 * L.north.R + 12, label .. ": canvas fits the north box (" .. p.ch .. ")")
    -- canvas fields are the ones upstream's shared methods read
    assertEq(p.infoY, p.ch + 6, label .. ": info lines right under the map")
    assertTrue(p.infoY + 2 * m.lineH <= math.min(p.bOpenMap.y, p.bBld[1].y, p.bBld[2].y, p.bBld[3].y), label .. ": info lines above the buttons")
    assertEq(p.cx, L.listW + 12, label .. ": map right of the list")
    assertEq(p.cx + p.cw, pw, label .. ": map reaches the panel edge")
    for i = 1, 3 do assertTrue(p.bBld[i].x >= p.cx, label .. ": building button " .. i .. " under the map") end
    assertTrue(p.bOpenMap.x + p.bOpenMap.width == pw and p.bCancel.x + p.bCancel.width == pw, label .. ": base map / cancel at the right edge")
    assertEq(p.bSave.x + p.bSave.width + 8 <= p.bCancel.x or p.bSave.y < p.bCancel.y, true, label .. ": save left of / above cancel")

    -- 3) drawing: own render used, text inside its area
    local r0 = calls.render
    SNTBasePanel.render(p)
    assertEq(calls.render, r0, label .. ": own render used, upstream's not")
    assertEq(calls.info, 0, label .. ": own info lines used")
    assertEq(p.clip, nil, label .. ": clip cleared after the render")
    local N = L.north
    local helpT, msgT, northT
    for _, t in ipairs(p.texts) do
        assertTrue(not t.dropped, label .. ": text '" .. t.s .. "' not dropped by the clip")
        assertTrue(t.x >= 0 and t.x + t.w <= pw + 1, label .. ": text '" .. t.s .. "' inside the panel width (x=" .. t.x .. " w=" .. t.w .. ")")
        assertTrue(t.y >= 0 and t.y + fs <= ph, label .. ": text '" .. t.s .. "' inside the panel height")
        if t.y == p.cy + 6 then helpT = t end
        if t.y == L.msgY then msgT = t end
        if t.s == TR.IGUI_SNS_North then northT = t end
    end
    assertTrue(helpT ~= nil, label .. ": help text drawn")
    assertTrue(helpT.x >= p.cx and helpT.x + helpT.w <= N.x - N.R, label .. ": help text left of the north box")
    assertTrue(msgT ~= nil and msgT.y >= helpT.y + fs, label .. ": message under the help text")
    assertTrue(msgT.x >= p.cx and msgT.x + msgT.w <= p.cx + p.cw, label .. ": message inside the map")
    assertTrue(msgT.y + fs <= p.cy + p.ch, label .. ": message inside the map (height)")
    assertTrue(northT ~= nil, label .. ": north label drawn")
    assertTrue(northT.x >= N.x - N.R and northT.x + northT.w <= N.x + N.R and northT.y >= N.y - N.R and northT.y + fs <= N.y + N.R,
        label .. ": north label inside the north box")
    assertTrue(N.x - N.R >= p.cx and N.x + N.R <= p.cx + p.cw and N.y - N.R >= p.cy and N.y + N.R <= p.cy + p.ch, label .. ": north box inside the map")
    assertTrue(not overlap({ x = northT.x, y = northT.y, w = northT.w, h = fs }, { x = helpT.x, y = helpT.y, w = helpT.w, h = fs }), label .. ": help and north do not overlap")
    -- the label and the arrow tip do not overlap (label centred behind the tip)
    local th = math.max(2, math.floor(fs / 8))
    local tip
    for _, r in ipairs(p.rects) do
        if r.w == th and r.h == th and r.x >= N.x - N.R and r.x <= N.x + N.R and r.y >= N.y - N.R and r.y <= N.y + N.R then
            assertTrue(r.x >= N.x - N.R - th and r.x + r.w <= N.x + N.R + th and r.y >= N.y - N.R - th and r.y + r.h <= N.y + N.R + th, label .. ": arrow inside the north box")
            tip = tip or r
        end
    end
    assertTrue(tip ~= nil, label .. ": arrow drawn")
    assertEq(p.usedRects[1][4], fs + 10, label .. ": help rectangle for the name labels follows the font")
    assertTrue(p.usedRects[2][3] == 2 * N.R and p.usedRects[2][1] == N.x - N.R, label .. ": north rectangle for the name labels")
    -- other directions of north stay inside the box too
    for _, dir in ipairs({ { 0.7071, -0.7071 }, { -0.7071, -0.7071 }, { 1, 0 }, { -1, 0 }, { 0, 1 } }) do
        NORTH = dir
        p.texts, p.rects = {}, {}
        SNTBasePanel.render(p)
        for _, t in ipairs(p.texts) do
            if t.s == TR.IGUI_SNS_North then
                assertTrue(t.x >= N.x - N.R - 0.01 and t.x + t.w <= N.x + N.R + 0.01 and t.y >= N.y - N.R - 0.01 and t.y + fs <= N.y + N.R + 0.01,
                    label .. ": north label inside the box for direction " .. dir[1] .. "," .. dir[2])
                assertTrue(not t.dropped, label .. ": north label not dropped")
            end
        end
    end
    NORTH = { 0, -1 }
    -- empty-group message with the "waiting" text too
    SNS.Client.bmap = nil
    p.texts = {}
    SNTBasePanel.render(p)
    local waits = 0
    for _, t in ipairs(p.texts) do
        -- a message that does not fit is cut with "..." (never drawn wider than the map)
        if t.y == L.msgY and (t.s == TR.IGUI_SNT_MineWait or (t.s:sub(-3) == "..." and TR.IGUI_SNT_MineWait:find(t.s:sub(1, -4), 1, true) == 1)) then
            waits = waits + 1
            assertTrue(t.x + t.w <= p.cx + p.cw, label .. ": waiting message inside the map")
        end
    end
    assertEq(waits, 1, label .. ": waiting message")
    SNS.Client.bmap = true

    -- 4) info lines: two lines, pitch from the font, text inside the map width, above the buttons
    local function checkInfo(setup, what)
        local q = mkPanel(pw, ph)
        SNTBasePanel.prerender(q)
        setup(q)
        q.texts = {}
        SNTBasePanel.drawInfoLines(q, q._h, q._it)
        assertEq(calls.info, 0, label .. ": " .. what .. ": own info lines used")
        local ys = {}
        for _, t in ipairs(q.texts) do
            assertTrue(t.x >= q.cx and t.x + t.w <= q.cx + q.cw + 1, label .. ": " .. what .. ": '" .. t.s .. "' inside the map width")
            assertTrue(t.y >= q.infoY and t.y + fs <= q.infoY + 2 * q.mztM.lineH, label .. ": " .. what .. ": '" .. t.s .. "' inside the info area")
            ys[t.y] = true
        end
        assertTrue(#q.texts >= 1, label .. ": " .. what .. ": text drawn")
        for y in pairs(ys) do
            assertTrue(y == q.infoY or y == q.infoY + q.mztM.lineH, label .. ": " .. what .. ": line positions")
        end
        assertTrue(q.infoY + q.mztM.lineH + fs <= q.bOpenMap.y, label .. ": " .. what .. ": second line above the buttons")
    end
    checkInfo(function(q) end, "group")
    checkInfo(function(q)
        q._h = { sk = "t", e = { 1, 2, 0 }, c = 85, hit = true, turret = { [4] = "ok", [5] = LX.turretName, [7] = 30, [8] = 60, [9] = 12, [13] = false } }
    end, "turret under attack")
    checkInfo(function(q)
        q._h = { sk = "f", e = { 1, 2, 0 }, c = 85 }
        q._it = { sk = "f", n = 4, c = 60, e = { 1, 2, 0 } }
    end, "fence section")
    checkInfo(function(q) q.move = { id = 1 } end, "move")
    checkInfo(function(q) q.move = { id = 1 }; q.moveCheck = function() return nil, 3, 1, { s = 40 } end; q.move.big = true end, "move big")
    checkInfo(function(q) q.resultLine = function() return LX.saved, { 0.5, 1, 0.5 } end end, "result")

    -- 5) list rows: real row height, text inside the row and the list width, left text before the right text
    local lw = p.list.width
    for n, row in ipairs(ITEMS) do
        local list = mkCtl(0, 0, lw, p.list.height, { items = {}, itemheight = m.rowH, selected = 0, basePanel = p })
        list.texts, list.rects = {}, {}
        function list:drawText(s, x, y, r, g, b, a, f) self.texts[#self.texts + 1] = { s = s, x = x, y = y, w = units(s) * fh(f) } end
        function list:drawRect(x, y, w, h, a) self.rects[#self.rects + 1] = { x = x, y = y, w = w, h = h, a = a } end
        local item = { item = row.item, height = m.rowH }
        list.items[1] = item
        local y0 = 100
        local ret = p.list.doDrawItem(list, y0, item, n % 2 == 0)
        assertEq(ret, y0 + m.rowH, label .. ": row " .. n .. " returns y + row height")
        assertEq(calls.row, 0, label .. ": row " .. n .. ": own row drawing used")
        table.sort(list.texts, function(a, b) return a.x < b.x end)
        for _, t in ipairs(list.texts) do
            assertTrue(t.x >= 0 and t.x + t.w <= lw, label .. ": row " .. n .. " text '" .. t.s .. "' inside the list (x=" .. t.x .. " w=" .. t.w .. " list " .. lw .. ")")
            assertTrue(t.y >= y0 and t.y + fs <= y0 + m.rowH, label .. ": row " .. n .. " text inside the row height")
        end
        for i = 2, #list.texts do
            assertTrue(list.texts[i].x >= list.texts[i - 1].x + list.texts[i - 1].w, label .. ": row " .. n .. " texts do not overlap")
        end
        for _, r in ipairs(list.rects) do
            assertTrue(r.y >= y0 and r.y + r.h <= y0 + m.rowH, label .. ": row " .. n .. " rectangle inside the row")
            assertTrue(r.x >= 0 and r.x + r.w <= lw, label .. ": row " .. n .. " rectangle inside the list")
            if r.w == r.h then
                -- state dot: before its text
                assertTrue(r.w >= 8 and (list.texts[1] == nil or r.x + r.w <= list.texts[1].x), label .. ": row " .. n .. " state dot left of the text")
            end
        end
    end

    -- 6) right click: row from the real heights (rows of different heights too)
    for i = 1, 8 do
        p.list.items[i] = { item = ITEMS[i].item, height = m.rowH }
    end
    p.list.items[2].height = m.rowH * 2
    p.list.yscroll = -m.rowH * 2.5
    local function click(contentY)
        p.picked = nil
        p.menus = 0
        local ret = p.list.onRightMouseUp(p.list, 5, contentY + p.list.yscroll)
        assertEq(ret, true, label .. ": right click handled")
        return p.picked
    end
    assertEq(click(m.rowH * 0.5), nil, label .. ": a group row opens no menu")
    assertEq(click(m.rowH * 1.5), nil, label .. ": a kind row opens no menu")
    assertEq(click(m.rowH * 3.5), ITEMS[3].item, label .. ": right click on row 3 (second row is double height)")
    assertEq(p.menus, 1, label .. ": menu opened")
    assertEq(click(m.rowH * 4.5), ITEMS[4].item, label .. ": right click on row 4")
    assertEq(click(m.rowH * 5.5), ITEMS[5].item, label .. ": right click on row 5")
    assertEq(click(m.rowH * 100), nil, label .. ": right click below the rows")
    assertEq(p.oldRightCalls, 0, label .. ": upstream's right-click closure is not used")
    return p
end

local FONTS = { { 14, 20 }, { 16, 23 }, { 26, 33 }, { 38, 45 } }
-- 1040x650: default page (14/16); 1040x583: page of the smallest window at 38/45; 1480x950: about the 26/33 default window
-- (1500x1100); 2497x1655: page of the 38/45 default window (2517x1852); 1480x1000 / 2497x1700: roomier variants
local SIZES = { { 1040, 650 }, { 1040, 583 }, { 1480, 950 }, { 1480, 1000 }, { 2497, 1655 }, { 2497, 1700 } }
-- page size inside a window the way MZTSentinelTurretsFix lays it out: width W - 20; top = title bar + 10 + tab bar,
-- bottom = resize strip + close button + 20 (title bar approximated by the Medium font height)
local function pageOf(fs, fm, W, H)
    local tabH = math.max(30, fm + 7)
    local rh = math.ceil((fs + 6) / 2 + 2)
    return W - 20, H - (fm + 10 + tabH) - (rh + math.max(24, fs + 8) + 20)
end
local WINDOWS = { { 1060, 780 }, { 1500, 1100 }, { 2517, 1852 }, { 1900, 1040 } }
-- texts: Chinese (every character full width), English at a realistic and at the worst width (every character full width)
local MODES = { { "cn", 1.0 }, { "en", 0.6 }, { "en", 1.0 } }
for _, md in ipairs(MODES) do
    setLang(md[1], md[2])
    for _, f in ipairs(FONTS) do
        for _, s in ipairs(SIZES) do
            checkPage(f[1], f[2], s[1], s[2])
        end
        for _, wnd in ipairs(WINDOWS) do
            local pw, ph = pageOf(f[1], f[2], wnd[1], wnd[2])
            checkPage(f[1], f[2], pw, ph, false, "window " .. wnd[1] .. "x" .. wnd[2])
            -- invitations make the Members title long: the column grows (up to its share) so the text still fits
            checkPage(f[1], f[2], pw, ph, true, "window " .. wnd[1] .. "x" .. wnd[2])
        end
        checkPage(f[1], f[2], 1040, 650, true)
        checkPage(f[1], f[2], 2497, 1700, true)
    end
    checkPage(38, 45, 1040, 583, true)
end
setLang("cn", 1.0)

-- numbers for the CHANGELOG budget
if os.getenv and os.getenv("MZT_BUDGET") then
    for _, f in ipairs(FONTS) do
        for _, s in ipairs(SIZES) do
            setFont(f[1], f[2])
            local p = mkPanel(s[1], s[2])
            SNTBasePanel.prerender(p)
            local L, m = p.mztL, p.mztM
            local ys, leftRows = {}, 0
            for _, r in pairs(L.left) do
                if not ys[r.y] then ys[r.y] = true; leftRows = leftRows + 1 end
            end
            realPrint(string.format("font %d panel %dx%d: ctlH %d rowH %d lineH %d | list %d x %d (y %d) | buttons rows left %d right %d | map %dx%d at x %d | info lines at y %d, info %d | north box %d | listRows %d",
                f[1], s[1], s[2], m.ctlH, m.rowH, m.lineH, L.listW, L.listH, L.listY, leftRows, L.rightRows,
                p.cw, p.ch, p.cx, p.infoY, L.infoH, 2 * L.north.R, math.floor(L.listH / m.rowH)))
        end
    end
end

-- ===========================================================================
-- same layout over many frames; follows resize, font and text changes
-- ===========================================================================
setFont(38, 45)
local pr = mkPanel(2497, 1700)
SNTBasePanel.prerender(pr)
local Lt, key1 = pr.mztL, pr.mztLayoutKey
local before = { pr.cBase.x, pr.cBase.width, pr.list.height, pr.bNew.x, pr.bNew.y, pr.bOpenMap.x, pr.cw, pr.ch }
for _ = 1, 5 do SNTBasePanel.prerender(pr) end
assertEq(pr.mztL, Lt, "same layout table while nothing changes")
assertEq(pr.mztLayoutKey, key1, "same layout key")
local after = { pr.cBase.x, pr.cBase.width, pr.list.height, pr.bNew.x, pr.bNew.y, pr.bOpenMap.x, pr.cw, pr.ch }
for i = 1, #before do assertEq(after[i], before[i], "layout value " .. i .. " stable over frames") end
local onRight = pr.list.onRightMouseUp
SNTBasePanel.prerender(pr)
assertEq(pr.list.onRightMouseUp, onRight, "right-click hook installed once")

pr:setHeight(1500)
SNTBasePanel.prerender(pr)
assertTrue(pr.mztL ~= Lt, "layout recomputed after a height change")
assertEq(pr.bNew.y + pr.bNew.height, 1500 - 2, "bottom buttons follow the height")
assertEq(pr.ch, 1500 - pr.mztL.infoH, "map height follows the height")
pr:setWidth(2000)
SNTBasePanel.prerender(pr)
assertEq(pr.cx + pr.cw, 2000, "map follows the width")
assertEq(pr.bOpenMap.x + pr.bOpenMap.width, 2000, "base map button follows the width")
local Lw = pr.mztL
setFont(16, 23)                                     -- font changed: new metrics
SNTBasePanel.prerender(pr)
assertTrue(pr.mztL ~= Lw and pr.mztM.fS == 16 and pr.mztM.rowH == 24, "layout recomputed after a font change")
assertEq(pr.list.itemheight, 24, "row height follows the font")
setFont(38, 45)
-- existing rows follow a row-height change and the list's scroll height is rebuilt
local pq = mkPanel(1040, 650)
pq.list.items = { { height = 22, item = ITEMS[1].item }, { height = 22, item = ITEMS[2].item }, { height = 22, item = ITEMS[3].item } }
SNTBasePanel.prerender(pq)
for _, it in ipairs(pq.list.items) do assertEq(it.height, 46, "existing row height follows the font") end
assertEq(pq.list.scrollHeight, 3 * 46, "scroll height follows the rows")
-- a longer building-button title widens the slot (and the layout is recomputed)
local pt = mkPanel(2497, 1700)
SNTBasePanel.prerender(pt)
local w3 = pt.bBld[3].width
pt.bBld[3].title = LX.longBtn
SNTBasePanel.prerender(pt)
assertTrue(pt.bBld[3].width > w3 and pt.bBld[3].width >= units(pt.bBld[3].title) * 38 + 24, "button widens with its text")
assertEq(pt.bSave.x, pt.bBld[3].x, "save keeps the place of the third building button")
-- more / longer base names widen the choice (and the list column up to its share)
setFont(16, 23)
local pc = mkPanel(2000, 900)
SNTBasePanel.prerender(pc)
local cw0 = pc.cBase.width
local longest = LX.longOpt
pc.cBase.options[#pc.cBase.options + 1] = { text = longest }
pc.baseKey = pc.baseKey .. "|g3=" .. longest
SNTBasePanel.prerender(pc)
assertTrue(pc.cBase.width > cw0 and pc.cBase.width >= units(longest) * 16 + 40, "choice width follows the longest option (" .. pc.cBase.width .. ")")
assertEq(pc.cBase.x + pc.cBase.width, pc.mztL.listW, "choice still fills the column")

-- ===========================================================================
-- failure fallback: each fix switches itself off, logs once, upstream runs
-- ===========================================================================
-- layout error (rows of the list are not a table): upstream prerender / render / info / rows take over
M = newClass()
setFont(38, 45)
prints = {}
local broken = mkPanel(1040, 650)
broken.list.items = 5
SNTBasePanel.prerender(broken)
assertEq(calls.pre, 1, "upstream prerender still runs after a layout error")
assertEq(broken.mztL, nil, "no layout after an error")
assertTrue(#prints == 1 and tostring(prints[1]):find("Base page layout fix disabled", 1, true) ~= nil, "layout failure is logged once")
SNTBasePanel.prerender(broken)
assertEq(calls.pre, 2, "upstream prerender runs every frame")
assertEq(#prints, 1, "no second log line")
SNTBasePanel.render(broken)
assertEq(calls.render, 1, "upstream render used after a layout error")
SNTBasePanel.drawInfoLines(broken, nil, nil)
assertEq(calls.info, 1, "upstream info lines used after a layout error")
local rr = SNTBasePanel.drawRow({ itemheight = 46 }, 10, { height = 46 }, false)
assertEq(calls.row, 1, "upstream rows used after a layout error")
assertEq(rr, 10 + 46, "row call still returns y + row height")

-- drawing error: upstream render takes over, clip and stencil reset, logged once
M = newClass()
setFont(26, 33)
prints = {}
local pd = mkPanel(1040, 650)
function pd:drawGrid() self.stencil = true; error("boom") end
SNTBasePanel.prerender(pd)
SNTBasePanel.render(pd)
assertEq(calls.render, 1, "upstream render used after a drawing error")
assertEq(pd.clip, nil, "clip reset after a drawing error")
assertEq(pd.stencil, false, "stencil reset after a drawing error")
assertTrue(#prints == 1 and tostring(prints[1]):find("Base page drawing fix disabled", 1, true) ~= nil, "drawing failure is logged once")
SNTBasePanel.render(pd)
assertEq(calls.render, 2, "upstream render keeps drawing")
assertEq(#prints, 1, "drawing failure logged once")

-- info-line error
M = newClass()
prints = {}
local pi = mkPanel(1040, 650)
SNTBasePanel.prerender(pi)
function pi:resultLine() error("info boom") end
SNTBasePanel.drawInfoLines(pi, nil, nil)
assertEq(calls.info, 1, "upstream info lines used after an error")
assertTrue(#prints == 1 and tostring(prints[1]):find("info lines fix disabled", 1, true) ~= nil, "info failure logged")
SNTBasePanel.drawInfoLines(pi, nil, nil)
assertEq(#prints, 1, "info failure logged once")

-- row error (a row without data)
M = newClass()
prints = {}
local pw2 = mkPanel(1040, 650)
SNTBasePanel.prerender(pw2)
local ry = pw2.list.doDrawItem(pw2.list, 10, { item = {}, height = 24 }, false)
assertEq(calls.row, 1, "upstream rows used after an error")
assertEq(ry, 10 + 24, "row error: y + row height")
assertTrue(#prints == 1 and tostring(prints[1]):find("list rows fix disabled", 1, true) ~= nil, "row failure logged")

-- right-click error: the upstream closure takes over
M = newClass()
prints = {}
local pk = mkPanel(1040, 650, { itemheight = 24 })
SNTBasePanel.prerender(pk)
pk.list.items = 5
assertEq(pk.list.onRightMouseUp(pk.list, 1, 1), true, "right click returns")
assertEq(pk.oldRightCalls, 1, "upstream closure used after an error")
assertTrue(#prints == 1 and tostring(prints[1]):find("list click fix disabled", 1, true) ~= nil, "click failure logged")

-- not ready (children not built yet): nothing happens, nothing is disabled
M = newClass()
prints = {}
local pn = mkPanel(1040, 650)
pn.bBld = nil
SNTBasePanel.prerender(pn)
assertEq(pn.mztL, nil, "no layout before the children exist")
assertEq(#prints, 0, "not a failure")
pn.bBld = {}
for i = 1, 3 do pn.bBld[i] = mkCtl(0, 0, 120, 24, { title = "" }) end
SNTBasePanel.prerender(pn)
assertTrue(pn.mztL ~= nil, "layout once the children exist")

-- loaded together with the window frame fix and the Networks page fix, in every order, with game boot / start events
local FIX_PATH = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelTurretsFix.lua"
local NET_PATH = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelNetPage.lua"
local ORDERS = { { "base", "fix", "net" }, { "fix", "base", "net" }, { "fix", "net", "base" }, { "net", "base", "fix" }, { "net", "fix", "base" }, { "base", "net", "fix" } }
local PATHS = { base = BASE_PATH, fix = FIX_PATH, net = NET_PATH }
for _, order in ipairs(ORDERS) do
    local tag = table.concat(order, ",")
    newClass()
    _G.MZTSentinelBasePage, _G.MZTSentinelTurretsFix, _G.MZTSentinelNetPage = nil, nil, nil
    local handlers = {}
    Events = { OnGameBoot = { Add = function(fn) handlers[#handlers + 1] = fn end }, OnGameStart = { Add = function(fn) handlers[#handlers + 1] = fn end } }
    prints = {}
    SNTBasePanel = { prerender = function() calls.pre = calls.pre + 1 end, render = function() calls.render = calls.render + 1 end,
        drawInfoLines = function() calls.info = calls.info + 1 end, drawRow = function(list, y, item) calls.row = calls.row + 1; return y + 22 end }
    origRowFn = SNTBasePanel.drawRow
    local plainPre = SNTBasePanel.prerender
    for _, name in ipairs(order) do dofile(PATHS[name]) end
    assertEq(#prints, 0, "joint load " .. tag .. ": nothing printed")
    assertTrue(SNTBasePanel._mztBasePageApplied == true and SNTBasePanel.prerender ~= plainPre, "joint load " .. tag .. ": base page patched")
    local patched = SNTBasePanel.prerender
    assertEq(#handlers, 6, "joint load " .. tag .. ": three modules registered their boot / start handlers")
    for _ = 1, 2 do
        for _, h in ipairs(handlers) do h() end
    end
    assertEq(SNTBasePanel.prerender, patched, "joint load " .. tag .. ": install stays idempotent after the events")
    setFont(26, 33)
    local pj = mkPanel(1480, 950)
    SNTBasePanel.prerender(pj)
    assertTrue(pj.mztL ~= nil and pj.list.itemheight == 34, "joint load " .. tag .. ": base page lays out")
    assertEq(#prints, 0, "joint load " .. tag .. ": no fix disabled message")
end
Events = nil
_G.MZTSentinelBasePage, _G.MZTSentinelTurretsFix, _G.MZTSentinelNetPage = nil, nil, nil

-- server: the module does nothing
function isServer() return true end
SNTBasePanel = {}
local savedM = _G.MZTSentinelBasePage
local ret = dofile(BASE_PATH)
assertEq(ret, nil, "server: no module")
assertEq(SNTBasePanel.prerender, nil, "server: no patch")
function isServer() return false end
_G.MZTSentinelBasePage = savedM

print = realPrint
_G.next = origNext
print("sentinel base page tests passed (" .. CASES .. " page cases)")
