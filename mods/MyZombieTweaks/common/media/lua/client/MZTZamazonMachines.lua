-- Slot machine, car bonus and player vending machine: the mod's windows keep their rules, layout and
-- mouse areas, and only the drawing is replaced (NeatUI panels, engine font, icons of game items).
-- Coordinates are the design units of those windows, multiplied by self.s.
require "MZTZamazonPages"

local M = MZTShop
local K = M.kit
local fontH, textW, FILL = K.fontH, K.textW, K.FILL

local WHITE, GREY = K.COLOR.white, { 0.42, 0.42, 0.42 }
local GREEN, ACCENT, IDLE, OFF, RED = FILL.go, FILL.accent, FILL.idle, FILL.off, FILL.stop
local TEXT_FONT = 19     -- height in design units of ordinary text in these windows

-- the design is for small fonts, so the window grows with the player's font
local function scaleFor(w, h)
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    return math.min((sw - 40) / w, (sh - 40) / h, math.max(1, fontH() / TEXT_FONT))
end

-- the mod's own open() never goes above its design size, so the new size is set just before the
-- children are made; a window the player moved stays where it was
local function enlarge(class, w, h, extra)
    local initialise = class.initialise
    class.initialise = function(win)
        local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
        local centred = math.abs(win.x - (sw - win.width) / 2) < 2 and math.abs(win.y - (sh - win.height) / 2) < 2
        win.s = scaleFor(w, h)
        win:setWidth(math.floor(w * win.s))
        win:setHeight(math.floor(h * win.s))
        win:setX(centred and math.floor((sw - win.width) / 2) or math.max(0, math.min(win.x, sw - win.width)))
        win:setY(centred and math.floor((sh - win.height) / 2) or math.max(0, math.min(win.y, sh - win.height)))
        if extra then extra(win) end
        initialise(win)
    end
end

-- the machines' blue and cyan inks and lines become greys of the same brightness, like the other windows
local function neutral(c)
    if c[3] - c[1] < 0.08 or c[3] < c[2] - 0.1 then return c end
    local g = c[1] * 0.3 + c[2] * 0.6 + c[3] * 0.1
    return { g, g, g }
end

-- dark ink was meant for light artwork; on dark panels it has to be light
local function ink(c)
    if c[1] * 0.3 + c[2] * 0.6 + c[3] * 0.1 >= 0.35 then return neutral(c) end
    -- the machines' own "switched off" ink
    if math.abs(c[1] - 30 / 255) < 0.01 and math.abs(c[2] - 40 / 255) < 0.01 then return GREY end
    return WHITE
end

-- text with its height in design units; shrinks to 60 % and then cuts to fit maxW. Returns the width
local function write(win, s, x, cy, align, px, col, maxW, a)
    s = K.tidy(tostring(s or ""))
    if s == "" then return 0 end
    local k, font = win.s, UIFont.Medium
    local zoom = px * k / fontH(font)
    local w = textW(s, font) * zoom
    if maxW and w > maxW * k then
        local smaller = math.max(zoom * 0.6, zoom * maxW * k / w)
        w, zoom = w * smaller / zoom, smaller
        if w > maxW * k + 1 then
            s = K.fit(s, maxW * k / zoom, font)
            w = textW(s, font) * zoom
        end
    end
    local left = x * k
    if align == "c" then left = left - w / 2 elseif align == "r" then left = left - w end
    col = ink(col or WHITE)
    win:drawTextZoomed(s, left, cy * k - fontH(font) * zoom / 2, zoom, col[1], col[2], col[3], a or 1, font)
    return w / k
end

local function rect(win, x, y, w, h, col, a)
    local k = win.s
    win:drawRect(x * k, y * k, w * k, h * k, a or 1, col[1], col[2], col[3])
end
local function border(win, x, y, w, h, col, a)
    local k = win.s
    for i = 0, 2 do win:drawRectBorder(x * k + i, y * k + i, w * k - i * 2, h * k - i * 2, a or 1, col[1], col[2], col[3]) end
