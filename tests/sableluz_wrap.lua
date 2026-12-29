-- MZTSableLuzWrap: every Chinese text of the lightsaber mod fits its box at the largest font, nothing is lost,
-- the descriptions keep to the lines the window shows, and getText is put back even after an error.
local function check(ok, msg) if not ok then error("ASSERTION FAILED: " .. msg, 2) end end
local ROOT = "mods/MyZombieTweaks/common/media/lua/"
local TR = {}
for line in io.lines(ROOT .. "shared/Translate/CN/IG_UI.json") do
    local k, v = line:match('^%s*"(IGUI_[^"]+)": "(.*)",?%s*$')
    if k then TR[k] = v end
end
local wide
UIFont = { Small = "S", Medium = "M", Large = "L" }
local function measure(font, s)
    local w = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b >= 0xE0 then w = w + wide[font] elseif b < 0x80 then w = w + wide[font] * 0.55 end
    end
    return w
end
function getTextManager() return { MeasureStringX = function(_, f, s) return measure(f, s) end, getFontHeight = function(_, f) return wide[f] end } end
function getCore() return { getScreenWidth = function() return 3840 end, getScreenHeight = function() return 2019 end } end
local function realGetText(k) return TR[k] or k end
getText = realGetText
function isServer() return false end
local start = {}
Events = { OnGameStart = { Add = function(f) start[#start + 1] = f end } }

-- the mod's own line breaker, same in both windows
local function partir(texto, font, ancho)
    local lineas, actual = {}, ""
    for palabra in string.gmatch(texto, "%S+") do
        local prueba = (actual == "") and palabra or (actual .. " " .. palabra)
        if actual ~= "" and measure(font, prueba) > ancho then table.insert(lineas, actual); actual = palabra
        else actual = prueba end
    end
    if actual ~= "" then table.insert(lineas, actual) end
    return lineas
end
local closing = TR.IGUI_MZT_SLNoLineStart
check(closing and #closing > 10, "IGUI_MZT_SLNoLineStart missing")
local function fits(key, lines, font, width, maxLines)
    for i, l in ipairs(lines) do
        check(measure(font, l) <= width, key .. " too wide: " .. l)
        check(i == 1 or not closing:find(l:match("^[%z\1-\127\194-\244][\128-\191]*"), 1, true), key .. " starts with punctuation: " .. l)
    end
    check(#lines <= maxLines, key .. " has " .. #lines .. " lines")
    check((table.concat(lines):gsub(" ", "")) == (TR[key]:gsub(" ", "")), key .. " text changed")
end

local vision, panel = 0, 0
for _, size in ipairs({ { S = 13, M = 20, L = 24 }, { S = 18, M = 23, L = 28 }, { S = 23, M = 27, L = 33 }, { S = 26, M = 31, L = 38 } }) do
    wide = size
    local shown, fail
    SableLuz = { Vision = { mostrar = function(t, tier, xp, o) shown = { t, tier, xp, o } end }, FuerzaPanel = {} }
    local key
    function SableLuz.FuerzaPanel.render()
        if fail then error("boom") end
        shown = { getText(key), getText("IGUI_SL_Locked") }
    end
    start = {}
    dofile(ROOT .. "client/MZTSableLuzWrap.lua")
    start[1](); start[1]()
    for k, v in pairs(TR) do
        if k:find("^IGUI_SL_EcoV_") or k:find("^IGUI_SL_CrystalV_") then
            SableLuz.Vision.mostrar(v, 1, 7, "o")
            check(shown[2] == 1 and shown[3] == 7 and shown[4] == "o", "arguments lost")
            fits(k, partir(shown[1], "M", 644), "M", 644, 4)
            vision = vision + 1
        elseif k:find("^IGUI_SL_Desc") or k:find("^IGUI_SL_AtqDesc_") or k:find("^IGUI_SL_Atq.*Aviso$") then
            key = k
            SableLuz.FuerzaPanel.render({})
            check(shown[2] == TR.IGUI_SL_Locked, "other texts are not touched")
            fits(k, partir(shown[1], "S", 304), "S", 304, k:find("Aviso$") and 5 or k:find("AtqDesc") and 4 or 2)
            panel = panel + 1
        end
    end
    SableLuz.Vision.mostrar("Someone was here.", 0, 0)
    check(shown[1] == "Someone was here.", "English is left alone")
    fail = true
    check(not pcall(SableLuz.FuerzaPanel.render, {}), "the error is passed on")
    check(getText == realGetText, "getText is put back")
end
check(vision >= 4 * 108 and panel >= 4 * 22, "texts checked: " .. vision .. " " .. panel)

-- the windows of the quests and the archive: the shared breakers, and the size of the window
local function paragraphs(text, font, width)
    local out = {}
    for p in (text .. "\n"):gmatch("(.-)\n") do
        local l = partir(p, font, width)
        if #l == 0 then l = { "" } end
        for _, s in ipairs(l) do out[#out + 1] = s end
    end
    return out
end
wide = { S = 26, M = 31, L = 38 }
local drawn, buttons
local function button(h) return { h = h, getHeight = function(b) return b.h end, setHeight = function(b, v) b.h = v end, setY = function(b, y) b.y = y end } end
SableLuz = {
    Estilo = { partir = paragraphs, marco = function(_, _, _, _, h) drawn[#drawn + 1] = "frame " .. h end, txt = function(_, s, _, y) if s == TR.IGUI_SL_Q_Recompensa then drawn.reward = y end end, separador = function(_, _, y) drawn[#drawn + 1] = "line " .. y end },
    Misiones = { partir = partir },
    MisionNota = { envolver = function(t, w, m) return paragraphs(t, "S", w) end },
    DiarioVentana = { pestanas = function(ui, _, _, y) drawn[#drawn + 1] = "tabs " .. y; SableLuz.Estilo.separador(ui, 0, y + 40); return y end },
    MisionesVentana = { W = 860, H = 620, COL = 272 },
}
local V = SableLuz.MisionesVentana
V.abrir = function() buttons = { btnCerrar = button(36), getHeight = function() return V.H end }; return buttons end
ISSLMisiones = { prerender = function(self)
    SableLuz.Estilo.marco(self, 0, 0, V.W, self.height)
    SableLuz.Estilo.separador(self, 0, 74); SableLuz.DiarioVentana.pestanas(self, nil, nil, 84); SableLuz.Estilo.separador(self, 0, self.height - 44)
    if self.fail then error("boom") end
    self.ficha = { x = 0, y = 100, w = 500, h = 400 }
    SableLuz.Estilo.txt(self, getText("IGUI_SL_Q_Recompensa"), 0, 500 - 12 - wide.S - 4)
end, botonMapa = function(self) self.btnMapa:setY(500 - 12 - self.btnMapa.h) end }
start = {}
dofile(ROOT .. "client/MZTSableLuzWrap.lua"); start[1]()
local long = 0
for k, v in pairs(TR) do
    if k:find("^IGUI_SL_") and not v:find("[<\\]") then
        for _, l in ipairs(SableLuz.Estilo.partir(v, "M", 420)) do check(measure("M", l) <= 420, k .. " too wide: " .. l) end
        for _, l in ipairs(SableLuz.Misiones.partir(v, "S", 304)) do check(measure("S", l) <= 304, k .. " too wide: " .. l) end
        for _, l in ipairs(SableLuz.MisionNota.envolver(v, 460, function(s) return measure("S", s) end)) do check(measure("S", l) <= 460, k .. " too wide: " .. l) end
        long = long + 1
    end
end
check(long > 3000, "texts checked: " .. long)
check(#SableLuz.Estilo.partir("a\n\nb", "M", 420) == 3, "paragraphs are kept")
drawn = {}
V.abrir(); V.abrir()
check(V.W == 1176 and V.H == 848 and V.COL == 371, "the window grows once: " .. V.W .. " " .. V.H .. " " .. V.COL)
check(buttons.btnCerrar.y >= V.H - 42 and buttons.btnCerrar.y + 36 <= V.H, "the buttons stay under the line")
local quests = { height = V.H }
ISSLMisiones.prerender(quests)
check(table.concat(drawn, ",") == "frame 848,line 82,tabs 92,line 132,line 802" and quests.height == V.H, "title, line and tabs apart: " .. table.concat(drawn, ","))
check(not pcall(ISSLMisiones.prerender, { fail = true, height = V.H }), "the error is passed on")
-- the largest font: twice the size, and a taller foot
wide = { S = 38, M = 45, L = 50 }; drawn = {}
V.abrir(); quests.height = V.H; ISSLMisiones.prerender(quests)
check(V.W == 1720 and V.H == 1240 and V.COL == 544, "twice the size: " .. V.W .. " " .. V.H .. " " .. V.COL)
check(drawn[#drawn] == "line 1182" and drawn[1] == "frame 1240", "the foot is lifted: " .. table.concat(drawn, ","))
-- the reward line and the map button stay in the 40 px that the text of the card leaves free
for _, s in ipairs({ 19, 26, 33, 38 }) do
    wide = { S = s, M = s + 7, L = s + 12 }; quests.btnMapa = button(s + 10); quests.height = V.H
    ISSLMisiones.prerender(quests); ISSLMisiones.botonMapa(quests)
    local b = quests.btnMapa
    check(b.y >= 460 and b.y + b.h <= 498 and b.h >= s, "map button at " .. s .. ": " .. b.y .. " " .. b.h)
    check(drawn.reward >= 460 and drawn.reward + s <= 500, "reward at " .. s .. ": " .. drawn.reward)
end
wide = { S = 26, M = 31, L = 38 }; V.abrir()
drawn = {}; SableLuz.Estilo.separador({}, 0, 5); check(drawn[1] == "line 5", "the line drawing is put back")
-- what stands next to the buttons at the foot and on one row fits
for _, k in ipairs({ "IGUI_SL_Q_Pie", "IGUI_SL_Ar_Pie" }) do check(measure("S", TR[k]) <= V.W - 32 - 8 - 2 * math.max(96, measure("S", TR.IGUI_SL_Ctl_Abrir) + 28), k .. " runs under the buttons") end
local row = 26
for _, s in ipairs({ "misiones", "diario", "personaje", "criatura", "lugar", "logro" }) do row = row + measure("M", TR["IGUI_SL_Ar_Sec_" .. s]) + 24 end
check(row <= V.W, "the tabs fit")
check(measure("S", TR.IGUI_SL_Q_TabActivas .. TR.IGUI_SL_Q_TabHechas) + 26 <= V.COL + 16, "the list tabs fit")
SableLuz = nil; start = {}
dofile(ROOT .. "client/MZTSableLuzWrap.lua"); start[1]()
print("sableluz_wrap: OK")
