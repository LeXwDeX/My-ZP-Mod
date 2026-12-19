-- Regression tests for the font-aware Networks page of the Junkyard Sentinel window (MZTSentinelNetPage + the
-- window frame hooks in MZTSentinelTurretsFix): for the Small font heights 14/16 (normal), 26 and 38 (big font option),
-- in Chinese+English (the shipped mix: keys without a Chinese translation fall back to English) and English only,
-- nothing leaves the window, no control or text overlaps another, the row height / sketch legend / footer follow the font.
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil) from the repository root.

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
local NET_PATH = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelNetPage.lua"
local CN_PATH = "mods/MyZombieTweaks/common/media/lua/shared/Translate/CN/IG_UI.json"

-- ---- environment mocks -----------------------------------------------------
local fS, fM = 14, 20
local function setFont(s, m) fS, fM = s, m end
-- Latin characters are ASCII_W of the font height wide (a Small font is about 0.4), every other character is a full-width one
local ASCII_W = 0.6
local function textW(s, f)
    local w = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b < 0x80 then w = w + ASCII_W elseif b >= 0xC0 then w = w + 1 end
    end
    return math.ceil(w * (f == "Medium" and fM or fS))
end
UIFont = { Small = "Small", Medium = "Medium" }
local function fh(f) return f == "Medium" and fM or fS end
function getTextManager()
    return {
        getFontHeight = function(_, f) return fh(f) end,
        MeasureStringX = function(_, f, s) return textW(s, f) end,
    }
end
local screenW, screenH = 3840, 2019
function getCore() return { getScreenWidth = function() return screenW end, getScreenHeight = function() return screenH end } end

local EN = {
    IGUI_SNS_DetectAll = "Zombies and NPCs",
    IGUI_SNS_DetectNpcs = "NPCs only",
    IGUI_SNS_DetectZombies = "Zombies only",
    IGUI_SNS_Inside2 = "%1 inside",
    IGUI_SNS_North = "N",
    IGUI_SNS_RoleMember = "Member",
    IGUI_SNS_SkLampHint = "Alarm lamp - right-click for its settings",
    IGUI_SNS_SkOpen = "Click: edit the lines (big view)  -  right-click a lamp: lamp settings",
    IGUI_SNS_ViewGame = "View: Game",
    IGUI_SNS_ViewMap = "View: Map",
    IGUI_SNS_ViewTip = "Game view: drawn like the game (isometric, north is up-right). Map view: seen from above, north up. Your choice is remembered.",
    IGUI_SNS_WinAlarm = "ALARM",
    IGUI_SNS_WinAlarmBar = "ALARM",
    IGUI_SNS_WinAllQuiet = "On - all quiet",
    IGUI_SNS_WinBroken = "%1 broken line(s)",
    IGUI_SNS_WinBuild = "Connect loose posts here into a network",
    IGUI_SNS_WinChecked = "%1/%2 lines checked",
    IGUI_SNS_WinClosed = "closed",
    IGUI_SNS_WinColKind = "Kind",
    IGUI_SNS_WinColName = "Name",
    IGUI_SNS_WinColOwner = "Owner",
    IGUI_SNS_WinColStatus = "Status",
    IGUI_SNS_WinColWhere = "Where",
    IGUI_SNS_WinCount = "%1 networks",
    IGUI_SNS_WinCountLoose = "%1 loose posts / lamps",
    IGUI_SNS_WinCrossAgo = "posts %1 - %2 - %3 s ago",
    IGUI_SNS_WinDay = "Day %1, %2",
    IGUI_SNS_WinEditLines = "Edit lines",
    IGUI_SNS_WinHere = "here (%1 tiles)",
    IGUI_SNS_WinHintShort = "Double-click: show lines in the world",
    IGUI_SNS_WinInfoLamps = "%1 lamps",
    IGUI_SNS_WinInfoOwner = "Owner %1",
    IGUI_SNS_WinInfoPosts = "%1/%2 posts, %3",
    IGUI_SNS_WinInvitesBtn = "Invitations",
    IGUI_SNS_WinKeep = "Keep (cancel removal)",
    IGUI_SNS_WinKm = "%1 km %2",
    IGUI_SNS_WinLamp = "Lamp",
    IGUI_SNS_WinLastAlarms = "Last alarms:",
    IGUI_SNS_WinLegLamp = "lamp",
    IGUI_SNS_WinLegNpc = "NPC",
    IGUI_SNS_WinLegPost = "post",
    IGUI_SNS_WinLegZed = "zombie",
    IGUI_SNS_WinLegZedIn = "zombie inside",
    IGUI_SNS_WinLocation = "Location",
    IGUI_SNS_WinLooseBtn = "Loose posts / lamps (%1)",
    IGUI_SNS_WinLooseHelp = "Connect them into a network, teleport there (admin), or let them be removed (admin).",
    IGUI_SNS_WinLooseInfo = "no network / no link",
    IGUI_SNS_WinMap = "Map",
    IGUI_SNS_WinMembers = "Members (%1)",
    IGUI_SNS_WinMute = "Mute 1 min",
    IGUI_SNS_WinMuted = "muted",
    IGUI_SNS_WinNetsBtn = "Back to networks",
    IGUI_SNS_WinNoAlarms = "none yet",
    IGUI_SNS_WinNone = "No network selected.",
    IGUI_SNS_WinNpc = "NPC",
    IGUI_SNS_WinOff = "Off",
    IGUI_SNS_WinOn = "On",
    IGUI_SNS_WinOpenRing = "open",
    IGUI_SNS_WinPending = "removed when loaded",
    IGUI_SNS_WinPost = "Post",
    IGUI_SNS_WinPosts = "posts %1",
    IGUI_SNS_WinRemoveLoaded = "Remove when loaded",
    IGUI_SNS_WinSettings = "Settings",
    IGUI_SNS_WinShowAll = "show all",
    IGUI_SNS_WinShowLess = "show less",
    IGUI_SNS_WinSort = "Sort:",
    IGUI_SNS_WinSortDist = "Distance",
    IGUI_SNS_WinSortName = "Name",
    IGUI_SNS_WinSortOwner = "Owner",
    IGUI_SNS_WinSortStatus = "Status",
    IGUI_SNS_WinStop = "Stop alarm",
    IGUI_SNS_WinSwitchOff = "OFF",
    IGUI_SNS_WinSwitchOn = "ON",
    IGUI_SNS_WinTeleport = "Teleport",
    IGUI_SNS_WinTestLeft = "Test mode: %1 left - walk through every line",
    IGUI_SNS_WinTestMode = "test mode",
    IGUI_SNS_WinTiles = "%1 tiles %2",
    IGUI_SNS_WinUnderAttack = "Under attack",
    IGUI_SNS_WinUnmute = "Unmute",
    IGUI_SNS_WinVia = "via bridge from %1",
    IGUI_SNS_WinYourRole = "you: %1",
    IGUI_SNS_WinZombie = "zombie",
    IGUI_SNT_AdminFilterOn = "Admin filter: networks of %1",
}
local MIX = {}
for k, v in pairs(EN) do MIX[k] = v end
do
    local f = io.open(CN_PATH, "r")
    assertTrue(f ~= nil, "Chinese translation file readable from the repository root")
    local overridden = 0
    for line in f:lines() do
        local k, v = line:match('^%s*"([%w_]+)"%s*:%s*"(.*)"%s*,?%s*$')
        if k and v and EN[k] ~= nil then
            MIX[k] = (v:gsub("\\(.)", function(c) if c == "n" then return "\n" end return c end))
            overridden = overridden + 1
        end
    end
    f:close()
    assertTrue(overridden >= 10, "some of the page's keys have a Chinese translation (" .. overridden .. ")")
