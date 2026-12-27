-- Small dialogs of the shop in NeatUI style: questions, place names, notes, survey, manual price,
-- toasts and the slips that slide in from the right. Each replaces the original window's .open.
require "MZTZamazonPages"
require "ISUI/ISToolTipInv"

local M = MZTShop
local K = M.kit
local now, zam, fontH, textW, COLOR = K.now, K.zam, K.fontH, K.textW, K.COLOR

local NOTE_MS, FADE_MS, SLIDE_MS = 8000, 1000, 350
local CELLS_PER_ROW = 6

--================================ dialog =======================================--
-- opts: owner (class whose .instance points here), title, icon, lines = {{text, color, font, maxLines}},
--       entry = { text, max, numbers, hint }, cells = {{icon, label}}, choice, status(win) -> text, color
--       buttons = {{label, fn(win), accent, keep, off(win)}}  (a button closes the dialog unless keep)
local Dialog = ISPanel:derive("MZTShopDialog")

function Dialog:createChildren()
    local o, fh = self.opts, fontH()
    local pad, w = fh, self.width
    local inner = w - pad * 2
    local y = pad
    self.blocks = {}
    local function add(line)
        local font = line[3] or UIFont.Small
        local rows = K.wrap(line[1], inner, line[4] or 40, font)
        table.insert(self.blocks, { y = y, rows = rows, color = line[2] or COLOR.white, font = font })
        y = y + #rows * fontH(font) + math.floor(fh * 0.4)
    end
    self.headH = 0
    if o.title then
        y = math.floor(fh * 0.5)
        add({ o.title, COLOR.white, UIFont.Medium, 2 })
        self.headH = y
        y = y + math.floor(fh * 0.6)
    end
    if o.icon then
        self.iconY, self.iconSize = y, fh * 4
        y = y + self.iconSize + math.floor(fh * 0.4)
    end
    for _, line in ipairs(o.lines or {}) do add(line) end
    if o.entry then
        local e = ISTextEntryBox:new(tostring(o.entry.text or ""), pad, y, inner, math.floor(fh * 1.6))
        e.font = UIFont.Small
        K.styleEntry(e)
        e:initialise()
        e:instantiate()
        if o.entry.numbers and e.setOnlyNumbers then e:setOnlyNumbers(true) end
        if o.entry.max and e.setMaxTextLength then e:setMaxTextLength(o.entry.max) end
        if o.entry.hint and e.setPlaceholderText then e:setPlaceholderText(o.entry.hint) end
        e.onCommandEntered = function() self:press(o.buttons[1]) end
        self:addChild(e)
        self.entry = e
        y = y + math.floor(fh * 2)
    end
    if o.cells then
        local per = math.min(CELLS_PER_ROW, #o.cells)
        local size = math.floor(math.min(fh * 3, (inner - (per - 1) * 6) / per))
        local left = (w - per * size - (per - 1) * 6) / 2
        self.cells = {}
        for i, cell in ipairs(o.cells) do
            local col, row = (i - 1) % per, math.floor((i - 1) / per)
            self.cells[i] = { x = left + col * (size + 6), y = y + row * (size + 6), w = size, h = size, icon = cell.icon, label = cell.label }
        end
        y = y + math.ceil(#o.cells / per) * (size + 6) + math.floor(fh * 0.4)
    end
    if o.status then
        self.statusY = y
        y = y + fh + math.floor(fh * 0.4)
    end
    local n = #o.buttons
    local bw = math.floor((inner - (n - 1) * 8) / n)
    self.buttons = {}
    for i, def in ipairs(o.buttons) do
        local b = K.newButton(self, pad + (i - 1) * (bw + 8), y, bw, math.floor(fh * 1.6), def.label, function() self:press(def) end)
        b.accent, b.def = def.accent, def
        self.buttons[i] = b
    end
    self:setHeight(y + math.floor(fh * 1.6) + pad)
end

function Dialog:press(def)
    if def.off and def.off(self) then return end
    if not def.keep then self:close() end
    if def.fn then def.fn(self) end
end

function Dialog:typed()
    return self.entry and (self.entry:getText() or "") or ""
end

function Dialog:prerender()
    K.frame(self, 0, 0, self.width, self.height, self.headH)
    for _, b in ipairs(self.buttons) do b.off = b.def.off ~= nil and b.def.off(self) or false end
    if self.opts.icon then
        K.drawItem(self, { icon = self.opts.icon }, (self.width - self.iconSize) / 2, self.iconY, self.iconSize)
    end
    for _, block in ipairs(self.blocks) do
        local c = block.color
        for i, line in ipairs(block.rows) do
            self:drawTextCentre(line, self.width / 2, block.y + (i - 1) * fontH(block.font), c[1], c[2], c[3], 1, block.font)
        end
    end
    for i, cell in ipairs(self.cells or {}) do
        K.slot(self, cell.x, cell.y, cell.w, cell.h)
        local on = self.choice and (i == self.choice or (self.opts.upTo and i < self.choice))
        if on then K.card(self, cell.x, cell.y, cell.w, cell.h, K.FILL.cardHover, K.FILL.lineSelected) end
        K.drawItem(self, { icon = cell.icon }, cell.x + 5, cell.y + 5, cell.w - 10, (on or not self.opts.upTo) and 1 or 0.45)
    end
    if self.opts.status then
        local line, c = self.opts.status(self)
        c = c or COLOR.dim
        self:drawTextCentre(K.fit(line or "", self.width - fontH() * 2), self.width / 2, self.statusY, c[1], c[2], c[3], 1, UIFont.Small)
    end
end

function Dialog:onMouseUp(x, y)
    for i, cell in ipairs(self.cells or {}) do
        if K.inBox(cell, x, y) then self.choice = i end
    end
    return ISPanel.onMouseUp(self, x, y)
end

function Dialog:close()
    if self.entry and self.entry:isFocused() then self.entry:unfocus() end
    self:setVisible(false)
    self:removeFromUIManager()
    if self.opts.owner and self.opts.owner.instance == self then self.opts.owner.instance = nil end
end

function M.dialog(opts)
    if opts.owner and opts.owner.instance then opts.owner.instance:close() end
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local w = math.floor(math.min(sw * 0.9, fontH() * (opts.wide or 24)))
    local o = ISPanel:new(math.floor((sw - w) / 2), 0, w, 100)
    setmetatable(o, Dialog)
    o.opts, o.choice, o.background, o.moveWithMouse = opts, opts.choice, false, true
    o:initialise()
    o:addToUIManager()
    -- a very long note at a big font: use the screen's width before running off its bottom
    if o.height > sh * 0.95 and not opts.wide then
        opts.wide = sw / fontH()
        o:close()
        return M.dialog(opts)
    end
    o:setY(math.max(0, math.floor((sh - o.height) / 2)))
    o:setAlwaysOnTop(true)
    o:bringToTop()
    if o.entry then o.entry:focus() end
    if opts.owner then opts.owner.instance = o end
    return o
end

--================================ the dialogs ==================================--
local function openConfirm(opts)
    opts = opts or {}
    local lines = {}
    if opts.big then table.insert(lines, { opts.big, COLOR.white, UIFont.Medium }) end
    if opts.sub then table.insert(lines, { opts.sub, COLOR.dim }) end
    if opts.text then table.insert(lines, { opts.text, COLOR.white }) end
    return M.dialog({ owner = ZamazonConfirm, title = opts.title, lines = lines, buttons = {
        { label = getText("UI_Yes"), accent = true, fn = function() if opts.onYes then opts.onYes() end end },
        { label = getText("UI_No") } } })
end

local MAX_VALUABLES = 8

-- before a sale with valuable things in it: names them; the second button puts them back and keeps the rest
function M.askValuables(win, dear, key)
    local text = K.text
    local lines = { { text("DearQuestion"), COLOR.orange } }
    for i = 1, math.min(#dear, MAX_VALUABLES) do
        table.insert(lines, { text("DearLine", dear[i].name, tostring(dear[i].n), tostring(dear[i].amount)), COLOR.white, UIFont.Small, 2 })
    end
    if #dear > MAX_VALUABLES then table.insert(lines, { text("DearMore", tostring(#dear - MAX_VALUABLES)), COLOR.dim }) end
    MZTShop.log("client asks before selling " .. #dear .. " valuable stacks, first " .. tostring(dear[1].group.fullType))
    return M.dialog({ owner = M.valuableDialog, title = text("DearTitle"), icon = dear[1].group.icon, lines = lines, buttons = {
        { label = text("DearSell"), fn = function() win:onSell(key) end },
        { label = text("DearKeep"), accent = true, fn = function()
            for _, d in ipairs(dear) do win.basket[d.group.key] = nil end
            win:refreshSell()
        end } } })
end

local function openPlace(kind, default)
    local cells
    if kind == "addr" then
        cells = {}
        for i = 1, #Zamazon.ADDR_ICONS do cells[i] = { icon = M.placeIcon(i) } end
    end
    return M.dialog({ owner = ZamazonPlaceDialog, title = zam(kind == "base" and "NameTitleBase" or "AddrBtnSave"),
        lines = { { zam("NameLabel"), COLOR.dim } }, cells = cells, choice = cells and 1 or nil,
        entry = { text = default, max = Zamazon.PLACE_NAME_MAX, hint = zam(kind == "base" and "NamePhBase" or "NamePhAddr") },
        status = function(win) return zam("NameHint"), win.bad and COLOR.red or COLOR.dim end,
        buttons = { { label = zam("NameSave"), accent = true, keep = true, fn = function(win)
            local name = Zamazon.cleanPlaceName(win:typed())
            if not name then win.bad = true; return end
            win:close()
            if kind == "base" then Zamazon.request("setBase", { name = name })
            else Zamazon.request("setAddr", { name = name, icon = win.choice }) end
        end }, { label = zam("NameCancel") } } })
end

local function openAirdropNote(d)
    if type(d) ~= "table" then return end
    local name = d.car
    if d.carType then
        local ok, n = pcall(Zamazon.vehicleDisplayName, string.match(tostring(d.carType), "([^.]+)$"))
        if ok and n and n ~= "" then name = n end
    end
    local lines = { { tostring(name or "?"), COLOR.white, UIFont.Medium, 2 } }
    if d.skinLabel and d.skinLabel ~= "" then table.insert(lines, { zam("F_Texture", d.skinLabel), COLOR.dim }) end
    table.insert(lines, { zam("NoteZone"), COLOR.orange })
    table.insert(lines, { zam("NoteMapHint") })
    table.insert(lines, { zam("NoteEta"), COLOR.orange })
    table.insert(lines, { zam("NoteEtaRange") })
    if d.id and Zamazon.flaredAirdrops and Zamazon.flaredAirdrops[d.id] and Zamazon.flareAirdropMin then
        table.insert(lines, { zam("NoteFlare", tostring(Zamazon.flareAirdropMin()), tostring(Zamazon.flareAirdropMax())), COLOR.red })
    end
    table.insert(lines, { zam("NoteOpen"), COLOR.dim })
    return M.dialog({ owner = ZamazonNoteWindow, title = zam("NoteTitle"), icon = M.icon("CarKey"), lines = lines,
        buttons = { { label = zam("NoteClose"), accent = true } } })
end

-- the original builds the text; it runs with wrapping off, and only its lines are kept
local originalDroneNote
local function openDroneNote(d)
    if type(d) ~= "table" then return end
    local wrapLines = ZamazonText.wrapLines
    ZamazonText.wrapLines = function(s) return { s } end
    local ok, err = pcall(originalDroneNote, d)
    ZamazonText.wrapLines = wrapLines
    if not ok then error(err) end
    local window = ZamazonDroneNoteWindow.instance
    local lines, title = {}, nil
    for _, l in ipairs(window.lines) do
        if l.font then title = l.text elseif l.text then table.insert(lines, { l.text }) end
    end
    table.insert(lines, { zam("DNote_Sign"), COLOR.dim })
    window:close()
    return M.dialog({ owner = ZamazonDroneNoteWindow, title = title, icon = M.icon("Notebook"), lines = lines,
        buttons = { { label = zam("NoteClose"), accent = true } } })
end

local function openSurvey(id)
    if not id then return end
    local cells = {}
    for i = 1, 5 do cells[i] = { icon = M.icon("TrophyGold") } end
    return M.dialog({ owner = ZamazonSurveyWindow, title = zam("SurveyTitle"), cells = cells, upTo = true,
        lines = { { zam("SurveyQuestion") }, { zam("SurveyFoot"), COLOR.dim } },
        status = function(win) return win.choice and zam("SurveyStar" .. win.choice) or zam("SurveyPick") end,
        buttons = { { label = zam("SurveySend"), accent = true, off = function(win) return win.choice == nil end,
            fn = function(win) ZamazonSurveyWindow.send({ voted = win.choice, itemId = id, close = function() end }) end },
            { label = zam("NameCancel") } } })
end

-- administrators only: ZamazonShopEdit.askPrice calls this on the shop window
function M.Window:showShopPrice(t)
    local mult = Zamazon.sb("PriceMultiplier", 100)
    local function value(win)
        local n = tonumber(win:typed())
        if n and n == math.floor(n) and n >= Zamazon.SHOP_PRICE_MIN and n <= Zamazon.SHOP_PRICE_MAX then return n end
    end
    return M.dialog({ owner = M.priceDialog, title = zam("ShopPriceTitle"), icon = t.icon,
        lines = { { t.name or "?" }, { zam("ShopPriceNormal", "$" .. tostring(t.normal or 0)), COLOR.dim } },
        entry = { text = t.manual or math.max(1, math.floor((t.normal or 1) * 100 / math.max(1, mult) + 0.5)), max = 7, numbers = true },
        status = function(win)
            local n = value(win)
            if not n then return zam("ShopPriceLimits", "$" .. Zamazon.SHOP_PRICE_MIN, "$" .. Zamazon.SHOP_PRICE_MAX), COLOR.red end
            return mult ~= 100 and zam("ShopPriceMult", tostring(mult / 100), "$" .. tostring(Zamazon.manualFinal(n))) or ""
        end,
        buttons = { { label = zam("ShopPriceOk"), accent = true, off = function(win) return value(win) == nil end,
            fn = function(win) ZamazonShopEdit.send("price", t.target, t.keys, tonumber(win:typed())) end },
            { label = zam("ShopPriceCancel") } } })
end
M.priceDialog = {}

--================================ item hint ====================================--
-- the game's own item window for the card on the right while the mouse is on its picture and text
local tip, tipType, tipItem
local broken = {}      -- types whose item cannot be made or shown: never tried again

local function itemFor(fullType)
    if broken[fullType] then return nil end
    if tipType ~= fullType then
        -- cars, furniture cards and pages without goods have no item script; a carcass needs its animal
        local script = ScriptManager.instance:getItem(fullType)
        local ok, item = pcall(function() return script and not string.find(fullType, "CorpseAnimal", 1, true) and instanceItem(fullType) or nil end)
        tipType, tipItem = fullType, ok and item or nil
        if not tipItem then broken[fullType] = true end
    end
    return tipItem
end

local function renderTip(self)
    local ok, err = pcall(ISToolTipInv.render, self)
    if not ok and tipType and not broken[tipType] then
        broken[tipType] = true
        MZTShop.log("client no item hint for " .. tipType .. ": " .. tostring(err))
    end
end

function M.hideHint()
    if tip and tip:getIsVisible() then
        tip:setVisible(false)
        tip:removeFromUIManager()
    end
end

function M.itemHint(win)
    local card = win.tab ~= "sell" and win.detail and win.detail.icon
    local over = card and not card.isVehicle and not card.furniture and type(card.fullType) == "string" and card.fullType ~= ""
        and win:isMouseOver()
        and K.inBox({ x = win.detailX, y = win.bodyY, w = win.detailW, h = (win.detailBottom or win.bodyY) - win.bodyY }, win:getMouseX(), win:getMouseY())
    local item = over and itemFor(card.fullType)
    if not item then return M.hideHint() end
    if not tip then
        tip = ISToolTipInv:new(item)
        tip:initialise()
        tip.render = renderTip
        tip.backgroundColor.a = 0.9
        tip:setVisible(false)
    end
    tip:setItem(item)
    tip:setOwner(win)
    tip:setCharacter(getPlayer())
    if not tip:getIsVisible() then
        tip:setVisible(true)
        tip:addToUIManager()
        tip:setAlwaysOnTop(true)
    end
    tip:bringToTop()
end

--================================ toasts and slips =============================--
-- The mod stacks toasts downwards from 80 pixels below the top edge, over the inventory windows. Its layout is
-- mirrored: the first one sits right above the hotbar, later ones on top of it.
local TOAST_TOP = 80

local function toastFloor()
    local floor = getCore():getScreenHeight()
    local bar = getPlayerHotbar and getPlayerHotbar(0)
    if bar and bar:getIsVisible() and bar:getY() > floor * 0.75 then floor = bar:getY() end
    return floor - math.floor(fontH() * 0.5)
end

local function mirroredY(self, y)
    ISPanel.setY(self, toastFloor() - (y - TOAST_TOP) - self.height)
end

local function installToast()
    local create = ZamazonToast.new
    ZamazonToast.new = function(class, message, kind, holdMs)
        local o = create(class, message, kind, holdMs)
        local fh = fontH()
        local limit = math.min(getCore():getScreenWidth() * 0.8, fh * 24)
        o.rows = K.wrap(message, limit - fh * 2, 4)
        local w = 0
        for _, row in ipairs(o.rows) do w = math.max(w, textW(row)) end
        o:setWidth(math.floor(w + fh * 2))
        o:setHeight(#o.rows * fh + fh)
        o:setX(math.floor((getCore():getScreenWidth() - o.width) / 2))
        o.setY = mirroredY
        o:setY(TOAST_TOP)
        return o
    end
    ZamazonToast.prerender = function(self)
        local a = self.alpha
        if a <= 0 then return end
        local fh, c = fontH(), self.color
        K.card(self, 0, 0, self.width, self.height, K.FILL.inner, K.FILL.line, a)
        self:drawRect(4, 6, 4, self.height - 12, a, c.r, c.g, c.b)
        for i, row in ipairs(self.rows) do
            self:drawTextCentre(row, self.width / 2 + 3, fh / 2 + (i - 1) * fh, 1, 1, 1, a, UIFont.Small)
        end
    end
end

-- draws a slip next to a 1x1 element, so it never takes the game's clicks
local function drawSlip(self, class, icon, lines)
    local t = now() - self.born
    if t >= NOTE_MS then
        self:removeFromUIManager()
        if class.current == self then class.current = nil end
        return
    end
    local a = t > NOTE_MS - FADE_MS and (NOTE_MS - t) / FADE_MS or 1
    local k = t < SLIDE_MS and 1 - t / SLIDE_MS or 0
    local fh = fontH()
    local w, h, box = fh * 16, (#lines + 1) * fh, math.floor(fh * 2.2)
    self:setX(getCore():getScreenWidth() - w - 6)
    local dx = math.floor(w * k * k)
    K.card(self, dx, 0, w, h, K.FILL.body, K.FILL.line, a)
    if icon then K.drawItem(self, { icon = icon }, dx + fh / 2, (h - box) / 2, box, a) end
    local x = dx + box + fh
    for i, line in ipairs(lines) do
        local c = line[2] or COLOR.white
        self:drawText(K.fit(line[1], w - box - fh * 1.5), x, fh / 2 + (i - 1) * fh, c[1], c[2], c[3], a, UIFont.Small)
    end
end

local MARKET_TAGS = { short = "EcoTagShort", surplus = "EcoTagSurplus", demand = "EcoTagDemand", mid = "EcoTagMid" }

local function installSlips()
    ZamazonOrderNote.render = function(self)
        local style = Zamazon.ORDER_STYLES[self.order.style] or Zamazon.ORDER_STYLES.normal
        local left = math.max(0, (self.order.endH or 0) - getGameTime():getWorldAgeHours())
        local lines = { { getText(style.tag), COLOR.orange }, { self.title }, { zam("OrdPay", Zamazon.orderMoney(self.pay)), COLOR.green },
            { Zamazon.orderLeftText(left), COLOR.dim }, { zam("OrdWhere"), COLOR.dim } }
        if self.extra > 0 then table.insert(lines, { zam("OrdNoteMore", tostring(self.extra)), COLOR.dim }) end
        drawSlip(self, ZamazonOrderNote, self.icon, lines)
    end
    ZamazonMarketNote.render = function(self)
        local c = self.lineCol
        local left = math.max(0, (self.endH or 0) - getGameTime():getWorldAgeHours())
        drawSlip(self, ZamazonMarketNote, self.icons and self.icons[1] and self.icons[1][1], { { zam(MARKET_TAGS[self.kind]), COLOR.orange },
            { self.title }, { self.line2, c[1] > c[2] and COLOR.red or COLOR.green }, { self.clockText or Zamazon.orderLeftText(left), COLOR.dim },
            { self.foot, COLOR.dim } })
    end
end

-- the mod builds the gift menu (player -> level and price) itself; its prices get the shop's money format
local function installGiftMenu()
    local list = Zamazon.Client and Zamazon.Client.handlers and Zamazon.Client.handlers.subGiftList
    for i, open in ipairs(list or {}) do
        list[i] = function(args)
            local add = ISContextMenu.addOption
            -- only the levels carry a target, so player names stay as they are
            ISContextMenu.addOption = function(menu, name, target, ...)
                return add(menu, target and K.tidy(name) or name, target, ...)
            end
            local ok, err = pcall(open, args)
            ISContextMenu.addOption = add
            if not ok then error(err) end
        end
    end
end

--================================ install ======================================--
function M.installPopups()
    installGiftMenu()
    if ZamazonConfirm then ZamazonConfirm.open = openConfirm end
    if ZamazonPlaceDialog then ZamazonPlaceDialog.open = openPlace end
    if ZamazonNoteWindow then ZamazonNoteWindow.open = openAirdropNote end
    if ZamazonSurveyWindow then ZamazonSurveyWindow.open = openSurvey end
    if ZamazonDroneNoteWindow then
        originalDroneNote = ZamazonDroneNoteWindow.open
        ZamazonDroneNoteWindow.open = openDroneNote
    end
    if ZamazonToast then installToast() end
    if ZamazonOrderNote and ZamazonMarketNote then installSlips() end
    -- the cash machine's menu entry carries the shop's own picture
    Events.OnFillWorldObjectContextMenu.Add(function(_, context)
        -- the mod keeps the callback local, so its own label is the only way to find the entry
        for _, option in ipairs(context.options or {}) do
            if option.name == zam("Consolidate") then option.iconTexture = M.icon("MoneyBundle") end
        end
    end)
end