end
local function box(win, x, y, w, h)
    local k = win.s
    K.slot(win, x * k, y * k, w * k, h * k)
end
local function panel(win, x, y, w, h)
    local k = win.s
    K.card(win, x * k, y * k, w * k, h * k, FILL.inner, FILL.line)
end
local function face(win, x, y, w, h, col, a)
    local k = win.s
    K.face(win, x * k, y * k, w * k, h * k, col[1], col[2], col[3], a)
end
local function window(win, w, h)
    local k = win.s
    K.frame(win, 0, 0, w * k, h * k, 0)
end

--================================ slot machine =================================--
local NUM_PX = { val = 24, big = 34, box = 24, tile = 24, sm = 14, xs = 13 }
local LABEL_PX = { Spin = 30, BoteTitle = 22, ApTitle = 26, ApDone = 26, Choose = 24, ChooseGift = 22, Won = 22, Fuel = 22, Parts = 22,
    ApStart = 22, Payouts = 20, ChooseItem = 20 }

local function labelText(key)
    local s = getText("UI_Zamazon_Slot_" .. key)
    if s == "UI_Zamazon_Slot_" .. key then return "" end
    return (string.gsub(s, "%%%%", "%%"))
end

local function symbol(win, k, x, y, size, a)
    if k == "7" then
        write(win, "7", x + size / 2, y + size / 2, "c", size * 0.9, { 1, 0.3, 0.2 }, nil, a)
        return
    end
    local icon = Zamazon.SLOT_ICON[k]
    if type(icon) == "string" then icon = getTexture(icon) end
    if icon then win:pic(icon, x, y, size, size, a) end
end

local function machine(win, L, mode)
    local LY = ZamazonSlotLayout
    window(win, LY.W, LY.H)
    face(win, LY.W - 47, 13, 32, 32, RED)
    write(win, "X", LY.W - 31, 29, "c", 18, WHITE)
    box(win, 40, 38, 260, 72)
    box(win, 900, 38, 240, 72)
    for r = 0, 2 do box(win, L.rx + r * (L.cw + L.gap), L.ry, L.cw, L.rh * 3) end
    panel(win, L.px0, L.py0, L.px1 - L.px0, L.py1 - L.py0)
    local s = L.sign
    box(win, s[1], s[2], s[3] - s[1], s[4] - s[2])
    box(win, L.cx - 96, 196, 192, 36)
    if mode == "money" then
        box(win, 380, 30, 440, 86)
        for i = -1, 1, 2 do
            face(win, L.cx + i * 78 - 21, 275, 42, 42, IDLE)
            write(win, i < 0 and "-" or "+", L.cx + i * 78, 296, "c", 26, WHITE)
        end
        box(win, L.cx - 50, 276, 100, 40)
    else
        local h, q, rule = L.head, L.search, L.rule
        box(win, h[1], h[2], h[3] - h[1], h[4] - h[2])
        box(win, q[1], q[2], q[3] - q[1], q[4] - q[2])
        write(win, "X", q[3] - 21, (q[2] + q[4]) / 2, "c", 16, WHITE)
        box(win, rule[1], rule[2], rule[3] - rule[1], rule[4] - rule[2])
        box(win, L.cx - 74, 282, 148, 42)
    end
end

local function payRows(win)
    local L = ZamazonSlotLayout.money
    for i, k in ipairs(Zamazon.SLOT_PAY_ORDER) do
        local y = L.pay_y0 + (i - 1) * L.pay_step
        for j = 0, 2 do symbol(win, k, L.px0 + 12 + j * 33, y + 3, 30) end
        if Zamazon.SLOT_PAY[k] then write(win, "x" .. Zamazon.SLOT_PAY[k], L.px1 - 22, y + 18, "r", 20, WHITE) end
    end
    for j = 0, 1 do symbol(win, "C", L.px0 + 12 + j * 33, L.cherry_cy - 15, 30) end
