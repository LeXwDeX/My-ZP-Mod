-- Dynamic Outposts (Workshop 3791152383): its outpost panel has rows of 18 px, so at large font sizes they run into each
-- other, in a window that is mostly empty. Here the panel is drawn in NeatUI style, with rows as high as the font and a
-- window as large as what it shows. What it shows, its buttons, hotkey, auto-hide and saved place stay with the mod: its own
-- render runs with its drawing functions replaced, and what it would have drawn is laid out anew.
if isServer() or not getActivatedMods():contains("claimableoutposts_dynamic_hordes") then return end
if not (ClaimableOutposts and ClaimableOutposts.Client) then return end

local REFRESH_MS, BIG, ALPHA = 250, 5000, 0.94
local GREY, HEAD = { 0.66, 0.66, 0.68 }, { 0.95, 0.70, 0.40 }
local BAD, WARN = { 0.95, 0.42, 0.30 }, { 1, 0.65, 0.25 }
local K

local function tr(s) return MZTOutpostsText and MZTOutpostsText(s) or s end

-- sizes, all from the font
local function sizes()
    local fh, mh = K.fontH(), K.fontH(UIFont.Medium)
    return { fh = fh, mh = mh, pad = math.floor(fh * 0.5), head = math.floor(fh * 1.5), row = math.floor(fh * 1.35), nav = math.floor(fh * 1.4) }
end

local function rowColor(label, state, r, g, b)
    if label == "Power:" and state and (state.powerSourceOnline == false or state.inactiveReason == "power" or state.inactiveReason == "generator") then return BAD end
    if label == "Crate:" and state and (state.inactiveReason == "crate" or not state.crate) then return BAD end
    return { r or 0.94, g or 0.94, b or 0.94 }
end

-- what the mod would draw now
local function read(self, render)
    local got = { rows = {}, points = {} }
    local entry = self.entries and #self.entries > 0 and self:getSelectedEntry() or nil
    local state = entry and entry.state
    local width, height, base = self.width, self.height, ISCollapsableWindow.render
    ISCollapsableWindow.render = function() end
    self.width, self.height = BIG, BIG -- nothing is shortened or left out for want of room
    self.drawTextureScaled = function(_, texture) got.icon = texture end
    self.drawTextCentre = function(_, s) got.centre = tr(s) end
    self.drawInfoLine = function(_, label, value, _, r, g, b)
        if label == "Status:" then got.status, got.statusColor = tr(value), { r or 1, g or 1, b or 1 } return end
        local color = rowColor(label, state, r, g, b)
        if label == "Infested:" and not string.find(value, "^0 ") then color = WARN end
        table.insert(got.rows, { label = tr(label), value = tr(value), color = color })
    end
    self.drawText = function(_, s, _, _, _, _, _, _, font)
        if font == UIFont.Medium then got.name = s
        elseif #got.rows == 0 then got.kind = s
        else table.insert(got.points, tr((string.gsub(s, "^%[!%] ", "")))) end
    end
    local ok, err = pcall(render, self)
    self.width, self.height = width, height
    self.drawTextureScaled, self.drawTextCentre, self.drawInfoLine, self.drawText = nil, nil, nil, nil
    ISCollapsableWindow.render = base
    if ok then return got end
    if not self.mztError then print("[MyZombieTweaks] outpost panel: " .. tostring(err)) end
    self.mztError = true
end

-- where everything goes, and how large the window is
local function arrange(got, count)
    local s = sizes()
    local small, medium = UIFont.Small, UIFont.Medium
    local inner = math.floor(s.fh * 12)
    got.s, got.icons = s, s.mh + s.fh
    if got.name then
        inner = math.max(inner, got.icons + s.pad * 3 + math.max(K.textW(got.name, medium),
            K.textW(got.kind or "", small) + s.pad + K.textW(got.status or "", small)))
        got.column = 0
        for _, row in ipairs(got.rows) do got.column = math.max(got.column, K.textW(row.label, small)) end
        got.column = got.column + s.pad
        for _, row in ipairs(got.rows) do inner = math.max(inner, s.pad * 2 + got.column + K.textW(row.value, small)) end
        for i, point in ipairs(got.points) do inner = math.max(inner, s.pad * (i == 1 and 2 or 4) + K.textW(point, small)) end
    else
        inner = math.max(inner, K.textW(got.centre or "", small) + s.pad * 2)
    end
    -- in steps, so that a changing number does not move the window's edge
    got.w = math.max(250, math.ceil((math.min(inner, s.fh * 36) + s.pad * 2) / (s.fh * 2)) * s.fh * 2)
    local y = s.head + s.pad
    if count > 1 then
        got.nav = y
        y = y + s.nav + s.pad
    end
    got.top = y
    if got.name then
        y = y + got.icons + s.pad * 2 + s.pad
        got.first = y
        y = y + #got.rows * s.row
        if #got.points > 0 then
            got.list = y + s.pad
            y = got.list + s.pad + #got.points * s.row
        end
    else
        y = y + s.row
    end
    got.h = y + s.pad
    return got
