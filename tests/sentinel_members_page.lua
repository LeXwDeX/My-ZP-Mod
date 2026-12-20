-- Regression tests for the font-aware Junkyard Sentinel Base > "Members" page (MZTSentinelMembersPage): no overlap / nothing
-- outside the panel for the Small font heights 14/16 (normal), 26 and 38 (big font option) and several page sizes, the
-- panel follows its parent's size, list rows and the click on the "Builds in your base" box use the real row height,
-- invitation bars come from the layout, stable layout over frames, failure fallback.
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

local PATH = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelMembersPage.lua"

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
UIFont = { Small = "Small", Medium = "Medium" }
local function fh(f) return f == "Medium" and fM or fS end
function getTextManager()
    return {
        getFontHeight = function(_, f) return fh(f) end,
        MeasureStringX = function(_, f, s) return units(s) * fh(f) end,
    }
end
function isServer() return false end

local TRS = {}
TRS.cn = {
    IGUI_SNT_RoleTitle = "你的基地成员", IGUI_SNT_RoleTitleOf = "%1 的基地成员",
    IGUI_SNT_RoleDesc = "他们可以使用你的门、炮塔、塔、围栏和传感器网络——各分组的权限由服务器管理员设定。",
    IGUI_SNT_RolePlayer = "玩家：", IGUI_SNT_RoleInviteAs = "邀请为：", IGUI_SNT_RoleInvite = "邀请",
    IGUI_SNT_RoleChange = "更改分组", IGUI_SNT_RoleRemove = "移除", IGUI_SNT_RoleCancel = "取消邀请",
    IGUI_SNT_RoleBack = "返回建筑列表", IGUI_SNT_RoleAccept = "接受", IGUI_SNT_RoleDecline = "拒绝", IGUI_SNT_RoleLeave = "退出",
    IGUI_SNT_RoleColPlayer = "玩家", IGUI_SNT_RoleColGroup = "分组", IGUI_SNT_RoleColMay = "许可", IGUI_SNT_BF_Col = "在你的基地建造",
    IGUI_SNT_RoleNone = "暂无成员。选择玩家和分组后点击邀请。",
    IGUI_SNT_RoleNotYours = "只有所有者（或有邀请权限的成员）可以修改此列表。",
    IGUI_SNT_RoleMineHead = "发给你的邀请及你所属的基地", IGUI_SNT_RoleMineNone = "无", IGUI_SNT_RoleMore = "……另有 %1 个",
    IGUI_SNT_RoleInvitesYou = "%1 邀请你以 %2 身份加入他的基地", IGUI_SNT_RoleYouAreIn = "你在 %2 的基地中是 %1",
    IGUI_SNT_RoleMod = "协管员", IGUI_SNT_RoleMem = "成员", IGUI_SNT_RoleUsr = "用户",
    IGUI_SNT_BF_Explain = "在你的基地建造（点击切换）：",
    IGUI_SNT_BF_ModeFor = "为你代建", IGUI_SNT_BF_ModeOwn = "自有", IGUI_SNT_BF_ModeNo = "禁止",
    IGUI_SNT_BF_ExFor = "——该成员在你基地内建造的东西归你所有，炮塔计入你的数量上限。",
    IGUI_SNT_BF_ExOwn = "——在你的基地内建造属于他自己的东西。它们归他所有：计入他的炮塔上限，只有他（或管理员）能移除。",
    IGUI_SNT_BF_ExNo = "——不得在你的基地内建造。",
    IGUI_SNT_BF_ExStrangers = "非成员玩家不得在你的基地内建造。",
    IGUI_SNT_RoleYourBase = "你的基地", IGUI_SNT_RoleBaseOf = "%1 的基地",
}
TRS.en = {
    IGUI_SNT_RoleTitle = "Members of your base", IGUI_SNT_RoleTitleOf = "Members of the base of %1",
    IGUI_SNT_RoleDesc = "They may use your gates, turrets, towers, fences and sensor networks - what each group may do is set by the server admin.",
    IGUI_SNT_RolePlayer = "Player:", IGUI_SNT_RoleInviteAs = "Invite as:", IGUI_SNT_RoleInvite = "Invite",
    IGUI_SNT_RoleChange = "Change group", IGUI_SNT_RoleRemove = "Remove", IGUI_SNT_RoleCancel = "Cancel invitation",
    IGUI_SNT_RoleBack = "Back to the buildings", IGUI_SNT_RoleAccept = "Accept", IGUI_SNT_RoleDecline = "Decline", IGUI_SNT_RoleLeave = "Leave",
    IGUI_SNT_RoleColPlayer = "Player", IGUI_SNT_RoleColGroup = "Group", IGUI_SNT_RoleColMay = "May", IGUI_SNT_BF_Col = "Builds in your base",
    IGUI_SNT_RoleNone = "No members yet. Choose a player and a group and press Invite.",
    IGUI_SNT_RoleNotYours = "Only the owner (or a member allowed to invite) can change this list.",
    IGUI_SNT_RoleMineHead = "Invitations for you and bases you belong to", IGUI_SNT_RoleMineNone = "none", IGUI_SNT_RoleMore = "... and %1 more",
    IGUI_SNT_RoleInvitesYou = "%1 invites you into his base as %2", IGUI_SNT_RoleYouAreIn = "You are %1 in the base of %2",
    IGUI_SNT_RoleMod = "Moderator", IGUI_SNT_RoleMem = "Member", IGUI_SNT_RoleUsr = "User",
    IGUI_SNT_BF_Explain = "Builds in your base (click to switch):",
    IGUI_SNT_BF_ModeFor = "For you", IGUI_SNT_BF_ModeOwn = "Own", IGUI_SNT_BF_ModeNo = "No",
    IGUI_SNT_BF_ExFor = "- what this member builds inside your bases belongs to you. Turrets count for your limit.",
    IGUI_SNT_BF_ExOwn = "- builds his own things inside your bases. They are his: his turret limit, only he (or an admin) removes them.",
    IGUI_SNT_BF_ExNo = "- may not build inside your bases.",
    IGUI_SNT_BF_ExStrangers = "Players who are not members may not build inside your bases.",
    IGUI_SNT_RoleYourBase = "Your base", IGUI_SNT_RoleBaseOf = "Base of %1",
}
local TR = TRS.cn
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
function print(s) prints[#prints + 1] = s end

local PLAYER = { getUsername = function() return "me" end }
function getSpecificPlayer() return PLAYER end

-- wrapping as MZTSentinelTurretsFix.wrap does it (CJK per character, Latin per word)
MZTSentinelTurretsFix = {
    wrap = function(font, text, w)
        local units_ = {}
        for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            if #ch == 1 and ch:match("[%w%p]") then
                local last = units_[#units_]
                if last and last.ascii and not last.closed then last.s = last.s .. ch else units_[#units_ + 1] = { s = ch, ascii = true } end
            elseif #ch == 1 then
                local last = units_[#units_]
                if last and last.ascii then last.closed = true end
                units_[#units_ + 1] = { s = ch, sp = true }
            else
                units_[#units_ + 1] = { s = ch }
            end
        end
        local lines, cur = {}, ""
        for _, u in ipairs(units_) do
            local try = cur .. u.s
            if cur ~= "" and getTextManager():MeasureStringX(font, try) > w and not u.sp then
                lines[#lines + 1] = (cur:gsub("%s+$", ""))
                cur = u.s
            else
                cur = try
            end
        end
        if cur ~= "" then lines[#lines + 1] = cur end
        return lines
    end,
}

-- generic UI element
local ALIAS = { w = "width", h = "height" }
local function mkCtl(x, y, w, h, extra)
    local c = setmetatable({ x = x, y = y, width = w, height = h, visible = true }, {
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
    function c:isVisible() return self.visible end
    function c:setVisible(v) self.visible = v end
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end
local function mkCombo(opts)
    local c = mkCtl(0, 0, 210, 22, { options = {} })
    for i, t in ipairs(opts) do c.options[i] = { text = t } end
    function c:getOptionText(i) return self.options[i].text end
    return c
end
local function rectOf(c, name) return { x = c.x, y = c.y, w = c.width, h = c.height, name = name } end
local function overlap(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- ---- upstream stand-ins (SNS_Roles.lua) ---------------------------------------
ISPanel = { render = function() end, prerender = function() end }
ISScrollingListBox = { onMouseDown = function(list, x, y) list.baseClicks = (list.baseClicks or 0) + 1; return true end }
SNT = { Roles = {
    groupText = function(g) return getText(g == "mod" and "IGUI_SNT_RoleMod" or g == "mem" and "IGUI_SNT_RoleMem" or "IGUI_SNT_RoleUsr") end,
    mayText = function(g) return g == "mod" and "Doors, Turrets, Towers, Fences, Networks, Invite" or "Doors, Turrets" end,
} }
local calls
local function newClass()
    calls = { pre = 0, render = 0, row = 0, rebuild = 0 }
    SNTMembersPanel = {}
    local P = SNTMembersPanel
    P.MODE_KEY = { ["for"] = "IGUI_SNT_BF_ModeFor", own = "IGUI_SNT_BF_ModeOwn", no = "IGUI_SNT_BF_ModeNo" }
    P.MODE_COL = { ["for"] = { 0.96, 0.67, 0.16 }, own = { 0.47, 0.7, 1.0 }, no = { 0.55, 0.55, 0.55 } }
    function P.groupLine(r)
        local g = SNT.Roles.groupText(r.g)
        if r.st == "i" then return getText("IGUI_SNT_RoleMem") .. " (" .. g .. ")", { 0.95, 0.82, 0.27 } end
        return g, { 0.92, 0.92, 0.92 }
    end
    function P.rebuild(self)
        calls.rebuild = calls.rebuild + 1
        self.list.items = {}
        for i, r in ipairs(self.data) do
            self.list.items[i] = { item = r, height = self.list.itemheight }
        end
        self.mineRows = self.mineData
        self.cBase:setVisible(self.manyBases)
    end
    function P.prerender(self)
        calls.pre = calls.pre + 1
        ISPanel.prerender(self)
        if not self:isVisible() then return end
        for i, row in ipairs(self.rowsMine or {}) do
            if self.mineRows and self.mineRows[i] then self:drawRect(0, row.y - 1, self:getWidth(), 26, 0.6, 0.12, 0.12, 0.12, "upstream") end
        end
        if self.dirty then self.dirty = false; self:rebuild() end
    end
    function P.render(self) calls.render = calls.render + 1 end
    function P.drawRow(list, y, item, alt) calls.row = calls.row + 1; return y + 22 end
    return dofile(PATH)
end

local M = newClass()
assertTrue(M and M.VERSION == "0.3.35", "members page module returned, version 0.3.35")
local patchedPre = SNTMembersPanel.prerender
M.install(); M.install()
assertEq(SNTMembersPanel.prerender, patchedPre, "install is idempotent")
assertTrue(SNTMembersPanel._mztMembersApplied == true, "class patched")
local patchedRow = SNTMembersPanel.drawRow

local LXS = {
    cn = { names = { "玩家甲", "很长很长很长很长的玩家名称用来测试截断", "Zed" }, owner = "张三", longOpt = "一个名字非常非常长的基地名称" },
    en = { names = { "PlayerOne", "A very very very long player name used to test the truncation", "Zed" }, owner = "Alexander", longOpt = "A base name that is extremely long to test the width" },
}
local langName, LX = "cn", LXS.cn
local function setLang(lang, asciiF)
    langName, LX = lang, LXS[lang]
    TR = TRS[lang]
    ASCII_F = asciiF
end
setLang("cn", 1.0)

local MODES = { "for", "own", "no" }
local function mkPanel(pw, ph, opts)
    opts = opts or {}
    local parent = mkCtl(0, 0, opts.parentW or pw, opts.parentH or ph)
    local p = mkCtl(0, 0, pw, ph, { baseOwner = nil, mztSelf = true })
    p.parent = parent
    function p:getParent() return parent end
    for k, v in pairs(SNTMembersPanel) do p[k] = v end
    p.manyBases = opts.manyBases == true
    p.cBase = mkCombo({ getText("IGUI_SNT_RoleYourBase"), getText("IGUI_SNT_RoleBaseOf", LX.owner), LX.longOpt })
    p.cBase:setVisible(p.manyBases)
    p.cGroup = mkCombo({ getText("IGUI_SNT_RoleMod"), getText("IGUI_SNT_RoleMem"), getText("IGUI_SNT_RoleUsr") })
    p.bWho = mkCtl(70, 59, 200, 22)
    p.bInvite = mkCtl(516, 59, 120, 24, { title = getText("IGUI_SNT_RoleInvite") })
    p.list = mkCtl(0, 120, pw, 200, { items = {}, itemheight = 22, selected = 0, yscroll = 0 })
    p.list.getYScroll = function(self) return self.yscroll end
    p.list.setScrollHeight = function(self, v) self.scrollHeight = v end
    p.list.texts, p.list.rects = {}, {}
    function p.list:drawText(s, x, y, r, g, b, a, f)
        self.texts[#self.texts + 1] = { s = s, x = x, y = y, f = f, w = units(s) * fh(f) }
    end
    function p.list:drawRect(x, y, w, h) self.rects[#self.rects + 1] = { x = x, y = y, w = w, h = h } end
    function p.list:drawRectBorder(x, y, w, h) self.rects[#self.rects + 1] = { x = x, y = y, w = w, h = h, border = true } end
    p.list.panel = p
    p.list.doDrawItem = patchedRow
    p.list.onMouseDown = function(l, x, y) l.upstreamClicks = (l.upstreamClicks or 0) + 1; return true end
    p.bGroup = mkCtl(0, 330, 150, 24, { title = getText("IGUI_SNT_RoleChange") })
    p.bRemove = mkCtl(160, 330, 120, 24, { title = getText("IGUI_SNT_RoleRemove") })
    p.bBack = mkCtl(0, ph - 26, 180, 24, { title = getText("IGUI_SNT_RoleBack") })
    p.rowsMine = {}
    for i = 1, 3 do
        p.rowsMine[i] = { a = mkCtl(pw - 236, 0, 110, 24, { title = getText("IGUI_SNT_RoleAccept") }),
            b = mkCtl(pw - 120, 0, 110, 24, { title = getText("IGUI_SNT_RoleDecline") }), y = 430 + (i - 1) * 28 }
    end
    p.data = {}
    for i = 1, (opts.members or 3) do
        local nm = LX.names[((i - 1) % #LX.names) + 1]
        p.data[i] = { name = nm .. (i > 3 and i or ""), g = (i % 2 == 0) and "mod" or "mem", st = (i == 2) and "i" or "m" }
    end
    p.mineData = {}
    for i = 1, (opts.mine or 0) do
        p.mineData[i] = { kind = (i % 2 == 1) and "inv" or "in", owner = LX.names[2], g = "mem" }
    end
    p.canManageV = opts.canManage ~= false
    function p:canManage() return self.canManageV end
    function p:owner() return self.baseOwner or "me" end
    function p:mayTickBf() return true end
    function p:modeOf(r) return MODES[(#r.name % 3) + 1] end
    function p:toggleBuildsFor(r) self.toggled = r; return r.st == "m" end
    p.texts, p.rects = {}, {}
    function p:drawText(s, x, y, r, g, b, a, f)
        self.texts[#self.texts + 1] = { s = s, x = x, y = y, f = f, w = units(s) * fh(f) }
    end
    function p:drawRect(x, y, w, h, a, r, g, b, tag) self.rects[#self.rects + 1] = { x = x, y = y, w = w, h = h, tag = tag } end
    p.dirty = true
    return p
end

local function frame(p)
    p.texts, p.rects = {}, {}
    p.list.texts, p.list.rects = {}, {}
    p:prerender()
    p:render()
end

local CASES = 0
local overflowCases = {}
local function checkPage(fs, fm, pw, ph, opts, tag)
    opts = opts or {}
    CASES = CASES + 1
    setFont(fs, fm)
    local label = "members [" .. langName .. " ascii " .. ASCII_F .. "] font " .. fs .. " page " .. pw .. "x" .. ph ..
        (tag and (" (" .. tag .. ")") or "") .. " mine=" .. (opts.mine or 0) .. " members=" .. (opts.members or 3) ..
        (opts.manyBases and " bases" or "") .. (opts.canManage == false and " notyours" or "")
    local before = calls.pre
    local p = mkPanel(1040, 650, { parentW = pw, parentH = ph, manyBases = opts.manyBases, mine = opts.mine, members = opts.members, canManage = opts.canManage })
    frame(p)
    assertEq(calls.pre - before, 1, label .. ": upstream prerender runs once per frame")
    assertEq(p:getWidth(), pw, label .. ": page follows the parent width")
    assertEq(p:getHeight(), ph, label .. ": page follows the parent height")
    local L, m = p.mztL, p.mztM
    assertTrue(L ~= nil and m ~= nil, label .. ": layout computed")
    assertEq(m.ctlH, math.max(24, fs + 8), label .. ": control height")
    assertEq(m.rowH, math.max(22, fs + 8), label .. ": row height")
    assertEq(p.list.itemheight, m.rowH, label .. ": list row height")
    for _, it in ipairs(p.list.items) do assertEq(it.height, m.rowH, label .. ": item height") end

    -- controls: inside the page, high enough for the text, wide enough for the title, no overlap
    local set = {
        rectOf(p.bWho, "who"), rectOf(p.cGroup, "group"), rectOf(p.bInvite, "invite"), rectOf(p.list, "list"),
        rectOf(p.bGroup, "change"), rectOf(p.bRemove, "remove"), rectOf(p.bBack, "back"),
    }
    if p.manyBases then set[#set + 1] = rectOf(p.cBase, "bases") end
    for i = 1, math.min(3, #p.mineData) do
        if p.mineData[i].kind == "inv" then set[#set + 1] = rectOf(p.rowsMine[i].a, "mine" .. i .. "a") end
        set[#set + 1] = rectOf(p.rowsMine[i].b, "mine" .. i .. "b")
    end
    -- text blocks: labels, title, description, heads, note, explanation, invitation text
    local blocks = {}
    local function addBlock(name, x, y, w, h) blocks[#blocks + 1] = { x = x, y = y, w = w, h = h, name = name } end
    for _, t in ipairs(p.texts) do
        addBlock("text '" .. t.s .. "'", t.x, t.y, t.w, fh(t.f))
    end
    for _, t in ipairs(p.texts) do
        assertTrue(t.x >= 0 and t.y >= 0 and t.x + t.w <= pw and t.y + fh(t.f) <= ph, label .. ": text '" .. t.s .. "' inside the page (" .. t.x .. "," .. t.y .. "," .. t.w .. ")")
    end
    for _, a in ipairs(set) do
        assertTrue(a.x >= 0 and a.y >= 0 and a.x + a.w <= pw and a.y + a.h <= ph, label .. ": " .. a.name .. " inside the page (" .. a.x .. "," .. a.y .. "," .. a.w .. "," .. a.h .. ")")
        assertTrue(a.h >= m.ctlH or a.name == "list", label .. ": " .. a.name .. " high enough")
    end
    local roomy = fs <= 16 or pw >= 1480 + (fs - 26) * 40
    assertTrue(not roomy or p.bGroup.width >= units(getText("IGUI_SNT_RoleChange")) * fs, label .. ": change button holds its text")
    assertTrue(not roomy or p.bBack.width >= units(getText("IGUI_SNT_RoleBack")) * fs, label .. ": back button holds its text")
    assertTrue(not roomy or p.bRemove.width >= units(getText("IGUI_SNT_RoleCancel")) * fs, label .. ": remove button holds the longer text")
    assertTrue(not roomy or p.bInvite.width >= units(getText("IGUI_SNT_RoleInvite")) * fs, label .. ": invite button holds its text")
    if L.overflow then
        overflowCases[#overflowCases + 1] = label
    else
        for i = 1, #set do
            for j = i + 1, #set do
                assertTrue(not overlap(set[i], set[j]), label .. ": " .. set[i].name .. " overlaps " .. set[j].name)
            end
        end
        -- header row of the list is over the list, nothing else in it
        assertEq(L.listY, L.headY + m.rowH, label .. ": list starts under the head row")
        local head = { x = 0, y = L.headY, w = pw, h = m.rowH, name = "head" }
        for _, a in ipairs(set) do
            if a.name ~= "list" then assertTrue(not overlap(head, a), label .. ": head row overlaps " .. a.name) end
        end
        -- texts: none overlaps a control, none overlaps another text except through the head row / bars
        -- the "no members" hint is drawn on the empty list (upstream does the same, render() comes after the children)
        local listRect = rectOf(p.list, "list")
        local none
        for _, t in ipairs(blocks) do
            if t.x == 12 and t.y >= listRect.y and t.y < listRect.y + listRect.h then none = t.name end
        end
        for _, t in ipairs(blocks) do
            if t.name == none then
                assertTrue(t.x >= listRect.x and t.y >= listRect.y and t.x + t.w <= listRect.x + listRect.w and t.y + t.h <= listRect.y + listRect.h,
                    label .. ": the empty-list hint stays inside the list")
            else
                for _, a in ipairs(set) do
                    assertTrue(not overlap(t, a), label .. ": " .. t.name .. " overlaps " .. a.name)
                end
            end
        end
        for i = 1, #blocks do
            for j = i + 1, #blocks do
                if blocks[i].name ~= none and blocks[j].name ~= none then
                    assertTrue(not overlap(blocks[i], blocks[j]), label .. ": " .. blocks[i].name .. " overlaps " .. blocks[j].name)
                end
            end
        end
        -- the list keeps room for rows
        assertTrue(L.listH >= m.rowH * (L.compact and 2 or 3), label .. ": list rows")
        assertEq(p.list.height, L.listH, label .. ": list height from layout")
        assertEq(p.list.y + p.list.height + 8 <= p.bGroup.y, true, label .. ": buttons below the list")
        -- the heads of the columns are inside their columns and the list row texts stay in their columns
        local cols = L.cols
        for i = 1, 3 do assertTrue(cols.x[i] + cols.w[i] == cols.x[i + 1], label .. ": columns touch") end
        assertTrue(cols.x[4] + cols.w[4] <= pw - 8 + 1, label .. ": last column inside the page")
        assertTrue(cols.box <= cols.w[3], label .. ": box inside its column")
    end

    -- invitation bars: only the layout's, none of upstream's 26 px bars
    local bars = 0
    for _, r in ipairs(p.rects) do
        assertTrue(r.tag ~= "upstream", label .. ": upstream bar suppressed")
        if r.h == m.ctlH + 4 and r.w == pw then bars = bars + 1 end
    end
    assertEq(bars, math.min(3, #p.mineData), label .. ": one bar per invitation row")
    assertEq(#p.mineRows, #p.mineData, label .. ": mineRows restored after prerender")

    -- list rows: inside their columns, vertically centred and inside the row
    for i, it in ipairs(p.list.items) do
        p.list.texts, p.list.rects = {}, {}
        local y0 = (i - 1) * m.rowH
        local ret = p.list.doDrawItem(p.list, y0, it, i % 2 == 0)
        assertEq(ret, y0 + m.rowH, label .. ": row " .. i .. " returns its real height")
        for _, t in ipairs(p.list.texts) do
            assertTrue(t.y >= y0 and t.y + fh(t.f) <= y0 + m.rowH, label .. ": row " .. i .. " text '" .. t.s .. "' inside the row")
            assertTrue(t.x + t.w <= pw, label .. ": row " .. i .. " text '" .. t.s .. "' inside the list")
        end
        -- text of a column ends before the next column starts
        local cols = L.cols
        for _, t in ipairs(p.list.texts) do
            for c = 1, 4 do
                if t.x == cols.x[c] or t.x == cols.x[c] + 7 then
                    local right = (c < 4) and cols.x[c + 1] or pw
                    assertTrue(t.x + t.w <= right, label .. ": row " .. i .. " column " .. c .. " text '" .. t.s .. "' stays in its column")
                end
            end
        end
        for _, r in ipairs(p.list.rects) do
            if r.border then
                assertTrue(r.x >= cols.x[3] and r.x + r.w <= cols.x[4] and r.y >= y0 and r.y + r.h <= y0 + m.rowH, label .. ": box inside column 3 and row " .. i)
            end
        end
    end

    -- stable over frames
    local key = p.mztLayoutKey
    local lx, ly = p.list.y, p.bBack.y
    frame(p); frame(p)
    assertEq(p.mztLayoutKey, key .. "", label .. ": layout key stable") -- rebuild only runs while dirty
    assertEq(p.list.y, lx, label .. ": list stays")
    assertEq(p.bBack.y, ly, label .. ": back button stays")
    if os.getenv("MZT_BUDGET") then
        print = function(s) io.write(s .. "\n") end
        io.write(string.format("BUDGET %s: head y=%d list y=%d h=%d btn y=%d expl=%s mine y=%d back y=%d compact=%s rows=%d\n",
            label, L.headY, L.listY, L.listH, L.btnY, L.explY and tostring(L.explY) or "-", L.mineY, L.back.y, tostring(L.compact), L.inviteRows))
    end
    return p
end

-- ===========================================================================
-- font heights x page sizes x languages x states
-- ===========================================================================
local FONTS = { { 14, 20 }, { 16, 23 }, { 26, 33 }, { 38, 45 } }
-- page sizes as the base page gets them (window - frame): default per font, minimum window, 1080p, big window
local SIZES = { { 1040, 650 }, { 1040, 583 }, { 1480, 950 }, { 1480, 1000 }, { 1900, 900 }, { 2497, 1655 }, { 2497, 1700 } }
local STATES = {
    { mine = 0, members = 3 }, { mine = 1, members = 0 }, { mine = 3, members = 12 }, { mine = 5, members = 6, manyBases = true },
    { mine = 0, members = 3, canManage = false }, { mine = 2, members = 8, manyBases = true, canManage = false },
}
local langs = { { "cn", 1.0 }, { "en", 0.6 }, { "en", 1.0 } }
for _, lg in ipairs(langs) do
    setLang(lg[1], lg[2])
    for _, f in ipairs(FONTS) do
        for _, sz in ipairs(SIZES) do
            for _, st in ipairs(STATES) do
                checkPage(f[1], f[2], sz[1], sz[2], st)
            end
        end
    end
end
setLang("cn", 1.0)
-- the page sizes that have to fit without leaving the compact layout / overflowing
for _, lg in ipairs(langs) do
    setLang(lg[1], lg[2])
    for _, f in ipairs(FONTS) do
        local p = checkPage(f[1], f[2], 1480, 950, { mine = 3, members = 12, manyBases = true }, "default window")
        assertTrue(not p.mztL.overflow, "no overflow in the default window at font " .. f[1])
        if f[1] <= 26 then assertTrue(not p.mztL.compact, "explanation block kept at font " .. f[1] .. " in 1480x950 (" .. lg[1] .. ")") end
    end
    local p = checkPage(14, 20, 1040, 650, { mine = 3, members = 12 }, "normal")
    assertTrue(not p.mztL.compact and not p.mztL.overflow, "normal font, normal window: full layout")
    p = checkPage(16, 23, 1040, 650, { mine = 3, members = 12 }, "normal")
    assertTrue(not p.mztL.compact and not p.mztL.overflow, "16 px font, normal window: full layout")
    p = checkPage(38, 45, 2497, 1655, { mine = 3, members = 12, manyBases = true }, "big window")
    assertTrue(not p.mztL.compact and not p.mztL.overflow, "38 px font in its default window: full layout")
end
setLang("cn", 1.0)

-- ===========================================================================
-- page follows parent resize and font change; layout caches
-- ===========================================================================
do
    setFont(16, 23)
    local p = mkPanel(1040, 650, { mine = 2 })
    frame(p)
    local y1 = p.bBack.y
    p.parent:setHeight(900); p.parent:setWidth(1300)
    frame(p)
    assertEq(p:getWidth(), 1300, "resize: width follows the parent")
    assertEq(p.bBack.y, 900 - 2 - 24, "resize: back button at the new bottom")
    assertTrue(p.bBack.y ~= y1, "resize: moved")
    setFont(26, 33)
    frame(p)
    assertEq(p.bBack.height, 34, "font change: control height follows")
    assertEq(p.list.itemheight, 34, "font change: row height follows")
    for _, it in ipairs(p.list.items) do assertEq(it.height, 34, "font change: existing rows follow") end
    -- rebuild (new rows, new invitation count) gives a new layout
    local k = p.mztLayoutKey
    p.mineData[#p.mineData + 1] = { kind = "inv", owner = "x", g = "mem" }
    p.dirty = true
    frame(p)
    frame(p)
    assertTrue(p.mztLayoutKey ~= k, "new invitation row: layout recomputed")
    assertEq(p.mztM.nMine, 3, "new invitation row counted")
end

-- ===========================================================================
-- click on the "Builds in your base" box uses the real row heights and column
-- ===========================================================================
do
    setFont(26, 33)
    local p = mkPanel(1480, 950, { members = 6 })
    frame(p)
    local L, m = p.mztL, p.mztM
    local list = p.list
    local c = L.cols
    -- row 3 (index 3) is "m": toggled; row 2 is "i": not toggled -> falls to the list's own handler
    local function click(row, x)
        p.toggled = nil
        list.baseClicks, list.upstreamClicks = 0, 0
        local y = (row - 1) * m.rowH + 5
        local ret = list.onMouseDown(list, x, y)
        return ret
    end
    click(3, c.x[3] + 10)
    assertEq(p.toggled and p.toggled.name, list.items[3].item.name, "click in the box column toggles the row under the real row height")
    assertEq(list.baseClicks, 0, "toggle swallows the click")
    click(2, c.x[3] + 10)
    assertEq(p.toggled and p.toggled.name, list.items[2].item.name, "invited row is offered to the toggle (upstream refuses it)")
    assertEq(list.baseClicks, 1, "refused toggle: the click goes to the list's own handler")
    assertEq(list.upstreamClicks, 0, "upstream's fixed-pixel handler is not called")
    click(3, c.x[2] + 10)
    assertEq(p.toggled, nil, "click in another column does not toggle")
    assertEq(list.baseClicks, 1, "other column: list handler")
    -- with scroll: row at content position
    list.yscroll = -m.rowH
    p.toggled = nil
    list.onMouseDown(list, c.x[3] + 4, m.rowH + 2)
    assertEq(p.toggled and p.toggled.name, list.items[3].item.name, "scrolled list: the row under the click")
    list.yscroll = 0
end

-- ===========================================================================
-- invitation rows and visibility
-- ===========================================================================
do
    setFont(16, 23)
    local p = mkPanel(1040, 650, { mine = 2 })
    p.rowsMine[3].a:setVisible(false)
    frame(p)
    local L = p.mztL
    for i = 1, 3 do
        assertTrue(L.mine[i] ~= nil, "slot " .. i .. " placed")
        assertEq(p.rowsMine[i].a.y, L.mine[i].y, "slot " .. i .. " accept button y")
        assertEq(p.rowsMine[i].b.x, L.mine[i].b.x, "slot " .. i .. " decline button x")
        assertTrue(p.rowsMine[i].a.x + p.rowsMine[i].a.width + 8 <= p.rowsMine[i].b.x, "slot " .. i .. " buttons apart")
    end
    local nm = 0
    for _, t in ipairs(p.texts) do
        if t.s:find("邀请你", 1, true) or t.s:find("身份", 1, true) then nm = nm + 1 end
    end
    assertTrue(nm >= 1, "invitation text drawn")
    -- hidden page: upstream prerender returns early, no bars, no error
    p.visible = false
    p.texts, p.rects = {}, {}
    p:prerender()
    assertEq(#p.rects, 0, "hidden page draws no bars")
    p.visible = true
end

-- ===========================================================================
-- fallbacks: each failure switches that part off once and runs upstream
-- ===========================================================================
do
    -- layout failure
    newClass()
    prints = {}
    setFont(16, 23)
    local p = mkPanel(1040, 650, { mine = 1 })
    p.canManage = function() error("boom") end
    p:prerender(); p:prerender()
    assertEq(#prints, 1, "layout failure printed once")
    assertTrue(prints[1]:find("Members page layout fix disabled", 1, true) ~= nil, "layout failure message")
    assertEq(calls.pre, 2, "upstream prerender still runs")
    assertTrue(p.mztL == nil, "no layout after a failure")
    assertEq(#p.rects, 1, "after a failure only upstream's own bar is drawn")
    assertEq(p.rects[1].tag, "upstream", "after a failure the bar is upstream's")
    p:render()
    assertEq(calls.render, 1, "render falls back to upstream")
    local ret = p.list.doDrawItem and nil
    assertEq(SNTMembersPanel.drawRow(p.list, 0, { item = p.data[1], height = 30 }, false), 30, "row falls back to upstream drawing, real height returned")
    assertEq(calls.row, 1, "upstream row drawn")

    -- drawing failure
    newClass()
    prints = {}
    p = mkPanel(1040, 650)
    frame(p)
    function p:drawText(s, x, y, r, g, b, a, f) if f == "Medium" then error("draw boom") end end
    p:render(); p:render()
    assertEq(#prints, 1, "drawing failure printed once")
    assertTrue(prints[1]:find("drawing fix disabled", 1, true) ~= nil, "drawing failure message")
    assertEq(calls.render, 2, "upstream render runs after a drawing failure")

    -- row failure
    newClass()
    prints = {}
    p = mkPanel(1040, 650)
    frame(p)
    local item = { item = { name = "x", g = "mem", st = "m" }, height = 22 }
    local origGL = SNTMembersPanel.groupLine
    SNTMembersPanel.groupLine = function() error("row boom") end
    SNTMembersPanel.drawRow(p.list, 0, item, false)
    SNTMembersPanel.drawRow(p.list, 22, item, false)
    SNTMembersPanel.groupLine = origGL
    assertEq(#prints, 1, "row failure printed once")
    assertEq(calls.row, 2, "upstream rows after a row failure")

    -- click failure
    newClass()
    prints = {}
    p = mkPanel(1040, 650, { members = 3 })
    frame(p)
    p.toggleBuildsFor = function() error("click boom") end
    local c = p.mztL.cols
    p.list.onMouseDown(p.list, c.x[3] + 3, 5)
    p.list.onMouseDown(p.list, c.x[3] + 3, 5)
    assertEq(#prints, 1, "click failure printed once")
    assertEq(p.list.upstreamClicks, 2, "after a click failure upstream's handler runs")
end

-- missing children: no error, nothing placed
do
    newClass()
    prints = {}
    local p = mkPanel(1040, 650)
    p.bBack = nil
    p:prerender()
    assertEq(#prints, 0, "missing child: no error")
    assertTrue(p.mztL == nil, "missing child: no layout")
end

-- server: nothing loads
do
    local savedIsServer = isServer
    function isServer() return true end
    SNTMembersPanel = { prerender = function() end }
    local ret = dofile(PATH)
    assertTrue(ret == nil, "server: module not loaded")
    isServer = savedIsServer
end

-- no Chinese, no raw next( in the module
do
    local f = io.open(PATH, "rb")
    local src = f:read("*a")
    f:close()
    for i = 1, #src do assertTrue(src:byte(i) < 0x80, "module is ASCII only (byte " .. i .. ")") end
    assertTrue(not src:find("[^%w_]next%("), "no raw next(")
end

if os.getenv("MZT_BUDGET") then
    io.write("overflow cases: " .. #overflowCases .. "\n")
    for _, l in ipairs(overflowCases) do io.write("  " .. l .. "\n") end
end
_G.next = origNext
io.write("sentinel_members_page OK: " .. CASES .. " page cases, " .. #overflowCases .. " overflow\n")