end

-- picture name -> drawing; x, y are nil when the picture has a fixed place
local SLOT_ART = {
    bg_money = function(win) machine(win, ZamazonSlotLayout.money, "money") end,
    bg_object = function(win) machine(win, ZamazonSlotLayout.object, "object") end,
    pay_rows = payRows,
    pay_hl = function(win, x, y) rect(win, x, y, 213, 39, ACCENT) end,
    head_halo = function() end,
    shade_m = function() end,
    shade_o = function() end,
    halo_m = function(win, x, y) rect(win, x, y, 190, 128, ACCENT) end,
    halo_o = function(win, x, y) rect(win, x, y, 156, 104, ACCENT) end,
    win_m = function(win) local L = ZamazonSlotLayout.money; border(win, L.rx - 4, L.ry + L.rh, L.cw * 3 + L.gap * 2 + 8, L.rh, ACCENT) end,
    win_o = function(win) local L = ZamazonSlotLayout.object; border(win, L.rx - 4, L.ry + L.rh, L.cw * 3 + L.gap * 2 + 8, L.rh, ACCENT) end,
    spin_m_on = function(win) face(win, 974, 362, 164, 124, GREEN) end,
    spin_m_off = function(win) face(win, 974, 362, 164, 124, OFF) end,
    spin_o_on = function(win) face(win, 966, 424, 168, 124, GREEN) end,
    spin_o_off = function(win) face(win, 966, 424, 168, 124, OFF) end,
    toggle_sel = function(win, x, y) rect(win, x, y, 92, 30, ACCENT) end,
    cat_on = function(win, x, y) face(win, x + 10, y + 10, 38, 38, ACCENT) end,
    cat_off = function(win, x, y) face(win, x + 10, y + 10, 38, 38, IDLE) end,
    row_on = function(win, x, y, a) rect(win, x + 12, y + 12, 246, 44, ACCENT, 0.6 * a) end,
    row_off = function(win, x, y, a) rect(win, x + 12, y + 12, 246, 44, { 0.12, 0.12, 0.13 }, a) end,
    star = function(win, x, y, a, _, w) win:pic(M.icon("TrophyGold"), x, y, w or 40, w or 40, a) end,
    thumb = function(win, x, y, a, _, w, h) rect(win, x, y, w or 7, h or 70, ACCENT, a) end,
    ap_dim = function(win) rect(win, 0, 0, ZamazonSlotLayout.W, ZamazonSlotLayout.H, { 0, 0, 0 }, 0.65) end,
    ap_auto = function(win, x, y, a) face(win, x + 16, y + 16, 140, 36, IDLE, a) end,
    ap_stop = function(win, x, y, a) face(win, x + 16, y + 16, 140, 36, RED, a) end,
    ap_sq = function(win, x, y) rect(win, x, y, 14, 14, WHITE) end,
    ap_again_ico = function() end,
    ap_card = function(win) panel(win, 330, 166, 540, 424) end,
    ap_card_end = function(win) panel(win, 360, 150, 480, 398) end,
    ap_tile_on = function(win, x, y) face(win, x + 12, y + 12, 84, 82, ACCENT) end,
    ap_tile_off = function(win, x, y) face(win, x + 12, y + 12, 84, 82, IDLE) end,
    ap_seg = function(win) box(win, 448, 400, 304, 44) end,
    ap_seg_sel = function(win, x, y) rect(win, x, y, 146, 34, ACCENT) end,
    ap_startbtn = function(win) face(win, 490, 500, 220, 52, GREEN) end,
    ap_ok = function(win) face(win, 392, 484, 190, 42, GREEN) end,
    ap_again = function(win) face(win, 618, 484, 190, 42, ACCENT) end,
    ap_again_off = function(win) face(win, 618, 484, 190, 42, OFF) end,
    ap_balrow = function(win) rect(win, 384, 359, 432, 38, { 0.1, 0.3, 0.12 }) end,
    ap_balrow_neg = function(win) rect(win, 384, 359, 432, 38, { 0.35, 0.1, 0.08 }) end,
}

