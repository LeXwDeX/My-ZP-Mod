-- NeatUI shop for ZAMAZON TRADING: the window, the buy page and the sell page.
-- The other pages are in MZTZamazonPages.lua, small dialogs in MZTZamazonPopups.lua,
-- the slot machine and vending machine drawing in MZTZamazonMachines.lua.
-- Prices, checks and delivery stay with the mod; only its interface is replaced.
require "ISUI/ISPanel"
require "ISUI/ISButton"
require "ISUI/ISTextEntryBox"

MZTShop = MZTShop or {}
local M = MZTShop

local ALL, ORIGINALS, FURNITURE, HIDDEN, PRICED = 0, -1, -2, -3, -4
local BUILD_MS, CONFIRM_MS, REFRESH_MS, PAGE_MS, DETAIL_MS, MAX_SELL_LINES = 8, 3000, 500, 1000, 250, 400
local BUY_GAP_MS, PENDING_MS, DRAG_PX, MAX_ACTIONS = 400, 10000, 8, 7
local UI = "media/ui/NeatUI/"
-- the palette shared by Neat Crafting, Neat Building, NeatUI Equipment and NeatUI Mechanics:
-- near-black header, dark grey body, orange = selected, green = go, red = stop
local FILL = { header = 0.08, body = 0.15, inner = 0.10, card = 0.15, cardHover = 0.20,
    idle = { 0.20, 0.20, 0.20 }, hover = { 0.30, 0.30, 0.30 }, off = { 0.12, 0.12, 0.12 },
    accent = { 0.95, 0.50, 0.10 }, accentHover = { 1, 0.55, 0.15 }, go = { 0.20, 0.60, 0.20 }, goHover = { 0.24, 0.72, 0.24 },
    stop = { 0.80, 0.20, 0.20 }, stopHover = { 0.90, 0.28, 0.28 },
    line = { 0.30, 0.30, 0.32 }, lineHover = { 0.50, 0.50, 0.50 }, lineSelected = { 0.80, 0.50, 0.20 } }
local ACCENT = FILL.accent
-- text colours
local COLOR = { white = { 0.92, 0.92, 0.92 }, green = { 0.45, 0.85, 0.40 }, dim = { 0.62, 0.62, 0.64 },
    orange = { 0.95, 0.70, 0.40 }, red = { 0.95, 0.42, 0.30 } }

local function now() return getTimestampMs() end
local function text(key, ...) return getText("UI_MZT_Shop_" .. key, ...) end
local function zam(key, ...) return getText("UI_Zamazon_" .. key, ...) end
local function fontH(font) return getTextManager():getFontHeight(font or UIFont.Small) end
local function textW(s, font) return getTextManager():MeasureStringX(font or UIFont.Small, s) end

-- one way to write money (whole dollars only): the mod's texts mix "2.500 $", "$2.500", "150000 $" and "$150,000"
local function grouped(digits)
    digits = string.gsub(digits, "[.,]", "")
    local head = #digits % 3
    local out = string.sub(digits, 1, head)
    for i = head + 1, #digits, 3 do out = out .. (out ~= "" and "," or "") .. string.sub(digits, i, i + 2) end
    return out
end
local tidied, tidiedCount = {}, 0
local function tidy(s)
    if type(s) ~= "string" or not string.find(s, "$", 1, true) then return s end
    local known = tidied[s]
    if known then return known end
    local raw = s
    -- no gsub with a function: the game's Lua handles its captures and nil results differently
    local out, at = "", 1
    while true do
        local a, b, n = string.find(s, "(%d[%d.,]*) ?%$", at)
        if not a then break end
        local after = string.sub(s, b + 1, b + 1)
        if string.find(after, "^%d") then
            out = out .. string.sub(s, at, b)
        else
            out = out .. string.sub(s, at, a - 1) .. "$" .. grouped(n)
        end
        at = b + 1
    end
    s, out, at = out .. string.sub(s, at), "", 1
    while true do
        local a, b, n = string.find(s, "%$(%d[%d.,]*)", at)
        if not a then break end
        local body, rest = string.match(n, "^(.-)([.,]*)$")
        -- "$1.2M" is a shortened figure, not a grouped one
        if string.find(body, "^%d+$") or string.find(body, "^%d%d?%d?[.,]%d%d%d") then n = grouped(body) .. rest end
        out, at = out .. string.sub(s, at, a - 1) .. "$" .. n, b + 1
    end
    out = out .. string.sub(s, at)
    if tidiedCount > 600 then tidied, tidiedCount = {}, 0 end
    tidied[raw], tidiedCount = out, tidiedCount + 1
    return out
end

local function fit(s, width, font)
    s = tidy(s)
    if NeatTool and NeatTool.truncateText then return NeatTool.truncateText(s, width, font or UIFont.Small, "...") end
    return s
end

local function nine(el, name, x, y, w, h, r, g, b, a)
    local patch = NinePatchTexture.getSharedTexture(UI .. "DefaultPanel/" .. name .. ".png")
    if patch then
        patch:render(el:getAbsoluteX() + x, el:getAbsoluteY() + y, w, h, r, g, b, a)
    else
        el:drawRect(x, y, w, h, a, r, g, b)
    end
end

local function three(el, name, x, y, w, h, a, r, g, b)
    local patch = NeatTool and NeatTool.ThreePatch
    return patch and patch.drawHorizontal(el, x, y, w, h, getTexture(UI .. name .. "L.png"), getTexture(UI .. name .. "M.png"),
        getTexture(UI .. name .. "R.png"), a, r, g, b)
end

-- the square button art cut into two ends and a middle: the cuts are inside one picture, so nothing shows between them
local function bigFace(el, x, y, w, h, r, g, b, a)
    local fill, border = getTexture(UI .. "Button/Background.png"), getTexture(UI .. "Button/Boarder.png")
    if not fill or not border then return false end
    local side = math.floor(math.min(h, w) / 2)
    local function draw(tex, alpha, r1, g1, b1)
        el:drawSubTexture(tex, 0, 0, 32, 64, x, y, side, h, alpha, r1, g1, b1)
        if w > 2 * side then el:drawSubTexture(tex, 31, 0, 2, 64, x + side, y, w - 2 * side, h, alpha, r1, g1, b1) end
        el:drawSubTexture(tex, 32, 0, 32, 64, x + w - side, y, side, h, alpha, r1, g1, b1)
    end
    draw(fill, a, r, g, b)
    draw(border, a, 0.4, 0.4, 0.4)
    return true
end

-- NeatUI button: a solid fill under the framework's outline, a rounded square for square buttons and a
-- pill for the rest (the square art stretched to a two-character label looked blurred). Shared with the re-drawn machine windows
local function face(el, x, y, w, h, r, g, b, a)
    a = a or 1
    -- the machine windows are scaled: parts of a pixel left lines between the pieces
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    -- the framework's art is 64 high; enlarged, its three pieces show their seams and the corner steps below leave holes
    if h > 64 and bigFace(el, x, y, w, h, r, g, b, a) then return end
    if w < h * 1.2 then
        local fill, border = getTexture(UI .. "Button/Background.png"), getTexture(UI .. "Button/Boarder.png")
        if fill and border then
            el:drawTextureScaled(fill, x, y, w, h, 0.85 * a, r, g, b)
            el:drawTextureScaled(border, x, y, w, h, a, 0.4, 0.4, 0.4)
            return
        end
    else
        -- plain fill stepped at the corners so every edge ends under the outline's stroke:
        -- the framework's pill texture has a square right end that showed outside it
        local edge, corner = math.floor(h * 4.5 / 64 + 0.5), math.floor(h / 8 + 0.5)
        -- the outline's ends are squeezed when the button is narrower than both of them
        local side = math.floor(edge * math.min(1, w / (2 * h)))
        el:drawRect(x + side, y + corner, w - 2 * side, h - 2 * corner, 0.85 * a, r, g, b)
        el:drawRect(x + corner, y + edge, w - 2 * corner, corner - edge, 0.85 * a, r, g, b)
        el:drawRect(x + corner, y + h - corner, w - 2 * corner, corner - edge, 0.85 * a, r, g, b)
        three(el, "Button/Button_FULL_", x, y, w, h, a, 0.4, 0.4, 0.4)
        return
    end
    el:drawRect(x, y, w, h, 0.85 * a, r, g, b)
end

-- window look of the family: rounded header, flat body, a black line between them
local function frame(el, x, y, w, h, headerH, a)
    a = a or 1
    if headerH > 0 then nine(el, "MainTitle_BG", x, y, w, headerH, FILL.header, FILL.header, FILL.header, a) end
    nine(el, headerH > 0 and "MainPanelBG_FlatTop" or "MainPanelBG_RoundTop", x, y + headerH, w, h - headerH, FILL.body, FILL.body, FILL.body, a)
    if headerH > 0 then el:drawRect(x, y + headerH - 1, w, 1, a, 0, 0, 0) end
end

-- rounded card with a thin outline
local function card(el, x, y, w, h, fill, line, a)
    nine(el, "InnerPanel_BG", x, y, w, h, line[1], line[2], line[3], a or 1)
    nine(el, "InnerPanel_BG", x + 2, y + 2, w - 4, h - 4, fill, fill, fill, a or 1)
end

local function dragged()
    if not ISMouseDrag or not ISMouseDrag.dragging then return nil end
    local items = ISInventoryPane.getActualItems(ISMouseDrag.dragging)
    if items and #items > 0 then return items end
    return nil
end

local function inBox(box, x, y)
    return x >= box.x and x < box.x + box.w and y >= box.y and y < box.y + box.h
end

-- every word of the query must appear
local function matches(haystack, query)
    for word in string.gmatch(query, "%S+") do
        if not string.find(haystack, word, 1, true) then return false end
    end
    return true
end

-- text boxes a shade darker than the panels, with the same outline
local function styleEntry(e)
    e.backgroundColor = { r = 0.08, g = 0.08, b = 0.08, a = 0.95 }
    e.borderColor = { r = FILL.line[1], g = FILL.line[2], b = FILL.line[3], a = 0.9 }
