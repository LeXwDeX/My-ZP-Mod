-- Regression tests for MZTSentinelTurretsFix (Junkyard Sentinel window resize / build tab fixes).
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).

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

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelTurretsFix.lua"

local now = 0
function getTimestampMs() return now end
UIFont = { Small = "Small", Medium = "Medium" }
function getTextManager()
    return {
        getFontHeight = function(_, f) return f == "Medium" and 20 or 14 end,
        MeasureStringX = function(_, _, s) return #s * 10 end,
    }
end
local screenW, screenH = 3840, 2019
function getCore() return { getScreenWidth = function() return screenW end, getScreenHeight = function() return screenH end } end
function getText(k) if k == "IGUI_MZT_SNT_NoLineStart" then return ")" end return k end
function getTexture() return nil end
function getSpecificPlayer() return {} end
ISPanel = { render = function() end, prerender = function() end }
Events = nil

local checks = 0
local B = {
    RECIPES = {}, CAT_LABEL = {},
    check = function() checks = checks + 1; return { ok = true } end,
    childrenOf = function() return {} end,
    recipeName = function(r) return r.id end,
}
for i = 1, 10 do B.RECIPES[i] = { id = "r" .. i, cat = "c" } end

local origDrawCalls = 0
local P = {
    drawRow = function() origDrawCalls = origDrawCalls + 1 end,
    render = function() end,
    prerender = function() end,
}
SNT = { Build = B, BuildUI = {} }
SNT.BuildUI.newPanel = function()
    SNT.BuildUI.Panel = P
    return { list = {} }
end

local closes = 0
SNSNetWindow = {}
function SNSNetWindow.new(_, x, y)
    local o = { x = x, y = y, width = 1060, height = 780, resizable = false }
    function o:setWidth(v) self.width = v end
    function o:setHeight(v) self.height = v end
    function o:getX() return self.x end
    function o:getY() return self.y end
    function o:setX(v) self.x = v end
    function o:setY(v) self.y = v end
    return o
end
function SNSNetWindow.prerender() end
function SNSNetWindow.close() closes = closes + 1 end

local M = dofile(path)
assertTrue(M and M.VERSION, "module returned")

-- wrap: spaces and unspaced (CJK-like, high bytes) text
local lines = M.wrap("Small", "aaa bbb ccc", 45)
assertEq(#lines, 3, "ascii words wrap")
local cjk = string.rep("\228", 20)
lines = M.wrap("Small", cjk, 55)
assertTrue(#lines >= 4, "unspaced text is broken into several lines")
for _, ln in ipairs(lines) do assertTrue(#ln * 10 <= 55, "line fits") end
lines = M.wrap("Small", "ab)cd", 20)
for _, ln in ipairs(lines) do assertTrue(ln:sub(1, 1) ~= ")", "closing punctuation never starts a line") end
assertEq(M.wrap("Small", "x y", 100), M.wrap("Small", "x y", 100), "wrap result cached")
assertEq(M.fit("Small", "abcdefghij", 1000), "abcdefghij", "fit keeps short text")
assertTrue(#M.fit("Small", "abcdefghij", 55) * 10 <= 55 + 10, "fit cuts long text")

-- newPanel wrapper patches the class and the list row callback
local panel = SNT.BuildUI.newPanel()
assertTrue(P.drawRow ~= nil and panel.list.doDrawItem == P.drawRow, "row callback replaced")

-- row checks are budgeted: 10 rows in one frame run at most 2 B.check
local list = {
    items = {}, selected = 0,
    getWidth = function() return 300 end, getHeight = function() return 600 end, getYScroll = function() return 0 end,
    drawRect = function() end, drawRectBorder = function() end, drawText = function() end, drawTextureScaled = function() end,
}
local pnl = { width = 1000, height = 700, refresh = function() end, drawRect = function() end, drawRectBorder = function() end }
P.prerender(pnl)
checks = 0
local y = 0
for i = 1, 10 do
    local item = { item = B.RECIPES[i], text = "r" }
    list.items[i] = item
    y = P.drawRow(list, y, item, false)
end
assertEq(checks, 2, "B.check budget per frame")
assertTrue(y >= 10 * 56, "row height is at least 56")
-- cached entries do not run again within the TTL
local before = checks
P.prerender(pnl)
for i = 1, 2 do P.drawRow(list, 0, list.items[i], false) end
assertEq(checks, before, "cached rows do not re-check within TTL")
now = now + 2000
P.prerender(pnl)
for i = 1, 10 do P.drawRow(list, 0, list.items[i], false) end
assertEq(checks, before + 2, "expired rows re-check, still budgeted")

-- off-screen rows are not checked
now = now + 5000
P.prerender(pnl)
local far = { item = { id = "far" }, text = "x" }
checks = 0
P.drawRow(list, 100000, far, false)
assertEq(checks, 0, "off-screen row skipped")

-- window: resizable, min = created size, panels follow, last size kept
local w = SNSNetWindow.new(SNSNetWindow, 100, 100)
assertEq(w.resizable, true, "window resizable")
assertEq(w.minimumWidth, 1060, "min width")
assertEq(w.minimumHeight, 780, "min height")
local function mkPanel(y)
    local p = { w = 1040, h = 650, y = y }
    function p:getWidth() return self.w end
    function p:getHeight() return self.h end
    function p:setWidth(v) self.w = v end
    function p:setHeight(v) self.h = v end
    function p:getY() return self.y end
    function p:getX() return 10 end
    return p
end
w.buildPanel = mkPanel(60)
w.bClose = mkPanel(0)
function w.bClose:getX() return self.x or 0 end
function w.bClose:setX(v) self.x = v end
function w.bClose:setY(v) self.y = v end
w:setWidth(1500); w:setHeight(1000)
SNSNetWindow.prerender(w)
assertEq(w.buildPanel.w, 1480, "panel width follows window")
assertEq(w.buildPanel.h, 1000 - 60 - 54, "panel height follows window")
assertEq(w.bClose.x, 1400, "close button x")
assertEq(w.bClose.y, 962, "close button y")
SNSNetWindow.close(w)
assertEq(closes, 1, "original close called")
local w2 = SNSNetWindow.new(SNSNetWindow, 100, 100)
assertEq(w2.width, 1500, "last width restored")
assertEq(w2.height, 1000, "last height restored")

_G.next = origNext
print("MZTSentinelTurretsFix tests passed")