local function autoBar(B)
    return function(win)
        box(win, B[1], B[2], B[3] - B[1], B[4] - B[2])
        rect(win, B[5], B[7] - 10, B[6] - B[5], 20, { 0.16, 0.16, 0.17 })
    end
end

local function slotImage(win, name, x, y, a, col, w, h)
    a = a or 1
    if SLOT_ART[name] then return SLOT_ART[name](win, x, y, a, col, w, h) end
    local sym, size = string.match(name, "^sym_(%w+)_(%d+)$")
    if sym then return symbol(win, sym, x, y, w or tonumber(size), a) end
    if string.find(name, "^ap_tri") then return write(win, ">", x + 6, y + 7, "c", 18, col, nil, a) end
    if string.find(name, "^pill_") then return rect(win, x, y, w, h, string.find(name, "on") and { 0.4, 0.25, 0.08 } or { 0.2, 0.2, 0.21 }, a) end
end

local function numberWidth(style, s, k)
    local w = 0
    for i = 1, #s do
        local g = ZamazonSlotLayout.num[style][string.byte(s, i)]
        if g then w = w + g[3] end
    end
    return w * k
end

local function installSlot()
    local LY = ZamazonSlotLayout
    SLOT_ART.ap_bar, SLOT_ART.ap_bar_o = autoBar(LY.auto.bar_m), autoBar(LY.auto.bar_o)
    local S = ZamazonSlotWindow
    S.img = slotImage
    S.lab = function(win, key, x, cy, align, col, maxW, a, k)
        -- there was a picture above this label; without it the label sits in the middle of its button
        if key == "Spin" then cy = win.mode == "object" and 486 or 424 end
        return write(win, labelText(key), x, cy, align, (LABEL_PX[key] or 17) * (k or 1), col, maxW, a)
    end
    S.labW = function(win, key)
        return textW(labelText(key), UIFont.Medium) * (LABEL_PX[key] or 17) / fontH(UIFont.Medium)
    end
    -- figures stay within the room the original digits took
    S.num = function(win, style, s, x, cy, align, col, k, a)
        k = k or 1
        return write(win, s, x, cy, align, (NUM_PX[style] or 20) * k, col, math.max(12, numberWidth(style, s, k)), a)
    end
    S.text = function(win, s, x, cy, align, k, col, maxW, a) return write(win, s, x, cy, align, 17 * k, col, maxW, a) end
    S.textW = function(_, s, k) return textW(s, UIFont.Medium) * 17 * k / fontH(UIFont.Medium) end
    S.apFill = function(win, name, x, y, w) if w > 0.5 then rect(win, x, y, w, 14, name == "ap_fill" and ACCENT or GREEN) end end
    -- "endless" has no digit of its own in the game's font
    S.drawInf = function(win, _, x, cy, col, k, align) return write(win, "--", x, cy, align, 24 * (k or 1), col) end

    enlarge(S, LY.W, LY.H)
end

--================================ car bonus ====================================--
local BONUS_ITEMS = { fuel = { "PetrolCan", "PetrolCan" }, parts = { "NormalTire1", "CarBattery1" } }