end

-- orders of the left column of the sell page; "Default" keeps the order of the inventory
local SELL_SORTS = { "Default", "Most", "Fewest", "Dearest", "Cheapest", "Damaged" }
M.sellSort = "Default"

--================================ widgets ======================================--
local Button = ISButton:derive("MZTShopButton")

function Button:render()
    local over = not self.off and self:isMouseOver()
    local c = over and FILL.hover or FILL.idle
    if self.off then c = FILL.off
    elseif self.stop then c = over and FILL.stopHover or FILL.stop
    elseif self.accent then c = over and FILL.goHover or FILL.go
    elseif self.active then c = over and FILL.accentHover or FILL.accent end
    face(self, 0, 0, self.width, self.height, c[1], c[2], c[3], self.off and 0.6 or 1)
    if self.cross then
        local icon, size = getTexture(UI .. "ICON/Icon_False.png"), math.floor(self.height * 0.6)
        if icon then
            self:drawTextureScaled(icon, (self.width - size) / 2, (self.height - size) / 2, size, size, 1, 0.92, 0.92, 0.92)
            return
        end
    end
    local ink = self.off and 0.42 or 0.95
    self:drawTextCentre(fit(self.label, self.width - 8), self.width / 2, (self.height - fontH()) / 2, ink, ink, ink, 1, UIFont.Small)
end

function Button:onMouseUp(x, y)
    if self.shop and self.shop:release() then return true end
    return ISButton.onMouseUp(self, x, y)
end

function Button:onRightMouseUp()
    if self.onRight then self.onRight() end
    return true
end

local function newButton(owner, x, y, w, h, label, fn)
    local b = Button:new(x, y, w, h, "", owner, fn)
    b.label, b.cross = label, label == "X"
    b:setDisplayBackground(false)
    b:initialise()
    owner:addChild(b)
    return b
end

-- CJK has no spaces, so wrap by character, breaking at a space when there is one
local function wrapNow(s, width, maxLines, font)
    local lines, line = {}, ""
    for i = 1, #s do
        local c = string.sub(s, i, i)
        if c == "\n" or (line ~= "" and textW(line .. c, font) > width) then
            if #lines + 1 >= maxLines then
                table.insert(lines, fit(line .. string.sub(s, i), width, font))
                return lines
            end
            local head, tail = string.match(line, "^(.*) ([^ ]*)$")
            if c ~= "\n" and head and head ~= "" and c ~= " " then line, c = head, tail .. c end
            table.insert(lines, line)
            line = (c == " " or c == "\n") and "" or c
        else
            line = line .. c
        end
    end
    if line ~= "" then table.insert(lines, line) end
    return lines
end

local wrapped, wrappedCount = {}, 0
local function wrap(s, width, maxLines, font)
    s = tidy(tostring(s or ""))
    local key = tostring(font) .. "|" .. math.floor(width) .. "|" .. maxLines .. "|" .. s
    if not wrapped[key] then
        if wrappedCount > 600 then wrapped, wrappedCount = {}, 0 end
        wrapped[key], wrappedCount = wrapNow(s, width, maxLines, font), wrappedCount + 1
    end
    return wrapped[key]
end

local function slot(el, x, y, w, h)
    nine(el, "InnerPanel_BG", x, y, w, h, FILL.inner, FILL.inner, FILL.inner, 1)
end

local function drawItem(el, data, x, y, size, alpha)
    if data.iconLoad then ZamazonUI.ensureIcon(data) end
    local icon = data.icon
    if not icon then return end
    local dx, dy, w, h = 0, 0, size, size
    if ZamazonUI.fitIcon then dx, dy, w, h = ZamazonUI.fitIcon(icon, size, size) end
    ZamazonUI.drawIcon(el, icon, x + dx, y + dy, w, h, alpha or 1, 1, 1, 1)
end

-- one line of the scroll view, holding several cards side by side
local Row = ISPanel:derive("MZTShopRow")

function Row:cardAt(x)
    local step = self.cardW + self.gap
    local i = math.floor(x / step) + 1
    if x - (i - 1) * step > self.cardW then return nil end
    return self.data and self.data[i]
end

function Row:prerender()
    if not self.data then return end
    local fh, cw, h = fontH(), self.cardW, self.height
    local hover = self:isMouseOver() and self:cardAt(self:getMouseX())
    local box = math.floor(fh * 2.8)
    for i, data in ipairs(self.data) do
        local x = (i - 1) * (cw + self.gap)
        if data.empty then
            slot(self, x, 0, cw, h)
            if not data.over then
                self:drawTextCentre(fit(data.label or "", cw - 8), x + cw / 2, (h - fh) / 2, 0.5, 0.5, 0.5, 1, UIFont.Small)
            end
        else
            local line = data.selected and FILL.lineSelected or data == hover and FILL.lineHover or FILL.line
            card(self, x, 0, cw, h, (data == hover or data.selected) and FILL.cardHover or FILL.card, line)
            slot(self, x + 8, 8, cw - 16, box)
            drawItem(self, data, x + (cw - box) / 2 + 4, 12, box - 8, data.dim and 0.4 or 1)
            -- colour strip of a paint that has no picture in the game
            for n, c in ipairs(data.swatch or {}) do
                local sw = (cw - 16) / #data.swatch
                self:drawRect(x + 8 + (n - 1) * sw, 8 + box - fh * 0.5, sw, fh * 0.5, data.dim and 0.4 or 1, c[1], c[2], c[3])
            end
            local ty = box + 12
            for n, line in ipairs(wrap(data.name, cw - 16, 2)) do
                self:drawTextCentre(line, x + cw / 2, ty + (n - 1) * fh, 1, 1, 1, 1, UIFont.Small)
            end
            local c = data.rightColor or COLOR.green
            self:drawTextCentre(fit(data.right or "", cw - 8), x + cw / 2, ty + fh * 2, c[1], c[2], c[3], 1, UIFont.Small)
            if data.tag then
                local t = data.tagColor or COLOR.orange
                local label = fit(data.tag, cw - 28)
                self:drawRect(x + 8, 8, textW(label) + 10, fh, 0.9, t[1] * 0.55, t[2] * 0.55, t[3] * 0.55)
                self:drawText(label, x + 13, 8, 1, 1, 1, 1, UIFont.Small)
            end
        end
        if data.over then
            self:drawRect(x, 0, cw, h, 0.4, FILL.stop[1], FILL.stop[2], FILL.stop[3])
            self:drawRectBorder(x, 0, cw, h, 0.9, FILL.stop[1], FILL.stop[2], FILL.stop[3])
            -- over the icon, so the name stays readable
            local oy = data.empty and (h - fh) / 2 or 8 + (box - fh) / 2
            self:drawRect(x + 1, oy, cw - 2, fh, 0.75, 0.25, 0, 0)
            self:drawTextCentre(fit(data.over, cw - 8), x + cw / 2, oy, 1, 0.85, 0.8, 1, UIFont.Small)
        end
    end
end

function Row:onMouseDown(x)
    local data = self:cardAt(x or self:getMouseX())
    if data and data.group then
        self.shop.press = { card = data, grid = self.grid, x = getMouseX(), y = getMouseY() }
    end
    return true
end

function Row:onMouseUp(x)
    if self.shop:release() then return true end
    local data = self:cardAt(x or self:getMouseX())
    if data and not data.empty then self.grid.onPick(data) end
    return true
end

function Row:onRightMouseDown() return true end

function Row:onRightMouseUp(x)
    local data = self:cardAt(x or self:getMouseX())
    if data and not data.empty then self.grid.onPick(data, true) end
    return true
end

--================================ window =======================================--
local Window = ISPanel:derive("MZTShopWindow")
M.Window = Window

-- name -> { title(), shown(w), cards(w, query), pick(w, card, right), detail(w, card), footer(w), enter(w), leave(w), search }
-- detail returns { icon, lines = {{text, color, font, maxLines}}, buttons = {{id, label, fn, accent, off, confirm, once}},
--                  qty, count, onQty(n), entry, draw(w, x, y, width, height) }; icon is a card, head(w) a line for pages without a search
M.pages = M.pages or {}
M.tabOrder = { "buy", "sell", "cart", "offer", "gamble", "bet", "orders", "subs", "drone", "dest", "bank", "list" }

function Window:new(tier)
    local fh = fontH()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local w = math.floor(math.min(sw * 0.94, math.max(fh * 50, 960)))
    local h = math.floor(math.min(sh * 0.92, math.max(fh * 36, 640)))
    local o = ISPanel:new(math.floor((sw - w) / 2), math.floor((sh - h) / 2), w, h)
    setmetatable(o, self)
    self.__index = self
    o.tier, o.background, o.moveWithMouse = tier, false, true
    o.tab, o.category, o.group, o.quantity = "buy", ALL, nil, 1
    o.picked, o.kept = {}, {}   -- tab -> selected card id / card
    o.basket, o.seq = {}, 0     -- group key -> { ids = {itemID -> true}, n, seq }
    return o
end

function Window:button(x, y, w, label, fn)
    local b = newButton(self, x, y, w, self.rowH, label, fn)
    b.shop = self
    return b
end

-- text box with a placeholder and a clear button; the query is polled in update()
function Window:searchBox(x, y, w)
    local e = ISTextEntryBox:new("", x, y, w - self.rowH - 4, self.rowH)
    e.font = UIFont.Small
    styleEntry(e)
    e:initialise()
    e:instantiate()
    self:addChild(e)
    if e.setPlaceholderText then e:setPlaceholderText(text("SearchHint")) end
    e.query = ""
    e.clear = self:button(x + w - self.rowH, y, self.rowH, "X", function() e:setText("") end)
    return e
end

local function readQuery(entry)
    local s = entry:getInternalText()
    if not s or s == "" then s = entry.getText and entry:getText() or "" end
    return string.lower(s or "")
end