end

local function place(self)
    local s, got = sizes(), self.mztContent
    local size = s.head - 8
    local function put(b, x, y, w, h)
        if not b then return end
        b:setX(x) b:setY(y) b:setWidth(w) b:setHeight(h)
    end
    put(self.closeButton, self.width - size - 4, 4, size, size)
    put(self.collapseButton, self.width - size * 2 - 8, 4, size, size)
    put(self.pinButton, self.width - size * 2 - 8, 4, size, size)
    local y = got and got.nav or s.head + s.pad
    put(self.prevButton, s.pad, y, s.nav, s.nav)
    put(self.nextButton, self.width - s.pad - s.nav, y, s.nav, s.nav)
end

local function drawButton(b)
    local over = b:isMouseOver()
    local c = over and (b.mztCross and K.FILL.stopHover or K.FILL.hover) or K.FILL.idle
    K.face(b, 0, 0, b.width, b.height, c[1], c[2], c[3], 1)
    local icon = b.mztCross and getTexture("media/ui/NeatUI/ICON/Icon_False.png") or b.image
    if icon then
        local size = math.floor(b.height * 0.6)
        b:drawTextureScaled(icon, (b.width - size) / 2, (b.height - size) / 2, size, size, 1, 0.92, 0.92, 0.92)
    else
        b:drawTextCentre(b.title or "", b.width / 2, (b.height - K.fontH()) / 2, 0.95, 0.95, 0.95, 1, UIFont.Small)
    end
end

local function dressButtons(self)
    self.mztDressed = true
    self:setResizable(false)
    for _, name in ipairs({ "closeButton", "collapseButton", "pinButton", "prevButton", "nextButton" }) do
        local b = self[name]
        if b then
            b.mztCross = name == "closeButton"
            b:setDisplayBackground(false)
            b.render = drawButton
        end
    end
    if self.isCollapsed then
        self:setMaxDrawHeight(self:titleBarHeight())
        self:setHeight(self:titleBarHeight())
    end
    place(self)
end

local function drawFrame(self)
    local head = self:titleBarHeight()
    if self.isCollapsed then
        K.nine(self, "MainTitle_BG", 0, 0, self.width, head, K.FILL.header, K.FILL.header, K.FILL.header, ALPHA)
    else
        K.frame(self, 0, 0, self.width, self.height, head, ALPHA)
    end
    local s = sizes()
    self:drawText(K.fit(self.title or "", self.width - head * 2 - s.pad * 2), s.pad, (head - s.fh) / 2, 0.92, 0.92, 0.92, 1, UIFont.Small)
end

local function drawContent(self)
    local got = self.mztContent
    if self.isCollapsed or not got then return end
    local s, small = got.s, UIFont.Small
    local function text(t, x, y, room, c, font)
        self:drawText(K.fit(t, room, font), x, y, c[1], c[2], c[3], 1, font or small)
    end
    if not got.name then
        self:drawTextCentre(got.centre or "", self.width / 2, got.top, 0.9, 0.9, 0.9, 1, small)
        return
    end
    if got.nav then self:drawTextCentre(got.centre or "", self.width / 2, got.nav + (s.nav - s.fh) / 2, GREY[1], GREY[2], GREY[3], 1, small) end
    local x, right = s.pad, self.width - s.pad
    K.card(self, x, got.top, right - x, got.icons + s.pad * 2, K.FILL.cardHover, K.FILL.line, 1)
    if got.icon then self:drawTextureScaled(got.icon, x + s.pad, got.top + s.pad, got.icons, got.icons, 1, 1, 1, 1) end
    local tx = x + s.pad * 2 + got.icons
    text(got.name, tx, got.top + s.pad, right - s.pad - tx, { 1, 1, 1 }, UIFont.Medium)
    local sx, line = tx + K.textW(got.kind or "", small) + s.pad, got.top + s.pad + s.mh
    text(got.kind or "", tx, line, right - s.pad - tx, GREY)
    text(got.status or "", sx, line, right - s.pad - sx, got.statusColor or GREY)
    local y = got.first
    for _, row in ipairs(got.rows) do
        text(row.label, x + s.pad, y, got.column, GREY)
        text(row.value, x + s.pad + got.column, y, right - s.pad - x - s.pad - got.column, row.color)
        y = y + s.row
    end
    if got.list then
        self:drawRect(x, got.list, right - x, 1, 0.6, K.FILL.line[1], K.FILL.line[2], K.FILL.line[3])
        y = got.list + s.pad
        for i, point in ipairs(got.points) do
            local left = x + s.pad * (i == 1 and 1 or 3)
            if i > 1 then self:drawRect(x + s.pad, y + math.floor(s.fh / 2) - 3, 6, 6, 1, WARN[1], WARN[2], WARN[3]) end
            text(point, left, y, right - s.pad - left, i == 1 and HEAD or WARN)
            y = y + s.row
        end
    end