local function installBonus()
    local S, LY = ZamazonSlotBonus, ZamazonSlotLayout
    local P = LY.bonus.pad
    S.lab, S.text = ZamazonSlotWindow.lab, ZamazonSlotWindow.text
    S.img = function(win, name, x, y)
        if name == "bonus_bg" then
            local k = win.s
            K.frame(win, P * k, P * k, LY.bonus.w * k, LY.bonus.h * k, 0)
            box(win, P + 56, P + 20, 128, 128)
            face(win, P + LY.bonus.w - 32, P + 4, 28, 28, RED)
            write(win, "X", P + LY.bonus.w - 18, P + 18, "c", 18, WHITE)
        elseif string.find(name, "^bonus_choose") then
            face(win, x + 20, y + 20, 210, 48, name == "bonus_choose_on" and GREEN or OFF)
        else
            local key, state = string.match(name, "^bcard_(%a+)_(%a+)$")
            if not key then return end
            panel(win, x + 16, y + 16, 272, 176)
            if state == "on" then border(win, x + 16, y + 16, 272, 176, ACCENT) end
            for i, item in ipairs(BONUS_ITEMS[key]) do win:pic(M.icon(item), x + 72 + (i - 1) * 88, y + 34, 72, 72) end
        end
    end
    -- the subscription badge is the only small picture; the trophies stand for the levels everywhere
    S.pic = function(win, tex, x, y, w, h)
        local k = win.s
        if w < 60 then tex, w, h = M.icon(win.lvl == 2 and "TrophyGold" or "TrophySilver"), 26, 26 end
        if tex then win:drawTextureScaled(tex, x * k, y * k, w * k, h * k, 1, 1, 1, 1) end
    end
    enlarge(S, LY.bonus.w + 2 * P, LY.bonus.h + 2 * P, function(win) win.carIcon = M.icon("CarKey") end)
end

--================================ vending machine ==============================--
-- piece -> { width, height, kind of drawing, colour }
local PIECES = {
    buy_on = { 222, 60, "face", GREEN }, buy_off = { 222, 60, "face", OFF }, collect_on = { 222, 44, "face", GREEN },
    collect_off = { 222, 44, "face", OFF }, close = { 254, 44, "face", RED }, cancel = { 122, 44, "face", RED }, stop = { 80, 30, "face", RED },
    allbtn = { 86, 40, "face", IDLE }, back = { 264, 44, "face", IDLE }, key_up = { 68, 40, "face", IDLE }, key_down = { 68, 40, "face", ACCENT },
    qbtn = { 68, 40, "face", IDLE }, xbtn = { 28, 26, "face", RED }, artitle = { 254, 62, "box" },
    arled = { 100, 40, "box" }, pricebox = { 120, 26, "box" }, pricebox_edit = { 126, 32, "border", ACCENT }, sel = { 126, 155, "border", ACCENT },
    tag = { 86, 18, "rect", { 0.2, 0.2, 0.21 } }, sticker = { 38, 19, "rect", { 0.45, 0.28, 0.08 } }, floortag = { 52, 16, "rect", { 0.35, 0.22, 0.06 } },
    pill_sale = { 92, 24, "rect", { 0.15, 0.4, 0.18 } }, pill_nosale = { 92, 24, "rect", { 0.25, 0.25, 0.26 } },
    light_on = { 40, 40, "light", { 0.3, 0.9, 0.3 } }, light_off = { 40, 40, "light", { 0.5, 0.15, 0.1 } }, arpop = { 400, 200, "panel" },
    shadow = { 0, 0, "none" },
}
local PAINT = {
    face = function(win, x, y, p, a) face(win, x, y, p[1], p[2], p[4], a) end,
    rect = function(win, x, y, p, a) rect(win, x, y, p[1], p[2], p[4], a) end,
    border = function(win, x, y, p, a) border(win, x, y, p[1], p[2], p[4], a) end,
    box = function(win, x, y, p) box(win, x, y, p[1], p[2]) end,
    light = function(win, x, y, p) rect(win, x + 13, y + 6, 14, 14, p[4]) end,
    panel = function(win, x, y, p)
        rect(win, 0, 0, ZamazonVendLayout.W, ZamazonVendLayout.H, { 0, 0, 0 }, 0.6)
        panel(win, x, y, p[1], p[2])
        border(win, x, y, p[1], p[2], ACCENT)
    end,
    none = function() end,
}

