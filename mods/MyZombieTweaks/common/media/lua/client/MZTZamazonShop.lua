-- Plain NeatUI shop for ZAMAZON TRADING: buy, sell, and drag items from the inventory to sell.
-- Prices, checks and delivery stay with the mod; only the window is replaced.
require "ISUI/ISPanel"
require "ISUI/ISButton"
require "ISUI/ISTextEntryBox"

MZTShop = MZTShop or {}
local M = MZTShop

local ALL, BUILD_MS, CONFIRM_MS, REFRESH_MS, MAX_SELL_LINES = 0, 8, 3000, 500, 400
local ARM_MS, PENDING_MS = 400, 10000
local UI = "media/ui/NeatUI/"
local ORANGE = { r = 0.95, g = 0.55, b = 0.12 }

local function now() return getTimestampMs() end
local function text(key, ...) return getText("UI_MZT_Shop_" .. key, ...) end
local function fontH(font) return getTextManager():getFontHeight(font or UIFont.Small) end
local function textW(s, font) return getTextManager():MeasureStringX(font or UIFont.Small, s) end

local function fit(s, width, font)
    if NeatTool and NeatTool.truncateText then return NeatTool.truncateText(s, width, font or UIFont.Small, "...") end
    return s
end

local function nine(el, name, x, y, w, h, r, g, b, a)
    local patch = NinePatchTexture.getSharedTexture(UI .. "DefaultPanel/" .. name .. ".png")
    if patch then
        patch:render(el:getAbsoluteX() + x, el:getAbsoluteY() + y, w, h, r, g, b, a)
    else
        el:drawRect(x, y, w, h, a, r * 0.2, g * 0.2, b * 0.2)
    end
end

local function dragged()
    if not ISMouseDrag or not ISMouseDrag.dragging then return nil end
    local items = ISInventoryPane.getActualItems(ISMouseDrag.dragging)
    if items and #items > 0 then return items end
    return nil
end

--================================ widgets ======================================--
local Button = ISButton:derive("MZTShopButton")

function Button:render()
    local shade = self.active and 1 or (self:isMouseOver() and 0.42 or 0.26)
    local r, g, b = shade, shade, shade
    if self.active or self.accent then r, g, b = ORANGE.r * (self:isMouseOver() and 1 or 0.85), ORANGE.g * 0.85, ORANGE.b end
    local drawn = NeatTool and NeatTool.ThreePatch and NeatTool.ThreePatch.drawHorizontal(self, 0, 0, self.width, self.height,
        getTexture(UI .. "Button/Button_FULL_L.png"), getTexture(UI .. "Button/Button_FULL_M.png"),
        getTexture(UI .. "Button/Button_FULL_R.png"), 0.95, r, g, b)
    if not drawn then self:drawRect(0, 0, self.width, self.height, 0.95, r, g, b) end
    self:drawTextCentre(fit(self.label, self.width - 8), self.width / 2, (self.height - fontH()) / 2, 1, 1, 1, 1, UIFont.Small)
end

function Button:onMouseUp(x, y)
    if self.shop:tryDrop() then return true end
    return ISButton.onMouseUp(self, x, y)
end

-- CJK has no spaces, so wrap by character, breaking at a space when there is one
local function wrap(s, width, maxLines, font)
    local lines, line = {}, ""
    for i = 1, #s do
        local c = string.sub(s, i, i)
        if line ~= "" and textW(line .. c, font) > width then
            if #lines + 1 >= maxLines then
                table.insert(lines, fit(line .. string.sub(s, i), width, font))
                return lines
            end
            local head, tail = string.match(line, "^(.*) ([^ ]*)$")
            if head and head ~= "" and c ~= " " then line, c = head, tail .. c else tail = nil end
            table.insert(lines, line)
            line = c == " " and "" or c
        else
            line = line .. c
        end
    end
    if line ~= "" then table.insert(lines, line) end
    return lines
end

local function slot(el, x, y, w, h)
    el:drawRect(x, y, w, h, 0.95, 0.067, 0.07, 0.075)
    el:drawRect(x, y, w, 3, 0.9, 0, 0, 0)
    el:drawRect(x, y, 3, h, 0.6, 0, 0, 0)
    el:drawRect(x, y + h - 1, w, 1, 0.16, 1, 1, 1)
