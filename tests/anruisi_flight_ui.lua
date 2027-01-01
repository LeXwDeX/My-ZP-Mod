-- MZTAnruisiFlightGuide and MZTAnruisiDashboard: nothing overlaps or leaves the window at any font size and screen; the author's
-- buttons keep working; the author's window survives a failure. arg[1]: folder with the real
-- FirstFlightGuide.lua and HUD.lua of the Workshop mod (optional, a model of the same shape is used without it).
local function check(ok, msg) if not ok then error("ASSERTION FAILED: " .. msg, 2) end end
local ROOT = "mods/MyZombieTweaks/common/media/lua/"

local Base = {}
Base.__index = Base
function Base:derive(name) local c = setmetatable({ Type = name }, self); self.__index = self; return c end
function Base:initialise() self.children = {} end
function Base:createChildren() end
function Base:instantiate() self.javaObject = {}; self:createChildren() end
function Base:addChild(c) if not c.javaObject then c:instantiate() end; table.insert(self.children, c) end
local screen = {}
function Base:addToUIManager() if not self.javaObject then self:instantiate() end; screen[#screen + 1] = self end
function Base:removeFromUIManager() screen = {} end
function Base:setVisible() end
function Base:setDisplayBackground() end
function Base:setX(v) self.x = v end
function Base:setY(v) self.y = v end
function Base:setWidth(v) self.width = v end
function Base:setHeight(v) self.height = v end
function Base:isMouseOver() return false end
function Base:getAbsoluteX() return 0 end
function Base:getAbsoluteY() return 0 end

local fS, fM, sw, sh, lang = 28, 36, 3840, 2019, "CN"
UIFont = { Small = "S", Medium = "M", Large = "L" }
local function fh(f) return f == "S" and fS or fM end
local function width(f, s)
    local w = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b < 0x80 then w = w + fh(f) * 0.52 elseif b >= 0xC0 then w = w + fh(f) end
    end
    return math.ceil(w)
end
function getTextManager()
    return { getFontHeight = function(_, f) return fh(f) end, MeasureStringX = function(_, f, s) return width(f, s) end }
end
function getCore() return { getScreenWidth = function() return sw end, getScreenHeight = function() return sh end } end

local TR = {}
for _, l in ipairs({ "CN", "CH", "EN" }) do
    TR[l] = {}
    for line in io.lines(ROOT .. "shared/Translate/" .. l .. "/IG_UI.json") do
        local k, v = line:match('^%s*"(IGUI_MZT_Heli[GD]%a+_[^"]+)": "(.*)",?%s*$')
        if k then TR[l][k] = v end
    end
end
local THEIRS = {
    CN = { Title = "安瑞斯直升机 · 飞行指南", OK = "明白了", Never = "不再提醒", Warn = "注意：离地 2 米内无法水平移动，先拉升再前进。" },
    EN = { Title = "ANRUIS SKY - FLIGHT GUIDE", OK = "Got it", Never = "Don't show this again",
        Warn = "Note: no horizontal movement below 2 m - climb first." },
}
THEIRS.CH = THEIRS.CN
function getTextOrNull(k)
    local short = k:match("^IGUI_AnruisGuide_(.*)$")
    if short then return THEIRS[lang][short] end
    return TR[lang][k]
end
function getText(k)
    local v = getTextOrNull(k)
    check(v or not k:find("HeliGuide", 1, true), lang .. " lacks " .. k)
    return v or k
end

local ops
local function box(kind) return function(_, x, y, w, h) if ops then table.insert(ops, { kind = kind, x = x, y = y, w = w, h = h }) end end end
Base.drawRect, Base.drawRectBorder, Base.drawTextureScaled = box("rect"), box("rect"), box("rect")
function Base:drawText(s, x, y, _, _, _, _, f) if ops then table.insert(ops, { kind = "text", s = s, x = x, y = y, w = width(f, s), h = fh(f) }) end end
function Base:drawTextCentre(s, x, y, r, g, b, a, f) self:drawText(s, x - width(f, s) / 2, y, r, g, b, a, f) end
NinePatchTexture = { getSharedTexture = function() return nil end }

ISPanel, ISButton, ISTickBox, ISTextEntryBox = nil, nil, nil, nil
ISUIElement = Base:derive("ISUIElement")
ISPanel = ISUIElement:derive("ISPanel")
function ISPanel:new(x, y, w, h) self.__index = self; return setmetatable({ x = x, y = y, width = w, height = h }, self) end
ISButton = ISPanel:derive("ISButton")
function ISButton:new(x, y, w, h, title, target, onclick)
    local o = ISPanel.new(self, x, y, w, h); o.title, o.target, o.onclick = title, target, onclick; return o
end
ISTickBox = ISPanel:derive("ISTickBox")
function ISTickBox:new(x, y, w, h) local o = ISPanel.new(self, x, y, w, h); o.boxSize = h; return o end
function ISTickBox:addOption(s) self.option = s end
function ISTickBox:setWidthToFit() self.width = self.boxSize + 10 + width("S", self.option) end
function ISTickBox:isSelected() return self.on == true end

local seat = true
local md, player, vehicle = {}, {}, {}
function vehicle.getScriptName() return "Base.AnruisSky" end
function vehicle.getDriver() return player end
function player.getVehicle() return seat and vehicle or nil end
function player.getModData() return md end
function getPlayer() return player end
local files = {}
function getFileReader(name) if not files[name] then return nil end; return { readLine = function() return files[name] end, close = function() end } end
function getFileWriter(name) return { write = function(_, s) files[name] = s end, close = function() end } end
function isServer() return false end
function isClient() return true end
function setGameSpeed() end
function getGameSpeed() return 1 end
local clock = 0
function getTimestampMs() clock = clock + 1000; return clock end
local ticks = {}
Events = setmetatable({}, { __index = function(_, name)
    return { Add = function(fn) if name == "OnTick" then ticks[#ticks + 1] = fn end end }
end })
local realPrint, prints = print, {}
print = function(s) prints[#prints + 1] = tostring(s) end
local realRequire = require
require = function(name) if name == "AnruisFlight/HeliIds" then return { is = function() return true end } end end

dofile(ROOT .. "client/MZTZamazonShop.lua")
ticks = {}

local real = arg and arg[1] and io.open(arg[1] .. "/FirstFlightGuide.lua")
if real then
    real:close()
    dofile(arg[1] .. "/FirstFlightGuide.lua")
else
    local Guide = ISPanel:derive("AnruisFlightGuide")
    function Guide:createChildren() self.theirs = true end
    function Guide:prerender() end
    function Guide:onOK()
        if self.neverBox:isSelected(1) then md.AnruisGuideNever = true end
        self:removeFromUIManager()
    end
    local shown
    Events.OnTick.Add(function()
        if not seat then shown = false; return end
        if shown or md.AnruisGuideNever then return end
        shown = true
        local p = Guide:new(0, 0, 580, 440)
        p:initialise()
        p:addToUIManager()
    end)
end
dofile(ROOT .. "client/MZTPanelRestyle.lua")
local wrapper = ISPanel.addToUIManager
dofile(ROOT .. "client/MZTPanelRestyle.lua")
dofile(ROOT .. "client/MZTAnruisiFlightGuide.lua")
local function newSession() dofile(ROOT .. "client/MZTAnruisiFlightGuide.lua") end
dofile(ROOT .. "client/MZTAnruisiDashboard.lua")
check(ISPanel.addToUIManager == wrapper, "loading twice does not wrap twice")
check(rawget(ISUIElement, "addToUIManager") == nil, "ISUIElement is left alone")

local function tick() for _, fn in ipairs(ticks) do fn() end end
local function open()
    screen, seat = {}, false
    tick()
    seat = true
    tick()
    return screen[1]
end

local function apart(a, b) return a.x + a.w <= b.x + 0.01 or b.x + b.w <= a.x + 0.01 or a.y + a.h <= b.y + 0.01 or b.y + b.h <= a.y + 0.01 end

for _, l in ipairs({ "CN", "CH", "EN" }) do
    for _, c in ipairs({ { 14, 18, 1280, 720 }, { 16, 22, 1920, 1080 }, { 28, 36, 3840, 2019 }, { 38, 46, 3840, 2019 }, { 38, 46, 1920, 1080 } }) do
        lang, fS, fM, sw, sh = l, c[1], c[2], c[3], c[4]
        newSession()
        local label = l .. " font " .. fS .. " screen " .. sw .. "x" .. sh .. ": "
        local w = open()
        check(w and w.mztGuide, label .. "new layout used " .. (prints[#prints] or ""))
        check(w.x >= 0 and w.y >= 0 and w.x + w.width <= sw and w.y + w.height <= sh, label .. "on the screen (" .. w.width .. "x" .. w.height .. ")")
        ops = {}
        w:prerender()
        local drawn = ops
        ops = nil
        local texts = {}
        for _, o in ipairs(drawn) do
            check(o.x >= 0 and o.y >= 0 and o.x + o.w <= w.width + 0.01 and o.y + o.h <= w.height + 0.01, label .. "inside: " .. (o.s or o.kind))
            if o.kind == "text" then texts[#texts + 1] = o end
        end
        for _, child in ipairs({ w.neverBox, w.okBtn }) do
            check(child.x + child.width <= w.width and child.y + child.height <= w.height, label .. "footer inside")
            texts[#texts + 1] = { s = child.Type, x = child.x, y = child.y, w = child.width, h = child.height }
        end
        for i = 1, #texts do
            for j = i + 1, #texts do check(apart(texts[i], texts[j]), label .. texts[i].s .. " / " .. texts[j].s) end
        end
        check(#texts >= 40, label .. "all texts drawn")
    end
end

-- one window per session, whatever the author's marks say; "don't show again" survives them and the session
newSession()
local w = open()
check(w, "shown on the first flight of a session")
check(open() == nil, "boarding again: no second window")
md.AnruisGuideVersion = nil
check(open() == nil, "mod data reset by the server copy: no second window")
newSession()
w = open()
w.okBtn.onclick(w.okBtn.target, w.okBtn)
check(#screen == 0 and not md.AnruisGuideNever, "the button closes the window")
check(open() == nil, "closed: not shown again in this session")
newSession()
w = open()
check(w, "shown again in the next session")
w.neverBox.on = true
w.okBtn.onclick(w.okBtn.target, w.okBtn)
check(md.AnruisGuideNever == true, "the author's own mark is still set")
md.AnruisGuideNever, md.AnruisGuideVersion = nil, nil
newSession()
check(open() == nil, "ticked: not shown again, even when the mod data is gone")
files = {}

-- the dashboard: the real HUD.lua when given, else a model with the same fields and handlers
seat = true
isKeyDown = function() return false end
Keyboard = { KEY_LSHIFT = 1, KEY_RSHIFT = 2 }
function getCell()
    local zs = {}
    for i = 1, 80 do zs[i] = { getX = function() return 900 + i * 2 end, getY = function() return 1100 - i * 2 end } end
    return { getZombieList = function() return { size = function() return #zs end, get = function(_, i) return zs[i + 1] end } end }
end
function player.getX() return 1000 end
function player.getY() return 1000 end
function ISButton:setTooltip(s) self.tooltip = s end
THEIRS.HUD = {
    CN = { SPD = "速度", ALT = "高度", HDG = "航向", ROTOR = "旋翼", FUEL = "燃油", ENGINE = "引擎", TAKEOFF = "起飞", AIRBORNE = "已起飞",
        START = "启动", LOCK = "锁门", AC = "空调", LIGHT = "灯光", AUTOPILOT = "自动驾驶", MODE_SLIDE = "滑动模式", GROUND = "地面", FLIGHT = "飞行", MODE = "模式", MODE_NORMAL = "普通模式",
        MODE_STRAFE = "平移模式", CONTACT = "不明物", CONTACT_UNIT = " 个", CONTACT_NONE = "不明物：无信号", HIGHALT = "高空 75 米", NORMALALT = "普通 17 米" },
    EN = {}, -- the fallbacks in the file
}
THEIRS.HUD.CH = THEIRS.HUD.CN
local guideText = getTextOrNull
function getTextOrNull(k)
    local short = k:match("^IGUI_AnruisHUD_(.*)$")
    if short then return THEIRS.HUD[lang][short] end
    return guideText(k)
end
local realHud = arg and arg[1] and io.open(arg[1] .. "/HUD.lua")
local makeHud
if realHud then
    realHud:close()
    dofile(arg[1] .. "/HUD.lua")
    makeHud = AnruisHUD.create
else
    local Panel = ISPanel:derive("AnruisHUD")
    for _, n in ipairs({ "onStart", "onLock", "onAC", "onLight", "onAutopilot", "onHideHud" }) do Panel[n] = function(self) self.clicked = n end end
    makeHud = function()
        local p = Panel:new(0, 0, 660, 158)
        p:initialise()
        p:addToUIManager()
        return p
    end
end
for _, l in ipairs({ "CN", "CH", "EN" }) do
    for _, c in ipairs({ { 14, 18, 1280, 720 }, { 16, 22, 1920, 1080 }, { 28, 36, 3840, 2019 }, { 38, 46, 3840, 2019 }, { 38, 46, 1920, 1080 } }) do
        for _, d in ipairs({ false, { speed = 122.4, alt = 175.96, hdg = 359, fuel = 16, rotor = 1, engine = 100, high = true, armed = true },
            { speed = 0, alt = 0, hdg = 0, fuel = 100, rotor = 0, engine = 20, hold = 2.96, armed = false, slide = true } }) do
            lang, fS, fM, sw, sh = l, c[1], c[2], c[3], c[4]
            local label = "dashboard " .. l .. " font " .. fS .. " screen " .. sw .. ": "
            local w = makeHud()
            check(w.mztDash, label .. "new layout used " .. (prints[#prints] or ""))
            check(w.x >= 0 and w.y >= 0 and w.x + w.width <= sw and w.y + w.height <= sh, label .. "on the screen (" .. w.width .. "x" .. w.height .. ")")
            w.data = d or nil
            ops = {}
            w:prerender()
            local drawn = ops
            ops = nil
            local things = { { s = "map", x = w.mztDash.mapX, y = w.mztDash.pad, w = w.mztDash.map, h = w.mztDash.map } }
            for _, o in ipairs(drawn) do
                check(o.x >= 0 and o.y >= 0 and o.x + o.w <= w.width + 0.01 and o.y + o.h <= w.height + 0.01, label .. "inside: " .. (o.s or o.kind))
                if o.kind == "text" then things[#things + 1] = o end
            end
            local dash = w.mztDash
            for row = d and d.armed and 3 or 4, 1, -1 do
                things[#things + 1] = { s = "bar " .. row, x = dash.barX, y = dash.rowsY + (row - 1) * dash.rowH, w = dash.barW, h = dash.rowH }
            end
            for _, n in ipairs({ "btnStart", "btnLock", "btnAC", "btnLight", "btnAuto", "btnHide", "mztHelp" }) do
                local b = w[n]
                check(width("S", b.label) <= b.width, label .. n .. " text fits")
                things[#things + 1] = { s = n, x = b.x, y = b.y, w = b.width, h = b.height }
            end
            for i = 1, #things do
                for j = i + 1, #things do check(apart(things[i], things[j]), label .. things[i].s .. " / " .. things[j].s) end
            end
            check(#w.mztDots == 60, label .. "dots limited")
            if not realHud then
                w.btnLock.onclick(w.btnLock.target, w.btnLock)
                check(w.clicked == "onLock", label .. "button reaches the author's handler")
            end
        end
    end
end
-- other panels pass through; a failure leaves the author's window
local other = ISPanel:new(0, 0, 10, 10)
other:initialise()
other:addToUIManager()
check(other.mztGuide == nil and other.width == 10, "other panels are not touched")
local kit = MZTShop.kit
MZTShop.kit = nil
newSession()
w = open()
check(w and not w.mztGuide and w.width ~= 0 and rawget(w, "prerender") == nil, "failure keeps the author's window")
check(prints[#prints]:find("keeps its own layout", 1, true), "failure is logged")
check(not makeHud().mztDash, "failure keeps the author's dashboard")
MZTShop.kit = kit

print, require = realPrint, realRequire
print("anruisi_flight_ui: OK (" .. (real and "real" or "model of") .. " FirstFlightGuide.lua, " .. (realHud and "real" or "model of") .. " HUD.lua)")