local function showSearch(entry, on)
    if not on and entry:isFocused() then entry:unfocus() end
    entry:setVisible(on)
    entry.clear:setVisible(on)
end

-- a slot holding a virtual grid of cards
function Window:grid(x, y, w, h, onPick)
    local fh = fontH()
    local gap, bar = 8, math.floor(fh * 0.6) + 4
    local inner = w - 16 - bar
    local cols = math.max(1, math.floor((inner + gap) / (fh * 7 + gap)))
    local view = NIVirtualScrollView:new(x + 8, y + 8, w - 16, h - 16)
    view:initialise()
    self:addChild(view)
    view.onPick, view.cols = onPick, cols
    view.box = { x = x, y = y, w = w, h = h }
    view.cardW = math.floor((inner - gap * (cols - 1)) / cols)
    view.cardH = math.floor(fh * 2.8) + fh * 3 + 20
    local shop = self
    view:setConfig(view.cardH, gap)
    view:setOnCreateItem(function()
        local row = Row:new(0, 0, inner, view.cardH)
        row.background, row.shop, row.grid, row.cardW, row.gap = false, shop, view, view.cardW, gap
        return row
    end)
    view:setOnUpdateItem(function(row, data) row.data = data end)
    view.onMouseUp = function() return shop:release() end
    return view
end

local function fill(view, cards)
    view.cards = cards
    local rows = {}
    for i, card in ipairs(cards) do
        local n = math.floor((i - 1) / view.cols) + 1
        rows[n] = rows[n] or {}
        table.insert(rows[n], card)
    end
    view:setDataSource(rows, true)
end