end

local function drawItem(el, data, x, y, size)
    if data.iconLoad then ZamazonUI.ensureIcon(data) end
    if data.photo == nil and ZamazonUI.itemPhoto then data.photo = ZamazonUI.itemPhoto(data.fullType) or false end
    local icon = data.photo or data.icon
    if icon then ZamazonUI.drawIcon(el, icon, x, y, size, size, 1, 1, 1, 1) end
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
            local label = data.label or ""
            self:drawTextCentre(fit(label, cw - 8), x + cw / 2, (h - fh) / 2, 0.5, 0.5, 0.5, 1, UIFont.Small)
        else
            local shade = data == hover and 0.75 or 0.55
            if data.selected then
                nine(self, "InnerPanel_BG", x, 0, cw, h, ORANGE.r, ORANGE.g, ORANGE.b, 1)
                nine(self, "InnerPanel_BG", x + 3, 3, cw - 6, h - 6, 0.5, 0.4, 0.3, 1)
            else
                nine(self, "InnerPanel_BG", x, 0, cw, h, shade, shade, shade, 1)
            end
            slot(self, x + 8, 8, cw - 16, box)
            drawItem(self, data, x + (cw - box) / 2 + 4, 12, box - 8)
            local ty = box + 12
            for n, line in ipairs(wrap(data.name, cw - 16, 2)) do
                self:drawTextCentre(line, x + cw / 2, ty + (n - 1) * fh, 1, 1, 1, 1, UIFont.Small)
            end
            self:drawTextCentre(data.right or "", x + cw / 2, ty + fh * 2, 0.6, 0.9, 0.4, 1, UIFont.Small)
        end
    end
end

function Row:onMouseDown() return true end

function Row:onMouseUp(x)
    if self.shop:tryDrop() then return true end
    local data = self:cardAt(x or self:getMouseX())
    if data and not data.empty then self.grid.onPick(data) end
    return true
end
--================================ window =======================================--
local Window = ISPanel:derive("MZTShopWindow")
M.Window = Window

function Window:new(tier)
    local fh = fontH()
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local w = math.floor(math.min(sw * 0.94, math.max(fh * 48, 900)))
    local h = math.floor(math.min(sh * 0.9, math.max(fh * 34, 620)))
    local o = ISPanel:new(math.floor((sw - w) / 2), math.floor((sh - h) / 2), w, h)
    setmetatable(o, self)
    self.__index = self
    o.tier, o.background, o.moveWithMouse = tier, false, true
    o.tab, o.category, o.quantity, o.query = "buy", ALL, 1, ""
    o.basket = {}        -- group key -> { ids = {itemID -> true} }
    return o
end

