-- Regression tests for MZTQueuedActionsUI (Queued Actions queue panel layout / localization fix).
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

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTQueuedActionsUI.lua"

-- ---- environment mocks -----------------------------------------------------
local fontHeight = 14
local charWidth = 7        -- every character (ASCII byte or 3-byte CJK char) is 7 px wide
local measures = 0
UIFont = { Small = "Small" }
local function charCount(s)
    local n = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b < 0x80 or b >= 0xC0 then n = n + 1 end
    end
    return n
end
function getTextManager()
    return {
        getFontHeight = function() return fontHeight end,
        MeasureStringX = function(_, _, s) measures = measures + 1; return charCount(s) * charWidth end,
    }
end
local screenW, screenH = 1920, 1080
function getCore() return { getScreenWidth = function() return screenW end, getScreenHeight = function() return screenH end } end

local translations = {
    IGUI_MZT_QA_Queue = "Q(%1)", IGUI_MZT_QA_Clear = "CLR", IGUI_MZT_QA_More = "+%1 mo",
    IGUI_MZT_QA_Walk = "WALK", IGUI_MZT_QA_SitGround = "SIT", IGUI_MZT_QA_Build = "BUILD %1", IGUI_MZT_QA_GetUp = "GETUP",
}
local useTranslations = true
function getText(key, a)
    if useTranslations and translations[key] then
        local t = translations[key]
        if a ~= nil then t = t:gsub("%%1", function() return tostring(a) end) end
        return t
    end
    return key
