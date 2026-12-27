-- Shop pages other than buying and selling: cart, weekly offer, gambling, orders, subscription,
-- drone, delivery places, bank and the list of what the shop buys. Also the game icons they use.
require "MZTZamazonShop"

local M = MZTShop
local K = M.kit
local now, text, zam, fontH, COLOR = K.now, K.text, K.zam, K.fontH, K.COLOR
local P = M.pages

local SPIN_MS, IG_WAIT_MS, POLL_MS = 3000, 8000, 5000

--================================ icons ========================================--
-- the shop's own artwork is replaced by icons of items from the game
local CATEGORY_ITEMS = { "TinnedBeans", "Shirt_FormalWhite", "Pistol", "Bag_JanitorToolbox", "Plank", "Bandage", "Pot",
    "FishingRod", "Book", "Spiffo", "CarKey" }
local BOX_ITEMS = { lowcase = "Parcel_Medium", midcase = "TrophyBronze", highcase = "TrophySilver", vipcase = "TrophyGold", slot = "Bell" }
local PLACE_ITEMS = { "Key1", "Log", "Parcel_Medium", "PetrolCan", "Book", "Money", "FirstAidKit", "Pistol", "Wrench", "Hammer",
    "FishingRod", "Map" }

local icons = {}
function M.icon(item)
    if icons[item] == nil then
        local script = ScriptManager.instance:getItem("Base." .. item)
        icons[item] = script and script:getNormalTexture() or getTexture("media/inventory/Question_On.png") or false
    end
    return icons[item] or nil
end

function M.placeIcon(i) return M.icon(PLACE_ITEMS[tonumber(i) or 0] or "Map") end

function M.installIcons()
    ZamazonUI.QUESTION_ICON = getTexture("media/inventory/Question_On.png")
    ZamazonUI.itemPhoto = function() return nil end
    ZamazonUI.photoLoader = function() return nil end
    ZamazonUI.hasItemPhoto = function() return false end
    for i, item in ipairs(CATEGORY_ITEMS) do
        ZamazonUI.CATEGORY_ICONS[i] = M.icon(item)
        if Zamazon.ORDER_CAT_TEX and Zamazon.CATEGORY_LIST[i] then
            Zamazon.ORDER_CAT_TEX[Zamazon.CATEGORY_LIST[i].id] = M.icon(item)
        end
    end
    for i, option in ipairs(ZamazonUI.GAMBLING_OPTIONS or {}) do
        option.icon = BOX_ITEMS[option.key] and M.icon(BOX_ITEMS[option.key]) or ZamazonUI.CATEGORY_ICONS[i - 4]
    end
    if ZamazonVehicleCards then
        ZamazonVehicleCards.hasIcon = function() return false end
        ZamazonVehicleCards.iconByName = function() return nil end
        local build = ZamazonVehicleCards.buildOne
        ZamazonVehicleCards.buildOne = function(info, category)
            return build(info, category, M.icon(info.isTrailer and "NormalTire1" or "CarKey"))
        end
    end
    if ZamazonUI.resetCards then ZamazonUI.resetCards() end
end

--================================ helpers ======================================--
local function hours() return getGameTime():getWorldAgeHours() end
local function command(name, args) sendClientCommand(getPlayer(), "Zamazon", name, args or {}) end
local function subLevel() return tonumber(Zamazon.clientSub and Zamazon.clientSub.lvl) or 0 end
local function filtered(cards, query)
    if query == "" then return cards end
    local out = {}
    for _, c in ipairs(cards) do
        if K.matches(string.lower(tostring(c.name) .. " " .. tostring(c.fullType)), query) then table.insert(out, c) end
    end
    return out
end
local function copy(card, extra)
    local c = {}
    for k, v in pairs(card) do c[k] = v end
    for k, v in pairs(extra) do c[k] = v end
    return c
end

--================================ cart =========================================--
local function cartLine(card)
    for i, line in ipairs(Zamazon.Cart.lines) do
        if card and line.fullType == card.fullType then return line, i end
    end
end

P.cart = {
    title = function() return zam("CartTitle") end,
    shown = function() return Zamazon.Cart ~= nil end,
    head = function() return Zamazon.Cart.count() == 0 and zam("CartEmpty")
        or zam("CartTotal", tostring(Zamazon.Cart.pieces()), tostring(Zamazon.Cart.total())) end,
    cards = function()
        local out = {}
        for _, line in ipairs(Zamazon.Cart.lines) do
            table.insert(out, { id = line.fullType, fullType = line.fullType, name = line.name .. " x" .. line.qty, icon = line.icon,
                right = "$" .. tostring(Zamazon.Cart.unit(line) * line.qty) })
        end
        return out
    end,
    detail = function(w, card)
        local Cart = Zamazon.Cart
        if Cart.count() == 0 then return { lines = { { zam("CartEmpty"), COLOR.dim } } } end
        local whole = { cartFee = true }
        local q = M.quote(w, whole, 1)
        local lines = { { zam("CartName", tostring(Cart.count()), tostring(Cart.pieces())), COLOR.white, UIFont.Medium, 2 },
            { text("Total", tostring(q.total)), COLOR.green } }
        M.costLines(lines, q)
        local buttons = { { id = "pay", accent = true, label = text("BuyFor", tostring(q.total)),
            confirm = (q.danger > 0 or M.needsConfirm("buy")) and text("Confirm", tostring(q.total)) or nil,
            fn = function()
                if not M.canPay(q.total) then return end
                local items, saved = Cart.payload(), Cart.snapshot()
                Cart.clear()
                w.coupon = nil
                M.buySound()
                Zamazon.request("buyBatch", { tier = w.tier, items = items, coupon = q.coupon, danger = q.danger,
                    silent = Zamazon.silentSend() }, function(args)
                    if not args.ok then Cart.restore(saved) end
                    w:refresh()
                end)
            end } }
        table.insert(buttons, { id = "clear", label = zam("CartClear"), confirm = zam("CartClear") .. "?", fn = Cart.clear })
        M.payOptions(w, buttons, q)
        local line, index = cartLine(card)
        if line then
            table.insert(lines, { line.name, COLOR.orange })
            table.insert(buttons, { id = "remove", label = text("Remove"), fn = function() Cart.remove(index) end })
        end
        return { icon = line and card or nil, lines = lines, buttons = buttons, count = line and line.qty or nil,
            qty = line and Zamazon.maxQty() or nil,
            onQty = function(n) Cart.setQty(line, n); w.cardsAt = nil end }
    end,
}