function Window:createChildren()
    local fh = fontH()
    local pad = math.floor(fh * 0.5)
    local rowH = math.floor(fh * 1.6)
    self.pad, self.rowH = pad, rowH
    self.headerH = math.max(fontH(UIFont.Medium), rowH) + pad * 2
    local tabY = self.headerH + pad
    local bodyY = tabY + rowH + pad
    local barH = rowH + pad * 2
    local bodyH = self.height - bodyY - barH - pad
    self.tabY, self.bodyY, self.bodyH = tabY, bodyY, bodyH

    self.closeButton = self:button(self.width - pad - rowH, pad, rowH, "X", Window.close)
    self.closeButton.stop = true

    self.tabs = {}
    local shown, total = {}, 0
    for _, name in ipairs(M.tabOrder) do
        local page = M.pages[name]
        if page and (not page.shown or page.shown(self)) then
            local label = page.title()
            local w = textW(label) + fh
            table.insert(shown, { name = name, label = label, w = w })
            total = total + w
        end
    end
    local k = math.min(1, (self.width - pad * 2 - 4 * (#shown - 1)) / math.max(1, total))
    local tx = pad
    for _, t in ipairs(shown) do
        local w = math.floor(t.w * k)
        self.tabs[t.name] = self:button(tx, tabY, w, t.label, function(s) s:setTab(t.name) end)
        tx = tx + w + 4
    end

    local detailW = math.floor(math.min(fh * 15, self.width * 0.32))
    local detailX = self.width - pad - detailW
    self.detailX, self.detailW = detailX, detailW
    local gridY, gridH = bodyY + rowH + pad, bodyH - rowH - pad

    -- buy page: categories on the left
    local list = { { ALL, text("All") } }
    for i, name in ipairs(ZamazonUI.CATEGORY_NAMES) do table.insert(list, { i, name }) end
    if Zamazon.OriginalsList then table.insert(list, { ORIGINALS, zam("ExclTabOrig") }) end
    if ZamazonFurnitureUI then table.insert(list, { FURNITURE, zam("Sub_Furniture") }) end
    if ZamazonShopEdit and ZamazonShopEdit.canEdit() then
        table.insert(list, { HIDDEN, zam("ShopTagHidden") })
        table.insert(list, { PRICED, text("Priced") })
    end
    local catW = 0
    for _, c in ipairs(list) do catW = math.max(catW, textW(c[2])) end
    catW = math.floor(math.min(catW + fh * 1.5, self.width * 0.2))
    local catH = math.floor(math.min(rowH, (bodyH - 4 * (#list - 1)) / #list))
    self.categoryButtons = {}
    for i, c in ipairs(list) do
        local index = c[1]
        local b = self:button(pad, bodyY + (i - 1) * (catH + 4), catW, c[2], function(s) s:setCategory(index) end)
        b:setHeight(catH)
        b.index = index
        b.onRight = function()
            if not ZamazonShopEdit then return end
            if index > 0 then ZamazonShopEdit.openMenu({ catIndex = index })
            elseif index == FURNITURE then ZamazonShopEdit.openMenu({ furnCat = Zamazon.Furn.HIDE_ALL }) end
        end
        self.categoryButtons[i] = b
    end
    local gridX = pad * 2 + catW
    local gridW = detailX - pad - gridX
    local subW = math.floor(math.min(fh * 9, gridW * 0.4))
    self.search = self:searchBox(gridX, bodyY, gridW - subW - pad)
    self.groupButton = self:button(gridX + gridW - subW, bodyY, subW, text("SubAll"), Window.groupMenu)
    self.groupButton.onRight = function()
        if self.category == FURNITURE and self.group and ZamazonShopEdit then
            ZamazonShopEdit.openMenu({ furnCat = Zamazon.Furn.subHideKey(Zamazon.Furn.SUBS[self.group]) })
        end
    end
    local function pick(card, right) self:pick(card, right) end
    self.buyList = self:grid(gridX, gridY, gridW, gridH, pick)

    -- every other page except selling: one wide grid
    local wideW = detailX - pad * 2
    self.pageSearch = self:searchBox(pad, bodyY, wideW)
    self.pageList = self:grid(pad, gridY, wideW, gridH, pick)

    -- detail column: a pool of buttons, a quantity row and a number box
    local inX, inW = detailX + pad, detailW - pad * 2
    self.inX, self.inW = inX, inW
    self.actions = {}
    for i = 1, MAX_ACTIONS do self.actions[i] = self:button(inX, bodyY, inW, "", function(s) s:act(i) end) end
    self.minusButton = self:button(inX, bodyY, rowH, "-", function(s) s:addQuantity(-1) end)
    self.tenButton = self:button(inX + inW - rowH * 2, bodyY, rowH * 2, "+10", function(s) s:addQuantity(10) end)
    self.plusButton = self:button(self.tenButton.x - pad - rowH, bodyY, rowH, "+", function(s) s:addQuantity(1) end)
    self.entry = ISTextEntryBox:new("", inX, bodyY, inW, rowH)
    self.entry.font = UIFont.Small
    styleEntry(self.entry)
    self.entry:initialise()
    self.entry:instantiate()
    if self.entry.setOnlyNumbers then self.entry:setOnlyNumbers(true) end
    self:addChild(self.entry)

    -- sell page: what the player has, and the slots to drop things into
    local half = math.floor((self.width - pad * 3) / 2)
    local titleH = fh + pad
    self.halfW, self.basketX = half, pad * 2 + half
    -- the two buttons are as wide as their longest label, the search box takes the rest
    local sortLabels, groupLabels = {}, { text("All") }
    for _, sort in ipairs(SELL_SORTS) do table.insert(sortLabels, text("Sort" .. sort)) end
    for _, name in ipairs(ZamazonUI.CATEGORY_NAMES) do table.insert(groupLabels, name) end
    local function widthFor(labels)
        local widest = 0
        for _, s in ipairs(labels) do widest = math.max(widest, textW(s)) end
        return math.min(widest + fh, subW)
    end
    local sortW, groupW = widthFor(sortLabels), widthFor(groupLabels)
    self.sellSearch = self:searchBox(pad, bodyY + titleH, half - sortW - groupW - pad * 2)
    self.sellGroupButton = self:button(pad + half - groupW, bodyY + titleH, groupW, text("All"), Window.sellMenu)
    self.sellSortButton = self:button(self.sellGroupButton.x - pad - sortW, bodyY + titleH, sortW, text("Sort" .. M.sellSort), Window.sortMenu)
    local ownedY = titleH + rowH + pad
    self.ownedList = self:grid(pad, bodyY + ownedY, half, bodyH - ownedY, function(row, one)
        if not one and isShiftKeyDown() then self:askAmount(row) else self:basketAdd(row, one and 1 or nil) end
    end)
    self.basketList = self:grid(self.basketX, bodyY + titleH, half, bodyH - titleH, function(row, one) self:basketRemove(row, one) end)
    local by = self.height - pad - rowH
    self.footY = by
    local sellW = math.max(textW(text("SellNow")), textW(text("ConfirmSell", "9999999"))) + fh * 2
    self.sellButton = self:button(self.width - pad - sellW, by, sellW, text("SellNow"), Window.onSell)
    self.sellButton.accent = true
    local clearW = textW(text("Clear")) + fh * 2
    self.clearButton = self:button(self.sellButton.x - pad - clearW, by, clearW, text("Clear"),
        function(s) s.basket, s.sellAt = {}, nil; s:refreshSell() end)
    local addW = textW(text("AddAll")) + fh * 2
    self.addAllButton = self:button(self.clearButton.x - pad - addW, by, addW, text("AddAll"), Window.addAll)

    self:setTab(self.tab)
end

function Window:setTab(tab)
    if not self.tabs[tab] then tab = "buy" end
    local old = M.pages[self.tab]
    if self.tab ~= tab and old and old.leave then old.leave(self) end
    self.tab, self.arm, self.sellAt, self.quantity, self.press, self.dragCard = tab, nil, nil, 1, nil, nil
    self.current = self.kept[tab]
    for name, b in pairs(self.tabs) do b.active = name == tab end
    local page = M.pages[tab]
    local buy, sell = tab == "buy", tab == "sell"
    for _, b in ipairs(self.categoryButtons) do b:setVisible(buy) end
    showSearch(self.search, buy)
    showSearch(self.sellSearch, sell)
    showSearch(self.pageSearch, not buy and not sell and page.search == true)
    self.groupButton:setVisible(buy)
    self.buyList:setVisible(buy)
    self.pageList:setVisible(not buy and not sell)
    self.pageSearch:setText("")
    self.pageSearch.query = ""
    if self.entry:isFocused() then self.entry:unfocus() end
    self.entry:setText("")
    for _, el in ipairs({ self.ownedList, self.basketList, self.sellButton, self.clearButton, self.addAllButton, self.sellGroupButton, self.sellSortButton }) do
        el:setVisible(sell)
    end
    if page.enter then page.enter(self) end
    if sell then self:refreshSell() else self:refreshCards() end
    self:refreshDetail()
end

-- the list the current page shows
function Window:view()
    return self.tab == "buy" and self.buyList or self.pageList
end

function Window:refreshCards()
    if self.tab == "sell" then return end
    local page, view = M.pages[self.tab], self:view()
    local cards = page.cards(self, self.tab == "buy" and self.search.query or self.pageSearch.query)
    local id, found = self.picked[self.tab], nil
    for _, card in ipairs(cards) do
        card.selected = id ~= nil and card.id == id
        if card.selected then found = card end
    end
    -- a catalogue choice stays while another category or search is shown
    self.current = found or (self.tab == "buy" and self.kept.buy) or nil
    self.kept[self.tab] = self.current
    fill(view, cards)
    self.cardsAt = now()
end

function Window:pick(card, right)
    local page = M.pages[self.tab]
    if page.pick and page.pick(self, card, right) then
        self:refreshCards()
        self:refreshDetail()
        return
    end
    if self.current then self.current.selected = false end
    self.picked[self.tab], self.current, self.kept[self.tab] = card.id, card, card
    self.quantity, self.arm = 1, nil
    card.selected = true
    self:refreshDetail()
end

function Window:addQuantity(n)
    local limit = self.detail and self.detail.qty or 1
    self.quantity = math.max(1, math.min(self.quantity + n, limit))
    if self.detail and self.detail.onQty then self.detail.onQty(self.quantity) end
    self.arm = nil
    self:refreshDetail()
end

function Window:refreshDetail()
    local page = M.pages[self.tab]
    local d = page.detail and page.detail(self, self.current) or {}
    self.detail, self.detailAt = d, now()
    if d.count then self.quantity = d.count end
    -- the question lasts exactly as long as its label
    if self.arm and now() - self.arm.at > CONFIRM_MS then self.arm = nil end
    local y = self.bodyY + self.bodyH
    for i, b in ipairs(self.actions) do
        local def = d.buttons and d.buttons[i]
        b:setVisible(def ~= nil)
        if def then
            y = y - self.pad / 2 - self.rowH
            b:setY(y)
            local armed = self.arm and self.arm.id == def.id
            b.label, b.accent, b.off = armed and def.confirm or def.label, def.accent, def.off
        end
    end
    for _, b in ipairs({ self.minusButton, self.plusButton, self.tenButton }) do b:setVisible(d.qty ~= nil) end
    if d.qty then
        y = y - self.pad / 2 - self.rowH
        for _, b in ipairs({ self.minusButton, self.plusButton, self.tenButton }) do b:setY(y) end
        self.qtyY = y
    end
    self.entry:setVisible(d.entry ~= nil)
    if d.entry then
        y = y - self.pad / 2 - self.rowH
        self.entry:setY(y)
    end
    self.detailBottom = y - self.pad
end

-- runs a detail button; ones that spend something need a second click
function Window:act(i)
    local def = self.detail and self.detail.buttons and self.detail.buttons[i]
    if not def or def.off then return end
    -- one click too many does not start the next purchase
    if def.once and self.paidAt and now() - self.paidAt < BUY_GAP_MS then return end
    if def.confirm then
        local armed = self.arm
        if not armed or armed.id ~= def.id then
            self.arm = { id = def.id, at = now() }
            self:refreshDetail()
            return
        end
        self.arm = nil
    end
    if def.once then self.paidAt = now() end
    def.fn()
    if M.instance() == self then
        self:refreshCards()
        self:refreshDetail()
    end
end

--================================ buying =======================================--
local function addRow(build, card, category)
    if not card then return end
    card.category, card.id = category, card.fullType
    card.search = string.lower(tostring(card.name) .. " " .. tostring(card.fullType) .. " " .. (card.searchText or ""))
    build.seen[card.fullType] = card
    table.insert(build.rows, card)
end

-- the catalogue is large, so rows are built a few milliseconds per frame
function Window:buildStep()
    if M.rows then return true end
    if not Zamazon.refined then
        Zamazon.refineBegin()
        Zamazon.refineStep(BUILD_MS)
        return false
    end
    local build = M.build or { cat = 1, i = 1, rows = {}, seen = {} }
    M.build = build
    local deadline = now() + BUILD_MS
    while build.cat <= #Zamazon.CATEGORY_LIST do
        local id = Zamazon.CATEGORY_LIST[build.cat].id
        local entries = Zamazon.Catalog[id] or {}
        local entry = entries[build.i]
        if entry then
            if not entry.furniture then addRow(build, ZamazonUI.cardForType(entry.fullType), build.cat) end
        else
            if id == Zamazon.CAT_VEHICLES then build.cars = build.cars or Zamazon.getVehicles() or {} end
            local info = build.cars and build.cars[build.i - #entries]
            if info then
                local ok, card = pcall(ZamazonVehicleCards.buildOne, info, build.cat)
                if ok then addRow(build, card, build.cat) end
            else
                build.cat, build.i, build.cars = build.cat + 1, 0, nil
            end
        end
        build.i = build.i + 1
        if now() >= deadline then return false end
    end
    if not build.originals then
        build.originals = true
        for _, entry in ipairs(Zamazon.OriginalsList or {}) do
            if not build.seen[entry.fullType] then addRow(build, ZamazonUI.cardForType(entry.fullType), ORIGINALS) end
            if build.seen[entry.fullType] then build.seen[entry.fullType].shopOriginal = true end
        end
    end
    if ZamazonFurnitureUI and not build.furniture then
        local ok, done = pcall(ZamazonFurnitureUI.step, BUILD_MS)
        if ok and not done then return false end
        build.furniture = true
        for _, card in ipairs(ok and ZamazonFurnitureUI.cards() or {}) do addRow(build, card, FURNITURE) end
    end
    M.rows, M.build = build.rows, nil
    return true
end

local function hiddenRow(row)
    if ZamazonShopEdit then
        if ZamazonShopEdit.cardOff(row) then return true end
    elseif not row.isVehicle and Zamazon.isHiddenType(row.fullType) then
        return true
    end
    if row.isVehicle then return Zamazon.isHiddenCar(row.fullType) end
    return Zamazon.originalHidden(row.fullType)
end

function Window:inCategory(row, query)
    if self.category == HIDDEN then return row.hiddenNow end
    if self.category == PRICED then return ZamazonShopEdit.cardPriced(row) end
    -- a search stays inside the chosen category; under "all" it finds furniture too
    if self.category == ALL then return query ~= "" or row.category ~= FURNITURE end
    if self.category == ORIGINALS then return row.shopOriginal == true end
    return row.category == self.category and (not self.group or row.subGroup == self.group)
end

local function groupName(category, group)
    if group == ZamazonUI.BROKEN_GROUP then return zam("Sub_Broken") end
    if group == ZamazonUI.CRAFTED_GROUP then return zam("Sub_Crafted") end
    if category == FURNITURE and ZamazonFurnitureUI then return ZamazonFurnitureUI.subName(group) end
    local labels = ZamazonUI.CATEGORY_SUBFILTERS and ZamazonUI.CATEGORY_SUBFILTERS[category]
    return labels and labels[group]
end

function Window:groupMenu()
    local count, order = {}, {}
    for _, row in ipairs(M.rows or {}) do
        local g = row.category == self.category and row.subGroup
        if g and groupName(self.category, g) then
            if not count[g] then table.insert(order, g) end
            count[g] = (count[g] or 0) + 1
        end
    end
    table.sort(order)
    local menu = ISContextMenu.get(0, getMouseX(), getMouseY())
    local function choose(_, group)
        self.group, self.buyList.scrollOffset = group, 0
        self:refreshCards()
    end
    menu:addOption(text("SubAll"), nil, choose, nil)
    for _, g in ipairs(order) do menu:addOption(groupName(self.category, g) .. " (" .. count[g] .. ")", nil, choose, g) end
end

function Window:setCategory(index)
    self.category, self.group = index, nil
    self.search:setText("")
    self.search.query = ""
    self.buyList.scrollOffset = 0
    self:refreshCards()
end

-- unit price, fee, coupon and danger surcharge, exactly as the mod shows them
function M.quote(w, card, qty)
    local base = card.cartFee and Zamazon.Cart.total() or (Zamazon.shownUnit(card, "buy") or 0) * qty
    local fee = ZamazonWindow.cardFee(card)
    local options, coupon, save = {}, nil, 0
    if Zamazon.couponCtx then
        options = Zamazon.couponOptions(Zamazon.couponCtx(card, qty))
        for _, g in ipairs(options) do
            if w.coupon == g.ft .. "|" .. tostring(g.cat) then coupon, save = g, g.save end
        end
    end
    local danger = ZamazonWindow.cardDanger(card, base + fee - save)
    return { base = base, fee = fee, danger = danger, save = save, options = options, total = base + fee - save + danger,
        coupon = coupon and { id = coupon.item:getID(), key = Zamazon.couponKey(coupon.ft, save) } or nil, chosen = coupon }
end

function M.canPay(total)
    if Zamazon.playerMoney(getPlayer()) >= total then return true end
    Zamazon.toast(zam("ToastNoMoney"), "error")
    return false
end

function M.costLines(lines, q)
    if q.fee > 0 then table.insert(lines, { text("Fee", tostring(q.fee)), COLOR.dim }) end
    if q.danger > 0 then table.insert(lines, { text("Danger", tostring(q.danger)), COLOR.red }) end
    if q.save > 0 then table.insert(lines, { text("Saved", tostring(q.save)), COLOR.green }) end
end

-- coupon and silent-delivery buttons, shared by the buy, offer and cart pages
function M.payOptions(w, buttons, q)
    if #q.options > 0 then
        local label = q.chosen and Zamazon.couponShort(q.chosen.ft, q.chosen.cat) or zam("CouponNone")
        table.insert(buttons, { id = "coupon", label = text("Coupon", label), fn = function()
            local menu = ISContextMenu.get(0, getMouseX(), getMouseY())
            local function choose(_, key) w.coupon, w.detailAt = key, nil end
            menu:addOption(zam("CouponNone"), nil, choose, nil)
            for _, g in ipairs(q.options) do
                menu:addOption(tidy(Zamazon.couponShort(g.ft, g.cat) .. " x" .. g.count .. "  -$" .. g.save), nil, choose,
                    g.ft .. "|" .. tostring(g.cat))
            end
        end })
    end
    local silent = Zamazon.silentState and Zamazon.silentState()
    if silent == "on" or silent == "off" then
        table.insert(buttons, { id = "silent", label = text(silent == "on" and "SilentOn" or "SilentOff"),
            fn = function() Zamazon.setSilentPref(silent ~= "on") end })
    end
end

-- the mod's own sound, silent when its option is off
function M.buySound()
    if ZamazonConfirmPanel and ZamazonConfirmPanel.playBuySound then ZamazonConfirmPanel.playBuySound() end
end

function M.addToCart(card, qty)
    local ok, why = Zamazon.Cart.add(card, qty)
    if ok then
        Zamazon.toast(text("InCart", card.name, tostring(qty)), "ok")
    elseif why == "full" then
        Zamazon.toast(zam("CartFull", tostring(#Zamazon.Cart.lines)), "error")
    end
    return ok
end

function M.needsConfirm(mode) return not Zamazon.isConfirmOn or Zamazon.isConfirmOn(mode) end

-- the buy column for a catalogue, vehicle or special-offer card
function M.buyDetail(w, card)
    if not card then return { lines = { { M.rows and text("Pick") or text("Loading"), COLOR.dim } } } end
    if card.lazyInit then
        local init = card.lazyInit
        card.lazyInit = nil
        pcall(init, card)
    end
    local limit = card.isVehicle and 1 or Zamazon.maxQty()
    if card.offerKind then limit = math.max(1, math.min(limit, card.offerLeft or 1)) end
    w.quantity = math.min(w.quantity, limit)
    local qty = w.quantity
    local q = M.quote(w, card, qty)
    local lines = { { card.name, COLOR.white, UIFont.Medium, 2 },
        { text("Unit", tostring(Zamazon.shownUnit(card, "buy") or "?")), COLOR.green } }
    for _, extra in ipairs(card.extraLines or {}) do table.insert(lines, extra) end
    -- market events and sale days
    local eco = Zamazon.ecoShowInfo and Zamazon.ecoShowInfo(card, "buy")
    if eco then
        table.insert(lines, { zam("EcoBefore") .. " $" .. eco.old .. "  (" .. (eco.pct > 0 and "+" or "") .. eco.pct .. "%)",
            eco.pct > 0 and COLOR.red or COLOR.green })
    end
    M.costLines(lines, q)
    local desc = card.desc
    if ZamazonFacts and ZamazonFacts.pick and not card.descLines then
        -- the mod measures with its own 14 px letters
        local ok, facts = pcall(ZamazonFacts.pick, card, math.floor(w.inW * 14 / fontH()), 8)
        desc = ok and facts or desc
    end
    if not desc and card.descLines then
        local parts = {}
        for _, l in ipairs(card.descLines) do table.insert(parts, type(l) == "table" and tostring(l.text or l[1] or "") or tostring(l)) end
        desc = table.concat(parts, " ")
    end
    if desc then table.insert(lines, { desc, COLOR.dim, nil, 8 }) end
    local buttons = {}
    table.insert(buttons, { id = "buy", once = true, accent = true, off = card.locked,
        label = card.locked or text("BuyFor", tostring(q.total)),
        -- a danger surcharge always asks, like in the original
        confirm = (q.danger > 0 or M.needsConfirm("buy")) and text("Confirm", tostring(q.total)) or nil,
        fn = function()
            if not M.canPay(q.total) then return end
            w.coupon = nil
            M.buySound()
            if card.isVehicle then
                Zamazon.request("buy", { tier = w.tier, fullType = card.fullType, vehicle = true, skin = card.skinIndex, offer = card.offerKind })
            else
                local subbed = Zamazon.clientSubbed()
                Zamazon.request("buy", { tier = w.tier, fullType = card.fullType, qty = qty, danger = q.danger, offer = card.offerKind,
                    eco = card.offerKind and Zamazon.offerKey(card.fullType, false, subbed) or Zamazon.buyKey(card.fullType, subbed),
                    coupon = q.coupon, silent = Zamazon.silentSend() })
            end
        end })
    if not card.isVehicle and not card.offerKind and Zamazon.Cart then
        table.insert(buttons, { id = "cart", label = zam("CartAdd"), fn = function() M.addToCart(card, qty) end })
    end
    if card.variants and #card.variants > 1 then
        local at = card.variantIndex or 1
        table.insert(buttons, { id = "skin", label = text("Skin", card.variants[at].label or tostring(at)), fn = function()
            local menu = ISContextMenu.get(0, getMouseX(), getMouseY())
            for i, v in ipairs(card.variants) do
                menu:addOption(tostring(v.label or i), nil, function()
                    ZamazonVariants.select(card, i)
                    w.detailAt = nil
                end)
            end
        end })
    end
    M.payOptions(w, buttons, q)
    return { icon = card, lines = lines, buttons = buttons, qty = limit > 1 and limit or nil }
end

M.pages.buy = {
    title = function() return text("Buy") end,
    cards = function(w, query)
        local shown = {}
        local admin = ZamazonShopEdit and ZamazonShopEdit.canEdit()
        for _, row in ipairs(M.rows or {}) do
            row.hiddenNow = hiddenRow(row)
            if (admin or not row.hiddenNow) and w:inCategory(row, query) and matches(row.search, query) then
                local entry = row.isVehicle and Zamazon.getVehicle(row.fullType) or Zamazon.CatalogByType[row.fullType]
                row.price = entry and entry.price or row.price
                row.right = "$" .. tostring(Zamazon.shownUnit(row, "buy"))
                row.tag = row.hiddenNow and zam("ShopTagHidden") or nil
                row.dim = row.hiddenNow
                table.insert(shown, row)
            end
        end
        for _, b in ipairs(w.categoryButtons) do b.active = b.index == w.category end
        w.groupButton.label = w.group and groupName(w.category, w.group) or text("SubAll")
        w.shownCount = #shown
        return shown
    end,
    pick = function(w, card, right)
        if not right then return false end
        if ZamazonShopEdit and ZamazonShopEdit.openMenu(card) then return true end
        if not card.isVehicle and Zamazon.Cart then M.addToCart(card, 1) end
        return true
    end,
    detail = function(w, card) return M.buyDetail(w, card) end,
    footer = function(w)
        if not M.rows then return text("Loading") end
        local sale = Zamazon.clientSaleNow and Zamazon.clientSaleNow()
        local found = text("Found", tostring(w.shownCount or 0))
        if not sale then return found end
        return found .. "    " .. zam("SaleName_" .. sale.id) .. "  -" .. tostring(Zamazon.saleDayPct(sale)) .. "%  "
            .. Zamazon.saleScopeText(sale) .. "  " .. Zamazon.orderLeftText(Zamazon.saleLeftHours(sale))
    end,
}

--================================ selling ======================================--
M.pages.sell = { title = function() return text("Sell") end }

local function collect(container, player, out, depth, wanted)
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if wanted(item, player) then
            table.insert(out, item)
        elseif depth < 4 and item.IsInventoryContainer and item:IsInventoryContainer() then
            collect(item:getInventory(), player, out, depth + 1, wanted)
        end
    end
end

-- a card can stand for several item types; the one of a piece the player can stake, as the server knows it
function M.stakeType(card)
    local held, player = {}, getPlayer()
    MZTShop.withPartials(collect, player:getInventory(), player, held, 0, Zamazon.itemSellable)
    for _, item in ipairs(held) do
        local key = MZTShop.itemKey(item)
        local entry = Zamazon.CatalogByType[key]
        if entry and entry.fullType == card.fullType and Zamazon.itemBroken(item) == (card.broken == true) then
            return MZTShop.serverType(key)
        end
    end
    return card.fullType
end

-- what the shop would take from the inventory, one group per card of the catalogue. A card can stand for several item types
-- (all newspapers are one card), so each piece keeps its own type for the sale
function Window:scan()
    local items, groups, order, byId = {}, {}, {}, {}
    if not Zamazon.refined then Zamazon.refineCatalog() end
    local player = getPlayer()
    local main = player:getInventory()
    MZTShop.withPartials(collect, main, player, items, 0, Zamazon.itemSellableShop)
    for _, item in ipairs(items) do
        local own = MZTShop.itemKey(item)
        local entry = Zamazon.CatalogByType[own]
        if entry then
            local broken = Zamazon.itemBroken(item)
            local key = entry.fullType .. (broken and "#broken" or "")
            local g = groups[key]
            if not g then
                g = { key = key, entry = entry, fullType = entry.fullType, broken = broken, names = {}, named = {}, own = {},
                    icon = item:getTex(), ids = {}, packed = {}, health = {}, worst = 1 }
                groups[key] = g
                table.insert(order, g)
            end
            local title = item:getDisplayName()
            if not g.named[title] then
                g.named[title] = true
                table.insert(g.names, title)
            end
            table.insert(item:getContainer() == main and g.ids or g.packed, item:getID())
            g.own[item:getID()] = MZTShop.serverType(own)
            local max = item:getConditionMax()
            local health = max > 0 and math.max(0, math.min(1, item:getCondition() / max)) or 1
            g.health[item:getID()], g.worst = health, math.min(g.worst, health)
            byId[item:getID()] = g
        end
    end
    for _, g in ipairs(order) do
        -- part of a stack is taken from the main inventory first, then from the bags carried
        for _, id in ipairs(g.packed) do table.insert(g.ids, id) end
        -- pieces with titles of their own (dated newspapers): the card names the product, the search finds every title
        local name = #g.names > 1 and (g.entry.name or g.entry.whole and g.entry.whole.name) or g.names[1]
        if g.broken then name = name .. " " .. zam("BrokenSuffix") end
        if g.entry.partial then name = name .. " " .. text("NotFull") end
        g.base = name
        g.search = string.lower(name .. " " .. table.concat(g.names, " ") .. " " .. g.fullType)
    end
    return groups, order, byId
end

function Window:sellUnit(group)
    return ZamazonUI.getSellPrice(group.entry.price, group.broken, group.fullType)
end

-- whether a stack belongs to the category and the search shown on the left
function Window:sellShown(g)
    return (not self.sellCategory or g.entry.categoryId == self.sellCategory) and matches(g.search, self.sellSearch.query)
end

function Window:sortMenu()
    local menu = ISContextMenu.get(0, getMouseX(), getMouseY())
    local function choose(_, sort)
        M.sellSort, self.ownedList.scrollOffset = sort, 0
        self.sellSortButton.label = text("Sort" .. sort)
        self:refreshSell()
    end
    for _, sort in ipairs(SELL_SORTS) do menu:addOption(text("Sort" .. sort), nil, choose, sort) end
end

-- rows: { g, n = pieces still on the left, unit = price of one }
local function sortOwned(rows, sort)
    if sort == "Default" then return end
    for i, r in ipairs(rows) do
        r.at = i
        if sort == "Most" then r.rank = -r.n
        elseif sort == "Fewest" then r.rank = r.n
        elseif sort == "Dearest" then r.rank = -r.unit
        elseif sort == "Cheapest" then r.rank = r.unit
        else r.rank = r.worst end
    end
    table.sort(rows, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.at < b.at
    end)
end

function Window:sellMenu()
    local count = {}
    for _, g in ipairs(self.order or {}) do
        local id = g.entry.categoryId
        if id then count[id] = (count[id] or 0) + 1 end
    end
    local menu = ISContextMenu.get(0, getMouseX(), getMouseY())
    local function choose(_, id, name)
        self.sellCategory, self.ownedList.scrollOffset = id, 0
        self.sellGroupButton.label = name or text("All")
        self:refreshSell()
    end
    menu:addOption(text("All"), nil, choose, nil)
    for i, cat in ipairs(Zamazon.CATEGORY_LIST) do
        local name = ZamazonUI.CATEGORY_NAMES[i]
        if count[cat.id] then menu:addOption(name .. " (" .. count[cat.id] .. ")", nil, choose, cat.id, name) end
    end
end

-- how many sell slots work now, and how many the scanner has in a whole day (nil = no daily limit).
-- MZTZamazonSellSlots.lua enforces the same rule on the server.
function Window:slotLimit()
    local left = Zamazon.getScannerUsesLeft(getPlayer(), self.tier)
    if not left then return MAX_SELL_LINES, nil end
    return left, math.max(left, math.floor(tonumber(Zamazon.sb("BasicDailyUses", 10)) or 10))
end

-- a type listed at this price or more is only sold after a question that names it
M.VALUABLE = 2000
M.valuableDialog = {}

-- the valuable stacks among these basket keys, dearest first, and a key that changes with their pieces
function Window:valuables(keys)
    local dear, ids = {}, {}
    for _, key in ipairs(keys) do
        local g, chosen = self.groups[key], self.basket[key]
        if (g.entry.price or 0) >= M.VALUABLE then
            table.insert(dear, { group = g, name = g.base, n = chosen.n, price = g.entry.price, amount = self:sellUnit(g) * chosen.n })
            for id in pairs(chosen.ids) do table.insert(ids, id) end
        end
    end
    table.sort(dear, function(a, b)
        if a.price ~= b.price then return a.price > b.price end
        return a.group.key < b.group.key
    end)
    table.sort(ids)
    return dear, table.concat(ids, ",")
end

-- basket keys in the order they were put in; the first ones get the usable slots
function Window:basketOrder()
    local keys = {}
    for key in pairs(self.basket) do table.insert(keys, key) end
    table.sort(keys, function(a, b) return self.basket[a].seq < self.basket[b].seq end)
    return keys
end

function Window:refreshSell()
    local groups, order, byId = self:scan()
    self.groups, self.order, self.byId = groups, order, byId
    for key, chosen in pairs(self.basket) do
        local kept, n = {}, 0
        for _, id in ipairs(groups[key] and groups[key].ids or {}) do
            if chosen.ids[id] then kept[id], n = true, n + 1 end
        end
        if n == 0 then self.basket[key] = nil else chosen.ids, chosen.n = kept, n end
    end
    local function card(g, count, amount)
        return { group = g, fullType = g.fullType, icon = g.icon, name = g.base .. " x" .. count, right = "$" .. tostring(amount) }
    end
    local owned, basket, total, pieces = {}, {}, 0, 0
    local rows, damaged = {}, M.sellSort == "Damaged"
    for _, g in ipairs(order) do
        local chosen = self.basket[g.key]
        local n = chosen and chosen.n or 0
        if #g.ids > n and self:sellShown(g) then
            local worst = 1
            for _, id in ipairs(g.ids) do
                if not (chosen and chosen.ids[id]) then worst = math.min(worst, g.health[id]) end
            end
            table.insert(rows, { g = g, n = #g.ids - n, unit = self:sellUnit(g), worst = worst })
        end
        -- the stack hands out its pieces in this order until the next scan: most damaged first
        if damaged and g.worst < 1 then
            local at = {}
            for i, id in ipairs(g.ids) do at[id] = i end
            table.sort(g.ids, function(a, b)
                if g.health[a] ~= g.health[b] then return g.health[a] < g.health[b] end
                return at[a] < at[b]
            end)
        end
    end
    sortOwned(rows, M.sellSort)
    for _, r in ipairs(rows) do
        local c = card(r.g, r.n, r.unit)
        if damaged and r.worst < 1 then c.right = math.floor(r.worst * 100) .. "%  " .. c.right end
        table.insert(owned, c)
    end
    local limit, daily = self:slotLimit()
    local keys = self:basketOrder()
    for i, key in ipairs(keys) do
        local g, n = groups[key], self.basket[key].n
        local c = card(g, n, self:sellUnit(g) * n)
        if i > limit then
            c.over = text("Over")
        else
            total, pieces = total + self:sellUnit(g) * n, pieces + n
        end
        table.insert(basket, c)
    end
    self.sellTotal, self.sellPieces = total, pieces
    self.slotsUsed, self.slotsMax, self.slotsDaily = #keys, limit, daily
    -- empty slots: usable ones, then the locked rest of the day in red
    local cols = self.basketList.cols
    local want = daily and math.max(daily, #keys) or #keys + 1
    want = math.max(cols * 2, math.ceil(want / cols) * cols)
    for i = #basket + 1, want do
        table.insert(basket, { empty = true, label = i == #keys + 1 and text("DropHere") or "", over = i > limit and text("Locked") or nil })
    end
    fill(self.ownedList, owned)
    fill(self.basketList, basket)
    self.refreshedAt = now()
end

-- adds one item id to the basket, within the server's per-type and line limits. False and why when it stays out
function Window:put(group, id)
    local chosen = self.basket[group.key]
    if not chosen then
        local lines = 0
        for _ in pairs(self.basket) do lines = lines + 1 end
        if lines >= MAX_SELL_LINES then return false, "lines" end
        self.seq = self.seq + 1
        chosen = { ids = {}, n = 0, seq = self.seq }
        self.basket[group.key] = chosen
    end
    if chosen.ids[id] then return false, "already" end
    if chosen.n >= Zamazon.maxSellQty() then return false, "typeLimit" end
    chosen.ids[id], chosen.n = true, chosen.n + 1
    return true
end

-- put() with a tally for the log
function Window:putCounted(tally, group, id)
    local ok, why = self:put(group, id)
    why = ok and "added" or why
    tally[why] = (tally[why] or 0) + 1
    return ok
end

function Window:logBasket(what, tally)
    MZTShop.log("client " .. what .. ": added=" .. (tally.added or 0) .. " already=" .. (tally.already or 0)
        .. " overTypeLimit=" .. (tally.typeLimit or 0) .. " overLineLimit=" .. (tally.lines or 0) .. " refused=" .. (tally.refused or 0)
        .. " | basket stacks=" .. tostring(self.slotsUsed) .. " usable=" .. tostring(self.slotsMax) .. " tier=" .. tostring(self.tier)
        .. " perType=" .. tostring(Zamazon.maxSellQty()))
end

-- why the shop does not take an item dropped on the window
local function refusal(item, player)
    local ok, why = pcall(function()
        local key = MZTShop.itemKey(item)
        if string.find(key, "^Moveables%.") and not Zamazon.fullTypeSellableShop(key) then return "furniture" end
        if not Zamazon.CatalogByType[key] then return "notInCatalogue" end
        if not Zamazon.fullTypeSellableShop(key) then return "typeNotBought" end
        if item:isFavorite() then return "favourite" end
        if player:isEquipped(item) or player:isEquippedClothing(item) then return "equipped" end
        if item:IsInventoryContainer() and item:getInventory():getItems():size() > 0 then return "notEmpty" end
        if item:getOutermostContainer() ~= player:getInventory() then return "notCarried" end
        return "otherRule"
    end)
    return ok and why or "unknown"
end

-- the texts for those reasons; the ones not listed read RefusedOther
local REFUSED = { furniture = "RefusedFurniture", notInCatalogue = "RefusedType", typeNotBought = "RefusedType",
    favourite = "RefusedFavourite", equipped = "RefusedEquipped", notEmpty = "RefusedNotEmpty", notCarried = "RefusedNotCarried" }
local MAX_NAMED = 3

-- one message per reason, naming the items it holds for
local function tellRefused(refused, reasons)
    local order, byText = {}, {}
    for _, item in ipairs(refused) do
        local key = REFUSED[reasons[item]] or "RefusedOther"
        local r = byText[key]
        if not r then
            r = { key = key, names = {}, seen = {}, pieces = 0 }
            byText[key] = r
            table.insert(order, r)
        end
        r.pieces = r.pieces + 1
        local name = item:getDisplayName()
        if not r.seen[name] then
            r.seen[name] = true
            table.insert(r.names, name)
        end
    end
    for _, r in ipairs(order) do
        local names = table.concat(r.names, " / ", 1, math.min(#r.names, MAX_NAMED))
        if #r.names > MAX_NAMED then names = text("RefusedMore", names, tostring(r.pieces)) end
        Zamazon.toast(text("Refused", names, text(r.key)), "error")
    end
end

-- count: how many to add, nil = the whole stack
function Window:basketAdd(row, count)
    local group, added, tally = self.groups[row.group.key], 0, {}
    for _, id in ipairs(group and group.ids or {}) do
        if count and added >= count then break end
        if self:putCounted(tally, group, id) then added = added + 1 end
    end
    self.sellAt = nil
    self:refreshSell()
    self:logBasket("add " .. row.group.key .. " x" .. tostring(count or "all"), tally)
end

function Window:askAmount(row)
    M.dialog({ title = row.name, icon = row.icon, entry = { text = "", max = 4, numbers = true, hint = text("HowMany") },
        buttons = { { label = text("PutIn"), accent = true, fn = function(win)
            local n = math.floor(tonumber(win:typed()) or 0)
            if n > 0 and M.instance() == self then self:basketAdd(row, n) end
        end }, { label = getText("UI_Cancel") } } })
end

function Window:basketRemove(row, one)
    local chosen = self.basket[row.group.key]
    if chosen and one then
        -- the piece that would have been put in last, so the ones out of bags leave first
        local ids = self.groups[row.group.key].ids
        for i = #ids, 1, -1 do
            if chosen.ids[ids[i]] then
                chosen.ids[ids[i]], chosen.n = nil, chosen.n - 1
                break
            end
        end
    elseif chosen then
        self.basket[row.group.key] = nil
    end
    self.sellAt = nil
    self:refreshSell()
end

-- everything the search shows, most valuable stacks first so they get the usable slots
function Window:addAll()
    self:refreshSell()
    local list = {}
    for _, g in ipairs(self.order) do
        if self:sellShown(g) then
            table.insert(list, { g = g, worth = self:sellUnit(g) * math.min(#g.ids, Zamazon.maxSellQty()) })
        end
    end
    table.sort(list, function(a, b)
        if a.worth ~= b.worth then return a.worth > b.worth end
        return a.g.key < b.g.key
    end)
    local tally = {}
    for _, e in ipairs(list) do
        for _, id in ipairs(e.g.ids) do self:putCounted(tally, e.g, id) end
    end
    self.sellAt = nil
    self:refreshSell()
    self:logBasket("add everything shown (" .. #list .. " stacks)", tally)
end

-- mouse released: ends a card drag or an inventory drag; true when it was one
function Window:release()
    local card, press = self.dragCard, self.press
    self.press, self.dragCard = nil, nil
    if card and press then
        local x, y = getMouseX() - self:getAbsoluteX(), getMouseY() - self:getAbsoluteY()
        self:refreshSell()
        if press.grid == self.ownedList and inBox(self.basketList.box, x, y) then
            self:basketAdd(card)
        elseif press.grid == self.basketList and not inBox(self.basketList.box, x, y) then
            self:basketRemove(card)
        end
        return true
    end
    return self:tryDrop()
end

function Window:trackDrag()
    local press = self.press
    if not press then return end
    if self.tab ~= "sell" then self.press, self.dragCard = nil, nil; return end
    if not isMouseButtonDown(0) then
        -- released somewhere that got no mouse event
        if self.dragCard then self:release() else self.press = nil end
    elseif not self.dragCard and math.abs(getMouseX() - press.x) + math.abs(getMouseY() - press.y) > DRAG_PX then
        self.dragCard = press.card
    end
end

-- true when an inventory drag ended on this window, whatever tab it was on
function Window:tryDrop()
    local items = dragged()
    if not items then return false end
    -- the source pane resets its own drag state on mouse up
    if ISMouseDrag.draggingFocus then ISMouseDrag.draggingFocus:onMouseUp(0, 0) end
    ISMouseDrag.dragging, ISMouseDrag.draggingFocus = nil, nil
    self.moving = false
    if self.tab ~= "sell" then self:setTab("sell") end
    self:refreshSell()
    local refused, reasons, tally = {}, {}, {}
    for _, item in ipairs(items) do
        local group = self.byId[item:getID()]
        if group then
            self:putCounted(tally, group, item:getID())
        else
            table.insert(refused, item)
            reasons[item] = refusal(item, getPlayer())
        end
    end
    tellRefused(refused, reasons)
    self.sellAt = nil
    self:refreshSell()
    tally.refused = #refused
    self:logBasket("drop of " .. #items .. " pieces", tally)
    MZTShop.logList("client refused", refused, function(item)
        return tostring(MZTShop.itemKey(item)) .. "#" .. tostring(item:getID()) .. "=" .. reasons[item]
    end)
    return true
end

-- confirmed: the key of the valuable stacks the player said yes to (the sell button passes itself here)
function Window:onSell(confirmed)
    if self.pending and now() - self.pending < PENDING_MS then
        MZTShop.log("client sell click ignored: the last sale has no answer yet")
        return
    end
    self:refreshSell()
    local lines, sold = {}, {}
    local subbed = Zamazon.clientSubbed()
    for i, key in ipairs(self:basketOrder()) do
        if i > self.slotsMax then break end
        local g, chosen = self.groups[key], self.basket[key]
        -- one line per item type: the server does not know which types this window shows as one card.
        -- Every line names its pieces, or the server takes any of the type, also out of another bag
        local types, ids = {}, {}
        for id in pairs(chosen.ids) do
            local own = g.own[id]
            if not ids[own] then
                ids[own] = {}
                table.insert(types, own)
            end
            table.insert(ids[own], id)
        end
        if #lines + #types > MAX_SELL_LINES then break end
        table.sort(types)
        table.insert(sold, key)
        for _, own in ipairs(types) do
            table.insert(lines, { fullType = own, card = g.fullType, broken = g.broken, qty = #ids[own], ids = ids[own], eco = Zamazon.ecoKey(own, subbed) })
        end
    end
    if #lines == 0 then
        MZTShop.log("client sell click with nothing to sell: basket stacks=" .. tostring(self.slotsUsed) .. " usable=" .. tostring(self.slotsMax))
        return
    end
    local dear, dearKey = self:valuables(sold)
    if #dear > 0 and confirmed ~= dearKey then
        self.sellAt = nil
        M.askValuables(self, dear, dearKey)
        return
    end
    -- an unlimited scanner sells the whole queue on one click; only limited uses are worth a second one
    if #dear == 0 and self.slotsDaily and M.needsConfirm("sell") then
        if not self.sellAt or now() - self.sellAt > CONFIRM_MS then
            self.sellAt = now()
            return
        end
    end
    self.sellAt, self.pending = nil, now()
    M.buySound()
    MZTShop.log("client selling " .. #sold .. " of " .. tostring(self.slotsUsed) .. " stacks in the basket, usable="
        .. tostring(self.slotsMax) .. " shown total=$" .. tostring(self.sellTotal))
    Zamazon.request("sellBatch", { tier = self.tier, items = lines }, function(args)
        self.pending = nil
        -- stacks over the slot limit stay in the basket
        if args.ok then
            for _, key in ipairs(sold) do self.basket[key] = nil end
        end
        local left = 0
        for _ in pairs(self.basket) do left = left + 1 end
        MZTShop.log("client stacks left in the basket: " .. left)
    end)
end

--================================ window events ================================--
function Window:onMouseUp(x, y)
    if self:release() then self.moving = false; return true end
    return ISPanel.onMouseUp(self, x, y)
end

function Window:update()
    ISPanel.update(self)
    if not self:getIsVisible() then return end
    self:trackDrag()
    local built = M.rows ~= nil
    if not built and self:buildStep() then self.cardsAt = nil end
    if self.tab == "sell" then
        local query = readQuery(self.sellSearch)
        if query ~= self.sellSearch.query or not self.refreshedAt or now() - self.refreshedAt >= REFRESH_MS then
            self.sellSearch.query = query
            self:refreshSell()
        end
    else
        local buy = self.tab == "buy"
        local entry = buy and self.search or self.pageSearch
        local query = readQuery(entry)
        if query ~= entry.query then
            entry.query, self.cardsAt = query, nil
            self:view().scrollOffset = 0
        end
        -- the catalogue only changes with prices or rules, which clear cardsAt (here, below and in refreshAfterPrices)
        if not self.cardsAt or (not buy and now() - self.cardsAt >= PAGE_MS) then
            self:refreshCards()
            self.detailAt = nil
        end
        if not self.detailAt or now() - self.detailAt >= DETAIL_MS then self:refreshDetail() end
    end
    if not self.moneyAt or now() - self.moneyAt >= REFRESH_MS then
        self.money, self.moneyAt = Zamazon.playerMoney(getPlayer()), now()
        -- a market event or a sale day began or ended: the prices on the cards change
        local moment = Zamazon.ecoMoment and Zamazon.ecoMoment() .. "#" .. Zamazon.saleMoment(Zamazon.clientSubbed())
        if moment ~= self.moment then self.moment, self.cardsAt = moment, nil end
    end
    M.itemHint(self)
end

function Window:onMouseWheel() return true end

function Window:drawDetail()
    local pad, fh = self.pad, fontH()
    slot(self, self.detailX, self.bodyY, self.detailW, self.bodyH)
    local d, cx = self.detail or {}, self.detailX + self.detailW / 2
    local top, bottom = self.bodyY + pad, self.detailBottom or (self.bodyY + self.bodyH)
    local blocks, used = {}, 0
    for _, line in ipairs(d.lines or {}) do
        local font = line[3] or UIFont.Small
        local rows = wrap(line[1], self.inW, line[4] or 3, font)
        table.insert(blocks, { rows = rows, color = line[2] or COLOR.white, font = font })
        used = used + #rows * fontH(font) + 4
    end
    local y, drawH = top, d.draw and fh * 5 or 0
    local size = math.floor(math.min(bottom - top - used - pad - drawH, self.inW, fh * 5))
    if d.icon and size < fh * 2 then size = math.floor(fh * 2) end
    if d.icon then
        drawItem(self, d.icon, cx - size / 2, y, size)
        y = y + size + pad
    end
    if d.draw then
        d.draw(self, self.inX, y, self.inW, drawH)
        y = y + drawH
    end
    for _, block in ipairs(blocks) do
        local h, c = fontH(block.font), block.color
        for _, line in ipairs(block.rows) do
            if y + h > bottom then return end
            self:drawTextCentre(line, cx, y, c[1], c[2], c[3], 1, block.font)
            y = y + h
        end
        y = y + 4
    end
end

-- real minutes until the game's midnight, when the daily uses come back
function M.minutesToReset()
    local gt = getGameTime()
    return math.max(1, math.ceil((24 - gt:getTimeOfDay()) / 24 * gt:getMinutesPerDay()))
end

function Window:prerender()
    local pad, fh = self.pad, fontH()
    frame(self, 0, 0, self.width, self.height, self.headerH)
    local mh = (self.headerH - fontH(UIFont.Medium)) / 2
    self:drawText(text("Title"), pad * 2, mh, COLOR.white[1], COLOR.white[2], COLOR.white[3], 1, UIFont.Medium)
    local money = tidy(text("Money", tostring(self.money or 0)))
    local left = Zamazon.getScannerUsesLeft(getPlayer(), self.tier)
    if left then money = text("Uses", tostring(left), tostring(M.minutesToReset())) .. "    " .. money end
    local room = self.closeButton.x - pad * 4 - textW(text("Title"), UIFont.Medium)
    local font = textW(money, UIFont.Medium) <= room and UIFont.Medium or UIFont.Small
    money = fit(money, room, font)
    self:drawText(money, self.closeButton.x - pad - textW(money, font), (self.headerH - fontH(font)) / 2,
        COLOR.green[1], COLOR.green[2], COLOR.green[3], 1, font)

    local sell = self.tab == "sell"
    for _, view in ipairs(sell and { self.ownedList, self.basketList } or { self:view() }) do
        slot(self, view.box.x, view.box.y, view.box.w, view.box.h)
    end
    local footY = self.footY + (self.rowH - fh) / 2
    if not sell then
        self:drawDetail()
        if self.detail and self.detail.qty then
            self:drawTextCentre("x" .. self.quantity, (self.minusButton.x + self.rowH + self.plusButton.x) / 2,
                self.qtyY + (self.rowH - fh) / 2, 1, 1, 1, 1, UIFont.Small)
        end
        local page = M.pages[self.tab]
        local head = page.head and page.head(self)
        if head and not page.search then
            self:drawText(fit(head, self.detailX - pad * 2), pad, self.bodyY + (self.rowH - fh) / 2, 0.85, 0.85, 0.85, 1, UIFont.Small)
        end
        local foot = page.footer and page.footer(self) or ""
        self:drawText(fit(foot, self.width - pad * 2), pad, footY, 0.8, 0.8, 0.8, 1, UIFont.Small)
        return
    end
    local bonus = Zamazon.subSellPct and Zamazon.clientSub and Zamazon.subSellPct(Zamazon.clientSub.lvl) or 0
    local owned = text("Owned")
    if bonus > 0 then
        local pill = zam("SellBonusPill", Zamazon.subLevelName(Zamazon.clientSub.lvl), tostring(bonus))
        self:drawText(pill, pad + self.halfW - textW(pill), self.bodyY, COLOR.green[1], COLOR.green[2], COLOR.green[3], 1, UIFont.Small)
        owned = fit(owned, self.halfW - textW(pill) - pad)
    end
    self:drawText(fit(owned, self.halfW), pad, self.bodyY, 0.8, 0.8, 0.8, 1, UIFont.Small)
    local used, limit = self.slotsUsed or 0, self.slotsMax or 0
    local title = self.slotsDaily and text("Slots", tostring(used), tostring(limit), tostring(self.slotsDaily))
        or text("SlotsFree", tostring(used), tostring(limit))
    local c = used > limit and COLOR.red or COLOR.orange
    self:drawText(fit(title, self.halfW), self.basketX, self.bodyY, c[1], c[2], c[3], 1, UIFont.Small)
    local confirming = self.sellAt and now() - self.sellAt <= CONFIRM_MS
    self.sellButton.label = confirming and text("ConfirmSell", tostring(self.sellTotal or 0)) or text("SellNow")
    self.sellButton.off = used == 0 or limit == 0
    local foot = used == 0 and text("SellHint") or text("SellTotal", tostring(self.sellPieces or 0), tostring(self.sellTotal or 0))
    if used > limit then foot = foot .. "    " .. text("OverCount", tostring(used - limit)) end
    self:drawText(fit(foot, self.addAllButton.x - pad * 2), pad, footY, COLOR.green[1], COLOR.green[2], COLOR.green[3], 1, UIFont.Small)
end

-- drawn after the children so the drop target and the dragged stack stay visible over the grid
function Window:render()
    if self.tab ~= "sell" then return end
    -- nothing on the left: say when the server's rules are the reason
    if #(self.order or {}) == 0 then
        local limited = Zamazon.sellCategoriesLimited and Zamazon.sellCategoriesLimited()
        local why = Zamazon.sb("SellOnlyValuables", true) and "SellNothing" or limited and "SellNothingCats"
        local left = self.ownedList.box
        for i, line in ipairs(why and wrap(zam(why), left.w - self.pad * 4, 6) or {}) do
            self:drawTextCentre(line, left.x + left.w / 2, left.y + left.h / 3 + (i - 1) * fontH(), 0.8, 0.8, 0.8, 1, UIFont.Small)
        end
    end
    local box = self.basketList.box
    local dropping = dragged() or self.dragCard
    local width, c = dropping and 3 or 1, dropping and ACCENT or FILL.line
    for i = 0, width - 1 do
        self:drawRectBorder(box.x + i, box.y + i, box.w - i * 2, box.h - i * 2, 1, c[1], c[2], c[3])
    end
    if self.dragCard then
        local size = math.floor(fontH() * 2.2)
        local x, y = self:getMouseX() + 12, self:getMouseY() + 12
        drawItem(self, self.dragCard, x, y, size, 0.9)
        self:drawText(tidy(self.dragCard.name), x + size + 6, y + (size - fontH()) / 2, 1, 1, 1, 1, UIFont.Small)
    end
end

-- the mod's client code talks to ZamazonWindow.instance through these
function Window:refreshAfterPrices()
    M.rows, M.build = nil, nil
    if ZamazonUI.resetCards then ZamazonUI.resetCards() end
    self.kept, self.current, self.cardsAt, self.detailAt = {}, nil, nil, nil
end
Window.onShopRulesChanged = Window.refreshAfterPrices

-- the subscription and base windows' instance slot points here while their page is open
function Window:refresh() self.cardsAt, self.detailAt = nil, nil end

function Window:onTradeResult(args)
    if not args.ok and args.code == "noScanner" then self:close(); return end
    self.moneyAt, self.refreshedAt, self.detailAt = nil, nil, nil
    if self.tab ~= "buy" then self.cardsAt = nil end
end

function Window:close()
    local page = M.pages[self.tab]
    if page.leave then page.leave(self) end
    for _, e in ipairs({ self.search, self.pageSearch, self.sellSearch, self.entry }) do
        if e and e:isFocused() then e:unfocus() end
    end
    self:setVisible(false)
    self:removeFromUIManager()
    if M.valuableDialog.instance then M.valuableDialog.instance:close() end
    M.hideHint()
    if ZamazonWindow.instance == self then ZamazonWindow.instance = nil end
end

--================================ install ======================================--
M.kit = { now = now, text = text, zam = zam, fontH = fontH, textW = textW, fit = fit, tidy = tidy, nine = nine, face = face, wrap = wrap,
    slot = slot, drawItem = drawItem, inBox = inBox, matches = matches, newButton = newButton, COLOR = COLOR, FILL = FILL,
    frame = frame, card = card, styleEntry = styleEntry }

function M.instance() return ZamazonWindow.instance end

-- the best scanner carried decides prices and sell slots, whichever one was used to open the shop
function M.open(tier, tab)
    local player = getPlayer()
    tier = Zamazon.bestScannerTier and player and Zamazon.bestScannerTier(player) or tier
    local old = ZamazonWindow.instance
    if old and old:getIsVisible() then
        if tier then old.tier = tier end
        if tab then old:setTab(tab) end
        old:bringToTop()
        return old
    end
    local window = Window:new(tier or ZamazonWindow.DEFAULT_TIER or "v99")
    if tab then window.tab = tab end
    window:initialise()
    ZamazonWindow.instance = window
    window:addToUIManager()
    return window
end

function M.install()
    if M.installed or not (ZamazonWindow and ZamazonUI and NIVirtualScrollView and NinePatchTexture) then return false end
    M.installed = true
    for _, part in ipairs({ "installIcons", "installPages", "installPopups", "installMachines" }) do
        if M[part] then M[part]() end
    end
    local open = function(tier) return M.open(tier) end
    ZamazonWindow.open = open
    Zamazon.openWindow = open
    return true
end

Events.OnGameStart.Add(M.install)