end

-- the line above the panel about the outpost the player is at (an option of the mod)
local function drawStrip(self)
    ISPanel.render(self)
    if not self.message then return end
    local s = sizes()
    if self.icon then self:drawTextureScaled(self.icon, s.pad, (self.height - s.mh) / 2, s.mh, s.mh, 1, 1, 1, 1) end
    local x, y = s.pad * 2 + s.mh, math.floor(s.pad / 2)
    self:drawText(K.fit(self.message, self.width - x - s.pad), x, y, 1, 1, 1, 1, UIFont.Small)
    for _, detail in ipairs({ self.attackDetail or "", self.secondAttackDetail or "" }) do
        y = y + s.fh
        if detail ~= "" then self:drawText(K.fit(detail, self.width - x - s.pad), x, y, 1, 0.64, 0.51, 1, UIFont.Small) end
    end
end

local function dress(class)
    local render, prerender, setResizable, sync = class.render, class.prerender, class.setResizable, class.syncStatusStrip
    if not (render and prerender and setResizable and sync and class.getSelectedEntry and class.drawInfoLine and class.layoutChildren) then
        print("[MyZombieTweaks] outpost panel NOT restyled (Dynamic Outposts changed)")
        return
    end
    function class:titleBarHeight() return math.floor(K.fontH() * 1.5) end
    function class:setResizable() setResizable(self, false) end
    class.layoutChildren = place
    class.render = drawContent

    function class:prerender()
        if not self.mztDressed then dressButtons(self) end
        if not self.isCollapsed then
            local entry, count, now = self.entries and self.entries[self.selectedIndex or 1], #(self.entries or {}), K.now()
            if not self.mztContent or entry ~= self.mztEntry or count ~= self.mztCount or now >= (self.mztNext or 0) then
                self.mztEntry, self.mztCount, self.mztNext = entry, count, now + REFRESH_MS
                local got = read(self, render)
                if got then self.mztContent = arrange(got, count) end
                -- no narrower while it is open: the ">" button stays where it is from page to page
                local fh = K.fontH()
                if got and self.mztFont == fh then got.w = math.max(got.w, self.mztWidth or 0) end
                if got then self.mztFont, self.mztWidth = fh, got.w end
            end
            local got = self.mztContent or { w = self.width, h = self.height }
            if self.width ~= got.w or self.height ~= got.h or self.mztNav ~= got.nav then
                self.mztNav = got.nav
                self:setWidth(got.w)
                self:setHeight(got.h)
                place(self)
            end
        end
        local base = ISCollapsableWindow.prerender
        ISCollapsableWindow.prerender = drawFrame
        local ok, err = pcall(prerender, self)
        ISCollapsableWindow.prerender = base
        if not ok then error(err) end
    end

    local show = class.showHUD
    if show then
        function class:showHUD(...)
            self.mztWidth = nil
            return show(self, ...)
        end
    end

    function class:syncStatusStrip(...)
        sync(self, ...)
        local strip = self.statusStrip
        if not strip or not strip:getIsVisible() then return end
        strip.render = drawStrip
        local s = sizes()
        local lines = 1 + (strip.attackDetail and 1 or 0) + (strip.secondAttackDetail and 1 or 0)
        local h = math.max(s.mh, lines * s.fh) + s.pad
        strip:setHeight(h)
        if self:getY() < h + 3 and not self.moving then self:setY(h + 3) end
        strip:setY(math.max(0, math.floor(self:getY() - h - 3)))
    end
end

-- the class is local to the mod; it is reached through the first panel made
local function findPanel()
    for _, panel in pairs(ClaimableOutposts.Client.OutpostHUDInstances or {}) do
        Events.OnTick.Remove(findPanel)
        K = MZTShop and MZTShop.kit
        if K and NinePatchTexture then dress(getmetatable(panel)) end
        return
    end
end
Events.OnTick.Add(findPanel)