end
local TR = MIX
local function setLang(t) TR = t end
function getText(k, a, b, c)
    local s = TR[k] or k
    local args = { a, b, c }
    return (s:gsub("%%(%d)", function(i) return tostring(args[tonumber(i)]) end))
end
local now = 0
function getTimestampMs() return now end
Events = nil
local prints = {}
local realPrint = print
function print(s) prints[#prints + 1] = tostring(s) end

-- ---- UI element mocks --------------------------------------------------------
local ALIAS = { w = "width", h = "height" }
local function mkCtl(x, y, w, h, extra)
    local c = setmetatable({ x = x, y = y, width = w, height = h, visible = true, enable = true }, {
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
    function c:setVisible(v) self.visible = v and true or false end
    function c:setTitle(t) self.title = t end
    function c:setEnable(v) self.enable = v end
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end
local function mkBtn(x, y, w, h, title) return mkCtl(x, y, w, h, { title = title }) end
local function mkCombo(x, y, w, h, opts)
    local c = mkCtl(x, y, w, h, { options = {}, baseHeight = h })
    for i, t in ipairs(opts) do c.options[i] = { text = t } end
    function c:getOptionText(i) return self.options[i].text end
    return c
end
local function recorder(o)
    o.rects, o.texts = {}, {}
    function o:drawRect(x, y, w, h) self.rects[#self.rects + 1] = { x = x, y = y, w = w, h = h } end
    function o:drawRectBorder() end
    function o:drawText(s, x, y, r, g, b, a, f)
        self.texts[#self.texts + 1] = { s = s, x = x, y = y, f = f, w = textW(s, f), h = fh(f) }
    end
end
local function mkList(x, y, w, h)
    local l = mkCtl(x, y, w, h, { items = {}, itemheight = 24, selected = 0 })
    recorder(l)
    function l:clear() self.items = {} end
    function l:addItem(name, item) self.items[#self.items + 1] = { text = name, item = item, height = self.itemheight } end
    return l
end
local function overlap(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- ---- game data mocks ---------------------------------------------------------
local ADMIN = false
local D = {}
local function resetData()
    D = { alarm = false, testMs = 0, invites = 0, attacked = false, mode = "nets", muted = 0, allAlarms = false }
end
resetData()
local function mkNet(id, name, owner, nPosts)
    local posts, links = {}, {}
    for i = 1, nPosts do posts[i] = { 10000 + i * 6, 10000 + (i % 3) * 5, 0 } end
    for i = 1, nPosts - 1 do links[#links + 1] = { i, i + 1 } end
    links[#links + 1] = { 1, nPosts }
    links[1].broken = true
    local la = {}
    for i = 1, 6 do la[i] = { h = 24 * i + 5, tod = 7.5, w = i % 2 == 0 and "n" or "z", a = i, b = i + 1, v = i == 1 and "North bridge" or nil, c = i == 2 and 3 or 1 } end
    return {
        id = id, nm = name, lbl = name, o = owner, r = owner == "me" and "o" or "m", off = false, posts = posts, links = links,
        lamps = { { 10010, 10005, 0, 1, 1 }, { 10020, 10010, 0, 1, 1 }, { 10030, 10015, 0, 1, 1 } },
        la = la, det = "z", cutSet = { ["1|3"] = true },
    }
end
local NETS = {
    mkNet(1, "Junkyard Sentinel North Perimeter Defence", "me", 8),
    mkNet(2, "East gate", "someone", 4),
    mkNet(3, "Farm", "me", 5),
}
NETS[3].off = true
local LOOSE = {
    { 10100, 10100, 0, "p", "me", false, "k1" },
    { 10110, 10120, 0, "l", "SomePlayerName", true, "k2" },
}
local player = { getX = function() return 10000 end, getY = function() return 10000 end, getZ = function() return 0 end, getUsername = function() return "me" end }
function getSpecificPlayer() return player end
SNT = { Build = { RECIPES = {} }, BuildUI = {}, isAdmin = function() return ADMIN end }
SNS = {
    ROLE_KEYS = { m = "IGUI_SNS_RoleMember" }, MAX_POSTS = 12,
    label = function(id, nm) return nm or ("Net " .. id) end,
    key = function(x, y, z) return x .. "," .. y .. "," .. z end,
    dist = function(x1, y1, x2, y2) return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) end,
    fieldPolys = function() return { 1 } end,
}
local Client = {
    getNets = function() return NETS end,
    loose = LOOSE,
    invites = {},
    can = function() return true end,
    alarmOn = function() return D.alarm end,
    insideOf = function() return D.alarm and 2 or 0 end,
    mutedLeft = function() return D.muted end,
    testLeft = function() return D.testMs end,
    testInfo = function() return { "1-2", "2-3" }, { { 1, 2, "zombie", 4000 }, { 2, 3, "zombie", 9000 }, { 3, 4, "npc", 15000 }, { 4, 5, "x", 1 } }, 0 end,
    viewMode = function() return D.view or "iso" end,
    project = function(x, y, mode)
        if mode == "map" then return x, y end
        return (x - y) * 0.7071, (x + y) * 0.7071 / 2
    end,
    northDir = function(mode)
        if mode == "map" then return 0, -1 end
        return 0.894, -0.447
    end,
    zedColor = function(f) return 0.9, 0.3, 0.2, f % 2 == 1 end,
    zedsOf = function() return { { 10010, 10003, 1 }, { 10025, 10008, 0 }, { 10015, 10012, 2 } } end,
    netBuildings = function() return { hit = D.attacked } end,
    watch = function() end,
}
SNS.Client = Client

ISCollapsableWindow = { render = function(self) self.baseRendered = (self.baseRendered or 0) + 1 end }
ISPanel = { render = function() end, prerender = function() end }

-- ---- the upstream window (class SNSNetWindow) in the shape the patches see ----------
local TABTITLES = { "Networks", "Base", "Build", "Power", "My objects", "Admin" }
local counters
local function resetCounters() counters = { pre = 0, render = 0, sketch = 0, row = 0 } end
resetCounters()

local function buildClass()
    local C = {}
    local function T(k, ...) return getText(k, ...) end
    function C.new(_, x, y)
        local o = setmetatable({ x = x, y = y, width = 1060, height = 780, tab = "nets", mode = "nets", resizable = false, count = 0, selId = 1 }, {
            __index = function(t, k) local a = ALIAS[k]; if a then return rawget(t, a) end return C[k] end,
            __newindex = function(t, k, v) rawset(t, ALIAS[k] or k, v) end,
        })
        recorder(o)
        return o
    end
    function C:getX() return self.x end
    function C:getY() return self.y end
    function C:getWidth() return self.width end
    function C:getHeight() return self.height end
    function C:setX(v) self.x = v end
    function C:setY(v) self.y = v end
    function C:setWidth(v) self.width = v end
    function C:setHeight(v) self.height = v end
    function C:titleBarHeight() return math.max(16, fS + 1) end
    function C:resizeWidgetHeight() return (fS + 6) / 2 + 2 end
    function C:getMouseX() return -1000 end
    function C:getMouseY() return -1000 end
    function C:createChildren()
        local th = self:titleBarHeight()
        local mkTab = function(x, t) return mkCtl(x, th + 6, 140, 30, { title = t }) end
        self.tabNets, self.tabBase, self.tabBuild = mkTab(10, TABTITLES[1]), mkTab(158, TABTITLES[2]), mkTab(306, TABTITLES[3])
        self.tabPower, self.tabMine, self.tabAdmin = mkTab(454, TABTITLES[4]), mkTab(602, TABTITLES[5]), mkTab(750, TABTITLES[6])
        local top = th + 10 + 36
        local nc = {}
        local function add(c) nc[#nc + 1] = c; return c end
        self.sortBox = add(mkCombo(50, top, 130, 22, { T("IGUI_SNS_WinSortDist"), T("IGUI_SNS_WinSortName"), T("IGUI_SNS_WinSortOwner"), T("IGUI_SNS_WinSortStatus") }))
        self.modeBtn = add(mkBtn(196, top - 1, 200, 22, T("IGUI_SNS_WinLooseBtn", 0)))
        self.bInvites = add(mkBtn(410, top - 1, 130, 22, T("IGUI_SNS_WinInvitesBtn")))
        self.listY = top + 34 + 24
        self.list = add(mkList(10, self.listY, 330, 780 - self.listY - 80))
        self.list.doDrawItem = C.drawRow
        local dx, dy = 352, top + 34
        local dw = 1060 - dx - 10
        self.detailX, self.detailY, self.detailW = dx, dy, dw
        self.skY = dy + 58
        self.skH = math.max(180, 780 - self.skY - 300)
        local by = self.skY + self.skH + 10
        self.mainY, self.alarmY, self.alarmH = by, by + 42, 36
        self.histY = self.alarmY + self.alarmH + 10
        self.bOnOff = add(mkBtn(dx + dw - 110, dy + 2, 110, 22, T("IGUI_SNS_WinSwitchOn")))
        self.bView = add(mkBtn(dx + dw - 10 - 124, self.skY + 4, 124, 22, T("IGUI_SNS_ViewGame")))
        local bw = math.floor((dw - 24) / 4)
        self.bEdit = add(mkBtn(dx, by, bw, 22, T("IGUI_SNS_WinEditLines")))
        self.bMap = add(mkBtn(dx + bw + 8, by, bw, 22, T("IGUI_SNS_WinMap")))
        self.bMembers = add(mkBtn(dx + 2 * (bw + 8), by, bw, 22, T("IGUI_SNS_WinMembers", 0)))
        self.bSettings = add(mkBtn(dx + 3 * (bw + 8), by, bw, 22, T("IGUI_SNS_WinSettings")))
        self.bStop = add(mkBtn(dx + dw - 252, self.alarmY + 6, 124, 22, T("IGUI_SNS_WinStop")))
        self.bMute = add(mkBtn(dx + dw - 120, self.alarmY + 6, 112, 22, T("IGUI_SNS_WinMute")))
        self.bAllAlarms = add(mkBtn(dx + 200, self.histY - 2, 100, 22, T("IGUI_SNS_WinShowAll")))
        self.hidden = {}
        for _, k in ipairs({ "bRename", "bTest", "bReorder", "bRing", "bCollect", "cDetect", "cTest" }) do
            self[k] = add(mkBtn(0, 0, 10, 22, k)); self[k]:setVisible(false); self.hidden[#self.hidden + 1] = k
        end
        self.bBuild = add(mkBtn(dx, by, 348, 22, T("IGUI_SNS_WinBuild")))
        self.netBtnY = by
        if ADMIN then
            for _, k in ipairs({ "cOwner", "bTele", "bDelete", "ownerBox", "bAllOff", "bAllOn" }) do
                self[k] = add(mkBtn(0, 0, 10, 22, k)); self[k]:setVisible(false); self.hidden[#self.hidden + 1] = k
            end
            self.bLooseTele = add(mkBtn(dx, by + 40, 150, 22, T("IGUI_SNS_WinTeleport")))
            self.bLooseRm = add(mkBtn(dx + 158, by + 40, 190, 22, T("IGUI_SNS_WinRemoveLoaded")))
        end
        self.bClose = mkBtn(960, 742, 90, 24, "Close")
        self.netChildren = nc
        self.minePanel = mkCtl(10, top, 1040, 650)
        self.buildPanel = mkCtl(10, top, 1040, 650)
    end
    function C:selectedNet()
        for _, n in ipairs(NETS) do if n.id == self.selId then return n end end
        return nil
    end
    function C:selectedLoose()
        for _, e in ipairs(LOOSE) do if e[7] == self.selLoose then return e end end
        return nil
    end
    function C:ownerFilter() return D.ownerFilter, false end
    function C.underAttack(NB) return NB ~= nil and NB.hit == true end
    function C:updateButtons()
        local loose = self.mode == "loose"
        local n = (not loose) and self:selectedNet() or nil
        self.bView:setVisible(n ~= nil)
        self.bView:setTitle(T(Client.viewMode() == "map" and "IGUI_SNS_ViewMap" or "IGUI_SNS_ViewGame"))
        for _, b in ipairs({ self.bEdit, self.bMap, self.bMembers, self.bSettings, self.bOnOff }) do b:setVisible(not loose and n ~= nil) end
        self.bMap:setVisible(not loose)
        local alarm = n ~= nil and Client.alarmOn(n.id)
        self.bStop:setVisible(alarm)
        self.bMute:setVisible(alarm)
        if n then
            self.bOnOff:setTitle(n.off and T("IGUI_SNS_WinSwitchOff") or T("IGUI_SNS_WinSwitchOn"))
            self.bMute:setTitle(Client.mutedLeft(n.id) > 0 and T("IGUI_SNS_WinUnmute") or T("IGUI_SNS_WinMute"))
            self.bMembers:setTitle(T("IGUI_SNS_WinMembers", 3))
            self.bAllAlarms:setVisible(#(n.la or {}) > 3)
            self.bAllAlarms:setTitle(T(self.allAlarms and "IGUI_SNS_WinShowLess" or "IGUI_SNS_WinShowAll"))
        else
            self.bAllAlarms:setVisible(false)
        end
        self.inviteN = D.invites
        self.bInvites:setVisible(D.invites > 0)
        self.bBuild:setVisible(loose)
        if self.bLooseTele then
            self.bLooseTele:setVisible(loose)
            self.bLooseRm:setVisible(loose)
            local e = self:selectedLoose()
            if e then self.bLooseRm:setTitle(e[6] and T("IGUI_SNS_WinKeep") or T("IGUI_SNS_WinRemoveLoaded")) end
        end
    end
    function C:refresh()
        self.list:clear()
        if self.mode == "loose" then
            for i, e in ipairs(LOOSE) do
                self.list:addItem("x", { loose = e, key = e[7], name = e[4] == "l" and T("IGUI_SNS_WinLamp") or T("IGUI_SNS_WinPost"), owner = e[5] or "-" })
            end
            self.count = #LOOSE
            self.modeBtn:setTitle(T("IGUI_SNS_WinNetsBtn"))
        else
            for i, n in ipairs(NETS) do
                self.list:addItem(n.lbl, { net = n, id = n.id, name = n.lbl, owner = n.o, cx = 10000 + i * 300, cy = 10000 - i * 1200 })
            end
            self.count = #NETS
            self.modeBtn:setTitle(T("IGUI_SNS_WinLooseBtn", #LOOSE))
        end
        self.list.selected = 1
        self:updateButtons()
    end
    function C:prerender()
        counters.pre = counters.pre + 1
        if self.tab ~= "nets" then return end
        self:refresh()
    end
    function C:render() counters.render = counters.render + 1 end
    function C:drawSketch() counters.sketch = counters.sketch + 1 end
    function C.drawRow(list, y, item, alt) counters.row = counters.row + 1; return y + 24 end
    local closes = 0
    function C:close() closes = closes + 1 end
    return C
end

local function loadBoth(order)
    SNSNetWindow = buildClass()
    local F, P
    if order == "fix-first" then
        F = dofile(FIX_PATH); P = dofile(NET_PATH)
    else
        P = dofile(NET_PATH); F = dofile(FIX_PATH)
    end
    return SNSNetWindow, F, P
end

local C, F, P = loadBoth("page-first")
assertEq(F.VERSION, "0.3.31", "frame fix version")
assertEq(P.VERSION, "0.3.31", "net page version")
assertTrue(C._mztNetPageApplied == true, "page patch applied when its file loads before the frame fix")
C, F, P = loadBoth("fix-first")
assertTrue(C._mztNetPageApplied == true, "page patch applied when its file loads after the frame fix")
assertTrue(prints[1] == nil, "no error output while loading (" .. tostring(prints[1]) .. ")")
-- the page never goes on a window the frame fix has not patched (its layout would run before the frame layout)
SNSNetWindow = buildClass()
dofile(NET_PATH)
assertTrue(SNSNetWindow._mztNetPageApplied == nil, "page waits for the frame fix")
C, F, P = loadBoth("fix-first")

-- ---- scenario driver ---------------------------------------------------------
local function R(c) return { x = c:getX(), y = c:getY(), w = c:getWidth(), h = c:getHeight() } end
local function fmtR(r) return string.format("(%s,%s %sx%s)", tostring(r.x), tostring(r.y), tostring(r.w), tostring(r.h)) end
local function inside(r, W, H) return r.x >= 0 and r.y >= 0 and r.x + r.w <= W and r.y + r.h <= H end
local function isNumber(s) return s:match("^%d+$") ~= nil end
local function countPrints(pat)
    local n = 0
    for _, s in ipairs(prints) do if s:find(pat, 1, true) then n = n + 1 end end
    return n
end

local function frame(fs, fm, ww, wh, o)
    o = o or {}
    setFont(fs, fm)
    ADMIN = o.admin or false
    resetData()
    D.alarm = o.alarm or false
    D.attacked = o.attacked or false
    D.testMs = o.test and 95000 or 0
    D.invites = o.invites or 0
    D.muted = o.muted and 30000 or 0
    D.ownerFilter = o.filter
    local win = SNSNetWindow.new(SNSNetWindow, 0, 0)
    win:createChildren()
    win:setWidth(ww)
    win:setHeight(wh)
    win.tab = o.tab or "nets"
    win.mode = o.loose and "loose" or "nets"
    win.selId = o.none and 99 or 1
    win.selLoose = o.loose and "k2" or nil
    win.allAlarms = o.all or false
    for _ = 1, 4 do win:prerender() end
    return win
end

-- one render pass: the window text / rectangles and every list row
local function drawAll(win)
    win.rects, win.texts = {}, {}
    local list = win.list
    win:render()
    local rows, y = {}, 0
    for i, it in ipairs(list.items) do
        list.rects, list.texts = {}, {}
        local ny = list.doDrawItem(list, y, it, i % 2 == 0)
        rows[i] = { y = y, h = ny - y, rects = list.rects, texts = list.texts }
        y = ny
    end
    return rows
end

local CONTROLS = { "sortBox", "modeBtn", "bInvites", "list", "bOnOff", "bView", "bEdit", "bMap", "bMembers", "bSettings",
    "bStop", "bMute", "bAllAlarms", "bBuild", "bLooseTele", "bLooseRm", "bClose",
    "tabNets", "tabBase", "tabBuild", "tabPower", "tabMine", "tabAdmin" }

local function check(win, rows, label, o)
    o = o or {}
    local W, H = win.width, win.height
    local L, m = win.mztNL, win.mztNM
    assertTrue(L ~= nil and m ~= nil, label .. ": the page layout exists")
    local fs = m.fS
    assertEq(win.mztNetMinW, L.minW, label .. ": minimum width reported to the frame fix")
    assertEq(win.mztNetMinH, L.minH, label .. ": minimum height reported to the frame fix")
    if L.minW <= screenW - 20 then assertTrue(W >= L.minW, label .. ": window wide enough for the page (" .. W .. " vs " .. L.minW .. ")") end
    if L.minH <= screenH - 40 then assertTrue(H >= L.minH, label .. ": window tall enough for the page (" .. H .. " vs " .. L.minH .. ")") end
    assertTrue(win.minimumWidth >= math.min(L.minW, screenW - 20), label .. ": minimum width includes the page")
    assertEq(win.list.itemheight, m.rowH, label .. ": list row height follows the font")
    assertEq(m.rowH, math.max(24, fs + 8), label .. ": row height rule")
    for i, it in ipairs(win.list.items) do assertEq(it.height, m.rowH, label .. ": list item " .. i .. " height") end
    assertEq(win.sortBox.baseHeight, m.ctlH, label .. ": sort box base height")
    assertTrue(win.list.doDrawItem == SNSNetWindow.drawRow, label .. ": list rows drawn by the page")

    -- controls: inside the window, tall / wide enough for their text, no two overlap
    local vis = {}
    for _, k in ipairs(CONTROLS) do
        local c = win[k]
        if c and c:isVisible() then
            local r = R(c)
            r.name = k
            vis[#vis + 1] = r
            assertTrue(inside(r, W, H), label .. ": " .. k .. " inside the window " .. fmtR(r))
            local isTab = k:sub(1, 3) == "tab"
            if k ~= "list" and not isTab then
                assertTrue(r.h >= fs + (k == "bAllAlarms" and 3 or 6), label .. ": " .. k .. " tall enough " .. fmtR(r))
                if c.title then
                    assertTrue(r.w >= textW(c.title, "Small") + 12, label .. ": " .. k .. " wide enough for '" .. c.title .. "' " .. fmtR(r))
                end
            end
        end
    end
    for i = 1, #vis do
        for j = i + 1, #vis do
            assertTrue(not overlap(vis[i], vis[j]), label .. ": " .. vis[i].name .. " " .. fmtR(vis[i]) .. " overlaps " .. vis[j].name .. " " .. fmtR(vis[j]))
        end
    end
    local list = win.list
    assertEq(list:getX(), L.listX, label .. ": list x")
    assertEq(list:getY(), L.listY, label .. ": list under its head row")
    assertTrue(list:getY() + list:getHeight() <= L.hintY, label .. ": list ends above the hint")
    assertEq(win.sortBox:getHeight(), m.ctlH, label .. ": sort box height")
    assertTrue(win.sortBox:getWidth() >= m.sortOptW + 30, label .. ": sort box wide enough for its longest option")
    assertEq(win.bClose:getY(), L.closeRowY, label .. ": close button on the close row")
    assertTrue(win.bClose:getY() >= L.footY + 1, label .. ": close button under the footer line")

    -- window texts: inside the window, none on another text, none on a control
    local ts = {}
    for _, t in ipairs(win.texts) do
        local r = { x = t.x, y = t.y, w = t.w, h = t.h, s = t.s, f = t.f }
        assertTrue(inside(r, W, H), label .. ": text '" .. t.s .. "' inside the window " .. fmtR(r))
        if not isNumber(t.s) then ts[#ts + 1] = r end
    end
    for i = 1, #ts do
        for _, c in ipairs(vis) do
            assertTrue(not overlap(ts[i], c), label .. ": text '" .. ts[i].s .. "' " .. fmtR(ts[i]) .. " is on " .. c.name .. " " .. fmtR(c))
        end
        for j = i + 1, #ts do
            assertTrue(not overlap(ts[i], ts[j]), label .. ": text '" .. ts[i].s .. "' " .. fmtR(ts[i]) .. " overlaps '" .. ts[j].s .. "' " .. fmtR(ts[j]))
        end
    end
    -- the footer line, the hint above it
    local line = false
    for _, r in ipairs(win.rects) do
        if r.y == L.footY and r.h == 1 and r.w == W - 20 then line = true end
    end
    assertTrue(line, label .. ": footer line at the window bottom (" .. tostring(L.footY) .. ")")
    local hintText
    for _, t in ipairs(ts) do
        if t.y == L.hintY then hintText = t end
        if t.y >= L.hintY and t.y < L.footY then assertTrue(t.y + t.h <= L.footY, label .. ": hint above the footer line") end
        if t.y >= L.footY then
            assertTrue(t.y >= L.closeRowY and t.y + t.h <= H, label .. ": footer text '" .. t.s .. "' on the close row")
        end
    end
    assertTrue(hintText ~= nil, label .. ": hint drawn")
    assertTrue(hintText.x + hintText.w <= W - 10, label .. ": hint inside the window")
    if o.filter and o.admin then
        local seen = false
        for _, t in ipairs(ts) do if t.y >= L.closeRowY then seen = true end end
        assertTrue(seen, label .. ": admin filter note drawn on the close row")
    end

    -- sort row: invitation counter, count text
    if o.invites and o.invites > 0 then
        assertTrue(win.bInvites:isVisible(), label .. ": invitations button visible")
        local found = false
        for _, t in ipairs(win.texts) do
            if t.s == tostring(o.invites) then
                found = true
                assertTrue(t.x >= L.badgeX and t.x + t.w <= L.badgeX + L.badgeW + 0.5 and t.y >= L.badgeY and t.y + t.h <= L.badgeY + L.badge + 0.5,
                    label .. ": counter number inside its red block " .. fmtR(t))
            end
        end
        assertTrue(found, label .. ": invitation counter drawn")
        assertTrue(L.badgeX + L.badgeW <= W, label .. ": counter block inside the window")
        assertTrue(L.badge >= fs + 2, label .. ": counter block follows the font")
    end

    -- list head: the column titles stay in the head row and inside the list
    local headY = L.hy + math.floor((m.rowH - fs) / 2)
    local heads = 0
    for _, t in ipairs(ts) do
        if t.y == headY and t.x < L.dx then
            heads = heads + 1
            assertTrue(t.x >= L.listX and t.x + t.w <= L.listX + L.listW, label .. ": column title '" .. t.s .. "' inside the list head " .. fmtR(t))
        end
    end
    assertEq(heads, 3, label .. ": three column titles")
    assertEq(L.listW >= 220, true, label .. ": list width")

    -- list rows
    for i, row in ipairs(rows) do
        assertEq(row.h, m.rowH, label .. ": row " .. i .. " height")
        local texts = {}
        for _, t in ipairs(row.texts) do
            assertTrue(t.y >= row.y and t.y + t.h <= row.y + row.h, label .. ": row " .. i .. " text '" .. t.s .. "' inside its row " .. fmtR(t))
            assertTrue(t.x >= 0 and t.x + t.w <= L.listW - 13, label .. ": row " .. i .. " text '" .. t.s .. "' clear of the scroll bar " .. fmtR(t))
            texts[#texts + 1] = { x = t.x, y = t.y, w = t.w, h = t.h, s = t.s }
        end
        for a = 1, #texts do
            for b = a + 1, #texts do
                assertTrue(not overlap(texts[a], texts[b]), label .. ": row " .. i .. " '" .. texts[a].s .. "' overlaps '" .. texts[b].s .. "'")
            end
            for _, rc in ipairs(row.rects) do
                if rc.w < L.listW then
                    assertTrue(not overlap(texts[a], rc), label .. ": row " .. i .. " text '" .. texts[a].s .. "' under a dot / mark " .. fmtR(rc))
                    assertTrue(rc.y >= row.y and rc.y + rc.h <= row.y + row.h, label .. ": row " .. i .. " mark inside its row")
                end
            end
        end
    end

    local net = (not o.loose) and (not o.none) and o.tab == nil
    if net then
        -- detail header
        for _, t in ipairs(ts) do
            if t.y >= L.dy and t.y < L.skY and t.x >= L.listX + L.listW then
                assertTrue(t.x >= L.dx and t.x + t.w <= L.dx + L.dw, label .. ": header text '" .. t.s .. "' inside the detail column " .. fmtR(t))
                assertTrue(t.y + t.h <= L.skY, label .. ": header text above the sketch")
            end
        end
        local onoff = win.bOnOff
        assertEq(onoff:getX() + onoff:getWidth(), L.dx + L.dw, label .. ": switch button at the right edge")
        for _, t in ipairs(ts) do
            if t.f == "Medium" then
                assertTrue(t.x + t.w <= onoff:getX(), label .. ": title clear of the switch button")
                assertTrue(t.y + t.h <= L.infoY, label .. ": title above the info line")
            end
        end
        -- sketch
        local sk = win.skRect
        assertTrue(sk ~= nil, label .. ": sketch drawn")
        local skr = { x = sk[1], y = sk[2], w = sk[3], h = sk[4] }
        assertEq(skr.x, L.dx, label .. ": sketch x")
        assertEq(skr.y, L.skY, label .. ": sketch y")
        assertEq(skr.w, L.dw, label .. ": sketch width")
        assertEq(skr.h, L.skH, label .. ": sketch height")
        assertTrue(skr.h >= L.skMin, label .. ": sketch not below its minimum")
        assertTrue(skr.y + skr.h + 10 <= win.bEdit:getY(), label .. ": sketch above the main buttons")
        local v = R(win.bView)
        assertTrue(v.x >= skr.x and v.x + v.w <= skr.x + skr.w and v.y >= skr.y and v.y + v.h <= skr.y + skr.h, label .. ": view button inside the sketch")
        local north = getText("IGUI_SNS_North")
        local sawNorth, sawLegend, sawHint = false, 0, false
        for _, t in ipairs(ts) do
            if t.y >= skr.y and t.y < skr.y + skr.h then
                assertTrue(t.x >= skr.x and t.x + t.w <= skr.x + skr.w and t.y + t.h <= skr.y + skr.h, label .. ": sketch text '" .. t.s .. "' inside the sketch " .. fmtR(t))
                if t.s == north then
                    sawNorth = true
                    assertTrue(t.y >= v.y + v.h, label .. ": north letter under the view button")
                end
                if t.y == skr.y + 1 or t.y > skr.y and t.y < skr.y + skr.h - fs - 4 then sawLegend = sawLegend + 1 end
                if t.y == skr.y + skr.h - fs - 4 then sawHint = true end
            end
        end
        assertTrue(sawNorth, label .. ": north letter drawn")
        assertTrue(sawLegend >= 5, label .. ": five legend entries drawn (" .. sawLegend .. ")")
        assertTrue(sawHint, label .. ": sketch hint at the sketch bottom")
        -- main buttons
        local mains = { win.bEdit, win.bMap, win.bMembers, win.bSettings }
        for i, b in ipairs(mains) do
            assertEq(b:getY(), L.mainY, label .. ": main button " .. i .. " row")
            assertEq(b:getHeight(), m.ctlH, label .. ": main button " .. i .. " height")
            if i > 1 then assertEq(b:getX(), mains[i - 1]:getX() + mains[i - 1]:getWidth() + 8, label .. ": main button " .. i .. " gap") end
        end
        assertEq(mains[4]:getX() + mains[4]:getWidth(), L.dx + L.dw, label .. ": main buttons span the detail column")
        -- alarm bar
        if o.alarm then
            assertTrue(L.alarmY >= L.mainY + m.ctlH + 8, label .. ": alarm bar under the main buttons")
            local s, mu = R(win.bStop), R(win.bMute)
            assertTrue(s.y >= L.alarmY and s.y + s.h <= L.alarmY + L.alarmH, label .. ": stop button inside the bar")
            assertTrue(mu.y >= L.alarmY and mu.y + mu.h <= L.alarmY + L.alarmH, label .. ": mute button inside the bar")
            assertTrue(mu.x + mu.w <= L.dx + L.dw and s.x + s.w <= mu.x, label .. ": bar buttons inside the bar, in order")
            local barText = false
            for _, t in ipairs(ts) do
                if t.y >= L.alarmY and t.y < L.alarmY + L.alarmH then
                    barText = true
                    assertTrue(t.x >= L.dx and t.x + t.w <= s.x, label .. ": bar text left of the stop button " .. fmtR(t))
                    assertTrue(t.y + t.h <= L.alarmY + L.alarmH, label .. ": bar text inside the bar")
                end
            end
            assertTrue(barText, label .. ": alarm bar text drawn")
        end
        -- history
        local lastBottom, histTexts = 0, 0
        for _, t in ipairs(ts) do
            if t.y >= L.histY and t.y < L.hintY then
                histTexts = histTexts + 1
                lastBottom = math.max(lastBottom, t.y + t.h)
                assertTrue(t.x >= L.dx and t.x + t.w <= L.dx + L.dw, label .. ": history text inside the detail column")
            end
        end
        assertTrue(histTexts >= 2, label .. ": history drawn")
        assertTrue(lastBottom <= L.contentBot, label .. ": history above the hint (" .. lastBottom .. " vs " .. L.contentBot .. ")")
        if win.bAllAlarms:isVisible() then
            local a = R(win.bAllAlarms)
            assertTrue(a.y >= L.alarmY + L.alarmH and a.x + a.w <= L.dx + L.dw, label .. ": show-all button at the right of the history title")
        end
    end
    if o.loose then
        assertTrue(win.bBuild:isVisible(), label .. ": build button visible in loose mode")
        local b = R(win.bBuild)
        assertTrue(b.x + b.w <= L.dx + L.dw, label .. ": build button inside the detail column")
        assertEq(b.y, L.mainY, label .. ": build button row")
        local boxB = L.mainY - 10
        for _, t in ipairs(ts) do
            if t.y >= L.dy and t.y < boxB and t.x >= L.listX + L.listW then
                assertTrue(t.x >= L.dx and t.x + t.w <= L.dx + L.dw and t.y + t.h <= boxB, label .. ": loose text '" .. t.s .. "' inside the box " .. fmtR(t))
            end
        end
        if o.admin then
            local tl, rm = R(win.bLooseTele), R(win.bLooseRm)
            assertTrue(tl.y >= b.y + b.h and tl.y == rm.y and rm.x >= tl.x + tl.w and rm.x + rm.w <= L.dx + L.dw, label .. ": admin buttons under the build button")
        end
        assertEq(win.skRect, nil, label .. ": no sketch in loose mode")
    end
    if o.none then
        local seen = false
        for _, t in ipairs(ts) do if t.x == L.dx + 12 and t.y == L.dy + 12 then seen = true end end
        assertTrue(seen, label .. ": nothing-selected text drawn")
    end
end

-- ---- scenario matrix -----------------------------------------------------------------
local LANGS = { { "cn+en", MIX }, { "en", EN } }
local SIZES = {
    { 14, 20, 1060, 780 }, { 16, 23, 1060, 780 }, { 26, 33, 1500, 1100 }, { 38, 45, 2517, 1852 },
    { 38, 45, 1900, 1040 }, { 38, 45, 1060, 780 }, { 26, 33, 1060, 780 }, { 16, 23, 1400, 900 },
}
local STATES = {
    { name = "quiet" },
    { name = "alarm", alarm = true, attacked = true, muted = true, all = true },
    { name = "test", test = true },
    { name = "admin", admin = true, invites = 12, filter = "Some Player Name", alarm = true },
    { name = "none", none = true },
    { name = "loose", loose = true },
    { name = "loose admin", loose = true, admin = true, filter = "x" },
}
local frames = 0
local function matrix(tag)
    for _, lg in ipairs(LANGS) do
        setLang(lg[2])
        for _, sz in ipairs(SIZES) do
            for _, st in ipairs(STATES) do
                local label = tag .. lg[1] .. " font " .. sz[1] .. " " .. sz[3] .. "x" .. sz[4] .. " " .. st.name
                local o = {}
                for k, v in pairs(st) do o[k] = v end
                local win = frame(sz[1], sz[2], sz[3], sz[4], o)
                local rows = drawAll(win)
                check(win, rows, label, o)
                -- stable over frames: nothing is recomputed, nothing moves
                local NL, W, H = win.mztNL, win.width, win.height
                for _ = 1, 3 do win:prerender() end
                assertTrue(win.mztNL == NL, label .. ": layout cached while nothing changes")
                assertEq(win.width, W, label .. ": window width stable")
                assertEq(win.height, H, label .. ": window height stable")
                frames = frames + 1
            end
        end
    end
end
assertTrue(prints[1] == nil, "no error output before the matrix (" .. tostring(prints[1]) .. ")")
matrix("")
assertTrue(prints[1] == nil, "no error output while drawing (" .. tostring(prints[1]) .. ")")
setLang(MIX)

-- worst case: every Latin letter as wide as a Chinese character (the layout must still hold, the window grows)
ASCII_W = 1.0
SIZES = { { 14, 20, 1060, 780 }, { 16, 23, 1060, 780 }, { 26, 33, 1500, 1100 } }
matrix("worst ")
ASCII_W = 0.6
SIZES = nil
assertTrue(prints[1] == nil, "no error output in the worst case (" .. tostring(prints[1]) .. ")")

-- the default window keeps its size at the normal fonts: nothing grows and the list is the upstream 330 px
for _, sz in ipairs({ { 14, 20 }, { 16, 23 } }) do
    for _, lg in ipairs(LANGS) do
        setLang(lg[2])
        local win = frame(sz[1], sz[2], 1060, 780, { alarm = true })
        assertEq(win.width, 1060, "font " .. sz[1] .. " " .. lg[1] .. ": the default width is enough")
        assertEq(win.height, 780, "font " .. sz[1] .. " " .. lg[1] .. ": the default height is enough")
        assertEq(win.mztNL.listW, 330, "font " .. sz[1] .. ": upstream list width")
        local c = P.colOffsets(330, { 0, 150, 236 })
        assertEq(c[2], 150, "upstream column 2"); assertEq(c[3], 236, "upstream column 3")
    end
end
setLang(MIX)
do
    local c = P.colOffsets(660, { 0, 150, 236 })
    assertEq(c[2], 300, "columns follow the list width (2)"); assertEq(c[3], 472, "columns follow the list width (3)")
end

-- the window grows to what the page needs and never past the screen
do
    local win = frame(16, 23, 700, 500, {})
    assertTrue(win.width >= win.mztNetMinW and win.height >= win.mztNetMinH, "a too small window grows to the page minimum")
    assertTrue(win.minimumWidth >= win.mztNetMinW and win.minimumHeight >= win.mztNetMinH, "the frame minimum includes the page")
    local sw0, sh0 = screenW, screenH
    screenW, screenH = 1366, 768
    prints = {}
    win = frame(38, 45, 1346, 728, {})
    assertEq(win.width, 1346, "a window already at the screen size is not pushed further")
    assertTrue(win.height <= screenH - 40, "window height stays on the screen")
    drawAll(win)
    assertTrue(prints[1] == nil, "a page that cannot fit still draws without errors (" .. tostring(prints[1]) .. ")")
    screenW, screenH = sw0, sh0
end

-- font change and resize while the window is open
do
    setLang(MIX)
    local win = frame(16, 23, 1060, 780, { alarm = true })
    drawAll(win)
    local NL = win.mztNL
    win:setWidth(1700); win:setHeight(1000)
    win:prerender()
    assertTrue(win.mztNL ~= NL, "layout recomputed after a resize")
    assertTrue(win.mztNL.dw > NL.dw and win.mztNL.skH > NL.skH, "detail column and sketch follow the window")
    local rows = drawAll(win)
    check(win, rows, "after resize", { alarm = true })
    setFont(26, 33)
    for _ = 1, 4 do win:prerender() end
    rows = drawAll(win)
    check(win, rows, "after font change", { alarm = true })
    assertEq(win.list.itemheight, 34, "list rows follow a font change")
    setFont(14, 20)
    for _ = 1, 4 do win:prerender() end
    rows = drawAll(win)
    check(win, rows, "after font change back", { alarm = true })
    assertEq(win.list.itemheight, 24, "list rows follow the font back down")
    -- a list kept from a window drawn before the patch is switched to the new rows
    local c0 = buildClass()
    local oldWin = c0.new(c0, 0, 0)
    oldWin.tab = "nets"
    oldWin:createChildren()
    local oldRow = oldWin.list.doDrawItem
    SNSNetWindow = c0
    dofile(FIX_PATH)
    dofile(NET_PATH)
    oldWin:prerender(); oldWin:prerender()
    assertTrue(oldWin.list.doDrawItem == c0.drawRow and oldWin.list.doDrawItem ~= oldRow, "an older window gets the new row drawing")
end

-- other tabs: the page does not draw, the frame fix footer does
do
    resetCounters()
    local win = frame(16, 23, 1060, 780, { tab = "mine" })
    win.rects, win.texts = {}, {}
    win:render()
    assertEq(#win.texts, 0, "no networks page text on another tab")
    assertEq(counters.render, 0, "the frame fix handles other tabs")
    local line = false
    for _, r in ipairs(win.rects) do if r.h == 1 and r.w == win.width - 20 then line = true end end
    assertTrue(line, "footer line drawn on another tab")
end

-- failures fall back to the upstream code, once, with a log line
local baseGetText = getText
local failKey = nil
function getText(k, ...)
    if k == failKey or (failKey == "WHERE" and (k == "IGUI_SNS_WinHere" or k == "IGUI_SNS_WinTiles" or k == "IGUI_SNS_WinKm")) then error("no text " .. tostring(k)) end
    return baseGetText(k, ...)
end
do
    -- layout
    prints = {}
    loadBoth("fix-first"); resetCounters(); setLang(MIX)
    setFont(16, 23); ADMIN = false; resetData()
    local win = SNSNetWindow.new(SNSNetWindow, 0, 0)
    win:createChildren()
    win.bInvites.isVisible = function() error("boom") end
    win:prerender(); win:prerender()
    assertEq(countPrints("Networks page layout fix disabled"), 1, "layout failure logged once")
    assertEq(win.mztNL, nil, "no layout after a failure")
    win:render()
    assertEq(counters.render, 1, "upstream render runs after a layout failure")
    assertEq(countPrints("drawing fix disabled"), 0, "no drawing failure after a layout failure")
    -- drawing
    prints = {}
    loadBoth("fix-first"); resetCounters()
    win = frame(16, 23, 1060, 780, {})
    failKey = "IGUI_SNS_WinHintShort"
    win.rects, win.texts = {}, {}
    win:render(); win:render()
    failKey = nil
    assertEq(countPrints("Networks page drawing fix disabled"), 1, "drawing failure logged once")
    assertEq(counters.render, 2, "upstream render runs after a drawing failure")
    -- sketch
    prints = {}
    loadBoth("fix-first"); resetCounters()
    win = frame(16, 23, 1060, 780, {})
    local zeds = SNS.Client.zedsOf
    SNS.Client.zedsOf = function() error("zeds") end
    win:render(); win:render()
    SNS.Client.zedsOf = zeds
    assertEq(countPrints("Networks page sketch fix disabled"), 1, "sketch failure logged once")
    assertEq(counters.sketch, 2, "upstream sketch runs after a sketch failure")
    assertEq(countPrints("drawing fix disabled"), 0, "a sketch failure does not stop the page")
    -- rows
    prints = {}
    loadBoth("fix-first"); resetCounters()
    win = frame(16, 23, 1060, 780, {})
    failKey = "WHERE"
    local list = win.list
    list.rects, list.texts = {}, {}
    local y = 0
    for i, it in ipairs(list.items) do y = list.doDrawItem(list, y, it, false) end
    list.doDrawItem(list, 0, list.items[1], false)
    failKey = nil
    assertEq(countPrints("Networks page row fix disabled"), 1, "row failure logged once")
    assertTrue(counters.row >= #list.items, "upstream rows run after a row failure")
    loadBoth("fix-first"); resetCounters(); prints = {}
end
getText = baseGetText

-- source rules: no Chinese text in the Lua file, Kahlua has no bare next()
do
    local f = io.open(NET_PATH, "r")
    local src = f:read("*a")
    f:close()
    assertTrue(not src:find("[\228-\233][\128-\191][\128-\191]"), "no Chinese text in MZTSentinelNetPage.lua")
    assertTrue(not src:find("[^%w_%.:]next%("), "no bare next( in MZTSentinelNetPage.lua")
    assertTrue(src:find("_mztSentinelFixApplied", 1, true) ~= nil, "page waits for the frame fix")
end

_G.next = origNext
print = realPrint
print("sentinel_net_page: OK (" .. frames .. " window states)")
