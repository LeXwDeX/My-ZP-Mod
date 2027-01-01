--[[
MZTAnruisiFlightGuide - new layout for the flight guide of AnruisiTown (Workshop 3659676359), the window
shown when the player gets into the pilot seat of the helicopter.

AnruisFlight/FirstFlightGuide.lua draws in a fixed 580 x 440 box with 20 px between lines. With a bigger
font size (Small is about 28 px high on a 4K screen) the lines run into each other and leave the box. Here the
window is measured from the fonts and the texts, and the numbered sentences become a table: action, keys, note.

The author's code decides when to open the window and pauses single player; its class is a file local, so the
instance is changed as it is added to the screen. Its onOK reads self.neverBox and is the handler of the button.
If the measuring fails, the author's window is shown.

The author opens a new window whenever its marks in the player's mod data or its seat check are reset, which in
multiplayer happens again and again: the windows pile up. So it is let through once per game session, and
"don't show again" is also kept in a file on this computer (Zomboid/Lua), which no server copy overwrites.
Drawn with the shop's NeatUI kit. Texts are in Translate/<CN|CH|EN>/IG_UI.json; no Chinese in this file.
]]--

if isServer() then return end

require "ISUI/ISPanel"
require "ISUI/ISTickBox"
require "MZTZamazonShop"
require "MZTPanelRestyle"

local floor, max, min = math.floor, math.max, math.min

-- keys: names starting with "Key" are translated; "+" is drawn without a cap
local CONTROLS = {
    { "Takeoff", { "KeySpace" }, hot = true },
    { "Climb", { "KeySpace" } },
    { "Descend", { "Ctrl" } },
    { "Move", { "W", "S" } },
    { "Turn", { "A", "D" } },
    { "Strafe", { "Shift", "+", "W", "A", "S", "D" } },
    { "High", { "Tab" } },
    { "Auto" },
    { "Sling" },
}
local GAUGES = { { "Rotor" }, { "Fuel" }, { "Engine" }, { "Charge" } }

local function T(key) return getText("IGUI_MZT_HeliGuide_" .. key) end
local function upstream(key) return getText("IGUI_AnruisGuide_" .. key) end

