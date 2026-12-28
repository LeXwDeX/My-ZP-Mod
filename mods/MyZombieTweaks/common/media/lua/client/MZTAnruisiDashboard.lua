--[[
MZTAnruisiDashboard - new layout for the helicopter dashboard of AnruisiTown (Workshop 3659676359).

AnruisFlight/HUD.lua draws at fixed pixels in a 660 x 158 box made for a 14 px font, so at bigger font sizes
labels, values and buttons run into each other. Here everything is placed from the measured fonts and texts.

Visibility, the values (self.data), the buttons' actions and their colours stay with the author's update()
and handlers, reached through the instance (see MZTPanelRestyle). The author keeps the scanned zombies in a file
local, so the small map scans on its own, with the same range, interval and limit of dots.
Texts are the author's; no Chinese in this file.
]]--

if isServer() then return end

require "ISUI/ISPanel"
require "MZTZamazonShop"
require "MZTPanelRestyle"

local floor, max, min = math.floor, math.max, math.min
local BOTTOM = 30                                     -- distance to the bottom of the screen, as before
local SCAN_RANGE, SCAN_MS, MAX_DOTS = 100, 500, 60    -- as in the author's file
local TAKEOFF_S = 3                                   -- Flight.lua: state.spaceHold >= 3.0
local GREEN, AMBER, RED, BLUE = { 0.40, 0.85, 0.45 }, { 0.95, 0.75, 0.30 }, { 0.95, 0.42, 0.30 }, { 0.45, 0.80, 1 }

local function T(key, fallback)
    local s = getTextOrNull("IGUI_AnruisHUD_" .. key)
    return s and s ~= "" and s or fallback
end

local function contacts(n)
    if n <= 0 then return T("CONTACT_NONE", "Contacts: none") end
    return T("CONTACT", "Contacts") .. ": " .. n .. T("CONTACT_UNIT", "")
end
local function mode(strafe, slide)
    return T("MODE", "Mode") .. ": " .. (slide and T("MODE_SLIDE", "Slide") or strafe and T("MODE_STRAFE", "Strafe") or T("MODE_NORMAL", "Normal"))
end
local function altitude(high) return high and T("HIGHALT", "High altitude") or T("NORMALALT", "Normal altitude") end

local BUTTONS = {
    { "btnStart", "START", "Start", "onStart" },
    { "btnLock", "LOCK", "Lock", "onLock" },
    { "btnAC", "AC", "A/C", "onAC" },
    { "btnLight", "LIGHT", "Light", "onLight" },
    { "btnAuto", "AUTOPILOT", "Autopilot", "onAutopilot" },     -- the author's update() hides it where there is none
    { "btnHide", nil, nil, "onHideHud" },                       -- the author's button brings the window back
}

local function buttonText(b) return b[2] and T(b[2], b[3]) or getText("IGUI_MZT_HeliDash_Hide") end

