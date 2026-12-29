-- The outpost panel in NeatUI style: at every font size its texts stand apart and inside a window that fits them.
local ROOT = (arg and arg[1]) or "mods/MyZombieTweaks/common/media/lua"
local HUD = arg and arg[2] -- the mod's own ClaimableOutposts_HUD.lua, when it is at hand; else a class that draws like it
local function check(ok, msg) if not ok then error("ASSERTION FAILED: " .. msg, 2) end end

UIFont = { Small = "S", Medium = "M" }
local H = { S = 19, M = 29 }
local function measure(f, s) local w = 0; for i = 1, #s do local b = s:byte(i); if b >= 0xE0 then w = w + H[f] * .8 elseif b < 0x80 then w = w + H[f] * .45 end end return math.floor(w) end
function getTextManager() return { MeasureStringX = function(_, f, s) return measure(f, s) end, getFontHeight = function(_, f) return H[f] end } end
function getCore() return { getScreenWidth = function() return 3840 end, getScreenHeight = function() return 2019 end, getOptionFontSizeReal = function() return 5 end } end
function getTexture(p) return p end
function isServer() return false end
function isClient() return true end
function getMouseX() return 0 end
function getMouseY() return 0 end
function require() end
function sendClientCommand() end
function getText(k) return k end
function getActivatedMods() return { contains = function() return true end } end
local now = 1000
function getTimestampMs() return now end
local world = 100
function getGameTime() return { getWorldAgeHours = function() return world end } end
local ticks = {}
Events = setmetatable({}, { __index = function(t, k) local e = { Add = function(f) if k == "OnTick" then ticks[f] = true end end, Remove = function(f) ticks[f] = nil end }; rawset(t, k, e); return e end })

local drawn, frames
local Base = {}; Base.__index = Base
function Base:derive() local c = setmetatable({}, { __index = self }); c.__index = c; return c end
function Base:new(x, y, w, h) return setmetatable({ x = x, y = y, width = w, height = h, visible = true, children = {} }, { __index = self }) end
for _, p in ipairs({ { "X", "x" }, { "Y", "y" }, { "Width", "width" }, { "Height", "height" } }) do
    Base["get" .. p[1]] = function(s) return s[p[2]] end; Base["set" .. p[1]] = function(s, v) s[p[2]] = v end
