-- Regression: the VHS control panel is a stock ISCollapsableWindow (draggable title bar) with one tab per play
-- category, a tape list filtered by the active tab, and an auto-pause checkbox bound to VHSQueue.autoPause.
_G.next = nil
local function eq(a, b, m) if a ~= b then error("ASSERTION FAILED: " .. m .. " expected=" .. tostring(b) .. " actual=" .. tostring(a)) end end
local function ok(c, m) if not c then error("ASSERTION FAILED: " .. m) end end

local ROOT = "mods/MyZombieTweaks/common/media/lua/"
print = function() end
function require() end

-- ---- minimal stock-UI stand-ins (same derive/new/metatable conventions as the game classes)
local function class(base)
    local c = {}
    c.__index = c
    if base then setmetatable(c, { __index = base }) end
    function c:derive() return class(self) end
    return c
end
UIFont = { Small = "Small" }
function getTextManager()
    return { getFontHeight = function() return 14 end, MeasureStringX = function(_, _, text) return #text * 6 end }
end
function getCore() return { getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end } end
local now = 0
function getTimestampMs() now = now + 1000; return now end

local function element(self, x, y, w, h)
    local o = { x = x, y = y, width = w, height = h, children = {}, visible = true }
    setmetatable(o, self)
    self.__index = self
    return o
end
ISPanel = class()
function ISPanel:new(x, y, w, h) return element(self, x, y, w, h) end
function ISPanel:initialise() end
function ISPanel:instantiate()
    self.javaAnchors = { right = self.anchorRight, bottom = self.anchorBottom }
end
function ISPanel:noBackground() return self end
function ISPanel:setVisible(v) self.visible = v end
function ISPanel:setY(y) self.y = y end
function ISPanel:addChild(c) self.children[#self.children + 1] = c; c.parent = self end
function ISPanel:removeChild(c) for i, v in ipairs(self.children) do if v == c then table.remove(self.children, i) end end end
function ISPanel:createChildren() end
function ISPanel:addToUIManager()
    if not self.javaObject then self.javaObject = true; self:createChildren() end
    self.added = true
end
function ISPanel:removeFromUIManager() self.added = false end
function ISPanel:bringToTop() end

ISButton = class(ISPanel)
function ISButton:new(x, y, w, h, title, target, onclick)
    local o = element(self, x, y, w, h)
    o.title, o.target, o.onclick = title, target, onclick
    return o
end

ISCollapsableWindow = class(ISPanel)
function ISCollapsableWindow:new(x, y, w, h) local o = element(self, x, y, w, h); o.isCollapsed = false; return o end
function ISCollapsableWindow:createChildren() self.stockChildren = true end
function ISCollapsableWindow:titleBarHeight() return 16 end
function ISCollapsableWindow:resizeWidgetHeight() return 10 end
function ISCollapsableWindow:prerender() self.prerendered = true end
function ISCollapsableWindow:render() end
function ISCollapsableWindow:drawText(text) self.drawn = text end
function ISCollapsableWindow:close() self:setVisible(false) end

ISTabPanel = class(ISPanel)
function ISTabPanel:new(x, y, w, h) local o = element(self, x, y, w, h); o.viewList = {}; return o end
function ISTabPanel:setEqualTabWidth() end
function ISTabPanel:addView(name, view)
    self.viewList[#self.viewList + 1] = { name = name, id = #self.viewList + 1, view = view }
    if #self.viewList == 1 then self.activeView = self.viewList[1] end
end
function ISTabPanel:activateViewById(id)
    self.activeView = self.viewList[id]
    if self.onActivateView and self.target then self.onActivateView(self.target, self) end
end
function ISTabPanel:getActiveViewIndex() return self.activeView and self.activeView.id or nil end

ISTickBox = class(ISPanel)
function ISTickBox:new(x, y, w, h, name, target, method)
    local o = element(self, x, y, w, h)
    o.options, o.selected, o.target, o.method = {}, {}, target, method
    return o
end
function ISTickBox:addOption(name) self.options[#self.options + 1] = name end
function ISTickBox:setWidthToFit() end
function ISTickBox:setSelected(i, v) self.selected[i] = v end
function ISTickBox:isSelected(i) return self.selected[i] == true end
function ISTickBox:click() self.selected[1] = not self.selected[1]; self.method(self.target, 1, self.selected[1]) end

ISScrollingListBox = class(ISPanel)
function ISScrollingListBox:instantiate()
    self.javaAnchors = { right = self.anchorRight, bottom = self.anchorBottom }
end
function ISScrollingListBox:new(x, y, w, h) local o = element(self, x, y, w, h); o.items = {}; o.scroll = 0; return o end
function ISScrollingListBox:setFont() end
function ISScrollingListBox:clear() self.items = {} end
function ISScrollingListBox:addItem(text, item, tooltip) self.items[#self.items + 1] = { text = text, item = item, tooltip = tooltip } end
function ISScrollingListBox:getYScroll() return self.scroll end
function ISScrollingListBox:setYScroll(v) self.scroll = v end

-- ---- game data
_G.getText = function(key) return key end
dofile(ROOT .. "shared/VHSQueueShared.lua")
local S = VHSQueueShared

local function tape(id, codes)
    local media = { getLineCount = function() return 1 end, getLine = function() return { getCodes = function() return codes end } end }
    return { getID = function() return id end, getName = function() return "Tape" .. id end,
        getRecordedMediaIndex = function() return id end, getMediaData = function() return media end }
end
local tapes = { tape(1, "BOR-10"), tape(2, "ELC+10,MEC+5"), tape(3, "CRP+10"), tape(4, "RCP=Thing") }
local watched = {}
S.isVHS = function() return true end
S.linkedStorage = function() return {} end
S.containerOf = function() return {} end
S.inventoryItems = function() return tapes end
S.playerFinishedVHS = function(_, item) return watched[item:getID()] == true end

local startedWith, stopped, autoPauseSet
VHSQueue = {
    autoPause = false, queue = {}, history = {}, queueCategory = nil,
    isActive = function() return VHSQueue.active == true end,
    isPaused = function() return VHSQueue.paused == true end,
    start = function(category) startedWith = category end,
    stop = function() stopped = true end,
    previous = function() VHSQueue.prevCalled = true end,
    next = function() VHSQueue.nextCalled = true end,
    pause = function() VHSQueue.paused = true end,
    resume = function() VHSQueue.paused = false end,
    setAutoPause = function(v) autoPauseSet = v; VHSQueue.autoPause = v end,
}

dofile(ROOT .. "client/VHSQueue/VHSQueueControlPanel.lua")

ok(VHSQueueControlPanel.new ~= nil and VHSQueueTapeList ~= nil, "panel classes defined")
local w = VHSQueueControlPanel:new({}, { name = "p" })
ok(getmetatable(w) == VHSQueueControlPanel, "panel instance")
ok(VHSQueueControlPanel.createChildren ~= nil, "createChildren defined")
-- derives from the stock window, so the title bar drag/collapse/resize come from the game
local base = getmetatable(VHSQueueControlPanel).__index
ok(base == ISCollapsableWindow, "panel derives from ISCollapsableWindow")
ok(w.stockChildren, "stock window children (title bar, close, resize) are built")
ok(w.added and w.visible, "shown in the UI manager")

local function tabNames()
    local names = {}
    for _, v in ipairs(w.tabs.viewList) do names[#names + 1] = v.name end
    return table.concat(names, "|")
end
local function listTexts()
    local out = {}
    for _, it in ipairs(w.list.items) do out[#out + 1] = it.text end
    return table.concat(out, "\n")
end

w:refresh(true)
eq(tabNames(), "All|Entertainment|All skills|Recipes|Electricity|Mechanics|Carpentry", "tabs: all, entertainment, all skills, recipes, then each skill present")
eq(#w.list.items, 4, "all tab lists every tape")
ok(not listTexts():find("IGUI_"), "no translation key leaks into the list")

w.tabs:activateViewById(5)
eq(w.category, "skill:ELC", "activating a tab switches the category")
w:refresh(true)
eq(#w.list.items, 1, "electricity tab shows the electricity tape")
w.tabs:activateViewById(6)
w:refresh(true)
eq(#w.list.items, 1, "the same multi-skill tape also appears under mechanics")
w.tabs:activateViewById(2)
w:refresh(true)
eq(#w.list.items, 1, "entertainment tab")
w.tabs:activateViewById(4)
w:refresh(true)
eq(#w.list.items, 1, "recipe tab")

-- watched tapes stay listed (dimmed); a running category with no tapes keeps a placeholder row
watched[4] = true
w.tabs:activateViewById(4)
w:refresh(true)
eq(#w.list.items, 1, "watched tape still listed")
ok(w.list.items[1].item.watched, "watched tape flagged so it is drawn dim")
watched[4] = nil
VHSQueue.queueCategory = "skill:FIS"
w:refresh(true)
eq(w.category, "skill:FIS", "running category gets a tab even without tapes")
ok(w.list.items[1] and w.list.items[1].item.dim, "placeholder row when nothing matches")
VHSQueue.queueCategory = nil
w.seenQueueCategory = nil
w:refresh(true)
-- play button starts the active tab's category
w.tabs:activateViewById(5)
w.startButton.onclick(w.startButton.target)
eq(startedWith, "skill:ELC", "Play starts the active category")

-- checkbox <-> VHSQueue.autoPause
ok(not w.tick:isSelected(1), "checkbox mirrors VHSQueue.autoPause")
w.tick:click()
eq(autoPauseSet, true, "ticking the box enables auto-pause")
VHSQueue.autoPause = false
w:refresh(true)
ok(not w.tick:isSelected(1), "box follows the queue state when it changes elsewhere")

-- pause button toggles and relabels
w.pauseButton.onclick(w.pauseButton.target)
ok(VHSQueue.paused, "pause button pauses")
VHSQueue.active = true
w:refresh(true)
eq(w.pauseButton.title, "Resume", "button reads Resume while paused")
w.stopButton.onclick(w.stopButton.target)
ok(stopped, "stop button")

-- a running batch from another category jumps to its tab and shows why it is held
VHSQueue.queueCategory = "skill:MEC"
VHSQueue.remoteState = { currentName = "Tape2", index = 1, total = 1, pauseReason = "noBonus" }
_G.isClient = function() return true end
w:refresh(true)
eq(w.category, "skill:MEC", "panel follows the running batch's category")
ok(w.statusText:find("no book bonus", 1, true), "status explains the no-bonus hold")

-- anchors must be set before instantiate(): the Java element copies them once, so a later change would not resize
ok(w.list.javaAnchors and w.list.javaAnchors.right and w.list.javaAnchors.bottom, "list anchors reach the Java element")
ok(w.tabs.javaAnchors and w.tabs.javaAnchors.right, "tab strip anchor reaches the Java element")

-- multiplayer: the playing tape is in the VCR, so the panel adds a row for it from the server state
VHSQueue.active, VHSQueue.paused = true, false
VHSQueue.currentTape = nil
VHSQueue.queueCategory = "skill:ELC"
VHSQueue.remoteState = { currentName = "InVcr", currentId = 42, index = 1, total = 3, pauseReason = "noBonus" }
w:refresh(true)
local sawCurrent = false
for _, it in ipairs(w.list.items) do
    if it.item.remoteCurrent and it.text:find("InVcr", 1, true) and it.item.current then sawCurrent = true end
end
ok(sawCurrent, "playing tape is listed from the remote state")
ok(not w.statusText:find("no book bonus", 1, true), "no-bonus note only shows while paused")
VHSQueue.paused = true
w:refresh(true)
ok(w.statusText:find("no book bonus", 1, true), "no-bonus note shows while paused")
w:close()
ok(VHSQueueControlPanel.instance == nil and w.added == false, "close removes the window")