local function measure(K, sw, sh)
    local fh, big = K.fontH(), UIFont.Medium
    local bh, pad, gap, tight = K.fontH(big), floor(fh * 0.5), floor(fh * 0.9), floor(fh * 0.35)
    local L = { fh = fh, big = big, pad = pad, sw = sw, sh = sh }

    -- read-outs on top: label, value (room for the widest number), and the state on the right
    L.readY, L.readH = pad, max(fh, bh)
    local x = pad
    local function readout(key, fallback, widest)
        local r = { label = T(key, fallback), x = x }
        r.valueX = x + K.textW(r.label) + tight
        x = r.valueX + K.textW(widest, big) + gap
        return r
    end
    L.speed, L.alt, L.hdg = readout("SPD", "SPD", "888 km/h"), readout("ALT", "ALT", "888.8 m"), readout("HDG", "HDG", "888")
    local stateW = max(K.textW(T("FLIGHT", "FLIGHT"), big), K.textW(T("GROUND", "GROUND"), big))
    local topW = x + stateW - pad

    -- four bars and, beside them, three lines of text
    L.bars = { T("ROTOR", "ROTOR"), T("FUEL", "FUEL"), T("ENGINE", "ENGINE"), T("TAKEOFF", "TAKEOFF") }
    local labelW = 0
    for _, s in ipairs(L.bars) do labelW = max(labelW, K.textW(s)) end
    local valueW = max(K.textW("100%"), K.textW("3.0/3.0s"))
    local infoW = 0
    for _, s in ipairs({ contacts(0), contacts(MAX_DOTS), mode(true), mode(false), mode(false, true), altitude(true), altitude(false) }) do
        infoW = max(infoW, K.textW(s))
    end

    -- buttons: equal width; the help button closes the row
    L.btnH = floor(fh * 1.4)
    local btnW = 0
    for _, b in ipairs(BUTTONS) do btnW = max(btnW, K.textW(buttonText(b)) + fh) end
    L.btnW, L.btnGap = btnW, tight
    local buttonsW = #BUTTONS * (btnW + tight) + L.btnH

    L.rowH = floor(fh * 1.15)
    L.rowsY = L.readY + L.readH + floor(fh * 0.4)
    L.btnY = L.rowsY + 4 * L.rowH + floor(fh * 0.35)
    L.h = L.btnY + L.btnH + pad
    L.map = L.h - pad * 2

    local fixed = labelW + tight + tight + valueW + gap + infoW
    local wide = max(topW, buttonsW, fixed + fh * 7)
    -- a narrow screen takes the width from the bars
    wide = max(min(wide, floor(sw * 0.98) - L.map - pad * 2 - gap), topW, buttonsW, fixed + fh * 2)
    L.barX, L.barW = pad + labelW + tight, wide - fixed
    L.valueX = L.barX + L.barW + tight
    L.infoX = L.valueX + valueW + gap
    L.right = pad + wide
    L.mapX = L.right + gap
    L.w = L.mapX + L.map + pad
    return L
end

local function drawButton(self)
    local K = MZTShop.kit
    local c = self:isMouseOver() and self.backgroundColorMouseOver or self.backgroundColor
    K.face(self, 0, 0, self.width, self.height, min(1, c.r), min(1, c.g), min(1, c.b))
    self:drawTextCentre(self.label, self.width / 2, floor((self.height - K.fontH()) / 2), 0.95, 0.95, 0.95, 1, UIFont.Small)
end

local function createChildren(self)
    local K, L = MZTShop.kit, self.mztDash
    local x = L.pad
    for _, b in ipairs(BUTTONS) do
        local button = K.newButton(self, x, L.btnY, L.btnW, L.btnH, buttonText(b), self[b[4]])
        button.render = drawButton
        self[b[1]] = button
        x = x + L.btnW + L.btnGap
    end
    local help = K.newButton(self, L.right - L.btnH, L.btnY, L.btnH, L.btnH, "?", function() end)
    local lines = { T("HELP_TITLE", "Controls") }
    for i = 1, 7 do
        local s = T("HELP_" .. i)
        if s then table.insert(lines, s) end
    end
    help:setTooltip(table.concat(lines, "\n"))
    self.mztHelp = help
end

-- offsets of the zombies around the player, twice a second
local function scan(self)
    local now = getTimestampMs()
    if self.mztScanned and now - self.mztScanned < SCAN_MS then return self.mztDots end
    self.mztScanned, self.mztDots = now, {}
    local player, cell = getPlayer(), getCell()
    local list = cell and cell:getZombieList()
    if not player or not list then return self.mztDots end
    local px, py = player:getX(), player:getY()
    for i = 0, list:size() - 1 do
        if #self.mztDots >= MAX_DOTS then break end
        local z = list:get(i)
        if z then
            local dx, dy = z:getX() - px, z:getY() - py
            if dx * dx + dy * dy <= SCAN_RANGE * SCAN_RANGE then table.insert(self.mztDots, { dx, dy }) end
        end
    end
    return self.mztDots
end

local NOTHING = {}