end
function Base:setVisible(v) self.visible = v end
function Base:getIsVisible() return self.visible end
function Base:addChild(c) table.insert(self.children, c) end
function Base:isMouseOver() return false end
for _, n in ipairs({ "initialise", "instantiate", "addToUIManager", "setConsumeMouseEvents", "setDisplayBackground", "setImage", "bringToTop", "setMaxDrawHeight", "clearMaxDrawHeight", "drawRect", "drawRectBorder", "prerender", "render", "setStencilRect", "clearStencilRect" }) do Base[n] = function() end end
local function add(el, s, x, y, f) drawn[#drawn + 1] = { s = s, x = x, y = y, w = measure(f, s), h = H[f], el = el } end
function Base:drawText(s, x, y, _, _, _, _, f) add(self, s, x, y, f) end
function Base:drawTextCentre(s, x, y, _, _, _, _, f) add(self, s, x - measure(f, s) / 2, y, f) end
function Base:drawTextureScaled(t, x, y, w, h) drawn[#drawn + 1] = { s = "icon", x = x, y = y, w = w, h = h, el = self } end
ISPanel = Base:derive()
ISButton = Base:derive()
function ISButton:new(x, y, w, h, t, target, f) local b = Base.new(self, x, y, w, h); b.title, b.target, b.onclick = t, target, f; return b end
ISCollapsableWindow = ISPanel:derive()
function ISCollapsableWindow:titleBarHeight() return 20 end
function ISCollapsableWindow:resizeWidgetHeight() return 12 end
function ISCollapsableWindow:setResizable(v) self.resizable = v end
function ISCollapsableWindow:prerender() frames = "old" end
function ISCollapsableWindow:render() frames = "old" end
function ISCollapsableWindow:createChildren()
    for _, n in ipairs({ "closeButton", "pinButton", "collapseButton" }) do self[n] = ISButton:new(1, 1, 18, 18, ""); self[n].image = n end
end

NinePatchTexture = {}
local fill = setmetatable({}, { __index = function() return { 0.1, 0.1, 0.1 } end })
MZTShop = { kit = { now = getTimestampMs, fontH = function(f) return H[f or "S"] end, textW = function(s, f) return measure(f or "S", s) end,
    fit = function(s, w, f) check(measure(f or "S", s) <= w + 1, "cut: " .. s .. " in " .. w); return s end,
    nine = function() end, face = function() end, frame = function() frames = "new" end, card = function() end, FILL = fill } }
MZTOutpostsText = function(s) return ({ ["Crate:"] = "\231\174\177\229\173\144\239\188\154" })[s] or s end

local points = { { name = "East House", x = 1, y = 1 }, { name = "Northeast house", x = 1, y = 1 }, { name = "Self Storage Units", x = 1, y = 1 }, { name = "North House", x = 1, y = 1 } }
local outposts = { { id = "a", type = "ammo", name = "Anruisi Bunker Ammo Outpost", infestationPoints = points }, { id = "b", type = "food", name = "Rosewood Food Outpost", infestationPoints = points } }
local function state(t) t.claimed, t.active, t.status = true, true, "active"; t.infestations = t.infestations or {}; return t end
local states = { a = state({ nextRewardHour = 167, powerSourceOnline = true, crate = {} }), b = state({ nextRewardHour = 90, powerSourceType = "generator", generatorFuelPercent = 80, generatorConditionPercent = 95, powerSourceOnline = false, infestations = { true, false, true, true }, inactiveReason = "crate" }) }
local player = { getModData = function(p) p.md = p.md or {}; return p.md end, getPlayerNum = function() return 0 end, transmitModData = function() end, getUsername = function() return "me" end }
function getPlayer() return player end
function getSpecificPlayer(i) return i == 0 and player or nil end
function getNumActivePlayers() return 1 end
ModData = { getOrCreate = function() return { outposts = states } end }
ClaimableOutposts = { Client = { OutpostHUDInstances = {}, HasServerState = true, OutpostHUDRevision = 1 },
    Config = { Outposts = outposts, AllOutposts = outposts }, RewardSchedule = { AttackBlocks = function() return false end },
    IsPlayerAuthorizedForOutpost = function() return true end, IsInfestationPointEligible = function() return true end }

local panel
if HUD then
    dofile(HUD)
    for f in pairs(ticks) do for _ = 1, 121 do f() end end
    panel = ClaimableOutposts.Client.OutpostHUDInstances[0]; panel:createChildren() -- the game does this when it makes a window
else
    local C = ISCollapsableWindow:derive()
    function C:getSelectedEntry() return self.entries[self.selectedIndex] end
    function C:layoutChildren() end
    function C:syncStatusStrip() end
    function C:drawInfoLine(l, v, y, r, g, b) self:drawText(l, 12, y, 1, 1, 1, 1, "S"); self:drawText(v, 112, y, r, g, b, 1, "S") end
    function C:prerender() ISCollapsableWindow.prerender(self); self.prevButton:setVisible(#self.entries > 1); self.nextButton:setVisible(#self.entries > 1) end
    function C:render()
        ISCollapsableWindow.render(self)
        if #self.entries == 0 then self:drawTextCentre("No claimed outposts", 1, 1, 1, 1, 1, 1, "S") return end
        local e = self:getSelectedEntry()
        self:drawTextCentre(self.selectedIndex .. " / " .. #self.entries, 1, 1, 1, 1, 1, 1, "S")
        self:drawTextureScaled("ammo", 12, 1, 38, 38, 1, 1, 1, 1)
        self:drawText(e.outpost.name, 58, 1, 1, 1, 1, 1, "M"); self:drawText("Ammo", 58, 1, 1, 1, 1, 1, "S")
        local n = 0; for i = 1, 4 do if e.state.infestations[i] then n = n + 1 end end
        for _, r in ipairs({ { "Status:", "active" }, { "Resupply:", "2d 19h" }, { "Infested:", n .. " / 4" }, { "Power:", "Power: Online" }, { "Crate:", "ok" } }) do self:drawInfoLine(r[1], r[2], 1) end
        if n > 0 then self:drawText("Infested locations:", 12, 1, 1, 1, 1, 1, "S") end
        for i = 1, 4 do if e.state.infestations[i] and 20 < self.height - 100 then self:drawText("[!] " .. points[i].name, 24, 1, 1, 1, 1, 1, "S") end end
    end
    panel = setmetatable({ entries = {}, selectedIndex = 1, title = "Outposts", x = 20, y = 180, width = 990, height = 780, visible = true, children = {} }, C)
    panel:createChildren(); panel.prevButton = ISButton:new(0, 0, 28, 22, "<"); panel.nextButton = ISButton:new(0, 0, 28, 22, ">")
    panel.entries = { { outpost = outposts[1], state = states.a }, { outpost = outposts[2], state = states.b } }
    ClaimableOutposts.Client.OutpostHUDInstances[0] = panel
end
local class = getmetatable(panel)
local old = ticks; ticks = {}
dofile(ROOT .. "/client/MZTOutpostPanel.lua")
for f in pairs(ticks) do f() end
check(next(ticks) == nil, "it looks for the panel once")
ticks = old

local function draw(what)
    now, drawn, frames = now + 1000, {}, nil
    panel:prerender(); panel:render()
    check(frames == "new", what .. ": drawn in the new frame")
    for _, n in ipairs({ "closeButton", "collapseButton", "pinButton", "prevButton", "nextButton" }) do
        local b = panel[n]
        if b.visible and n ~= "pinButton" then drawn[#drawn + 1] = { s = "[" .. n .. "]", x = b.x, y = b.y, w = b.width, h = b.height } end
    end
    local all = {}
    for i, a in ipairs(drawn) do
        all[a.s] = a
        check(a.x >= 0 and a.y >= 0 and a.x + a.w <= panel.width + 1 and a.y + a.h <= panel.height, what .. ": outside: " .. a.s)
        for j = i + 1, #drawn do local b = drawn[j]
            check(not (a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h), what .. ": " .. a.s .. " over " .. b.s)
        end
    end
    return all
end
panel.visible = true
for _, f in ipairs({ { 19, 29 }, { 26, 33 }, { 33, 40 }, { 38, 45 } }) do
    H.S, H.M = f[1], f[2]
    panel.selectedIndex = 1
    local a = draw(f[1] .. " first")
    check(a["2d 19h"] and a["0 / 4"] and a["1 / 2"] and a["\231\174\177\229\173\144\239\188\154"], "the values are there")
    check(not a["Infested locations:"], "no list without infested places")
    check(a["IGUI_CO_TypeAmmo"] or a["Ammo"], "the kind of the outpost is shown")
    local h = panel.height
    panel.selectedIndex = 2
    a = draw(f[1] .. " second")
    check(a["3 / 4"] and a["Infested locations:"] and a["East House"] and a["Self Storage Units"] and a["North House"] and not a["Northeast house"], "the infested places are listed")
    local w, nx = panel.width, panel.nextButton.x
    panel.selectedIndex = 1; draw("back"); check(panel.width == w and panel.nextButton.x == nx, "the button stays in place")
    panel.selectedIndex = 2; draw("again")
    check(panel.height > h and panel.height < f[1] * 24, "the window fits its content: " .. panel.height)
end
local entries, get = panel.entries, class.refreshEntries
if get then class.refreshEntries = function() end end
panel.entries = { entries[1] }; panel.selectedIndex = 1
local a = draw("one"); check(not a["1 / 1"] and not a["[prevButton]"], "no selector for a single outpost")
panel.entries = {}; a = draw("none"); check(a["No claimed outposts"], "the message without outposts")
local good = panel.drawInfoLine -- an error in the mod's drawing leaves the panel as it was, and working
panel.entries = { { outpost = setmetatable({}, { __index = function() error("bad data") end }), state = {} } }; panel.selectedIndex = 1
local p = print; print = function() end; draw("bad data"); draw("bad data again"); print = p
check(panel.drawInfoLine == good, "nothing stays replaced after an error")
panel.isCollapsed, panel.height = true, panel:titleBarHeight()
drawn = {}; panel:prerender(); panel:render(); check(#drawn == 1 and drawn[1].s == panel.title, "only the title when collapsed")
panel.isCollapsed = false; panel:setResizable(true); check(panel.resizable == false, "its size is not set by hand")
check(rawget(panel, "drawText") == nil and rawget(panel, "drawInfoLine") == nil, "the drawing functions are put back")
print("OUTPOST_PANEL OK" .. (HUD and " (real panel)" or ""))
