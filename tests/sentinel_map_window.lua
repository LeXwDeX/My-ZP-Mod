-- Regression tests for the font-aware "Base map" window of the Junkyard Sentinel mod (MZTSentinelMapWindow, class SNSMapWindow):
-- for the Small font heights 14/16 (normal), 26 and 38 (big font option), Chinese+English (the shipped mix: keys without a Chinese
-- translation fall back to English) and English only, at several window sizes: every control is inside the window and tall / wide
-- enough for its text, nothing overlaps (controls, help text, "no network", attack text, north arrow, legend, bottom panel, hover box),
-- the layout is stable over frames, follows a resize / a font change, and failures fall back to the upstream code.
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

local FIX_PATH = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelMapWindow.lua"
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
    IGUI_SNT_Status_Ready = "Ready",
    IGUI_SNT_Status_Off = "Off",
    IGUI_SNT_Status_Empty = "Out of ammo",
    IGUI_SNT_Status_Wrong = "Wrong ammo",
    IGUI_SNT_Status_Reload = "Reloading",
    IGUI_SNT_Status_Limit = "Turret limit reached",
    IGUI_SNT_Status_NoOwner = "No owner - inactive",
    IGUI_SNT_Status_Low = "Low ammo",
    IGUI_SNS_Inside2 = "%1 inside",
    IGUI_SNS_WinColOwner = "Owner",
    IGUI_SNS_WinOn = "On",
    IGUI_SNS_WinOff = "Off",
    IGUI_SNS_WinAlarm = "ALARM",
    IGUI_SNS_WinClosed = "closed",
    IGUI_SNS_WinNone = "No network selected.",
    IGUI_SNS_WinClose = "Close",
    IGUI_SNS_WinCloseRing = "Close ring",
    IGUI_SNS_EdFit = "Fit",
    IGUI_SNS_EdLegLine = "line",
    IGUI_SNS_EdLegCut = "cut on purpose",
    IGUI_SNS_EdLegLong = "too long",
    IGUI_SNS_EdLegSel = "selected",
    IGUI_SNS_EdLegLoose = "loose post",
    IGUI_SNS_North = "N",
    IGUI_SNS_ViewGame = "View: Game",
    IGUI_SNS_ViewMap = "View: Map",
    IGUI_SNS_ViewTip = "Game view: drawn like the game (isometric, north is up-right). Map view: seen from above, north up. Your choice is remembered.",
    IGUI_SNS_SkLampHint = "Alarm lamp - right-click for its settings",
    IGUI_SNS_RoleOwner = "Owner",
    IGUI_SNS_RoleAdmin = "Network admin",
    IGUI_SNS_RoleMember = "Member",
    IGUI_SNS_WinMembers = "Members (%1)",
    IGUI_SNS_WinYourRole = "you: %1",
    IGUI_SNS_MapTitle = "Base map",
    IGUI_SNS_MapCenterMe = "Center on me",
    IGUI_SNS_MapEdit = "Edit lines",
    IGUI_SNS_MapShow = "Show in world",
    IGUI_SNS_MapHelp = "Wheel: zoom - drag: move - click: select a network or building - double-click: edit lines - right-click: menu",
    IGUI_SNS_MapAlarmVia = "ALARM via %1",
    IGUI_SNS_MapAlarmLine = "ALARM (line %1)",
    IGUI_SNS_MapInfo = "posts %1  lamps %2",
    IGUI_SNS_MapDist = "%1: %2 tiles %3",
    IGUI_SNS_MapYou = "you",
    IGUI_SNS_MapLegCrossed = "crossed line",
    IGUI_SNS_MapLegBridge = "bridge",
    IGUI_SNS_MapLegLampAlarm = "lamp: alarm",
    IGUI_SNS_MapLegLampVia = "lamp: via bridge",
    IGUI_SNS_MapTiles = "tiles",
    IGUI_SNS_MapPick = "Click a network or a building to select it",
    IGUI_SNT_Status_NoWeapon = "No weapon",
    IGUI_SNT_Status_BadWeapon = "Weapon not supported",
    IGUI_SNT_Status_Vanilla = "Vanilla weapon: use a Sentinel Turret",
    IGUI_SNT_Status_Missing = "Weapon missing (mod not loaded)",
    IGUI_SNS_WinAlarmBar = "ALARM",
    IGUI_SNT_MineOk = "OK",
    IGUI_SNS_MapBuildOn = "Buildings: On",
    IGUI_SNS_MapBuildOff = "Buildings: Off",
    IGUI_SNS_MapLegFence = "Fence",
    IGUI_SNS_MapLegGate = "Gate",
    IGUI_SNS_MapLegTurret = "Turret",
    IGUI_SNS_MapGateOpen = "Open gate",
    IGUI_SNS_MapGateClose = "Close gate",
    IGUI_SNS_MapLayers = "Layers",
    IGUI_SNS_MapLayerOn = "%1: shown",
    IGUI_SNS_MapLayerOff = "%1: hidden",
    IGUI_SNS_MapKindFence = "Fence",
    IGUI_SNS_MapKindGate = "Gate",
    IGUI_SNS_MapKindSlide = "Sliding gate",
    IGUI_SNS_MapKindTower = "Watchtower",
    IGUI_SNS_MapKindTurret = "Turret",
    IGUI_SNS_MapKindBar = "Spike barricade",
    IGUI_SNS_MapRangeOn = "Range: On",
    IGUI_SNS_MapRangeOff = "Range: Off",
    IGUI_SNS_MapDamaged = "Damaged (%1)",
    IGUI_SNS_MapDamagedNone = "Nothing damaged",
    IGUI_SNS_MapDamagedRow = "%1 at %2, %3 - condition %4 of 100",
    IGUI_SNS_MapAttack = "Under attack: %1",
    IGUI_SNS_MapLegAttack = "under attack",
    IGUI_SNS_MapTipOwner = "Owner: %1",
    IGUI_SNS_MapTipOpen = "Open",
    IGUI_SNS_MapTipClosed = "Closed",
    IGUI_SNS_MapTipAmmo = "Ammo: %1 / %2",
    IGUI_SNS_MapTipAmmoN = "Ammo: %1",
    IGUI_SNS_MapTipAmmoU = "Ammo: unlimited",
    IGUI_SNS_MapTipRange = "Range: %1 tiles",
    IGUI_SNS_MapTipOnTower = "On a watchtower",
    IGUI_SNS_MapTipHit = "Under attack!",
    IGUI_SNS_MapTipCond = "Condition",
    IGUI_SNS_MapTurretOn = "Turn turret on",
    IGUI_SNS_MapTurretOff = "Turn turret off",
    IGUI_SNT_MineRename = "Rename",
    IGUI_SNS_MapProblems = "Problems (%1)",
    IGUI_SNS_MapProbNone = "No problems",
    IGUI_SNS_MapProbRow = "%1 at %2, %3: %4",
    IGUI_SNS_MapProbAttack = "under attack",
    IGUI_SNS_MapProbEmpty = "out of ammo",
    IGUI_SNS_MapProbLow = "low on ammo",
    IGUI_SNS_MapProbOff = "turned off",
    IGUI_SNS_MapProbCond = "condition %1 of 100",
    IGUI_SNS_MapTipTurretOn = "Turret on it: %1",
    IGUI_SNS_MapTipTowerName = "On watchtower \"%1\"",
    IGUI_SNS_MapTipNoTurret = "No turret on it",
    IGUI_SNS_MapCondOf = "Condition %1/100",
}
local MIX = {}
for k, v in pairs(EN) do MIX[k] = v end
do
    local f = io.open(CN_PATH, "r")
    assertTrue(f ~= nil, "Chinese translation file readable from the repository root")
    local overridden = 0
    for line in f:lines() do
        local k, v = line:match('^%s*"([%w_]+)"%s*:%s*"(.*)"%s*,?%s*$')
        if k and v and (EN[k] ~= nil or k == "IGUI_MZT_SNT_NoLineStart") then
            MIX[k] = (v:gsub("\\(.)", function(c) if c == "n" then return "\n" end return c end))
            overridden = overridden + 1
        end
    end
    f:close()
    assertTrue(overridden >= 40, "most of the map's keys have a Chinese translation (" .. overridden .. ")")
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
local function overlap(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- ---- game data mocks ---------------------------------------------------------
local ADMIN = false
local D = {}
local function resetData()
    D = { alarm = nil, attack = 0, selId = nil, selb = nil, selB = nil, hover = nil, lamp = false, mouse = nil, nets = true, view = "iso",
          mapRange = false, mapBuild = true, mark = nil }
end
resetData()
local function mkNet(id, name, owner, nPosts, ox, oy)
    local posts, links = {}, {}
    for i = 1, nPosts do posts[i] = { ox + i * 6, oy + (i % 3) * 5, 0 } end
    for i = 1, nPosts - 1 do links[#links + 1] = { i, i + 1 } end
    links[#links + 1] = { 1, nPosts }
    links[1].broken = true
    return {
        id = id, nm = name, lbl = name, o = owner, r = owner == "me" and "o" or "m", off = false, posts = posts, links = links,
        lamps = { { ox + 10, oy + 5, 0, 1, 1 }, { ox + 20, oy + 10, 0, 1, 1 } }, br = { { id + 1 } }, mb = { 1, 2, 3 },
    }
end
local NETS = {
    mkNet(1, "Junkyard Sentinel North Perimeter Defence", "me", 8, 10000, 10000),
    mkNet(2, "East gate", "someone", 4, 10080, 10010),
    mkNet(3, "Farm", "me", 5, 10020, 10090),
}
local player = {
    getX = function() return 10003 end, getY = function() return 10004 end, getUsername = function() return "me" end,
    getForwardDirection = function() return { getX = function() return 1 end, getY = function() return 0 end } end,
}
function getSpecificPlayer() return player end
SNT = { isAdmin = function() return ADMIN end }
SNS = {
    ROLE_KEYS = { m = "IGUI_SNS_RoleMember" }, MAX_POSTS = 12,
    label = function(id, nm) return nm or ("Net " .. id) end,
    key = function(x, y, z) return x .. "," .. y .. "," .. z end,
    dist = function(x1, y1, x2, y2) return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) end,
}
local TOWER = { 10040, 10040, 0, "x", 35, "SomeOwnerWithALongName", true, "Watchtower Alpha Bravo Charlie North Wall Extra" }
local TURRET = { 10040, 10040, 0, "low", "Turret Name Number One Long", "SomeOwnerWithALongName", 120, 300, 25, "S", 40, true, false }
local Client = {
    getNets = function() return D.nets and NETS or {} end,
    can = function() return true end,
    viewMode = function() return D.view end,
    toggleView = function() end,
    project = function(x, y, mode)
        if mode == "map" then return x, y end
        return (x - y) * 0.7071, (x + y) * 0.7071 / 2
    end,
    northDir = function(mode)
        if mode == "map" then return 0, -1 end
        return 0.894, -0.447
    end,
    zedColor = function() return 0.9, 0.3, 0.2 end,
    zedsOf = function() return { { 10010, 10003, 1 }, { 10025, 10008, 0 } } end,
    alarmInfo = function(id) return (D.alarm and id == 1) and D.alarm or nil end,
    insideOf = function() return 0 end,
    MAP_NAME_SCALE = 6,
}
Client.bmap = { w = { TOWER }, t = { TURRET }, s = { { 10060, 10030, 0, "NR", 80, true, "me", false, 4, "Sliding Gate Number Seven North" } }, f = {}, b = {} }
SNS.Client = Client

local baseRendered, baseCounters
ISCollapsableWindow = {
    render = function(self) baseRendered = baseRendered + 1 end,
    prerender = function(self) end,
}
local function resetCounters() baseRendered = 0; baseCounters = { pre = 0, render = 0 } end
resetCounters()

-- ---- the upstream window (class SNSMapWindow) in the shape the patches see ----------
local function T(k, ...) return getText(k, ...) end
SEQ = 0
local function buildClass()
    local C = {}
    local STATUS_KEY = { ok = "IGUI_SNT_Status_Ready", low = "IGUI_SNT_Status_Low", empty = "IGUI_SNT_Status_Empty", off = "IGUI_SNT_Status_Off" }
    local TURRETC = { ok = { 0.4, 0.9, 0.5 }, low = { 1, 0.85, 0.3 }, empty = { 1, 0.35, 0.3 }, off = { 0.55, 0.55, 0.55 } }
    C.STATUS_KEY, C.TURRETC = STATUS_KEY, TURRETC
    local GREEN, YEL, RED = { 0.45, 0.9, 0.45 }, { 1, 0.8, 0.25 }, { 1, 0.35, 0.3 }
    function C.nameOrKind(h)
        if type(h.name) == "string" and h.name ~= "" then return T(h.kind) .. " \"" .. h.name .. "\"" end
        return T(h.kind)
    end
    function C.new(_, x, y, w, h)
        local o = setmetatable({ x = x, y = y, width = w, height = h, resizable = false, camX = 0, camY = 0, title = T("IGUI_SNS_MapTitle"), rects = {}, texts = {} }, {
            __index = function(t, k) local a = ALIAS[k]; if a then return rawget(t, a) end return C[k] end,
            __newindex = function(t, k, v) rawset(t, ALIAS[k] or k, v) end,
        })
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
    function C:minTitleBarWidth() return 3 * (fS + 2) + 10 + textW(self.title or "", "Small") end
    function C:setResizable(v) self.resizable = v end
    function C:getMouseX() return D.mouse and D.mouse[1] or -1000 end
    function C:getMouseY() return D.mouse and D.mouse[2] or -1000 end
    function C:drawRect(x, y, w, h, a) SEQ = SEQ + 1; self.rects[#self.rects + 1] = { x = x, y = y, w = w, h = h, a = a, clip = self.stencil, seq = SEQ } end
    function C:drawRectBorder() end
    function C:drawText(s, x, y, r, g, b, a, f)
        SEQ = SEQ + 1; self.texts[#self.texts + 1] = { s = s, x = x, y = y, f = f, w = textW(s, f), h = fh(f), clip = self.stencil, seq = SEQ }
    end
    function C:setStencilRect(x, y, w, h) self.stencil = { x = x, y = y, w = w, h = h } end
    function C:clearStencilRect() self.stencil = nil end
    local function addButton(self, x, y, w, label, fn)
        return mkCtl(x, y, w, 24, { title = label })
    end
    function C:createChildren()
        local th = self:titleBarHeight()
        local W, H = self:getWidth(), self:getHeight()
        self.cx, self.cy, self.cw, self.ch = 14, th + 40, W - 28, H - th - 40 - 84
        local bx = 14
        local function topButton(keys, arg)
            local wmax = 40
            for _, k in ipairs(keys) do wmax = math.max(wmax, textW(T(k, arg), "Small") + 18) end
            local b = addButton(self, bx, th + 8, wmax, T(keys[1], arg))
            bx = bx + wmax + 6
            return b
        end
        self.bFit = topButton({ "IGUI_SNS_EdFit" })
        self.bView = topButton({ "IGUI_SNS_ViewGame", "IGUI_SNS_ViewMap" })
        self.bMe = topButton({ "IGUI_SNS_MapCenterMe" })
        self.bBuild = topButton({ "IGUI_SNS_MapBuildOn", "IGUI_SNS_MapBuildOff" })
        self.bLayers = topButton({ "IGUI_SNS_MapLayers" })
        self.bRange = topButton({ "IGUI_SNS_MapRangeOff", "IGUI_SNS_MapRangeOn" })
        self.bDamaged = topButton({ "IGUI_SNS_MapProblems" }, 888)
        local py = self.cy + self.ch + 10
        self.panelY = py
        self.bEdit = addButton(self, W - 14 - 4 * 128, py + 30, 120, T("IGUI_SNS_MapEdit"))
        self.bShow = addButton(self, W - 14 - 3 * 128, py + 30, 120, T("IGUI_SNS_MapShow"))
        self.bMembers = addButton(self, W - 14 - 2 * 128, py + 30, 120, T("IGUI_SNS_WinMembers", 0))
        self.bClose = addButton(self, W - 14 - 128, py + 30, 120, T("IGUI_SNS_WinClose"))
        self.bBld = {}
        for i = 1, 3 do
            local b = addButton(self, W - 14 - (5 - i) * 128, py + 30, 120, "")
            b:setVisible(false)
            self.bBld[i] = b
        end
    end
    function C:viewMode() return D.view end
    function C:syncMode() end
    function C:toScreen(wx, wy)
        local u, v = Client.project(wx, wy, self:viewMode())
        return self.cx + self.cw / 2 + (u - self.camX) * self.scale, self.cy + self.ch / 2 + (v - self.camY) * self.scale
    end
    function C:inCanvas(x, y) return x >= self.cx and x <= self.cx + self.cw and y >= self.cy and y <= self.cy + self.ch end
    function C:fit()
        self.scale = 8
        local u, v = Client.project(10040, 10040, self:viewMode())
        self.camX, self.camY = u, v
    end
    function C:selected()
        if not D.selId then return nil end
        for _, n in ipairs(D.nets and NETS or {}) do if n.id == D.selId then return n end end
        return nil
    end
    function C:selectedBuilding()
        if not D.selb then return nil end
        self.selb = true
        return D.selB
    end
    function C:buildingOptions(h)
        local out = {}
        if h.sk == "g" or h.sk == "s" then
            out[#out + 1] = { T("IGUI_SNS_MapGateOpen"), function() end, true }
        end
        if h.turret then out[#out + 1] = { T("IGUI_SNS_MapTurretOff"), function() end, true } end
        if h.sk ~= "g" then out[#out + 1] = { T("IGUI_SNT_MineRename"), function() end, false } end
        out[#out + 1] = { T("IGUI_SNS_MapShow"), function() end, true }
        while #out > 3 do table.remove(out, 1) end
        return out
    end
    function C:updateBldButtons(h)
        local ops = h and self:buildingOptions(h) or {}
        self.bldOps = {}
        local first = 4 - #ops
        for i = 1, 3 do
            local b = self.bBld[i]
            local op = (i >= first) and ops[i - first + 1] or nil
            self.bldOps[i] = op
            b:setVisible(op ~= nil)
            if op then b:setTitle(op[1]); b:setEnable(op[3] == true) end
        end
    end
    function C:statusOf(n)
        local a = Client.alarmInfo(n.id)
        if a then
            if a.via then return T("IGUI_SNS_MapAlarmVia", a.vl or "?"), YEL, a end
            return T("IGUI_SNS_MapAlarmLine", a.ln), RED, a
        end
        if n.off then return T("IGUI_SNS_WinOff"), { 0.62, 0.62, 0.62 }, nil end
        return T("IGUI_SNS_WinOn"), GREEN, nil
    end
    function C:hitAt() if D.lamp then return { lamp = SNS.key(NETS[1].lamps[1][1], NETS[1].lamps[1][2], NETS[1].lamps[1][3]), net = NETS[1] } end return nil end
    function C:buildingAt() return D.hover end
    function C:problemList() local l = {}; for i = 1, D.problems or 3 do l[i] = i end; return l end
    function C:attackCount() return D.attack end
    function C:drawGrid() end
    function C:drawBuildings() end
    function C:drawSelection() end
    -- upstream's drawNames (the same logic): a name is left out when it would cover a rectangle of `used`
    local function overlaps(list, x, y, w, h)
        for _, r in ipairs(list) do
            if x < r[1] + r[3] and r[1] < x + w and y < r[2] + r[4] and r[2] < y + h then return true end
        end
        return false
    end
    function C:drawNames(used)
        self.nameRects = {}
        self.usedList = used
        local B = Client.bmap
        local tm = getTextManager()
        local fhh = tm:getFontHeight(UIFont.Small)
        local function label(txt, sx, sy)
            if type(txt) ~= "string" or txt == "" then return end
            local tw = tm:MeasureStringX(UIFont.Small, txt)
            local x, y = sx - tw / 2 - 3, sy + 10
            if x < self.cx or x + tw + 6 > self.cx + self.cw or y < self.cy or y + fhh + 2 > self.cy + self.ch then return end
            if overlaps(used, x, y, tw + 6, fhh + 2) then return end
            used[#used + 1] = { x, y, tw + 6, fhh + 2 }
            self.nameRects[#self.nameRects + 1] = { x = x, y = y, w = tw + 6, h = fhh + 2 }
            self:drawText(txt, x + 3, y + 1, 1, 0.92, 0.7, 1, UIFont.Small)
        end
        for _, w in ipairs(B.w or {}) do
            local sx, sy = self:toScreen(w[1] + 0.5, w[2] + 0.5)
            label(w[8], sx, sy + 4)
        end
        for _, g in ipairs(B.s or {}) do
            local sx, sy = self:toScreen(g[1] + 1.5 + 0.5, g[2] + 0.5)
            label(g[10], sx, sy)
        end
    end
    function C:prerender()
        baseCounters.pre = baseCounters.pre + 1
        ISCollapsableWindow.prerender(self)
        if self.panelY then
            self.upstreamPanelDrawn = (self.upstreamPanelDrawn or 0) + 1
        end
    end
    function C:render() baseCounters.render = baseCounters.render + 1 end
    function C:close() end
    function C:onFit() end
    return C
end

local function load()
    SNSMapWindow = buildClass()
    local M = dofile(FIX_PATH)
    return SNSMapWindow, M
end

local C, M = load()
assertEq(M.VERSION, "0.3.36", "map window fix version")
assertTrue(C._mztMapWindowApplied == true, "patch applied")
assertTrue(prints[1] == nil, "no error output while loading (" .. tostring(prints[1]) .. ")")
-- install is idempotent: the second run wraps nothing again
do
    local n, c, p, r = C.new, C.createChildren, C.prerender, C.render
    M.install(); dofile(FIX_PATH)
    assertTrue(C.new == n and C.createChildren == c and C.prerender == p and C.render == r, "install is idempotent")
end
-- a class missing upstream methods is left alone with one log line
do
    prints = {}
    SNSMapWindow = buildClass()
    SNSMapWindow.hitAt = nil
    dofile(FIX_PATH)
    assertTrue(SNSMapWindow._mztMapWindowApplied == nil, "an incompatible class is not patched")
    assertEq(#prints, 1, "one log line for an incompatible class")
    prints = {}
end
-- events registered once
do
    local boot, start = 0, 0
    Events = { OnGameBoot = { Add = function() boot = boot + 1 end }, OnGameStart = { Add = function() start = start + 1 end } }
    _G.MZTSentinelMapWindow = nil
    load()
    load()
    assertEq(boot, 1, "OnGameBoot registered once"); assertEq(start, 1, "OnGameStart registered once")
    Events = nil
end
C, M = load()

-- ---- scenario driver ---------------------------------------------------------
local function R(c) return { x = c:getX(), y = c:getY(), w = c:getWidth(), h = c:getHeight() } end
local function fmtR(r) return string.format("(%s,%s %sx%s)", tostring(r.x), tostring(r.y), tostring(r.w), tostring(r.h)) end
local function inside(r, W, H) return r.x >= 0 and r.y >= 0 and r.x + r.w <= W and r.y + r.h <= H end
local function contains(a, b) return b.x >= a.x and b.y >= a.y and b.x + b.w <= a.x + a.w and b.y + b.h <= a.y + a.h end
local function countPrints(pat)
    local n = 0
    for _, s in ipairs(prints) do if s:find(pat, 1, true) then n = n + 1 end end
    return n
end

local function setSel(o)
    D.selId = nil; D.selb = nil; D.selB = nil
    if o.net then D.selId = 1 end
    if o.bld then
        D.selb = true
        local kind = o.bld
        if kind == "tower" then
            D.selB = { sk = "w", kind = "IGUI_SNS_MapKindTower", e = TOWER, c = 35, o = "SomeOwnerWithALongName", hit = true, open = nil, tower = TOWER, turret = TURRET,
                       name = "Watchtower Alpha Bravo Charlie North Wall Extra" }
        elseif kind == "gate" then
            D.selB = { sk = "g", kind = "IGUI_SNS_MapKindGate", e = { 10050, 10050, 0 }, c = 88, o = "me", hit = false, open = true, side = "N" }
        else
            D.selB = { sk = "t", kind = "IGUI_SNS_MapKindTurret", e = TURRET, c = 22, o = "x", hit = false, turret = TURRET, name = "Tur" }
        end
    end
end

local function frame(fs, fm, ww, wh, o)
    o = o or {}
    setFont(fs, fm)
    ADMIN = o.admin or false
    resetData()
    setSel(o)
    D.nets = not o.nonets
    D.attack = o.attack or 0
    D.alarm = o.alarm
    D.lamp = o.lamp or false
    D.view = o.view or "iso"
    D.problems = o.problems
    D.mouse = nil
    D.hover = nil
    if o.hover then
        D.mouse = { 500, 400 }
        D.hover = {
            kind = "IGUI_SNS_MapKindTower", sk = "w", c = 35, o = "SomeOwnerWithALongName", hit = true, e = TOWER, tower = TOWER, turret = TURRET,
            name = "Watchtower Alpha Bravo Charlie North Wall Extra", open = true,
        }
    end
    if o.lamp then D.mouse = { 500, 400 } end
    resetCounters()
    local win = SNSMapWindow.new(SNSMapWindow, 0, 0, ww, wh)
    win:createChildren()
    win:setWidth(ww)
    win:setHeight(wh)
    for _ = 1, 4 do win:prerender() end
    return win
end

local function drawAll(win)
    win.rects, win.texts = {}, {}
    win:prerender()
    local pre = { rects = win.rects, texts = win.texts }
    win.rects, win.texts = {}, {}
    win:render()
    return pre
end

local TOP = { "bFit", "bView", "bMe", "bBuild", "bLayers", "bRange", "bDamaged" }
local BOTTOM = { "bEdit", "bShow", "bMembers", "bClose" }

local function check(win, pre, label, o)
    o = o or {}
    local W, H = win.width, win.height
    local L, m = win.mztL, win.mztM
    assertTrue(L ~= nil and m ~= nil, label .. ": the layout exists")
    local fs = m.fS
    assertTrue(win.resizable == true, label .. ": window resizable")
    assertEq(win.panelY, L.panelY, label .. ": panelY follows the layout")
    -- the window is as large as the layout needs when the screen allows it
    if L.minW <= screenW - 20 then assertTrue(W >= L.minW, label .. ": window wide enough (" .. W .. " vs " .. L.minW .. ")") end
    if L.minH <= screenH - 40 then assertTrue(H >= L.minH, label .. ": window tall enough (" .. H .. " vs " .. L.minH .. ")") end
    assertEq(win.minimumWidth, math.min(L.minW, screenW - 20), label .. ": minimum width")
    assertEq(win.minimumHeight, math.min(L.minH, screenH - 40), label .. ": minimum height")
    assertTrue(W <= screenW and H <= screenH, label .. ": window not larger than the screen")
    assertTrue(win.x >= 0 and win.y >= 0 and win.x + W <= screenW and win.y + H <= screenH, label .. ": window on the screen")

    -- controls
    local vis, rh = {}, m.rh
    local names = {}
    for _, k in ipairs(TOP) do names[#names + 1] = k end
    for _, k in ipairs(BOTTOM) do names[#names + 1] = k end
    for i = 1, 3 do names[#names + 1] = "bBld" .. i end
    for _, k in ipairs(names) do
        local c = win[k] or win.bBld[tonumber(k:match("bBld(%d)") or 0)]
        if c:isVisible() then
            local r = R(c)
            r.name = k
            vis[#vis + 1] = r
            assertTrue(inside(r, W, H), label .. ": " .. k .. " inside the window " .. fmtR(r))
            assertTrue(r.h >= fs + 8, label .. ": " .. k .. " tall enough " .. fmtR(r))
            assertTrue(r.w >= textW(c.title or "", "Small") + 12, label .. ": " .. k .. " wide enough for '" .. tostring(c.title) .. "' " .. fmtR(r))
            assertTrue(r.y + r.h <= H - rh, label .. ": " .. k .. " above the resize bar")
        end
    end
    for i = 1, #vis do
        for j = i + 1, #vis do
            assertTrue(not overlap(vis[i], vis[j]), label .. ": " .. vis[i].name .. " " .. fmtR(vis[i]) .. " overlaps " .. vis[j].name .. " " .. fmtR(vis[j]))
        end
    end
    -- the top buttons are as wide as the widest title they can show (it does not change while the view / range / buildings switch)
    local th = win:titleBarHeight()
    for _, k in ipairs(TOP) do
        local b = win[k]
        assertTrue(b:getY() >= th + 8, label .. ": " .. k .. " under the title bar")
        assertTrue(b:getY() + b:getHeight() + 8 <= L.cy, label .. ": " .. k .. " above the canvas")
    end

    -- canvas and panel
    local canvas = { x = L.cx, y = L.cy, w = L.cw, h = L.ch }
    local panel = { x = L.panelX, y = L.panelY, w = L.panelW, h = L.panelH }
    assertTrue(inside(canvas, W, H) and inside(panel, W, H), label .. ": canvas and panel inside the window")
    assertTrue(not overlap(canvas, panel), label .. ": canvas and panel do not overlap")
    assertTrue(panel.y + panel.h <= H - rh, label .. ": panel above the resize bar")
    assertEq(win.cx, L.cx, label .. ": cx"); assertEq(win.cy, L.cy, label .. ": cy")
    assertEq(win.cw, L.cw, label .. ": cw"); assertEq(win.ch, L.ch, label .. ": ch")
    if L.minH <= screenH - 40 then assertTrue(L.ch >= L.minCh, label .. ": canvas holds its fixed texts (" .. L.ch .. " vs " .. L.minCh .. ")") end
    for _, r in ipairs(vis) do
        if r.name:sub(1, 1) == "b" and (r.name == "bEdit" or r.name == "bShow" or r.name == "bMembers" or r.name == "bClose" or r.name:find("bBld", 1, true)) then
            assertTrue(contains(panel, r), label .. ": " .. r.name .. " inside the bottom panel " .. fmtR(r))
        else
            assertTrue(not overlap(r, canvas) and not overlap(r, panel), label .. ": " .. r.name .. " not on the canvas / panel")
        end
    end
    -- the upstream 64 px panel is not drawn in addition
    local upDrawn = 0
    for _, r in ipairs(pre.rects) do if r.h == 64 and r.w == W - 28 and r.y ~= L.panelY then upDrawn = upDrawn + 1 end end
    assertEq(upDrawn, 0, label .. ": no upstream panel box")
    local ownPanel = false
    for _, r in ipairs(pre.rects) do if r.x == panel.x and r.y == panel.y and r.w == panel.w and r.h == panel.h then ownPanel = true end end
    assertTrue(ownPanel, label .. ": own panel box drawn")
    assertEq(win.panelY, L.panelY, label .. ": panelY restored after the upstream prerender")

    -- texts
    local fixed = {}
    local function add(kind, t, rect)
        rect = rect or { x = t.x, y = t.y, w = t.w, h = t.h }
        rect.kind = kind
        rect.s = t.s
        fixed[#fixed + 1] = rect
    end
    local helpSet = {}
    for i, l in ipairs(L.helpLines) do helpSet[l] = i end
    local legendSet = {}
    for _, key in ipairs({ "IGUI_SNS_EdLegLine", "IGUI_SNS_MapLegCrossed", "IGUI_SNS_MapLegBridge", "IGUI_SNS_MapLegLampAlarm", "IGUI_SNS_MapLegLampVia",
                           "IGUI_SNS_MapYou", "IGUI_SNS_MapLegFence", "IGUI_SNS_MapLegGate", "IGUI_SNS_MapLegTurret", "IGUI_SNS_MapLegAttack" }) do
        legendSet[#legendSet + 1] = getText(key)
    end
    local seen = { help = 0, legend = 0, north = 0, none = 0, attack = 0, panel = 0 }
    local north = getText("IGUI_SNS_North")
    for _, t in ipairs(win.texts) do
        local r = { x = t.x, y = t.y, w = t.w, h = t.h }
        if helpSet[t.s] and t.clip then
            seen.help = seen.help + 1
            add("help", t)
            assertTrue(contains(canvas, r), label .. ": help line inside the canvas " .. fmtR(r))
            assertTrue(t.x + t.w <= L.compass.x - 2 or t.y + t.h <= L.compass.y or t.y >= L.compass.y + L.compass.h, label .. ": help line clear of the arrow")
        elseif t.s == north and t.f == "Small" and t.clip then
            seen.north = seen.north + 1
            assertTrue(contains(L.compass, r), label .. ": north letter inside its box " .. fmtR(r))
            add("north", t)
        elseif t.s == getText("IGUI_SNS_WinNone") and t.clip then
            seen.none = seen.none + 1
            add("none", t)
            assertTrue(contains(canvas, r), label .. ": 'no network' inside the canvas " .. fmtR(r))
            assertTrue(t.y >= L.helpBottom, label .. ": 'no network' under the help text")
        elseif t.s == getText("IGUI_SNS_MapAttack", o.attack or 0) and t.f == "Medium" then
            seen.attack = seen.attack + 1
            add("attack", t)
            assertTrue(contains(canvas, r), label .. ": attack text inside the canvas " .. fmtR(r))
        elseif t.y >= L.panelY and not t.clip then
            seen.panel = seen.panel + 1
            add("panel", t)
            assertTrue(contains(panel, r), label .. ": panel text '" .. t.s .. "' inside the panel " .. fmtR(r))
            for _, c in ipairs(vis) do
                assertTrue(not overlap(r, c), label .. ": panel text '" .. t.s .. "' " .. fmtR(r) .. " is on " .. c.name .. " " .. fmtR(c))
            end
        else
            for _, lg in ipairs(legendSet) do
                if t.s == lg and not t.clip then
                    seen.legend = seen.legend + 1
                    add("legend", t)
                    assertTrue(contains(canvas, r), label .. ": legend text '" .. t.s .. "' inside the canvas " .. fmtR(r))
                end
            end
        end
    end
    assertEq(seen.help, #L.helpLines, label .. ": all help lines drawn")
    assertEq(seen.north, 1, label .. ": north letter drawn once")
    assertEq(seen.legend, 10, label .. ": ten legend entries drawn")
    if o.nonets then assertEq(seen.none, 1, label .. ": 'no network' drawn") else assertEq(seen.none, 0, label .. ": 'no network' hidden") end
    if (o.attack or 0) > 0 then assertEq(seen.attack, 1, label .. ": attack text drawn") end
    assertTrue(seen.panel >= 1, label .. ": panel text drawn")
    assertTrue(#L.helpLines >= 1 and #L.helpLines <= 3, label .. ": help in one to three lines")
    -- legend marks
    local marks = {}
    for _, r in ipairs(win.rects) do
        if not r.clip and r.w == 20 and r.h == L.legend.thick then marks[#marks + 1] = { x = r.x, y = r.y, w = r.w, h = r.h, kind = "mark" } end
    end
    assertEq(#marks, 10, label .. ": ten legend marks")
    for _, mk in ipairs(marks) do
        assertTrue(contains(canvas, mk), label .. ": legend mark inside the canvas")
        fixed[#fixed + 1] = mk
    end
    -- compass: the arrow squares stay inside its box, the box inside the canvas
    assertTrue(contains(canvas, L.compass), label .. ": north arrow box inside the canvas " .. fmtR(L.compass))
    local ar = 0
    for _, r in ipairs(win.rects) do
        if r.clip and r.a == 0.95 and r.w <= 8 and r.h <= 8 then
            ar = ar + 1
            assertTrue(contains(L.compass, r), label .. ": arrow square inside the arrow box " .. fmtR(r))
        end
    end
    assertTrue(ar > 5, label .. ": arrow drawn")
    fixed[#fixed + 1] = { x = L.compass.x, y = L.compass.y, w = L.compass.w, h = L.compass.h, kind = "compass", s = "arrow" }
    for i = 1, #fixed do
        for j = i + 1, #fixed do
            local a, b = fixed[i], fixed[j]
            if not ((a.kind == "north" and b.kind == "compass") or (a.kind == "compass" and b.kind == "north")) then
                assertTrue(not overlap(a, b), label .. ": " .. a.kind .. " '" .. tostring(a.s) .. "' " .. fmtR(a) .. " overlaps " .. b.kind .. " '" .. tostring(b.s) .. "' " .. fmtR(b))
            end
        end
    end
    -- the building names keep off every fixed rectangle (upstream does that through `used`)
    for _, f in ipairs(fixed) do
        if f.kind ~= "panel" and f.kind ~= "mark" and f.kind ~= "north" and (f.kind ~= "attack" or (o.attack or 0) > 0 or true) then
            for _, nr in ipairs(win.nameRects or {}) do
                if f.kind ~= "attack" and f.kind ~= "none" then
                    assertTrue(not overlap(nr, f), label .. ": building name " .. fmtR(nr) .. " is on " .. f.kind .. " '" .. tostring(f.s) .. "' " .. fmtR(f))
                end
            end
        end
    end
    -- ... also on "no network" / attack, which are reserved even while they are not shown
    for _, nr in ipairs(win.nameRects or {}) do
        local rr = { x = L.cx + 8, y = L.noneY, w = math.max(m.noneW + 12, m.attackW), h = L.attackBottom - L.noneY }
        assertTrue(not overlap(nr, rr), label .. ": building name " .. fmtR(nr) .. " is on the reserved rows " .. fmtR(rr))
    end

    -- hover box
    if o.hover then
        local box
        for _, r in ipairs(win.rects) do if r.a == 0.92 and r.clip then box = r end end
        assertTrue(box ~= nil, label .. ": hover box drawn")
        assertTrue(contains(canvas, box), label .. ": hover box inside the canvas " .. fmtR(box))
        local ts = {}
        for _, t in ipairs(win.texts) do
            if t.clip and t.seq > box.seq and t.x >= box.x and t.x <= box.x + box.w and t.y >= box.y and t.y <= box.y + box.h then
                ts[#ts + 1] = { x = t.x, y = t.y, w = t.w, h = t.h, s = t.s }
                assertTrue(t.x + t.w <= box.x + box.w and t.y + t.h <= box.y + box.h, label .. ": hover text '" .. t.s .. "' inside its box " .. fmtR(t))
            end
        end
        assertTrue(#ts >= 6, label .. ": hover lines drawn (" .. #ts .. ")")
        for i = 1, #ts do
            for j = i + 1, #ts do
                assertTrue(not overlap(ts[i], ts[j]), label .. ": hover '" .. ts[i].s .. "' overlaps '" .. ts[j].s .. "'")
            end
        end
        -- condition bar: inside the box, right of its label
        local bars = 0
        for _, r in ipairs(win.rects) do
            if r.clip and r.seq > box.seq and r.a == 1 and r.h >= 9 and contains(box, r) and r.w > 10 then
                bars = bars + 1
                for _, t in ipairs(ts) do assertTrue(not overlap(r, t), label .. ": condition bar on hover text '" .. t.s .. "'") end
            end
        end
        if box.h + math.max(16, fs + 2) + 6 <= L.ch - 4 then assertTrue(bars >= 2, label .. ": condition bar drawn") else assertTrue(bars == 0 or bars >= 2, label .. ": condition bar whole") end
    end
    if o.lamp then
        local hint = getText("IGUI_SNS_SkLampHint")
        local found
        for _, t in ipairs(win.texts) do if t.s == hint then found = t end end
        assertTrue(found ~= nil, label .. ": lamp hint drawn")
        assertTrue(contains(canvas, { x = found.x, y = found.y, w = found.w, h = found.h }), label .. ": lamp hint inside the canvas")
    end
end

-- ---- scenario matrix -----------------------------------------------------------------
local LANGS = { { "cn+en", MIX }, { "en", EN } }
local SIZES = {
    { 14, 20, 1060, 780 }, { 16, 23, 1060, 780 }, { 26, 33, 1500, 1100 }, { 38, 45, 2517, 1852 },
    { 38, 45, 1900, 1040, 1920, 1080 }, { 38, 45, 1060, 780 }, { 26, 33, 1060, 780 }, { 16, 23, 1400, 900 }, { 14, 20, 760, 560 },
}
local STATES = {
    { name = "pick" },
    { name = "net", net = true, attack = 12 },
    { name = "net alarm", net = true, alarm = { via = true, vl = "North bridge with a very long name" }, attack = 3 },
    { name = "net alarm line", net = true, alarm = { ln = "12-13" }, lamp = true },
    { name = "tower", bld = "tower", attack = 99 },
    { name = "gate", bld = "gate" },
    { name = "turret", bld = "turret", hover = true },
    { name = "no nets", nonets = true },
    { name = "hover", hover = true, net = true },
    { name = "map view", view = "map", net = true, problems = 400 },
    { name = "admin", admin = true, net = true },
}
local frames = 0
local function matrix(tag)
    for _, lg in ipairs(LANGS) do
        setLang(lg[2])
        for _, sz in ipairs(SIZES) do
            screenW, screenH = sz[5] or 3840, sz[6] or 2019
            for _, st in ipairs(STATES) do
                local label = tag .. lg[1] .. " font " .. sz[1] .. " " .. sz[3] .. "x" .. sz[4] .. " " .. st.name
                local o = {}
                for k, v in pairs(st) do o[k] = v end
                local win = frame(sz[1], sz[2], sz[3], sz[4], o)
                local pre = drawAll(win)
                check(win, pre, label, o)
                -- stable over frames: nothing is recomputed, nothing moves
                local L, W, H = win.mztL, win.width, win.height
                for _ = 1, 3 do win:prerender() end
                assertTrue(win.mztL == L, label .. ": layout cached while nothing changes")
                assertEq(win.width, W, label .. ": window width stable")
                assertEq(win.height, H, label .. ": window height stable")
                drawAll(win)
                check(win, pre, label .. " (second frame)", o)
                frames = frames + 1
            end
        end
    end
    screenW, screenH = 3840, 2019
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
assertTrue(prints[1] == nil, "no error output in the worst case (" .. tostring(prints[1]) .. ")")

-- normal fonts: the default window of upstream is big enough, nothing grows
for _, sz in ipairs({ { 14, 20 }, { 16, 23 } }) do
    for _, lg in ipairs(LANGS) do
        setLang(lg[2])
        local win = frame(sz[1], sz[2], 980, 700, { net = true })
        assertEq(win.width, 980, "font " .. sz[1] .. " " .. lg[1] .. ": the default width is enough")
        assertEq(win.height, 700, "font " .. sz[1] .. " " .. lg[1] .. ": the default height is enough")
        assertEq(win.mztL.topRows, 1, "font " .. sz[1] .. " " .. lg[1] .. ": one toolbar row at the default size")
    end
end
setLang(MIX)

-- the window grows to what the layout needs and never past the screen
do
    local win = frame(16, 23, 500, 400, { net = true })
    assertTrue(win.width >= win.mztL.minW and win.height >= win.mztL.minH, "a too small window grows to the layout minimum")
    assertTrue(win.minimumWidth >= win.mztL.minW and win.minimumHeight >= win.mztL.minH, "the resize minimum follows the layout")
    screenW, screenH = 1366, 768
    prints = {}
    win = frame(38, 45, 1346, 728, { net = true, attack = 2 })
    assertEq(win.width, 1346, "a window already at the screen size is not pushed further")
    assertTrue(win.height <= screenH - 40 or win.height == 728, "window height stays on the screen")
    drawAll(win)
    assertTrue(prints[1] == nil, "a map that cannot fit still draws without errors (" .. tostring(prints[1]) .. ")")
    screenW, screenH = 3840, 2019
end

-- the first size grows with the font (upstream passes its 980 x 700 default)
do
    for _, fz in ipairs({ { 16, 23 }, { 26, 33 }, { 38, 45 } }) do
        setFont(fz[1], fz[2])
        local o = SNSMapWindow.new(SNSMapWindow, 100, 100, 980, 700)
        if fz[1] == 16 then
            assertEq(o.width, 980, "font 16: default width unchanged")
            assertEq(o.height, 700, "font 16: default height unchanged")
        else
            assertTrue(o.width > 980 and o.height > 700, "font " .. fz[1] .. ": the window opens bigger")
            assertTrue(o.width <= screenW - 20 and o.height <= screenH - 40, "font " .. fz[1] .. ": opens inside the screen")
        end
        assertTrue(o.resizable == true, "font " .. fz[1] .. ": resizable")
    end
end

-- font change and resize while the window is open
do
    setLang(MIX)
    local win = frame(16, 23, 1060, 780, { net = true, attack = 4 })
    drawAll(win)
    local L0 = win.mztL
    win:setWidth(1700); win:setHeight(1000)
    win:prerender()
    assertTrue(win.mztL ~= L0, "layout recomputed after a resize")
    assertTrue(win.mztL.cw > L0.cw and win.mztL.ch > L0.ch, "canvas follows the window")
    local pre = drawAll(win)
    check(win, pre, "after resize", { net = true, attack = 4 })
    setFont(26, 33)
    for _ = 1, 4 do win:prerender() end
    pre = drawAll(win)
    check(win, pre, "after font change", { net = true, attack = 4 })
    assertEq(win.mztM.ctlH, 34, "controls follow a font change")
    setFont(38, 45)
    for _ = 1, 4 do win:prerender() end
    pre = drawAll(win)
    check(win, pre, "after font change to 38", { net = true, attack = 4 })
    setFont(14, 20)
    for _ = 1, 4 do win:prerender() end
    pre = drawAll(win)
    check(win, pre, "after font change back", { net = true, attack = 4 })
    assertEq(win.mztM.ctlH, 24, "controls follow the font back down")
    -- selecting a building while the window is open changes the bottom buttons: the layout follows, nothing overlaps
    setSel({ bld = "tower" })
    for _ = 1, 3 do win:prerender() end
    pre = drawAll(win)
    check(win, pre, "after selecting a building", { bld = "tower", attack = 4 })
    setSel({ net = true })
    for _ = 1, 3 do win:prerender() end
    pre = drawAll(win)
    check(win, pre, "after selecting a network", { net = true, attack = 4 })
end

-- failures fall back to the upstream code, once, with a log line
local baseGetText = getText
local failKey = nil
function getText(k, ...)
    if k == failKey then error("no text " .. tostring(k)) end
    return baseGetText(k, ...)
end
do
    -- layout
    prints = {}
    load(); resetCounters(); setLang(MIX); setFont(16, 23); resetData()
    local win = SNSMapWindow.new(SNSMapWindow, 0, 0, 980, 700)
    win:createChildren()
    local up = {}
    local ref = buildClass()
    local rw = ref.new(ref, 0, 0, 980, 700)
    rw:createChildren()
    for _, k in ipairs({ "bFit", "bView", "bClose" }) do up[k] = R(rw[k]) end
    local upCy, upCh = rw.cy, rw.ch
    assertTrue(win.mztL ~= nil, "layout made at creation")
    win.bEdit.isVisible = function() error("boom") end
    win:setWidth(1200)
    win:prerender(); win:prerender()
    assertEq(countPrints("Map window layout fix disabled"), 1, "layout failure logged once")
    assertEq(win.mztL, nil, "no layout after a failure")
    assertEq(win.cy, upCy, "upstream canvas position restored"); assertEq(win.ch, upCh, "upstream canvas height restored")
    for k, r in pairs(up) do
        assertEq(win[k]:getX(), r.x, "upstream x of " .. k); assertEq(win[k]:getY(), r.y, "upstream y of " .. k)
        assertEq(win[k]:getWidth(), r.w, "upstream width of " .. k)
    end
    assertEq(win.resizable, false, "not resizable after a failure")
    win:render()
    assertEq(baseCounters.render, 1, "upstream render runs after a layout failure")
    assertEq(countPrints("drawing fix disabled"), 0, "no drawing failure after a layout failure")
    local w2 = SNSMapWindow.new(SNSMapWindow, 0, 0, 980, 700)
    assertEq(w2.resizable, false, "a window made after a failure is left as upstream")
    w2:createChildren(); w2:prerender(); w2:render()
    assertEq(w2.mztL, nil, "no layout on a later window after a failure")
    assertEq(countPrints("fix disabled"), 1, "still one log line")
    -- drawing
    prints = {}
    load(); resetCounters()
    win = frame(16, 23, 1060, 780, { net = true })
    failKey = "IGUI_SNS_MapPick"
    setSel({})
    win.stencil = nil
    win:render(); win:render()
    failKey = nil
    assertEq(countPrints("Map window drawing fix disabled"), 1, "drawing failure logged once")
    assertEq(baseCounters.render, 2, "upstream render runs after a drawing failure")
    assertEq(win.stencil, nil, "the stencil rectangle is cleared after a drawing failure")
    assertEq(win.mztL, nil, "layout dropped after a drawing failure")
    -- a failing player/data call in prerender falls back as well
    prints = {}
    load(); resetCounters()
    win = frame(16, 23, 1060, 780, { net = true })
    win.selected = function() error("selected") end
    win:prerender()
    assertEq(countPrints("Map window layout fix disabled"), 1, "prerender failure logged once")
    assertTrue(baseCounters.pre >= 1, "upstream prerender still runs")
    load(); resetCounters(); prints = {}
end
getText = baseGetText

-- source rules: no Chinese text in the Lua file, Kahlua has no bare next()
do
    local f = io.open(FIX_PATH, "r")
    local src = f:read("*a")
    f:close()
    assertTrue(not src:find("[\228-\233][\128-\191][\128-\191]"), "no Chinese text in MZTSentinelMapWindow.lua")
    assertTrue(not src:find("[^%w_%.:]next%("), "no bare next( in MZTSentinelMapWindow.lua")
    assertTrue(src:find('"0.3.36"', 1, true) ~= nil, "version constant")
    assertTrue(src:find("OnGameBoot", 1, true) ~= nil and src:find("OnGameStart", 1, true) ~= nil, "events registered")
    -- no shared upstream method is replaced: only these four are assigned on the class
    local assigned = {}
    for k in src:gmatch("P%.([%w_]+)%s*=%s*function") do assigned[#assigned + 1] = k end
    table.sort(assigned)
    assertEq(table.concat(assigned, ","), "createChildren,new,prerender,render", "the patch replaces exactly new / createChildren / prerender / render")
end

_G.next = origNext
print = realPrint
print("sentinel_map_window: OK (" .. frames .. " window states)")