local function prerender(self)
    local K, L, d = MZTShop.kit, self.mztDash, self.data or NOTHING
    local COLOR, FILL, fh = K.COLOR, K.FILL, L.fh
    local function put(s, x, y, c, font) self:drawText(s, x, y, c[1], c[2], c[3], 1, font or UIFont.Small) end

    K.frame(self, 0, 0, self.width, self.height, 0, 0.92)

    local smallY, bigY = L.readY + floor((L.readH - fh) / 2), L.readY + floor((L.readH - K.fontH(L.big)) / 2)
    local function readout(r, value)
        put(r.label, r.x, smallY, COLOR.dim)
        put(value, r.valueX, bigY, COLOR.white, L.big)
    end
    readout(L.speed, floor(d.speed or 0) .. " km/h")
    readout(L.alt, string.format("%.1f m", d.alt or 0))
    readout(L.hdg, string.format("%03d", floor(d.hdg or 0)))
    local flying = (d.rotor or 0) > 0.05
    local state = flying and T("FLIGHT", "FLIGHT") or T("GROUND", "GROUND")
    put(state, L.right - K.textW(state, L.big), bigY, flying and GREEN or AMBER, L.big)

    local barH = floor(fh * 0.5)
    local function bar(row, ratio, color, value)
        local y = L.rowsY + (row - 1) * L.rowH
        local textY, barY = y + floor((L.rowH - fh) / 2), y + floor((L.rowH - barH) / 2)
        put(L.bars[row], L.pad, textY, COLOR.dim)
        self:drawRect(L.barX, barY, L.barW, barH, 1, FILL.header, FILL.header, FILL.header)
        local fill = floor(L.barW * max(0, min(1, ratio)))
        if fill > 0 then self:drawRect(L.barX, barY, fill, barH, 0.95, color[1], color[2], color[3]) end
        put(value, L.valueX, textY, COLOR.white)
    end
    local rotor, fuel, engine, hold = d.rotor or 0, d.fuel or 0, d.engine or 0, d.hold or 0
    bar(1, rotor, GREEN, floor(rotor * 100) .. "%")
    bar(2, fuel / 100, fuel < 25 and RED or AMBER, floor(fuel) .. "%")
    bar(3, engine / 100, engine < 30 and RED or engine < 60 and AMBER or GREEN, floor(engine) .. "%")
    if d.armed then
        local y = L.rowsY + 3 * L.rowH + floor((L.rowH - fh) / 2)
        put(L.bars[4], L.pad, y, COLOR.dim)
        put(T("AIRBORNE", "AIRBORNE"), L.barX, y, GREEN)
    else
        bar(4, hold / TAKEOFF_S, AMBER, string.format("%.1f/%.1fs", min(hold, TAKEOFF_S), TAKEOFF_S))
    end

    local dots = scan(self)
    local strafe = isKeyDown(Keyboard.KEY_LSHIFT) or isKeyDown(Keyboard.KEY_RSHIFT)
    local infoY = L.rowsY + floor((L.rowH - fh) / 2)
    put(contacts(#dots), L.infoX, infoY, #dots > 20 and RED or COLOR.white)
    put(mode(strafe, d.slide), L.infoX, infoY + L.rowH, (strafe or d.slide) and BLUE or COLOR.white)
    put(altitude(d.high), L.infoX, infoY + L.rowH * 2, d.high and BLUE or COLOR.white)

    K.slot(self, L.mapX, L.pad, L.map, L.map)
    local cx, cy, dot = L.mapX + L.map / 2, L.pad + L.map / 2, max(3, floor(fh / 7))
    local scale = (L.map / 2 - dot) / SCAN_RANGE
    for _, z in ipairs(dots) do
        self:drawRect(floor(cx + z[1] * scale - dot / 2), floor(cy + z[2] * scale - dot / 2), dot, dot, 0.95, RED[1], RED[2], RED[3])
    end
    self:drawRect(floor(cx - dot), floor(cy - dot), dot * 2, dot * 2, 1, 0.95, 0.95, 0.95)
end

local function restyle(panel)
    local core = getCore()
    local sw, sh = core:getScreenWidth(), core:getScreenHeight()
    local L = measure(MZTShop.kit, sw, sh)
    panel:setWidth(L.w)
    panel:setHeight(L.h)
    panel:setX(max(0, floor((sw - L.w) / 2)))
    panel:setY(max(0, sh - L.h - BOTTOM))
    panel.mztDash, panel.createChildren, panel.prerender = L, createChildren, prerender
end

MZTPanelRestyle.register("AnruisHUD", restyle)