end
local prints = {}
local realPrint = print
function print(s) prints[#prints + 1] = s end

local handlers = {}
local function eventList(name)
    handlers[name] = handlers[name] or {}
    return {
        Add = function(fn) table.insert(handlers[name], fn) end,
        Remove = function(fn)
            for i = #handlers[name], 1, -1 do
                if handlers[name][i] == fn then table.remove(handlers[name], i) end
            end
        end,
    }
end
Events = { OnGameStart = eventList("OnGameStart"), OnTick = eventList("OnTick") }

local players = { [0] = {} }
function getSpecificPlayer(n) return players[n] end

-- ---- stand-in for the upstream QueuedActions panel -------------------------
local drawn
local removed = {}
local clears = 0
local pending = {}
QueuedActions = {
    maxRows = 10, frame = 0, panels = {},
    stash = {},
    describeAction = function(a) return a._label or "?" end,
    allPending = function() return pending end,
    groupRows = function(list)
        local rows = {}
        for i = 1, #list do
            rows[i] = { label = QueuedActions.describeAction(list[i]), actions = { list[i] } }
        end
        return rows
    end,
    removeRow = function(_, row) removed[#removed + 1] = row.label end,
    clearAll = function() clears = clears + 1 end,
    highlightBuilds = function() QueuedActions.highlights = (QueuedActions.highlights or 0) + 1 end,
}

local origPrerenderCalls = 0
local origMouseDownCalls = 0
local dragCalls = 0
ISPanel = { onMouseDown = function() dragCalls = dragCalls + 1 end }
local QueuePanel = { Type = "QueuedActionsPanel" }
QueuePanel.__index = QueuePanel
function QueuePanel.prerender() origPrerenderCalls = origPrerenderCalls + 1 end
-- the real upstream handler: its own delete test with the OLD fixed geometry (TOP 26, ROW 20, x >= width - 30)
function QueuePanel.onMouseDown(self, x, y)
    origMouseDownCalls = origMouseDownCalls + 1
    if y >= 26 and x >= self.width - 30 then
        local index = math.floor((y - 26) / 20) + 1
        if index > 1 and index <= math.min(#self.rows, QueuedActions.maxRows) then
            QueuedActions.removeRow(nil, self.rows[index])
            return true
        end
    end
    ISPanel.onMouseDown(self, x, y)
    return true
end

local function newButton()
    local b = { x = 0, y = 0, width = 70, height = 18, title = "Clear" }
    function b:setTitle(t) self.title = t end
    function b:setWidth(w) self.width = w end
    function b:setHeight(h) self.height = h end
    function b:setX(v) self.x = v end
    function b:setY(v) self.y = v end
    return b
end

local function newPanel(playerNum)
    local p = setmetatable({ playerNum = playerNum, x = 100, y = 100, width = 260, height = 30,
        backgroundColor = { r = 0, g = 0, b = 0, a = 0.7 }, borderColor = { r = 1, g = 1, b = 1, a = 0.8 },
        rows = {}, clearButton = newButton() }, QueuePanel)
    function p:setWidth(w) self.width = w end
    function p:setHeight(h) self.height = h end
    function p:getX() return self.x end
    function p:setX(v) self.x = v end
    function p:drawRectStatic(...) drawn.rects[#drawn.rects + 1] = { ... } end
    function p:drawRectBorderStatic(...) drawn.borders[#drawn.borders + 1] = { ... } end
    function p:drawText(text, x, y) drawn.texts[#drawn.texts + 1] = { text = text, x = x, y = y } end
    function p:drawTextCentre(text, x, y) drawn.centres[#drawn.centres + 1] = { text = text, x = x, y = y } end
    return p
end
local function resetDrawn() drawn = { rects = {}, borders = {}, texts = {}, centres = {} } end

-- ---- load -----------------------------------------------------------------
local M = dofile(path)
assertTrue(M and M.VERSION, "module returned")
assertEq(#handlers.OnGameStart, 1, "registers one OnGameStart handler")

-- translation keys exist in CN and EN IG_UI.json, with the %1 placeholder where the code passes an argument
do
    local needsArg = { IGUI_MZT_QA_Queue = true, IGUI_MZT_QA_More = true, IGUI_MZT_QA_Build = true,
        IGUI_MZT_QA_Read = true, IGUI_MZT_QA_Eat = true, IGUI_MZT_QA_Move = true }
    assertEq(#M.KEYS, 14, "14 translation keys are used")
    for _, lang in ipairs({ "CN", "EN" }) do
        local fh = assert(io.open("mods/MyZombieTweaks/common/media/lua/shared/Translate/" .. lang .. "/IG_UI.json", "rb"))
        local json = fh:read("*a")
        fh:close()
        for _, key in ipairs(M.KEYS) do
            local value = json:match("\n  \"" .. key .. "\": \"([^\"]*)\"")
            assertTrue(value and value ~= "", lang .. " has " .. key)
            if needsArg[key] then
                assertTrue(value:find("%1", 1, true), lang .. " " .. key .. " keeps the %1 placeholder")
            else
                assertTrue(not value:find("%", 1, true), lang .. " " .. key .. " has no stray %")
            end
        end
    end
end

-- UTF-8 helpers
local cjk = "\230\137\147\229\188\128\231\155\146\232\163\133\229\173\144\229\188\185"   -- 6 CJK characters
assertEq(#cjk, 18, "fixture is 6 three-byte characters")
assertEq(M.dropLastChar(cjk), cjk:sub(1, 15), "dropLastChar removes a whole 3-byte character")
assertEq(M.dropLastChar("abc"), "ab", "dropLastChar ascii")
assertEq(M.dropLastChar(""), "", "dropLastChar empty")

local function validUtf8(s)
    local i = 1
    while i <= #s do
        local b = s:byte(i)
        local len = b < 0x80 and 1 or (b >= 0xE0 and b < 0xF0 and 3) or (b >= 0xC0 and b < 0xE0 and 2) or (b >= 0xF0 and 4) or 0
        if len == 0 or i + len - 1 > #s then return false end
        for j = i + 1, i + len - 1 do
            local c = s:byte(j)
            if c < 0x80 or c >= 0xC0 then return false end
        end
        i = i + len
    end
    return true
end
for width = 7, 14 * 7, 7 do
    local cut = M.fit("Small", cjk .. cjk, width)
    assertTrue(validUtf8(cut), "fit keeps valid UTF-8 at width " .. width)
    assertTrue(charCount(cut) * charWidth <= math.max(width, 3 * charWidth), "fit result fits width " .. width .. " got " .. charCount(cut))
end
assertEq(M.fit("Small", "abc", 100), "abc", "short text untouched")

-- localization of fixed English labels
assertEq(M.localize("Walk"), "WALK", "exact label translated")
assertEq(M.localize("Build Wooden Floor"), "BUILD Wooden Floor", "prefix label translated with argument")
assertEq(M.localize("Sit on ground"), "SIT", "exact label translated")
assertEq(M.localize("Sit on ground", true), "SIT", "label built from a menu choice still gets the fixed-label translation")
assertEq(M.localize("Build > Floor", true), "Build > Floor", "menu labels are not prefix-translated")
assertEq(M.localize("Climb up ladder"), "Climb up ladder", "missing key falls back to the English text")
assertEq(M.localize("Build "), "Build ", "bare prefix is left alone")
assertEq(M.localize("Open Box of Bullets"), "Open Box of Bullets", "unknown text untouched")
assertEq(M.localize(nil), nil, "nil tolerated")

-- install: nothing happens before panels exist, retried on tick, then idempotent
local panel0 = newPanel(0)
local function runGameStart() for _, fn in ipairs(handlers.OnGameStart) do fn() end end
runGameStart()
assertTrue(not M.installed, "not installed without panels")
assertEq(#handlers.OnTick, 1, "retry handler registered")
QueuedActions.panels[0] = panel0
handlers.OnTick[1]()
assertTrue(M.installed and not M.incompatible, "installed once the panel exists")
assertEq(#handlers.OnTick, 1, "retry handler removes itself on the next tick")
handlers.OnTick[1]()
assertEq(#handlers.OnTick, 0, "retry handler gone")
local prerenderRef = QueuePanel.prerender
M.install()
assertEq(QueuePanel.prerender, prerenderRef, "install is idempotent")
assertEq(#prints, 1, "one log line")
-- describeAction wrapper: upstream labels that came from a menu choice are not touched
assertEq(QueuedActions.describeAction({ _label = "Walk" }), "WALK", "describeAction localized")
local withLabel = { _label = "Build > Floor", _qaLabel = "Build > Floor" }
assertEq(QueuedActions.describeAction(withLabel), "Build > Floor", "menu labels are returned as is")
assertEq(QueuedActions.describeAction({ _label = "Sit on ground", _qaLabel = "Sit on ground" }), "SIT", "queued sit label translated")

-- layout: long Chinese rows
local function actions(...)
    local list = {}
    for i, label in ipairs({ ... }) do list[i] = { _label = label } end
    return list
end
local longRow = cjk .. cjk .. cjk .. cjk .. cjk   -- 30 chars = 210 px
pending = actions(longRow, longRow .. "(5)", "Walk")
resetDrawn()
panel0.width, panel0.height = 260, 30
QueuedActions.frame = 1
panel0:prerender()
local L = panel0.mztL
assertTrue(L, "layout stored")
assertEq(origPrerenderCalls, 0, "patched prerender replaces the upstream one")
assertEq(L.rowH, fontHeight + 4, "row height from font")
assertEq(L.headerH, fontHeight + 4 + 6, "header height from font")
assertEq(L.width, panel0.width, "panel width applied")
local needRow = 8 + (charCount("> " .. longRow) + 0) * charWidth + 8 + L.xSlot
assertTrue(L.width >= math.min(480, needRow), "wide enough for the longest row (" .. L.width .. " vs " .. needRow .. ")")
assertTrue(L.width <= 480, "width capped at 480")
assertEq(panel0.height, L.headerH + 3 * L.rowH + 4, "height = header + rows + margin")
-- background / border use the same height that was just applied
assertEq(drawn.rects[1][4], panel0.height, "background drawn with the computed height")
assertEq(drawn.borders[1][4], panel0.height, "border drawn with the computed height")
-- button sits inside the header, right padded, not outside the panel
local b = panel0.clearButton
assertEq(b.title, "CLR", "Clear button translated")
assertTrue(b.x >= 0 and b.x + b.width <= panel0.width, "button inside the panel horizontally")
assertTrue(b.y >= 0 and b.y + b.height <= L.headerH, "button inside the header vertically")
assertEq(b.x + b.width, panel0.width - 8, "button right-aligned with padding")
-- every drawn text stays inside the panel and above the bottom edge
for _, t in ipairs(drawn.texts) do
    assertTrue(t.y + fontHeight <= panel0.height, "text row inside panel: " .. tostring(t.text))
    assertTrue(t.x + charCount(t.text) * charWidth <= panel0.width, "text fits horizontally: " .. tostring(t.text))
end
assertEq(drawn.texts[1].text, "Q(3)", "title shows the row count")
assertEq(#drawn.centres, 2, "x drawn for every row except the current one")
for _, c in ipairs(drawn.centres) do
    assertTrue(c.x + 3 <= panel0.width, "x inside the panel")
end

-- clicks: x slot of row 2 and 3 removes; row 1 / label area drags
removed = {}
local xClick = panel0.width - 4
assertTrue(panel0:onMouseDown(xClick, L.headerH + L.rowH + 2), "click on x of row 2 handled")
assertEq(#removed, 1, "row 2 removed")
assertEq(removed[1], longRow .. "(5)", "the right row removed")
panel0:onMouseDown(xClick, L.headerH + 2)
assertEq(#removed, 1, "current row has no x")
panel0:onMouseDown(10, L.headerH + L.rowH + 2)
assertEq(#removed, 1, "label area does not remove")
assertEq(dragCalls, 2, "everything else only drags the panel")
assertEq(origMouseDownCalls, 0, "the upstream click handler (old geometry) is never called")
panel0:onMouseDown(xClick, 3)
assertEq(#removed, 1, "header area does not remove")
assertEq(QueuedActions.highlights, 1, "highlightBuilds is still called every frame")

-- width does not shrink while the queue stays visible, resets after it was hidden
pending = actions("Walk")
QueuedActions.frame = 2
panel0:prerender()
local keptWidth = panel0.width
assertEq(keptWidth, L.width, "width is grow-only while visible")
QueuedActions.frame = 50
panel0:prerender()
assertTrue(panel0.width < keptWidth, "width resets after the panel was hidden")
assertEq(panel0.width, 200, "short queue uses the minimum width")

-- "+N more"
pending = {}
for i = 1, 13 do pending[i] = { _label = "Walk" } end
QueuedActions.frame = 51
resetDrawn()
panel0:prerender()
L = panel0.mztL
assertEq(L.shown, 10, "10 rows shown")
assertEq(panel0.height, L.headerH + 11 * L.rowH + 4, "extra line counted in the height")
assertEq(drawn.texts[#drawn.texts].text, "+3 mo", "more line uses the translation")
panel0:onMouseDown(panel0.width - 4, L.headerH + 10 * L.rowH + 2)
assertEq(#removed, 1, "click on the 'more' line removes nothing")
-- strip between the old (30 px) and the new (24 px) x slot: upstream would delete row 9 here
panel0:onMouseDown(panel0.width - 27, L.headerH + 8 * L.rowH + 2)
assertEq(#removed, 1, "click in the old-geometry strip removes nothing")

-- big font: still no overflow
fontHeight = 28
pending = actions(longRow, longRow, "Walk")
QueuedActions.frame = 52
resetDrawn()
panel0:prerender()
L = panel0.mztL
assertEq(L.rowH, 32, "row height scales with the font")
panel0:onMouseDown(panel0.width - 4, 60)
assertEq(#removed, 1, "big font: right edge of the current row removes nothing (old geometry would delete row 2)")
assertTrue(panel0.clearButton.y + panel0.clearButton.height <= L.headerH, "button inside header with a big font")
for _, t in ipairs(drawn.texts) do
    assertTrue(t.y + 28 <= panel0.height, "big font text inside panel: " .. tostring(t.text))
end
fontHeight = 14

-- narrow screen: capped at 45% of the screen, kept on screen
screenW = 640
pending = actions(longRow, longRow)
QueuedActions.frame = 100
panel0.x = 500
panel0:prerender()
assertTrue(panel0.width <= 288, "width capped by the screen fraction (" .. panel0.width .. ")")
assertTrue(panel0.x + panel0.width <= screenW, "panel moved back onto the screen")
screenW = 1920

-- no player / empty queue: nothing drawn, no error
pending = {}
resetDrawn()
QueuedActions.frame = 200
panel0:prerender()
assertEq(#drawn.texts, 0, "empty queue draws nothing")
assertEq(panel0.mztL, nil, "layout cleared")

-- missing translations fall back to English
useTranslations = false
pending = actions("Walk", "Walk")
QueuedActions.frame = 300
resetDrawn()
panel0:prerender()
assertEq(drawn.texts[1].text, "Queue (2)", "English fallback with argument")
assertEq(panel0.clearButton.title, "Clear", "English fallback for the button")
useTranslations = true

-- incompatible upstream: the patch backs off and leaves the panel class alone
do
    local keep = QueuedActions.groupRows
    local stub = function() end
    QueuePanel.prerender = stub
    QueuedActions.groupRows = nil
    M.installed, M.incompatible = nil, nil
    M.install()
    assertTrue(M.installed and M.incompatible, "incompatible API detected")
    assertEq(QueuePanel.prerender, stub, "panel class untouched when incompatible")
    QueuedActions.groupRows = keep
end

-- performance: the fit cache stops repeated measuring of the same text
do
    local text = longRow .. longRow
    M.fit("Small", text, 100)
    local before = measures
    for _ = 1, 50 do M.fit("Small", text, 100) end
    assertTrue(measures - before <= 50 * 1 + 1, "repeated fit() calls hit the caches")
end

-- QueuedActions absent: OnGameStart handler does nothing
do
    local savedQA = QueuedActions
    QueuedActions = nil
    local before = #handlers.OnTick
    runGameStart()
    assertEq(#handlers.OnTick, before, "no retry loop without the QueuedActions mod")
    QueuedActions = savedQA
end

_G.next = origNext
print = realPrint
io.write("queued_actions_ui: OK\n")