local function plain(name) return (string.gsub(name, "_%u$", "")) end

local VEND_ART = {
    frame = function(win) window(win, ZamazonVendLayout.W, ZamazonVendLayout.H); box(win, 18, 12, 964, 70) end,
    glass = function(win) box(win, 22, 88, 686, 492) end,
    mpanel = function(win) panel(win, 22, 88, 686, 492) end,
    mright = function(win) panel(win, 716, 88, 262, 492) end,
    bpanel = function(win) panel(win, 716, 88, 262, 492); box(win, 734, 118, 226, 98) end,
    tray = function(win) box(win, 306, 598, 398, 44) end,
    tab_on = function(win, x, y) face(win, x + 1, y + 1, 120, 60, ACCENT) end,
    tab_off = function(win, x, y) face(win, x + 1, y + 1, 120, 60, IDLE) end,
    addrem = function(win) face(win, 26, 598, 264, 44, IDLE) end,
    pg_prev = function(win) face(win, 26, 598, 64, 44, IDLE); write(win, "<", 58, 620, "c", 26, WHITE) end,
    pg_next = function(win) face(win, 226, 598, 64, 44, IDLE); write(win, ">", 258, 620, "c", 26, WHITE) end,
    pg_screen = function(win) box(win, 102, 602, 112, 36) end,
    cap_track = function(win) box(win, 121, 550, 476, 16) end,
    hov_tab = function(win, x, y) rect(win, x + 1, y + 1, 120, 60, WHITE, 0.14) end,
    -- reflections and stripes were only decoration
    refl = function() end,
    stripes = function() end,
}

local function installVending()
    local W, LY = ZamazonVendWindow, ZamazonVendLayout
    W.img = function(win, name, x, y)
        local art = VEND_ART[plain(name)]
        if art then art(win, x, y) end
    end
    W.piece = function(win, name, x, y, a)
        name = plain(name)
        if name == "arpanels" then
            panel(win, x, y, 466, 488)
            panel(win, x + 482, y, 466, 488)
            return
        end
        local p = PIECES[name]
        if p then PAINT[p[3]](win, x, y, p, a or 1) end
    end
    W.glow = function(win, mask, x, y, base)
        local p = PIECES[plain(base or mask)]
        if p then rect(win, x, y, p[1], p[2], WHITE, 0.14) end
    end
    W.glowImg = function(win, mask, name)
        local p = LY.img[name]
        if p then rect(win, p[1] + 1, p[2] + 1, p[3] - 2, p[4] - 2, WHITE, 0.14) end
    end
    W.text = function(win, style, s, x, y, align, c, va, maxW, a)
        local size = tonumber(string.match(style, "%d+")) or 14
        local px = size * 1.15
        -- the hint under the shelves was written below the middle of its tray
        if align == "c" and LY.bottom and y == LY.bottom.trayTextY then y = 620 end
        return write(win, s, x, va == "a" and y + size / 2 or y, align, px, { c[1] / 255, c[2] / 255, c[3] / 255 }, maxW, a)
    end
    -- rows and lines were tinted per machine model; the capacity bar becomes the accent on all of them
    W.rect = function(win, x, y, w, h, c, a)
        local col = { c[1] / 255, c[2] / 255, c[3] / 255 }
        rect(win, x, y, w, h, win.col and c == win.col.capFill and ACCENT or neutral(col), a)
    end
    -- hovering an item shows the full name in the game's tooltip, so long names are cut here
    W.ledText = function(win, style, s, x, y, maxW, c) return win:text(style, s, x, y, "l", c, "a", maxW) end
    enlarge(W, LY.W, LY.H)
end

function M.installMachines()
    if ZamazonSlotWindow and ZamazonSlotLayout then installSlot() end
    if ZamazonSlotBonus and ZamazonSlotWindow then installBonus() end
    if ZamazonVendWindow and ZamazonVendLayout then installVending() end
end