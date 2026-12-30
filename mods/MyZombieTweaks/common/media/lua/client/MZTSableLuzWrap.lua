--[[
MZTSableLuzWrap - line breaks for the Chinese texts of Sable de Luz (Workshop 3854623190, mod id sableluz).

The mod breaks lines only at spaces, in its vision box, Force window, quest and archive windows, notices and dialogs.
Chinese has none, so a whole text became one line that ran out of the box. Here the lines are measured first and a
space is put at each break; the mod's own code then breaks there. Texts without CJK are not touched.

The quest window (SableLuz_MisionesVentana.lua) has fixed sizes made for the smallest font: with a larger one its title
ran into the line below it and the tabs, lists and buttons over each other. It grows with the font here.
So does the Force window (SableLuz_FuerzaPanel.lua), which is also wider, and the text over the power bar
(SableLuz_FuerzaBarra.lua) stands above the bar instead of behind it.
]]--

if isServer() then return end

-- text width in the mod's windows (its constants are file locals): 680 - 2 * 18 and 332 - 2 * 14
local VISION_W, PANEL_W = 644, 304

-- one piece per CJK character or run of other characters. Characters that cannot start a line stay with the
-- piece before them. A character is one unit in the game and several bytes in
-- the tests: 128..191 goes on. Escapes such as "\192" are no use here, the game reads them as broken UTF-8.
local function pieces(s)
    local closing = getText("IGUI_MZT_SLNoLineStart")
    local list, cjk = {}, false
    local i, n = 1, #s
    while i <= n do
        local c = string.sub(s, i, i)
        i = i + 1
        local wide = string.byte(c) >= 192
        while i <= n and wide do
            local more = string.sub(s, i, i)
            if string.byte(more) < 128 or string.byte(more) > 191 then break end
            c, i = c .. more, i + 1
        end
        local last = list[#list]
        cjk = cjk or wide
        if last and wide and string.find(closing, c, 1, true) then
            last.s, last.wide = last.s .. c, true
        elseif last and not wide and not last.wide and c ~= " " then
            last.s = last.s .. c
        else
            table.insert(list, { s = c, wide = wide })
        end
    end
    return list, cjk
end

local done = {}
local function breakLines(s, measure, width)
    if type(s) ~= "string" then return s end
    local full = measure(s)
    if full <= width then return s end
    local id = full .. ":" .. width .. ":" .. s
    if done[id] then return done[id] end
    local list, cjk = pieces(s)
    local out = s
    if cjk then
        local lines, line = {}, ""
        for _, piece in ipairs(list) do
            if line ~= "" and measure(line .. piece.s) > width then
                table.insert(lines, line)
                line = string.gsub(piece.s, "^ ", "")
            else
                line = line .. piece.s
            end
        end
        table.insert(lines, line)
        out = table.concat(lines, " ")
    end
    done[id] = out
    return out
end

local function inFont(font)
    local tm = getTextManager()
    return function(s) return tm:MeasureStringX(font, s) end
end

local function breakParagraphs(text, measure, width)
    text = string.gsub(tostring(text or ""), "\\n", "\n")
    return (string.gsub(text, "[^\n]+", function(line) return breakLines(line, measure, width) end))
end

-- the small font this window was drawn for is 19 px high
local WINDOW_FONT_H = 19
-- height of its foot (text and buttons)
local FOOT_H = 44
-- what the mod keeps free at the foot of a quest card for the reward line and the map button
local CARD_FOOT_H = 40

local function fitQuestWindow(V, archive, style)
    local tm = getTextManager()
    local open, w, h, col = V.abrir, V.W, V.H, V.COL
    -- how much more a button of the small font (its height + 10) needs than the foot has
    local function lift() return math.max(0, tm:getFontHeight(UIFont.Small) + 10 + 10 - FOOT_H) end
    V.abrir = function(...)
        local small = tm:getFontHeight(UIFont.Small)
        local k = math.max(1, small / WINDOW_FONT_H)
        V.W = math.floor(math.min(w * k, math.max(w, getCore():getScreenWidth() - 40)))
        V.H = math.floor(math.min(h * k, math.max(h, getCore():getScreenHeight() - 60)))
        V.COL = math.floor(col * V.W / w)
        local window = open(...)
        -- the buttons stay between the bottom line and the edge
        local foot = FOOT_H + lift()
        for _, name in ipairs({ "btnCerrar", "btnControles" }) do
            local b = window and window[name]
            if b then b:setY(window:getHeight() - foot + math.floor((foot - b:getHeight()) / 2) + 1) end
        end
        return window
    end

    -- the line under the title is at 74 px, whatever the font; the tabs hang from it
    local prerender = ISSLMisiones.prerender
    ISSLMisiones.prerender = function(self)
        local small = tm:getFontHeight(UIFont.Small)
        local down = math.max(0, math.max(14 + small + tm:getFontHeight(UIFont.Large), 22 + 2 * small) + 4 - 74)
        local line, tabs, frame, write, first = style.separador, archive.pestanas, style.marco, style.txt, true
        -- everything is laid out from the height, so a smaller one lifts the foot; the frame keeps the real one
        local up, height = lift(), self.height
        self.height = height - up
        style.marco = function(ui, x, y, width, tall, ...) return frame(ui, x, y, width, tall + up, ...) end
        style.separador = function(ui, x, y, ...)
            if first then first, y = false, y + down end
            return line(ui, x, y, ...)
        end
        -- the reward line starts at its height + 16 above the foot of the card
        local reward, lower = getText("IGUI_SL_Q_Recompensa"), math.max(0, small + 16 - CARD_FOOT_H)
        style.txt = function(ui, s, x, y, ...) return write(ui, s, x, s == reward and y + lower or y, ...) end
        archive.pestanas = function(ui, colors, section, y, ...) return tabs(ui, colors, section, y + down, ...) end
        local ok, err = pcall(prerender, self)
        style.separador, archive.pestanas, style.marco, style.txt = line, tabs, frame, write
        self.height = height
        if not ok then error(err) end
    end

    -- "show on map" stands in the foot of the card, 12 px from its edge: made to fit there
    local place = ISSLMisiones.botonMapa
    ISSLMisiones.botonMapa = function(self)
        place(self)
        local b, card = self.btnMapa, self.ficha
        if not (b and card) then return end
        local tall = math.min(tm:getFontHeight(UIFont.Small) + 10, CARD_FOOT_H - 2)
        b:setHeight(tall)
        b:setY(card.y + card.h - tall - math.min(12, CARD_FOOT_H - tall))
    end
end

-- the Force window is laid out for 640 x 770 at the smallest font. It keeps its own numbers: what it draws is scaled,
-- and it is told the font and the mouse in its own units.
local FORCE_W, FORCE_H, WIDER = 640, 770, 1.15

local function forceScale()
    local k = math.max(1, getTextManager():getFontHeight(UIFont.Small) / WINDOW_FONT_H)
    local core = getCore()
    return math.max(1, math.min(k * WIDER, (core:getScreenWidth() - 20) / FORCE_W)),
        math.max(1, math.min(k, (core:getScreenHeight() - 20) / FORCE_H))
end

local function round(v) return math.floor(v + 0.5) end

-- drawing and measuring of one window in its own units: a size of 1 stays at least 1
local function scaled(ui, kx, ky)
    local function size(v, k) return v == 0 and 0 or math.max(1, round(v * k)) end
    local out = {}
    for _, name in ipairs({ "drawText", "drawTextRight", "drawTextCentre" }) do
        local draw = ui[name]
        out[name] = function(self, text, x, y, ...) return draw(self, text, round(x * kx), round(y * ky), ...) end
    end
    for _, name in ipairs({ "drawRect", "drawRectBorder" }) do
        local draw = ui[name]
        out[name] = function(self, x, y, w, h, ...) return draw(self, round(x * kx), round(y * ky), size(w, kx), size(h, ky), ...) end
    end
    local texture, mouseX, mouseY, height = ui.drawTextureScaled, ui.getMouseX, ui.getMouseY, ui.getHeight
    -- icons and rings stay square, around the same middle
    out.drawTextureScaled = function(self, tex, x, y, w, h, ...)
        if w ~= h then return texture(self, tex, round(x * kx), round(y * ky), size(w, kx), size(h, ky), ...) end
        local side = size(w, ky)
        return texture(self, tex, round((x + w / 2) * kx - side / 2), round(y * ky), side, side, ...)
    end
    out.getMouseX = function(self) return mouseX(self) / kx end
    out.getMouseY = function(self) return mouseY(self) / ky end
    out.getHeight = function(self) return height(self) / ky end
    return out
end

local function scaledText(tm, kx, ky)
    return {
        getFontHeight = function(_, font) return tm:getFontHeight(font) / ky end,
        MeasureStringX = function(_, font, text) return tm:MeasureStringX(font, text) / kx end,
    }
end

local function fitForceWindow(panel)
    local render = panel.render
    panel.render = function(self)
        if not self.drawText or not self.getHeight then return render(self) end
        local kx, ky = forceScale()
        local own, old, real, tall = scaled(self, kx, ky), {}, getTextManager, self.alto
        local tm = scaledText(real(), kx, ky)
        for name, f in pairs(own) do old[name] = rawget(self, name) or false; self[name] = f end
        getTextManager = function() return tm end
        self.alto = nil
        local ok, err = pcall(render, self)
        getTextManager = real
        for name, f in pairs(old) do self[name] = f or nil end
        self.alto = self.alto and round(self.alto * ky) or tall
        for _, z in ipairs(self.zonas or {}) do z.x, z.y, z.w, z.h = z.x * kx, z.y * ky, z.w * kx, z.h * ky end
        if not ok then error(err) end
    end
    local prerender = panel.prerender
    if not prerender then return end
    -- the window keeps to the screen with the width it has now
    panel.prerender = function(self)
        prerender(self)
        local width = round(FORCE_W * forceScale())
        if self:getWidth() ~= width then self:setWidth(width) end
        local x = math.max(0, math.min(self:getX(), getCore():getScreenWidth() - width - (self.pos and 0 or 10)))
        if x ~= self:getX() then self:setX(x) end
    end
end

-- the text over the bar is drawn from 0 and the bar at 16, whatever the font
local BAR_Y = 16
local function liftBarText(bar)
    local draw = bar.dibujar
    bar.dibujar = function(self, ...)
        local text, own = self.drawTextCentre, rawget(self, "drawTextCentre")
        self.drawTextCentre = function(ui, s, x, y, r, g, b, a, font)
            return text(ui, s, x, y + math.min(0, BAR_Y - 1 - getTextManager():getFontHeight(font)), r, g, b, a, font)
        end
        local ok, err = pcall(draw, self, ...)
        self.drawTextCentre = own
        if not ok then error(err) end
    end
end

local function install()
    local S = SableLuz
    if type(S) ~= "table" or S.mztWrap then return end
    S.mztWrap = true

    local vision = S.Vision
    if vision and vision.mostrar then
        local show = vision.mostrar
        vision.mostrar = function(text, ...)
            local broken = breakLines(text, inFont(UIFont.Medium), VISION_W)
            -- the time on screen follows the length; Chinese says the same in a third of the characters
            if broken ~= text then broken = broken .. string.rep(" ", #text * 2) end
            return show(broken, ...)
        end
    end

    local panel = S.FuerzaPanel
    if panel and panel.render then
        local render = panel.render
        panel.render = function(self)
            local real = getText
            getText = function(key, ...)
                local text = real(key, ...)
                if string.find(key, "^IGUI_SL_Desc") or string.find(key, "^IGUI_SL_AtqDesc_")
                    or string.find(key, "^IGUI_SL_Atq.*Aviso$") or key == "IGUI_SL_PanelGrow" then
                    return breakLines(text, inFont(UIFont.Small), PANEL_W)
                end
                return text
            end
            local ok, err = pcall(render, self)
            getText = real
            if not ok then error(err) end
        end
        fitForceWindow(panel)
    end
    local found, bar = pcall(require, "SableLuz_FuerzaBarra")
    if found and type(bar) == "table" and bar.dibujar then liftBarText(bar) end

    local style, quests, note = S.Estilo, S.Misiones, S.MisionNota
    if style and style.partir then
        local split = style.partir
        style.partir = function(text, font, width) return split(breakParagraphs(text, inFont(font), width), font, width) end
    end
    if quests and quests.partir then
        local split = quests.partir
        quests.partir = function(text, font, width) return split(breakParagraphs(text, inFont(font), width), font, width) end
    end
    if note and note.envolver then
        local split = note.envolver
        note.envolver = function(text, width, measure) return split(breakParagraphs(text, measure, width), width, measure) end
    end

    local window, archive = S.MisionesVentana, S.DiarioVentana
    if window and window.abrir and archive and archive.pestanas and style and style.separador and style.marco and style.txt and ISSLMisiones then
        fitQuestWindow(window, archive, style)
    end
end

Events.OnGameStart.Add(install)