function Window:button(x, y, w, label, fn)
    local b = Button:new(x, y, w, self.rowH, "", self, fn)
    b.shop, b.label = self, label
    b:setDisplayBackground(false)
    b:initialise()
    self:addChild(b)
    return b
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
    view.onMouseUp = function() return shop:tryDrop() end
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
    self.barY, self.bodyY, self.bodyH = self.height - barH, bodyY, bodyH

    self.closeButton = self:button(self.width - pad - rowH, pad, rowH, "X", Window.close)
    local bankW = textW(text("Deposit")) + fh * 2
    self.bankButton = self:button(self.closeButton.x - pad - bankW, pad, bankW, text("Deposit"), Window.deposit)
    local tabW = math.max(textW(text("Buy")), textW(text("Sell"))) + fh * 3
    self.buyTab = self:button(pad, tabY, tabW, text("Buy"), function(s) s:setTab("buy") end)
    self.sellTab = self:button(pad * 2 + tabW, tabY, tabW, text("Sell"), function(s) s:setTab("sell") end)
    local moreW = textW(text("Original")) + fh * 2
    self:button(self.width - pad - moreW, tabY, moreW, text("Original"), Window.openOriginal)

    -- buy page: categories, card grid, detail column
    local names = { text("All") }
    for i, name in ipairs(ZamazonUI.CATEGORY_NAMES) do names[i + 1] = name end
    local catW = 0
    for _, name in ipairs(names) do catW = math.max(catW, textW(name)) end
    catW = math.floor(math.min(catW + fh * 1.5, self.width * 0.22))
    local catH = math.floor(math.min(rowH, (bodyH - 4 * (#names - 1)) / #names))
    self.categoryButtons = {}
    for i, name in ipairs(names) do
        local index = i - 1
        local b = self:button(pad, bodyY + (i - 1) * (catH + 4), catW, name, function(s) s:setCategory(index) end)
        b:setHeight(catH)
        self.categoryButtons[i] = b
    end

    local detailW = math.floor(math.min(fh * 13, self.width * 0.28))
    local detailX = self.width - pad - detailW
    self.detailX, self.detailW = detailX, detailW
    local gridX = pad * 2 + catW
    local gridW = detailX - pad - gridX
    local searchW = textW(text("Search")) + pad
    self.searchX = gridX
    self.search = ISTextEntryBox:new("", gridX + searchW, bodyY, gridW - searchW, rowH)
    self.search.font = UIFont.Small
    self.search:initialise()
    self.search:instantiate()
    self:addChild(self.search)
    self.buyList = self:grid(gridX, bodyY + rowH + pad, gridW, bodyH - rowH - pad, function(row) self:select(row) end)

    local inX, inW = detailX + pad, detailW - pad * 2
    local buyY = bodyY + bodyH - pad - rowH
    self.buyButton = self:button(inX, buyY, inW, text("BuyNow"), Window.onBuy)
    self.buyButton.accent = true
    local qy = buyY - pad - rowH
    self.qtyY = qy
    self.minusButton = self:button(inX, qy, rowH, "-", function(s) s:addQuantity(-1) end)
    self.tenButton = self:button(inX + inW - rowH * 2, qy, rowH * 2, "+10", function(s) s:addQuantity(10) end)
    self.plusButton = self:button(self.tenButton.x - pad - rowH, qy, rowH, "+", function(s) s:addQuantity(1) end)

    -- sell page: what the player has, and the slot to drop things into
    local half = math.floor((self.width - pad * 3) / 2)
    local titleH = fh + pad
    self.halfW, self.basketX = half, pad * 2 + half
    self.ownedList = self:grid(pad, bodyY + titleH, half, bodyH - titleH, function(row) self:basketAdd(row) end)
    self.basketList = self:grid(self.basketX, bodyY + titleH, half, bodyH - titleH, function(row) self:basketRemove(row) end)

    local by = self.height - pad - rowH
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
    self.tab, self.confirmAt, self.sellAt = tab, nil, nil
    self.buyTab.active, self.sellTab.active = tab == "buy", tab == "sell"
    local buy = tab == "buy"
    if not buy and self.search:isFocused() then self.search:unfocus() end
    for _, b in ipairs(self.categoryButtons) do b:setVisible(buy) end
    for _, el in ipairs({ self.search, self.buyList, self.buyButton, self.tenButton, self.plusButton, self.minusButton }) do
        el:setVisible(buy)
    end
    for _, el in ipairs({ self.ownedList, self.basketList, self.sellButton, self.clearButton, self.addAllButton }) do
        el:setVisible(not buy)
    end
    if buy then self:applyFilter() else self:refreshSell() end
end
--================================ buying =======================================--
-- the catalogue is large, so rows are built a few milliseconds per frame
function Window:buildStep()
    if M.rows then return true end
    if not Zamazon.refined then
        Zamazon.refineBegin()
        Zamazon.refineStep(BUILD_MS)
        return false
    end
    local build = M.build or { cat = 1, i = 1, rows = {} }
    M.build = build
    local deadline = now() + BUILD_MS
    while build.cat <= #Zamazon.CATEGORY_LIST do
        local entries = Zamazon.Catalog[Zamazon.CATEGORY_LIST[build.cat].id] or {}
        local entry = entries[build.i]
        if entry then
            build.i = build.i + 1
            local script = not entry.furniture and ScriptManager.instance:getItem(entry.fullType)
            if script then
                local name = ZamazonUI.cleanName(entry.name or script:getDisplayName())
                table.insert(build.rows, { fullType = entry.fullType, price = entry.price, category = build.cat, name = name,
                    icon = ZamazonUI.itemIcon(script, entry.fullType), search = string.lower(name .. " " .. entry.fullType) })
            end
        else
            local info
            if Zamazon.CATEGORY_LIST[build.cat].id == Zamazon.CAT_VEHICLES then
                build.cars = build.cars or Zamazon.getVehicles() or {}
                info = build.cars[build.i - #entries]
            end
            if info then
                build.i = build.i + 1
                local ok, card = pcall(ZamazonVehicleCards.buildOne, info, build.cat)
                if ok and card then
                    card.category = build.cat
                    card.search = string.lower(card.name .. " " .. card.fullType)
                    table.insert(build.rows, card)
                end
            else
                build.cat, build.i, build.cars = build.cat + 1, 1, nil
            end
        end
        if now() >= deadline then return false end
    end
    M.rows, M.build = build.rows, nil
    return true
end

local function onSale(row)
    if row.isVehicle then return not Zamazon.isHiddenCar(row.fullType) end
    return not (Zamazon.isHiddenType(row.fullType) or Zamazon.originalHidden(row.fullType))
end

function Window:applyFilter()
    local shown, query = {}, string.lower(self.query)
    for _, row in ipairs(M.rows or {}) do
        -- a search looks through every category
        if (query ~= "" or self.category == ALL or row.category == self.category)
            and (query == "" or string.find(row.search, query, 1, true)) and onSale(row) then
            local entry = row.isVehicle and Zamazon.getVehicle(row.fullType) or Zamazon.CatalogByType[row.fullType]
            row.price = entry and entry.price or row.price
            row.right = "$" .. tostring(Zamazon.shownUnit(row, "buy"))
            row.selected = self.selected == row
            table.insert(shown, row)
        end
    end
    self.buyList.scrollOffset = 0
    fill(self.buyList, shown)
    for i, b in ipairs(self.categoryButtons) do b.active = (i - 1) == self.category end
end

function Window:setCategory(index)
    self.category = index
    self.search:setText("")
    self.query = ""
    self:applyFilter()
end

function Window:select(row)
    if self.selected then self.selected.selected = false end
    self.selected, self.quantity, self.confirmAt = row, 1, nil
    row.selected = true
end

function Window:maxQuantity()
    if not self.selected or self.selected.isVehicle then return 1 end
    return Zamazon.maxQty()
end

function Window:addQuantity(n)
    self.quantity = math.max(1, math.min(self.quantity + n, self:maxQuantity()))
    self.confirmAt = nil
end

-- unit price x quantity, delivery fee and danger surcharge, exactly as the mod shows it
function Window:cost()
    local row = self.selected
    if not row then return 0, 0, 0 end
    local fee = ZamazonWindow.cardFee(row)
    local total = Zamazon.shownUnit(row, "buy") * self.quantity + fee
    local danger = ZamazonWindow.cardDanger(row, total)
    return total + danger, fee, danger
end

function Window:onBuy()
    local row = self.selected
    if not row then return end
    local total, _, danger = self:cost()
    if Zamazon.playerMoney(getPlayer()) < total then
        Zamazon.toast(getText("UI_Zamazon_ToastNoMoney"), "error")
        return
    end
    if not self.confirmAt or now() - self.confirmAt > CONFIRM_MS then
        self.confirmAt = now()
        return
    end
    if now() - self.confirmAt < ARM_MS then return end
    self.confirmAt = nil
    if row.isVehicle then
        Zamazon.request("buy", { tier = self.tier, fullType = row.fullType, vehicle = true, skin = row.skinIndex })
    else
        Zamazon.request("buy", { tier = self.tier, fullType = row.fullType, qty = self.quantity, danger = danger,
            eco = Zamazon.buyKey(row.fullType, Zamazon.clientSubbed()), silent = Zamazon.silentSend() })
    end
end

--================================ selling ======================================--
local function collect(container, player, out, depth)
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if Zamazon.itemSellableShop(item, player) then
            table.insert(out, item)
        elseif depth < 4 and item.IsInventoryContainer and item:IsInventoryContainer() then
            collect(item:getInventory(), player, out, depth + 1)
        end
    end
end

-- what the shop would take from the inventory, grouped the way the server matches it
function Window:scan()
    local items, groups, order, byId = {}, {}, {}, {}
    if not Zamazon.refined then Zamazon.refineCatalog() end
    local player = getPlayer()
    collect(player:getInventory(), player, items, 0)
    for _, item in ipairs(items) do
        local entry = Zamazon.CatalogByType[Zamazon.itemKey(item)]
        if entry then
            local broken = Zamazon.itemBroken(item)
            local key = entry.fullType .. (broken and "#broken" or "")
            local g = groups[key]
            if not g then
                local name = item:getDisplayName()
                if broken then name = name .. " " .. getText("UI_Zamazon_BrokenSuffix") end
                g = { key = key, entry = entry, fullType = entry.fullType, broken = broken, base = name,
                    icon = item:getTex(), photo = false, ids = {} }
                groups[key] = g
                table.insert(order, g)
            end
            table.insert(g.ids, item:getID())
            byId[item:getID()] = g
        end
    end
    return groups, order, byId
end

function Window:sellUnit(group)
    return ZamazonUI.getSellPrice(group.entry.price, group.broken, group.fullType)
end

function Window:refreshSell()
    local groups, order, byId = self:scan()
    self.groups, self.byId = groups, byId
    local owned, basket, total, pieces = {}, {}, 0, 0
    for key, chosen in pairs(self.basket) do
        local kept, n = {}, 0
        for _, id in ipairs(groups[key] and groups[key].ids or {}) do
            if chosen.ids[id] then kept[id], n = true, n + 1 end
        end
        if n == 0 then self.basket[key] = nil else chosen.ids, chosen.n = kept, n end
    end
    for _, g in ipairs(order) do
        local unit = self:sellUnit(g)
        local n = self.basket[g.key] and self.basket[g.key].n or 0
        local function row(count, amount)
            return { group = g, fullType = g.fullType, icon = g.icon, photo = false,
                name = g.base .. " x" .. count, right = "$" .. tostring(amount) }
        end
        if #g.ids > n then table.insert(owned, row(#g.ids - n, unit)) end
        if n > 0 then
            table.insert(basket, row(n, unit * n))
            total, pieces = total + unit * n, pieces + n
        end
    end
    self.sellTotal, self.sellPieces = total, pieces
    table.insert(basket, { empty = true, label = text("DropHere") })
    while #basket < self.basketList.cols * 2 do table.insert(basket, { empty = true }) end
    fill(self.ownedList, owned)
    fill(self.basketList, basket)
    self.refreshedAt = now()
end

-- adds one item id to the basket, within the server's per-type and line limits
function Window:put(group, id)
    local chosen = self.basket[group.key]
    if not chosen then
        local lines = 0
        for _ in pairs(self.basket) do lines = lines + 1 end
        if lines >= MAX_SELL_LINES then return false end
        chosen = { ids = {}, n = 0 }
        self.basket[group.key] = chosen
    end
    if chosen.ids[id] or chosen.n >= Zamazon.maxSellQty() then return false end
    chosen.ids[id], chosen.n = true, chosen.n + 1
    return true
end

function Window:basketAdd(row)
    for _, id in ipairs(row.group.ids) do
        if self:put(row.group, id) then break end
    end
    self:refreshSell()
end

function Window:basketRemove(row)
    local chosen = self.basket[row.group.key]
    if chosen then
        for id in pairs(chosen.ids) do
            chosen.ids[id], chosen.n = nil, chosen.n - 1
            break
        end
    end
    self:refreshSell()
end

function Window:addAll()
    self:refreshSell()
    for _, g in pairs(self.groups) do
        for _, id in ipairs(g.ids) do self:put(g, id) end
    end
    self:refreshSell()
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
    local refused = 0
    for _, item in ipairs(items) do
        local group = self.byId[item:getID()]
        if group then self:put(group, item:getID()) else refused = refused + 1 end
    end
    if refused > 0 then Zamazon.toast(text("Refused", tostring(refused)), "error") end
    self:refreshSell()
    return true
end

function Window:onSell()
    if self.pending and now() - self.pending < PENDING_MS then return end
    local lines = {}
    local subbed = Zamazon.clientSubbed()
    self:refreshSell()
    for key, chosen in pairs(self.basket) do
        local g = self.groups[key]
        table.insert(lines, { fullType = g.fullType, broken = g.broken, qty = chosen.n,
            eco = Zamazon.ecoKey(g.fullType, subbed) })
    end
    if #lines == 0 then return end
    if not self.sellAt or now() - self.sellAt > CONFIRM_MS then
        self.sellAt = now()
        return
    end
    if now() - self.sellAt < ARM_MS then return end
    self.sellAt, self.pending = nil, now()
    Zamazon.request("sellBatch", { tier = self.tier, items = lines }, function(args)
        self.pending = nil
        if args.ok then self.basket = {} end
    end)
end
--================================ window events ================================--
function Window:deposit()
    Zamazon.request("bankDeposit", { tier = self.tier })
end

function Window:openOriginal()
    local tier = self.tier
    self:close()
    M.originalOpen(tier)
end

function Window:onMouseUp(x, y)
    if self:tryDrop() then return true end
    return ISPanel.onMouseUp(self, x, y)
end

function Window:update()
    ISPanel.update(self)
    if not self:getIsVisible() then return end
    local query = self.search:getInternalText() or ""
    if not self:buildStep() then
        self.query = query
    elseif self.tab == "buy" and (query ~= self.query or not self.filled) then
        self.query, self.filled = query, true
        self:applyFilter()
    end
    if self.tab == "sell" and now() - (self.refreshedAt or 0) >= REFRESH_MS then self:refreshSell() end
    if not self.moneyAt or now() - self.moneyAt >= REFRESH_MS then
        self.money, self.moneyAt = Zamazon.playerMoney(getPlayer()), now()
    end
end

function Window:onMouseWheel() return true end

function Window:prerender()
    local pad, fh = self.pad, fontH()
    nine(self, "MainPanelBG_FlatTop", 0, self.headerH, self.width, self.height - self.headerH, 0.45, 0.45, 0.45, 0.98)
    nine(self, "MainTitle_BG", 0, 0, self.width, self.headerH, 0.7, 0.7, 0.7, 1)
    self:drawRect(0, self.buyTab.y + self.rowH, self.width, 2, 1, ORANGE.r, ORANGE.g, ORANGE.b)
    local mh = (self.headerH - fontH(UIFont.Medium)) / 2
    self:drawText(text("Title"), pad * 2, mh, ORANGE.r, ORANGE.g, ORANGE.b, 1, UIFont.Medium)
    local money = text("Money", tostring(self.money or 0))
    local left = Zamazon.getScannerUsesLeft(getPlayer(), self.tier)
    if left then money = text("Uses", tostring(left)) .. "    " .. money end
    self:drawText(money, self.bankButton.x - pad - textW(money, UIFont.Medium), mh, 0.6, 0.95, 0.4, 1, UIFont.Medium)

    for _, view in ipairs(self.tab == "buy" and { self.buyList } or { self.ownedList, self.basketList }) do
        slot(self, view.box.x, view.box.y, view.box.w, view.box.h)
    end
    local footY = self.height - pad - self.rowH + (self.rowH - fh) / 2

    if self.tab == "buy" then
        self:drawText(text("Search"), self.searchX, self.search.y + (self.rowH - fh) / 2, 0.8, 0.8, 0.8, 1, UIFont.Small)
        slot(self, self.detailX, self.bodyY, self.detailW, self.bodyH)
        local row, cx, inW = self.selected, self.detailX + self.detailW / 2, self.detailW - pad * 2
        local footer = M.rows and text("Pick") or text("Loading")
        if row then
            local total, fee, danger = self:cost()
            local lines = { { wrap(row.name, inW, 3), 1, 1, 1 } }
            table.insert(lines, { { text("Unit", tostring(Zamazon.shownUnit(row, "buy"))) }, 0.6, 0.9, 0.4 })
            if fee > 0 then table.insert(lines, { wrap(text("Fee", tostring(fee)), inW, 2), 0.7, 0.7, 0.7 }) end
            if danger > 0 then table.insert(lines, { wrap(text("Danger", tostring(danger)), inW, 2), 0.95, 0.5, 0.4 }) end
            local used = 0
            for _, block in ipairs(lines) do used = used + #block[1] end
            local room = self.qtyY - self.bodyY - pad * 3 - used * fh
            local size = math.floor(math.max(0, math.min(room, inW, fh * 5)))
            local y = self.bodyY + pad
            if size >= fh then
                drawItem(self, row, cx - size / 2, y, size)
                y = y + size + pad
            end
            for _, block in ipairs(lines) do
                for _, line in ipairs(block[1]) do
                    self:drawTextCentre(line, cx, y, block[2], block[3], block[4], 1, UIFont.Small)
                    y = y + fh
                end
            end
            self:drawTextCentre("x" .. self.quantity, (self.minusButton.x + self.rowH + self.plusButton.x) / 2,
                self.qtyY + (self.rowH - fh) / 2, 1, 1, 1, 1, UIFont.Small)
            local confirming = self.confirmAt and now() - self.confirmAt <= CONFIRM_MS
            self.buyButton.label = confirming and text("Confirm", tostring(total)) or text("BuyNow") .. " $" .. total
            footer = text("Selected", row.name, tostring(self.quantity))
        else
            self.buyButton.label = text("BuyNow")
        end
        self:drawText(fit(footer, self.width - pad * 2), pad, footY, 0.8, 0.8, 0.8, 1, UIFont.Small)
    else
        local ty = self.bodyY
        self:drawText(fit(text("Owned"), self.halfW), pad, ty, 0.8, 0.8, 0.8, 1, UIFont.Small)
        self:drawText(fit(text("Basket"), self.halfW), self.basketX, ty, ORANGE.r, ORANGE.g, ORANGE.b, 1, UIFont.Small)
        local confirming = self.sellAt and now() - self.sellAt <= CONFIRM_MS
        self.sellButton.label = confirming and text("ConfirmSell", tostring(self.sellTotal or 0)) or text("SellNow")
        self:drawText(fit(text("SellTotal", tostring(self.sellPieces or 0), tostring(self.sellTotal or 0)),
            self.addAllButton.x - pad * 2), pad, footY, 0.6, 0.9, 0.4, 1, UIFont.Small)
    end
end

-- drawn after the children so the drop target stays visible over the grid
function Window:render()
    if self.tab ~= "sell" then return end
    local box = self.basketList.box
    local width = dragged() and 4 or 1
    for i = 0, width - 1 do
        self:drawRectBorder(box.x + i, box.y + i, box.w - i * 2, box.h - i * 2, 1, ORANGE.r, ORANGE.g, ORANGE.b)
    end
end
-- the mod's client code talks to ZamazonWindow.instance through these
function Window:refreshAfterPrices()
    M.rows, M.build, self.filled, self.selected = nil, nil, false, nil
end
Window.onShopRulesChanged = Window.refreshAfterPrices

function Window:onTradeResult(args)
    if not args.ok and args.code == "noScanner" then self:close(); return end
    self.moneyAt, self.refreshedAt = nil, nil
end

function Window:close()
    if self.search and self.search:isFocused() then self.search:unfocus() end
    self:setVisible(false)
    self:removeFromUIManager()
    if ZamazonWindow.instance == self then ZamazonWindow.instance = nil end
end

--================================ install ======================================--
function M.open(tier)
    local old = ZamazonWindow.instance
    if old and old:getIsVisible() then
        if tier then old.tier = tier end
        old:bringToTop()
        return old
    end
    local window = Window:new(tier or ZamazonWindow.DEFAULT_TIER or "v99")
    window:initialise()
    window:addToUIManager()
    ZamazonWindow.instance = window
    return window
end

function M.install()
    if M.originalOpen or not (ZamazonWindow and ZamazonUI and NIVirtualScrollView and NinePatchTexture) then return false end
    M.originalOpen = ZamazonWindow.open
    ZamazonWindow.open = M.open
    Zamazon.openWindow = M.open
    return true
end

Events.OnGameStart.Add(M.install)