--================================ weekly offer =================================--
local function offerLocked()
    return Zamazon.offerNeedsSub() and subLevel() == 0
end

P.offer = {
    title = function() return zam("ExclTabOffer") end,
    shown = function() return Zamazon.weeklyPct ~= nil end,
    search = true,
    enter = function(w) w.offerAt = now(); Zamazon.request("offerGet", {}) end,
    cards = function(w, query)
        local st, out = Zamazon.clientOffer, {}
        if not st then return out end
        local t = hours()
        if (t >= (st.endsH or t + 1) or (st.nextDayH and t >= st.nextDayH)) and now() - (w.offerAt or 0) > POLL_MS then
            w.offerAt = now()
            Zamazon.request("offerGet", {})
        end
        local locked = offerLocked() and zam("ExclLockTitle") or nil
        local function add(base, kind, pct, left, lines)
            local c = copy(base, { id = kind .. base.fullType, offerKind = kind, offerPct = pct, offerLeft = left, extraLines = lines })
            c.locked = left <= 0 and zam("ExclSold") or locked
            c.dim, c.tag = c.locked ~= nil, left <= 0 and zam("ExclSold") or zam("ExclPct", tostring(pct)):gsub("%%%%", "%%")
            c.tagColor = COLOR.red
            c.right = "$" .. tostring(Zamazon.shownUnit(c, "buy"))
            table.insert(lines, 1, { zam("EcoBefore") .. " $" .. tostring(Zamazon.shownUnit(base, "buy")), COLOR.dim })
            table.insert(out, c)
        end
        local f = st.flash
        if f and t >= (f.startH or 0) and t < (f.endH or 0) then
            local base = ZamazonUI.cardForType(f.fullType)
            if base then
                local m = math.max(1, math.ceil((f.endH - t) * 60))
                local ends = m >= 60 and text("EndsHM", tostring(math.floor(m / 60)), tostring(m % 60)) or zam("ExclFlashEndsM", tostring(m))
                add(base, "flash", Zamazon.flashPct(), f.left or 0, { { zam("ExclFlashTag"), COLOR.red }, { ends, COLOR.dim } })
            end
        end
        local info = st.car and Zamazon.getVehicle(st.car.vehicle)
        if info then
            local base = ZamazonVehicleCards.buildOne(info, #ZamazonUI.CATEGORY_NAMES)
            local lines = { { zam("ExclCarTag"), COLOR.orange }, { zam("ExclCarOnly1"), COLOR.dim } }
            if st.car.sold and st.car.buyer then table.insert(lines, { zam("ExclBoughtBy", tostring(st.car.buyer)), COLOR.dim }) end
            -- keep one card, so the loaded variants and the chosen paint survive a refresh
            if w.offerCar and w.offerCar.fullType == base.fullType then base = w.offerCar else w.offerCar, w.offerSkin = base, nil end
            if base.lazyInit then
                local init = base.lazyInit
                base.lazyInit = nil
                pcall(init, base)
            end
            add(base, "car", Zamazon.weeklyPct(), st.car.sold and 0 or 1, lines)
            local paint = base.variants and base.variants[w.offerSkin or 1]
            out[#out].variantIndex, out[#out].skinIndex = w.offerSkin or 1, paint and paint.skinIndex or base.skinIndex
        end
        for _, it in ipairs(st.items or {}) do
            local base = ZamazonUI.cardForType(it.fullType)
            if base then
                add(base, "week", Zamazon.weeklyPct(), tonumber(it.left) or 0, { { text("Left", tostring(it.left or 0)), COLOR.dim } })
            end
        end
        return filtered(out, query)
    end,
    detail = function(w, card)
        if not card then
            local sub = zam("ExclOfferSub", tostring(Zamazon.weeklyPct())):gsub("%%%%", "%%")
            local lines = { { zam("ExclOfferTitle"), COLOR.orange, UIFont.Medium }, { sub, COLOR.dim } }
            local st = Zamazon.clientOffer
            if st and st.endsH then
                local left = math.max(1, math.ceil(st.endsH - hours()))
                table.insert(lines, { left > 24 and zam("ExclChangeD", tostring(math.ceil(left / 24))) or zam("ExclChangeH", tostring(left)), COLOR.dim })
            end
            if offerLocked() then table.insert(lines, { zam("ExclLockSub"), COLOR.red }) end
            return { lines = lines }
        end
        local d = M.buyDetail(w, card)
        for _, b in ipairs(d.buttons) do
            if b.id == "skin" then
                b.fn = function()
                    local menu = ISContextMenu.get(0, getMouseX(), getMouseY())
                    for i, v in ipairs(card.variants) do
                        menu:addOption(tostring(v.label or i), nil, function() w.offerSkin = i; w:refresh() end)
                    end
                end
            end
        end
        return d
    end,
}

--================================ gambling boxes ===============================--
-- text of the lock on gambling, nil when it is open
local function gambleLock(w)
    if SandboxVars and SandboxVars.Zamazon then
        if SandboxVars.Zamazon.GamblingEnabled == false then return zam("LockOffTooltip") end
        if SandboxVars.Zamazon.GamblingNeedsUSB ~= false and w.tier ~= "v99" then return zam("LockTooltip") end
    end
end

P.gamble = {
    title = function() return text("Gamble") end,
    shown = function() return ZamazonUI.GAMBLING_OPTIONS ~= nil end,
    search = true,
    cards = function(w, query)
        ZamazonUI.refreshGamblingOptions()
        local lock, out = gambleLock(w), {}
        for _, option in ipairs(ZamazonShopEdit.visible(ZamazonUI.GAMBLING_OPTIONS)) do
            option.id, option.fullType, option.dim = "box" .. option.key, option.fullType or "", lock ~= nil
            option.right = option.price and "$" .. tostring(option.price) or ""
            table.insert(out, option)
        end
        return filtered(out, query)
    end,
    detail = function(w, card)
        local lock = gambleLock(w)
        local lines = { { card and (card.title or card.name) or zam("GamblingHeader"), COLOR.orange, UIFont.Medium, 2 } }
        if lock then table.insert(lines, { lock, COLOR.red, nil, 5 }) end
        if not card then return { lines = lines } end
        if card.desc then table.insert(lines, { card.desc, COLOR.dim, nil, 8 }) end
        if card.slot then
            return { icon = card, lines = lines, buttons = { { id = "slot", accent = true, off = lock ~= nil, label = zam("Slot_Play"),
                fn = function() ZamazonSlotWindow.open({ kind = "shop", tier = w.tier }) end } } }
        end
        w.quantity = math.min(w.quantity, Zamazon.maxQty())
        local total = (Zamazon.shownUnit(card, "buy") or card.price or 0) * w.quantity
        table.insert(lines, { text("Unit", tostring(card.price)), COLOR.green })
        return { icon = card, lines = lines, qty = Zamazon.maxQty(), buttons = { { id = "open" .. card.key, once = true, accent = true, off = lock ~= nil,
            label = text("BuyFor", tostring(total)), confirm = M.needsConfirm("buy") and text("Confirm", tostring(total)) or nil,
            fn = function()
                if not M.canPay(total) then return end
                M.buySound()
                Zamazon.request("gamble", { tier = w.tier, key = card.gambleKey, qty = w.quantity })
            end } } }
    end,
}

--================================ item gambling ================================--
-- w.ig: nil while choosing a stake, then { bet, cards, free, cost, spinAt, stop, result }
local function igClose(w)
    if w.ig and not w.ig.result then command("igEnd", { tier = w.tier }) end
    w.ig, w.igWait, w.picked.bet, w.kept.bet, w.current = nil, nil, nil, nil, nil
end

local function igCards(w, args)
    local cards = {}
    for i, c in ipairs(args.candidates or {}) do
        local base = ZamazonUI.cardForType(c.fullType)
        if base then
            table.insert(cards, copy(base, { id = "win" .. i .. base.fullType, index = i, chance = tonumber(c.chance) or 0 }))
        end
    end
    w.ig.cards, w.ig.free, w.ig.cost = cards, args.freeLeft or 0, args.rerollCost or 10
    w.picked.bet, w.kept.bet, w.current = nil, nil, nil
end

local function igBusy(w) return w.igWait ~= nil and now() - w.igWait < IG_WAIT_MS end
local function igSpinning(w) return w.ig and w.ig.spinAt and now() - w.ig.spinAt < SPIN_MS end

-- enough decimals to tell small chances apart, the smallest one the mod uses is 0.00006
local function chanceText(p)
    local decimals = 0
    while decimals < 5 and p * 10 ^ decimals < 5 do decimals = decimals + 1 end
    return string.format("%." .. decimals .. "f", p)
end

-- a green win zone and a pointer that sweeps it and stops on the server's answer
local function drawChance(w, card, x, y, width, height)
    local barH = math.floor(fontH() * 1.2)
    local top = y + math.floor((height - barH) / 2)
    local win = math.max(2, width * math.min(100, card.chance) / 100)
    w:drawRect(x, top, width, barH, 1, K.FILL.stop[1], K.FILL.stop[2], K.FILL.stop[3])
    w:drawRect(x, top, win, barH, 1, K.FILL.go[1], K.FILL.go[2], K.FILL.go[3])
    w:drawRectBorder(x, top, width, barH, 0.8, 1, 1, 1)
    local ig = w.ig
    if ig and ig.spinAt then
        local t = math.min(1, (now() - ig.spinAt) / SPIN_MS)
        local travel = (1 - (1 - t) ^ 3) * (6 + ig.stop)
        local lap = travel % 2
        local at = x + width * (lap > 1 and 2 - lap or lap)
        w:drawRect(at - 2, top - 8, 4, barH + 16, 1, 1, 1, 1)
    end
end

P.bet = {
    title = function() return text("Bet") end,
    shown = function() return ZamazonUI.getInventoryCards ~= nil end,
    search = true,
    leave = igClose,
    cards = function(w, query)
        local ig = w.ig
        if ig then
            for _, c in ipairs(ig.cards) do c.right = zam("ItemGamblingChance", chanceText(c.chance)):gsub("%%%%", "%%") end
            return filtered(ig.cards, query)
        end
        if gambleLock(w) then return {} end
        local out = MZTShop.withPartials(ZamazonUI.getInventoryCards, "bet")
        for _, c in ipairs(out) do
            c.id, c.right = c.fullType .. (c.broken and "#broken" or ""), "$" .. tostring(c.price or 0)
        end
        return filtered(out, query)
    end,
    pick = function(w) return igBusy(w) or (w.ig ~= nil and w.ig.spinAt ~= nil) end,
    footer = function(w) return w.ig and zam("ItemGamblingChoosePrize") or zam("ItemGamblingPrompt") end,
    detail = function(w, card)
        local lock = gambleLock(w)
        if lock then return { lines = { { zam("ItemGamblingHeader"), COLOR.orange, UIFont.Medium }, { lock, COLOR.red, nil, 5 } } } end
        local ig = w.ig
        if not ig then
            if not card then
                return { lines = { { zam("ItemGamblingHeader"), COLOR.orange, UIFont.Medium }, { zam("ItemGamblingExplain"), COLOR.dim, nil, 6 },
                    { zam("ItemGamblingPrompt"), COLOR.white } } }
            end
            return { icon = card, lines = { { card.name, COLOR.white, UIFont.Medium, 2 }, { text("Unit", tostring(card.price or 0)), COLOR.green } },
                buttons = { { id = "stake", accent = true, off = igBusy(w), label = text("Stake"), fn = function()
                    w.igWait = now()
                    local tier = w.tier
                    Zamazon.request("igBegin", { tier = tier, fullType = M.stakeType(card), broken = card.broken == true }, function(args)
                        w.igWait = nil
                        if not args.ok then return end
                        if M.instance() ~= w or w.tab ~= "bet" then command("igEnd", { tier = tier }); return end
                        w.ig = { bet = card }
                        igCards(w, args)
                        w:refresh()
                    end)
                end } } }
        end
        -- the list may still show the items to stake for one frame
        if card and not card.chance then card = nil end
        local lines, buttons = { { text("Staked", ig.bet.name), COLOR.dim, nil, 2 } }, {}
        local spinning = igSpinning(w)
        if ig.spinAt and not spinning then
            table.insert(lines, 1, { zam(ig.win and "ItemGamblingWin" or "ItemGamblingLose"), ig.win and COLOR.green or COLOR.red, UIFont.Medium })
            table.insert(buttons, { id = "again", accent = true, label = text("BetAgain"), fn = function() igClose(w) end })
        elseif spinning then
            table.insert(lines, { zam("ItemGamblingSpinning"), COLOR.white })
        else
            if card then
                table.insert(buttons, { id = "bet" .. card.id, accent = true, off = igBusy(w), label = text("BetGo"), confirm = text("BetSure"), fn = function()
                    w.igWait = now()
                    Zamazon.request("igBet", { tier = w.tier, index = card.index }, function(args)
                        w.igWait = nil
                        if not args.ok or w.ig ~= ig then return end
                        local edge = math.min(0.98, math.max(0.002, card.chance / 100))
                        local spot = (ZombRand(80) + 10) / 100
                        ig.win, ig.result, ig.spinAt = args.win == true, true, now()
                        ig.stop = ig.win and edge * spot or edge + (1 - edge) * spot
                        w:refresh()
                    end)
                end })
            else
                table.insert(lines, { zam("ItemGamblingChoosePrize"), COLOR.white })
            end
            local note = ig.free > 1 and zam("RerollFree", tostring(ig.free)) or ig.free == 1 and zam("RerollFreeOne") or zam("RerollCost", tostring(ig.cost))
            table.insert(buttons, { id = "reroll", off = igBusy(w), label = note, fn = function()
                w.igWait = now()
                Zamazon.request("igReroll", { tier = w.tier }, function(args)
                    w.igWait = nil
                    if args.ok and w.ig == ig then igCards(w, args); w:refresh() end
                end)
            end })
            table.insert(buttons, { id = "back", off = igBusy(w), label = text("BetBack"), fn = function() igClose(w) end })
        end
        if card then
            table.insert(lines, { card.name, COLOR.white, UIFont.Medium, 2 })
            local chance = zam("ItemGamblingChance", chanceText(card.chance)):gsub("%%%%", "%%")
            table.insert(lines, { chance, COLOR.green })
        end
        return { icon = card, lines = lines, buttons = buttons,
            draw = card and function(win, x, y, width, height) drawChance(win, card, x, y, width, height) end or nil }
    end,
}

--================================ orders =======================================--
local function ordersLocked() return Zamazon.ordersNeedSub() and subLevel() == 0 end

local function orderIcon(order)
    if order.kind == "cat" or order.kind == "lotcat" then return Zamazon.orderCatTexture(order.cat) end
    local line = order.lines and order.lines[1]
    return line and Zamazon.orderItemIcon(line.ft) or M.icon("Clipboard")
end

P.orders = {
    title = function() return zam("ExclTabOrders") end,
    shown = function() return Zamazon.ordersOn ~= nil and Zamazon.ordersOn() end,
    enter = function(w) w.ordersAt = now(); Zamazon.orderMarkDirty(); Zamazon.request("encargosGet", {}) end,
    head = function() return zam("OrdFoot", Zamazon.orderClock(Zamazon.ordersRenewHour()), tostring(Zamazon.ordersPerDay())) end,
    cards = function(w)
        local st, out, stale = Zamazon.clientOrders, {}, false
        if not st then return out end
        for i, order in ipairs(st.slots or {}) do
            if order.empty or not order.lines then
                stale = stale or hours() >= (st.nextH or hours() + 1)
                table.insert(out, { empty = true, label = zam("OrdEmptyTag") })
            else
                stale = stale or hours() >= (order.endH or hours() + 1)
                local _, full = Zamazon.orderHave(order)
                local style = Zamazon.ORDER_STYLES[order.style] or Zamazon.ORDER_STYLES.normal
                table.insert(out, { id = "order" .. tostring(order.id or i), order = order, fullType = "", icon = orderIcon(order),
                    name = Zamazon.orderTitle(order), right = Zamazon.orderMoney((Zamazon.orderPayFor(order, Zamazon.orderPayTier()))),
                    rightColor = full >= #order.lines and COLOR.green or COLOR.dim, dim = order.done == true, tag = getText(style.tag),
                    tagColor = { style.col[1] / 255, style.col[2] / 255, style.col[3] / 255 } })
            end
        end
        if stale and now() - (w.ordersAt or 0) > POLL_MS then
            w.ordersAt = now()
            Zamazon.request("encargosGet", {})
        end
        return out
    end,
    pick = function() Zamazon.orderMarkDirty() return false end,
    footer = function()
        local level, have, need = Zamazon.orderLevel(Zamazon.clientOrders and Zamazon.clientOrders.xp or 0)
        if level >= Zamazon.ORDER_LEVEL_MAX then return zam("OrdLevelMax") end
        local bonus = level > 0 and zam("OrdLevelBonus", tostring(level * 10)):gsub("%%%%", "%%") or zam("OrdLevelNone")
        return zam("OrdLevelProgress", tostring(level), tostring(have), tostring(need)) .. "    " .. bonus
    end,
    detail = function(w, card)
        if not card then
            return { icon = { icon = M.icon("Clipboard") }, lines = { { zam("ExclOrdersTitle"), COLOR.orange, UIFont.Medium },
                { zam("ExclOrdersSub"), COLOR.dim, nil, 4 }, { ordersLocked() and zam("ExclLockSubOrders") or "", COLOR.red } } }
        end
        local order = card.order
        local pay, normal = Zamazon.orderPayFor(order, Zamazon.orderPayTier())
        local have, full = Zamazon.orderHave(order)
        local lines = { { card.name, COLOR.white, UIFont.Medium, 2 }, { zam("OrdPay", Zamazon.orderMoney(pay)), COLOR.green },
            { zam("OrdNormal", Zamazon.orderMoney(normal)), COLOR.dim },
            { Zamazon.orderLeftText(math.max(0, (order.endH or 0) - hours())), COLOR.dim } }
        for i, line in ipairs(order.lines) do
            local name = line.ft and Zamazon.orderItemName(line.ft) or card.name
            local ok = (have[i] or 0) >= line.q
            table.insert(lines, { name .. "  " .. tostring(have[i] or 0) .. " / " .. tostring(line.q), ok and COLOR.green or COLOR.red, nil, 1 })
        end
        local ready = full >= #order.lines
        local waiting = w.orderWait and now() - w.orderWait < POLL_MS
        local locked = ordersLocked()
        return { icon = card, lines = lines, buttons = { { id = "order" .. card.id, accent = true,
            off = order.done == true or not ready or waiting or locked,
            label = order.done and zam("OrdBtnDone") or locked and zam("ExclLockTitle") or waiting and zam("OrdBtnSending")
                or zam(ready and "OrdBtnSell" or "OrdBtnShort"),
            confirm = M.needsConfirm("sell") and text("ConfirmSell", tostring(pay)) or nil,
            fn = function()
                w.orderWait = now()
                Zamazon.request("orderSell", { id = order.id, cont = Zamazon.orderContainerRefs() }, function()
                    w.orderWait = nil
                    Zamazon.orderMarkDirty()
                    w:refresh()
                end)
            end } } }
    end,
}

--================================ subscription =================================--
local LEVEL_ITEMS = { "TrophySilver", "TrophyGold", "CreditCard" }

local function subAction(lvl)
    local sub = Zamazon.clientSub or {}
    if sub.own then
        if lvl == sub.own then
            if sub.cancel then return "resume", zam("SubBtnResume") end
            return "cancel", zam("SubBtnCancel")
        end
        if sub.pending == lvl and not sub.cancel then return "undo", zam("SubBtnUndoChange") end
        return "change", zam("SubBtnChange", Zamazon.subLevelName(lvl))
    end
    return "join", zam("SubBtnJoin")
end

P.subs = {
    title = function() return zam("SubTitle") end,
    shown = function() return Zamazon.subOn ~= nil and Zamazon.subOn() end,
    -- the mod refreshes, and opens the gift menu on, ZamazonSubWindow.instance
    enter = function(w) ZamazonSubWindow.instance = w; command("subState") end,
    leave = function() ZamazonSubWindow.instance = nil end,
    head = function()
        local sub = Zamazon.clientSub
        if not sub or not sub.lvl then return zam("SubSubtitle", tostring(Zamazon.sb("SubDays", 30))) end
        local days = tostring(math.ceil((Zamazon.clientSubHoursLeft() or 0) / 24))
        local line = zam("SubRow", Zamazon.subLevelName(sub.lvl), days)
        if sub.cancel then line = line .. "    " .. zam("SubCancelledNote") elseif sub.pending then line = line .. "    " .. zam("SubPendingNote") end
        return line
    end,
    cards = function()
        local out = {}
        for lvl = 1, #LEVEL_ITEMS do
            local mine = subLevel() == lvl
            table.insert(out, { id = "sub" .. lvl, level = lvl, fullType = "", icon = M.icon(LEVEL_ITEMS[lvl]), name = Zamazon.subLevelName(lvl),
                right = "$" .. ZamazonSubWindow.money(Zamazon.subVal("Price", lvl)), tag = mine and text("Current") or nil })
        end
        return out
    end,
    detail = function(_, card)
        if not card then
            return { lines = { { zam("SubTitle"), COLOR.orange, UIFont.Medium }, { zam("SubSubtitle", tostring(Zamazon.sb("SubDays", 30))), COLOR.dim, nil, 3 },
                { zam("SubNoteCancel"), COLOR.dim, nil, 3 }, { zam("SubNoteDeath"), COLOR.dim, nil, 3 } } }
        end
        local sub, lvl = Zamazon.clientSub or {}, card.level
        local full = Zamazon.subVal("Price", lvl)
        local first = not sub["u" .. lvl] and Zamazon.sb("SubFirstTimeOffer", true) ~= false
        local fee = Zamazon.subFee(lvl, first)
        local lines = { { card.name, COLOR.orange, UIFont.Medium } }
        if fee < full then
            table.insert(lines, { zam("SubFirstMonth") .. " $" .. ZamazonSubWindow.money(fee), COLOR.green })
            table.insert(lines, { zam("SubThen", ZamazonSubWindow.money(full), tostring(Zamazon.sb("SubDays", 30))), COLOR.dim })
        else
            table.insert(lines, { zam("SubPerMonth", ZamazonSubWindow.money(full), tostring(Zamazon.sb("SubDays", 30))), COLOR.green })
        end
        for _, advantage in ipairs(ZamazonSubWindow.ADVANTAGES) do
            local ok, line = pcall(advantage, lvl, sub)
            if ok and line then table.insert(lines, { (line:gsub("%%%%", "%%")), COLOR.white, nil, 2 }) end
        end
        local action, label = subAction(lvl)
        local buttons = { { id = "sub" .. lvl, accent = action ~= "cancel", label = label,
            fn = function() ZamazonSubWindow.act(ZamazonSubWindow, action, lvl) end } }
        if isClient() and Zamazon.sb("SubGifting", true) ~= false then
            table.insert(buttons, { id = "gift", label = zam("SubBtnGift"), fn = function() command("subGiftList") end })
        end
        return { lines = lines, buttons = buttons }
    end,
}

--================================ drone ========================================--
-- what each paint looks like
local PAINT = { original = { { 0.75, 0.6, 0.4 } }, silver = { { 0.75, 0.76, 0.78 } }, orange = { { 0.95, 0.5, 0.1 } }, black = { { 0.05, 0.05, 0.05 } },
    gold = { { 0.85, 0.68, 0.2 } }, camo = { { 0.3, 0.36, 0.2 }, { 0.45, 0.38, 0.25 }, { 0.18, 0.22, 0.13 } },
    racing = { { 0.85, 0.1, 0.1 }, { 0.95, 0.95, 0.95 }, { 0.85, 0.1, 0.1 } }, platinum = { { 0.9, 0.9, 0.88 } },
    police = { { 0.1, 0.2, 0.7 }, { 0.95, 0.95, 0.95 } }, pink = { { 0.95, 0.5, 0.7 } }, xmas = { { 0.8, 0.1, 0.1 }, { 0.1, 0.5, 0.2 } } }

P.drone = {
    title = function() return zam("SubBtnDrone") end,
    shown = function() return Zamazon.droneStyleOn ~= nil and Zamazon.droneStyleOn() end,
    -- the mod's preview code calls self:stopPreview()
    enter = function(w) w.stopPreview = ZamazonDroneStyleWindow.stopPreview; command("subState") end,
    leave = function(w) w:stopPreview() end,
    head = function() return subLevel() == 0 and zam("DroneWinNoSub") or zam("DroneWinTitle") end,
    footer = function(w)
        -- the hum loops until it is stopped
        if w.preview and w.preview.stopAt and now() >= w.preview.stopAt then w:stopPreview() end
        return zam("DroneWinSoundHint")
    end,
    cards = function()
        local out, sub = {}, Zamazon.clientSub or {}
        local function add(kind, value, name, lvl, icon, chosen)
            local locked = lvl > subLevel()
            table.insert(out, { id = kind .. value, kind = kind, value = value, fullType = "", name = name, icon = M.icon(icon), dim = locked,
                locked = locked and zam("DroneLocked", Zamazon.subLevelName(lvl)) or nil,
                right = zam(kind == "skin" and "DroneWinColor" or "DroneWinSound"), rightColor = COLOR.dim, tag = chosen and text("Current") or nil })
        end
        for _, d in ipairs(Zamazon.DRONE_SKINS) do add("skin", d.skin, zam("DroneSkin_" .. d.key), d.lvl, "Parcel_Medium", (sub.dSkin or 0) == d.skin); out[#out].swatch = PAINT[d.key] end
        for _, d in ipairs(Zamazon.DRONE_SOUNDS) do add("sound", d.id, zam("DroneSound_" .. d.key), d.lvl, "Bell", (sub.dSound or 0) == d.id) end
        return out
    end,
    detail = function(w, card)
        if not card then return { lines = { { zam("DroneWinTitle"), COLOR.orange, UIFont.Medium } } } end
        local buttons = { { id = "use", accent = true, off = card.locked ~= nil or card.tag ~= nil, label = card.locked or card.tag or text("Use"),
            fn = function() ZamazonDroneStyleWindow.pick(w, card.kind, card.value) end } }
        if card.kind == "sound" then
            table.insert(buttons, { id = "listen", label = zam("DroneListen"), fn = function() ZamazonDroneStyleWindow.listen(w, card.value) end })
        end
        return { icon = card, lines = { { card.name, COLOR.white, UIFont.Medium } }, buttons = buttons }
    end,
}

--================================ delivery places ==============================--
local function waitText(h) return ZamazonBaseWindow.waitText(h) end

-- a free address slot, or why there is none
local function addressNote()
    local base = Zamazon.clientBase or {}
    local limit, wait = base.limit or 0, nil
    if limit <= 0 then return zam("AddrNoteSub") end
    local places = Zamazon.clientAddrs()
    for i = 1, limit do
        local a = places[i]
        if not (a and a.has) then
            local h = a and a.waitNow or 0
            if h <= 0 then return nil end
            wait = math.min(wait or h, h)
        end
    end
    return wait and zam("AddrNoteWait", waitText(wait)) or zam("AddrNoteFull")
end

P.dest = {
    title = function() return zam("BaseTitle") end,
    shown = function() return ZamazonBaseWindow ~= nil and Zamazon.clientBase ~= nil end,
    enter = function(w) ZamazonBaseWindow.instance = w; command("baseState") end,
    leave = function() ZamazonBaseWindow.instance = nil end,
    head = function() return zam("DestTitle") .. "    " .. zam("DestHint") end,
    cards = function()
        local base, out = Zamazon.clientBase or {}, {}
        local dest = Zamazon.clientDest and Zamazon.clientDest()
        local at, slot = dest and dest.kind, dest and dest.slot
        local fee = Zamazon.clientFeeHere and Zamazon.clientFeeHere({}) or 0
        table.insert(out, { id = "here", value = "here", icon = M.icon("Map"), name = zam("DestHere"), sub = zam("DestHereSub"),
            right = fee > 0 and zam("DestFee", tostring(fee)) or zam("DestFree"), tag = not dest and text("Current") or nil })
        table.insert(out, { id = "base", value = base.has and "base" or nil, icon = M.icon("Key1"), dim = not base.has,
            name = base.has and tostring(base.name) or zam("DestBaseNone"), sub = base.has and zam("DestBaseSub") or zam("DestBaseNoneSub"),
            right = base.has and zam("DestFree") or zam("DestBaseNoneSub"), tag = at == "base" and text("Current") or nil })
        local places = Zamazon.clientAddrs()
        for i = 1, Zamazon.addrSlots() do
            local a, locked = places[i], i > (base.limit or 0)
            local has = a and a.has
            local c = { id = "addr" .. i, slot = i, icon = has and M.placeIcon(a.icon) or M.icon("Map"), dim = locked or not has,
                name = has and tostring(a.name) or zam("DestEmpty"), sub = zam("DestAddrSub", tostring(i)), saved = has,
                value = has and not locked and i or nil, right = has and zam("DestFree") or "", tag = slot == i and text("Current") or nil }
            if locked then
                local need = Zamazon.addrNeedLevel(i)
                c.sub, c.right = zam("DestAddrLocked", tostring(i)), need and zam("DestNeed", Zamazon.subLevelName(need)) or ""
                c.rightColor = COLOR.dim
            elseif not has and a and (a.waitNow or 0) > 0 then
                c.sub = zam("DestAddrWait", tostring(i), waitText(a.waitNow))
            end
            table.insert(out, c)
        end
        for _, c in ipairs(out) do c.fullType = "" end
        return out
    end,
    detail = function(_, card)
        local base, buttons = Zamazon.clientBase or {}, {}
        local lines = { { card and card.name or zam("BaseTitle"), COLOR.orange, UIFont.Medium, 2 }, { card and card.sub or zam("BaseSubtitle"), COLOR.dim } }
        if card and card.value then
            table.insert(buttons, { id = "dest", accent = true, off = card.tag ~= nil, label = card.tag or text("SendHere"),
                fn = function() Zamazon.request("setDest", { dest = card.value }) end })
        end
        if card and card.saved then
            table.insert(buttons, { id = "delete", label = zam("CfDelAddr"), fn = function()
                local h = Zamazon.baseChangeHours()
                ZamazonConfirm.open({ title = zam("CfDelAddr"), text = h >= 24 and zam("AddrDelAsk", card.name, tostring(math.floor(h / 24)))
                    or zam("AddrDelAskFree", card.name), onYes = function() Zamazon.request("delAddr", { slot = card.slot }) end })
            end })
        end
        local wait = Zamazon.clientBaseWaitH()
        if base.has then
            local distance = Zamazon.clientBaseDistance()
            if distance then table.insert(lines, { zam("BaseDistLine", tostring(math.floor(distance))), COLOR.dim }) end
        else
            table.insert(lines, { zam("BaseNoneTipOff"), COLOR.dim, nil, 4 })
        end
        if wait > 0 then table.insert(lines, { zam("BaseWait", waitText(wait)), COLOR.red }) end
        table.insert(buttons, { id = "base", off = wait > 0, label = zam(base.has and "BaseBtnMove" or "BaseBtnSet"),
            fn = function() ZamazonPlaceDialog.open("base", base.has and tostring(base.name or "") or "") end })
        local note = addressNote()
        if note then table.insert(lines, { note, COLOR.dim, nil, 3 }) end
        table.insert(buttons, { id = "addr", off = note ~= nil, label = zam("AddrBtnSave"), fn = function() ZamazonPlaceDialog.open("addr", "") end })
        table.insert(lines, { zam("AddrNote"), COLOR.dim, nil, 3 })
        return { icon = card, lines = lines, buttons = buttons }
    end,
}

--================================ bank =========================================--
P.bank = {
    title = function() return zam("SubBalance") end,
    head = function() return zam("BankDepositTip") end,
    cards = function()
        local cash = Zamazon.carriedMoney and Zamazon.carriedMoney(getPlayer()) or 0
        return { { id = "bank", fullType = "", icon = M.icon("CreditCard"), name = zam("SubBalance"), right = "$" .. tostring(Zamazon.clientBank or 0) },
            { id = "cash", fullType = "", icon = M.icon("MoneyBundle"), name = text("Cash"), right = "$" .. tostring(cash) } }
    end,
    detail = function(w)
        local balance = Zamazon.clientBank or 0
        return { entry = true, icon = { icon = M.icon("MoneyBundle") },
            lines = { { text("Money", tostring(balance)), COLOR.green, UIFont.Medium }, { zam("BankDepositTip"), COLOR.dim, nil, 4 },
                { text("Amount"), COLOR.white, nil, 2 } },
            buttons = {
                { id = "withdraw", accent = true, off = balance <= 0, label = zam("BankWithdraw"), fn = function()
                    local typed = w.entry:getInternalText()
                    local amount = typed == "" and balance or math.floor(tonumber(typed) or 0)
                    if amount <= 0 then return end
                    w.entry:setText("")
                    Zamazon.request("bankWithdraw", { tier = w.tier, amount = math.min(amount, balance) })
                end },
                { id = "deposit", label = text("Deposit"), fn = function() Zamazon.request("bankDeposit", { tier = w.tier }) end } } }
    end,
}

--================================ what the shop buys ===========================--
P.list = {
    title = function() return text("List") end,
    shown = function() return Zamazon.fullTypeSellableShop ~= nil end,
    search = true,
    footer = function(w) return M.rows and zam("SellListCount", tostring(w.listCount or 0)) or zam("SellListLoading") end,
    cards = function(w, query)
        -- thousands of items: redo the list only when something it depends on changed
        local key = table.concat({ query, tostring(Zamazon.sellOverridesVersion), tostring(M.rows) }, "|")
        if w.listKey == key then return w.listCards end
        local admin, out = Zamazon.canEditSellList(getPlayer()), {}
        for _, row in ipairs(M.rows or {}) do
            if not row.isVehicle and not row.furniture and Zamazon.fullTypeSellable(row.fullType) and K.matches(row.search, query) then
                local yes = Zamazon.fullTypeSellableShop(row.fullType)
                if yes or admin then
                    table.insert(out, { id = row.fullType, fullType = row.fullType, name = row.name, icon = row.icon, dim = not yes,
                        right = zam(yes and "SellTagYes" or "SellTagNo"), rightColor = yes and COLOR.green or COLOR.red,
                        tag = Zamazon.sellOverrideState(row.fullType) and "*" or nil })
                end
            end
        end
        w.listKey, w.listCards, w.listCount = key, out, #out
        return out
    end,
    detail = function(w, card)
        if not card then return { lines = { { zam("SellListTitle"), COLOR.orange, UIFont.Medium }, { zam("SellHelpAll"), COLOR.dim, nil, 8 } } } end
        local buttons = {}
        if Zamazon.canEditSellList(getPlayer()) then
            local state = Zamazon.sellOverrideState(card.fullType) or "default"
            for _, s in ipairs({ { "allow", "ListAllow" }, { "deny", "ListDeny" }, { "default", "ListDefault" } }) do
                table.insert(buttons, { id = s[1], accent = state == s[1], off = state == s[1], label = text(s[2]), fn = function()
                    Zamazon.request("sellOverride", { keys = ZamazonShopEdit.cardKeys(card), state = s[1] }, function() w.listKey = nil; w:refresh() end)
                end })
            end
        end
        return { icon = card, buttons = buttons, lines = { { card.name, COLOR.white, UIFont.Medium, 2 }, { card.right, card.rightColor } } }
    end,
}

--================================ other entry points ===========================--
function M.installPages()
    local function opens(class, tab)
        if class then class.open = function() return M.open(Zamazon.currentTier(), tab) end end
    end
    opens(ZamazonSubWindow, "subs")
    opens(ZamazonBaseWindow, "dest")
    opens(ZamazonDroneStyleWindow, "drone")
end