-- every position of the window; air = free space in a row as a share of the font height
local function measure(K, sw, air)
    local fh, headFont = K.fontH(), UIFont.Medium
    local pad, gap = fh, floor(fh * 0.8)
    local capH, capGap = fh + 2 * max(2, floor(fh * 0.08)), floor(fh * 0.25)
    local L = { fh = fh, pad = pad, capH = capH, headFont = headFont, rows = {}, sections = {} }

    local nameW, keysW, noteW = 0, 0, 0
    local function read(defs, prefix)
        local out = {}
        for i, def in ipairs(defs) do
            local row = { name = T(prefix .. def[1]), note = T(prefix .. def[1] .. "Note"), caps = {}, hot = def.hot }
            local x = 0
            for n, key in ipairs(def[2] or {}) do
                local label = string.find(key, "^Key") and T(key) or key
                local w = K.textW(label) + (key == "+" and 0 or floor(fh * 0.7))
                if key ~= "+" then w = max(w, capH) end
                row.caps[n] = { x = x, w = w, label = label, plain = key == "+" }
                x = x + w + capGap
            end
            nameW, noteW = max(nameW, K.textW(row.name)), max(noteW, K.textW(row.note))
            keysW = max(keysW, x - capGap)
            out[i] = row
        end
        return out
    end
    local controls, gauges = read(CONTROLS, "Do"), read(GAUGES, "Gauge")

    -- footer: tick box on the left, button on the right
    L.title, L.ok, L.never = upstream("Title"), upstream("OK"), upstream("Never")
    L.btnW, L.btnH = max(floor(fh * 6), K.textW(L.ok) + fh * 2), floor(fh * 1.6)
    local footW = fh + 10 + K.textW(L.never) + gap + L.btnW

    L.keysX = pad + nameW + gap
    L.noteX = L.keysX + keysW + gap
    local want = max(L.noteX + noteW + pad, footW + pad * 2, K.textW(L.title, headFont) + pad * 2)
    L.w = floor(min(want, sw * 0.95))
    -- gauges have no keys: their note starts where the keys do
    local function place(rows, y)
        for _, row in ipairs(rows) do
            local x = #row.caps > 0 and L.noteX or L.keysX
            row.noteX, row.lines = x, K.wrap(row.note, max(L.w - pad - x, fh * 4), 6)
            row.y, row.h = y, max(capH, #row.lines * fh) + floor(fh * air)
            y = y + row.h
            table.insert(L.rows, row)
        end
        return y
    end
    local function section(key, y)
        table.insert(L.sections, { label = T(key), y = y })
        return y + fh + floor(fh * air)
    end

    L.headH = K.fontH(headFont) + 2 * floor(fh * 0.35)
    local y = section("Controls", L.headH + floor(fh * 0.6))
    y = section("Gauges", place(controls, y) + floor(fh * air))
    y = place(gauges, y) + floor(fh * air)
    local inset = floor(fh * 0.5)
    L.warn = { y = y, inset = inset, lines = K.wrap(upstream("Warn"), L.w - pad * 2 - inset * 2, 4) }
    L.warn.h = #L.warn.lines * fh + inset
    L.footY = y + L.warn.h + floor(fh * 0.6)
    L.h = L.footY + L.btnH + floor(fh * 0.6)
    return L
end

local function layout(K, sw, sh)
    local L
    for _, air in ipairs({ 0.45, 0.25, 0.1, 0 }) do
        L = measure(K, sw, air)
        if L.h <= sh * 0.95 then break end
    end
    return L
end

local function createChildren(self)
    local K, L = MZTShop.kit, self.mztGuide
    local box = ISTickBox:new(L.pad, L.footY + floor((L.btnH - L.fh) / 2), L.fh, L.fh, "", self, function() end)
    box:initialise()
    box:addOption(L.never)
    box:setWidthToFit()
    self:addChild(box)
    self.neverBox = box
    self.okBtn = K.newButton(self, L.w - L.pad - L.btnW, L.footY, L.btnW, L.btnH, L.ok, self.onOK)
    self.okBtn.accent = true
end

local function prerender(self)
    local K, L = MZTShop.kit, self.mztGuide
    local COLOR, FILL, fh, pad = K.COLOR, K.FILL, L.fh, L.pad
    local function put(s, x, y, c, font) self:drawText(s, x, y, c[1], c[2], c[3], 1, font or UIFont.Small) end

    K.frame(self, 0, 0, self.width, self.height, L.headH)
    put(L.title, pad, floor((L.headH - K.fontH(L.headFont)) / 2), COLOR.white, L.headFont)
    for _, s in ipairs(L.sections) do
        put(s.label, pad, s.y, COLOR.orange)
        local x = pad + K.textW(s.label) + floor(fh * 0.5)
        self:drawRect(x, s.y + floor(fh / 2), L.w - pad - x, 1, 1, FILL.line[1], FILL.line[2], FILL.line[3])
    end
    for _, row in ipairs(L.rows) do
        local mid = row.y + row.h / 2
        put(row.name, pad, floor(mid - fh / 2), COLOR.white)
        for _, cap in ipairs(row.caps) do
            local x = L.keysX + cap.x
            if not cap.plain then
                K.card(self, x, floor(mid - L.capH / 2), cap.w, L.capH, FILL.inner, row.hot and FILL.lineSelected or FILL.lineHover)
            end
            self:drawTextCentre(cap.label, x + cap.w / 2, floor(mid - fh / 2), 0.92, 0.92, 0.92, 1, UIFont.Small)
        end
        for i, line in ipairs(row.lines) do
            put(line, row.noteX, floor(mid - #row.lines * fh / 2) + (i - 1) * fh, row.hot and COLOR.orange or COLOR.dim)
        end
    end
    K.card(self, pad, L.warn.y, L.w - pad * 2, L.warn.h, FILL.inner, FILL.stop)
    for i, line in ipairs(L.warn.lines) do
        put(line, pad + L.warn.inset, L.warn.y + floor(L.warn.inset / 2) + (i - 1) * fh, COLOR.red)
    end
end

local function relayout(panel)
    local core = getCore()
    local sw, sh = core:getScreenWidth(), core:getScreenHeight()
    local L = layout(MZTShop.kit, sw, sh)
    panel:setWidth(L.w)
    panel:setHeight(L.h)
    panel:setX(max(0, floor((sw - L.w) / 2)))
    panel:setY(max(0, floor((sh - L.h) / 2)))
    panel.mztGuide, panel.createChildren, panel.prerender = L, createChildren, prerender
end

local NEVER_FILE = "MZT_HeliGuide_never.txt"
local shown = false

local function neverAgain()
    local reader = getFileReader(NEVER_FILE, false)
    if not reader then return false end
    local line = reader:readLine()
    reader:close()
    return line == "never"
end

local function remember()
    local writer = getFileWriter(NEVER_FILE, true, false)
    if not writer then return end
    writer:write("never")
    writer:close()
end

-- false = keep this window off the screen
local function restyle(panel)
    if shown or neverAgain() then
        -- the author pauses single player before it adds the window
        if panel.resumeSpeed and getGameSpeed() == 0 then setGameSpeed(1) end
        return false
    end
    shown = true
    local theirs = panel.onOK
    panel.onOK = function(self, ...)
        if self.neverBox and self.neverBox:isSelected(1) then pcall(remember) end
        return theirs(self, ...)
    end
    -- if our layout fails, the author's button is bound to the class: point it at the one above
    local make = panel.createChildren
    panel.createChildren = function(self)
        make(self)
        if self.okBtn then self.okBtn.onclick = self.onOK end
    end
    relayout(panel)
end

MZTPanelRestyle.register("AnruisFlightGuide", restyle)
