-- The real Force window of the lightsaber mod (arg 1: directory with its files, else skipped) at several font sizes:
-- no text over another, none out of the window, clicks where the buttons are drawn; the text over the power bar clear of it.
local function check(ok, msg) if not ok then error("ASSERTION FAILED: " .. msg, 2) end end
local DIR = arg and arg[1]
local f = DIR and io.open(DIR .. "/SableLuz_FuerzaPanel.lua")
if not f then print("sableluz_force_panel: SKIPPED") return end
f:close()
local L = "mods/MyZombieTweaks/common/media/lua/"
local TR = {}
for line in io.lines(L .. "shared/Translate/CN/IG_UI.json") do
    local k, v = line:match('^%s*"(IGUI_[^"]+)": "(.*)",?%s*$')
    if k then TR[k] = v end
end
function getText(k, ...) local t = TR[k] or k; for i, v in ipairs({ ... }) do t = t:gsub("%%" .. i, (tostring(v):gsub("%%", "%%%%"))) end return t end
UIFont = { Small = "S", Medium = "M", Large = "L" }
local size
local function measure(font, s)
    local w = 0
    for i = 1, #s do local b = s:byte(i); if b >= 0xC0 then w = w + size[font] elseif b < 0x80 then w = w + size[font] * 0.55 end end
    return w
end
local realTm = { MeasureStringX = function(_, f2, s) return measure(f2, s) end, getFontHeight = function(_, f2) return size[f2] end }
function getTextManager() return realTm end
local SW, SH
function getCore() return { getScreenWidth = function() return SW end, getScreenHeight = function() return SH end } end
function getTimestampMs() return 100000 end
function getMouseX() return 0 end
function getMouseY() return 0 end
function getTexture(n) return n end
function isServer() return false end
function isClient() return true end
function getSoundManager() return { playUISound = function() end } end
local start = {}
Events = setmetatable({}, { __index = function(_, k) return { Add = function(g) if k == "OnGameStart" then start[#start + 1] = g end end } end })
local player = { isDead = function() return false end, getModData = function() return {} end }
function getSpecificPlayer() return player end

local texts, boxes
local UI = {}
UI.__index = UI
function UI:derive() local c = setmetatable({}, { __index = self }); c.__index = c; return c end
function UI.new(class, x, y, w, h) return setmetatable({ x = x, y = y, width = w, height = h }, class) end
function UI:getX() return self.x end
function UI:getY() return self.y end
function UI:setX(v) self.x = v end
function UI:setY(v) self.y = v end
function UI:getWidth() return self.width end
function UI:setWidth(v) self.width = v end
function UI:getHeight() return self.height end
function UI:setHeight(v) self.height = v end
function UI:setVisible() end
function UI:getMouseX() return -1 end
function UI:getMouseY() return -1 end
local function text(s, x, y, font)
    if s ~= "" then texts[#texts + 1] = { s = s, x = x, y = y, w = measure(font, s), h = size[font] } end
end
function UI:drawText(s, x, y, _, _, _, _, font) text(s, x, y, font) end
function UI:drawTextRight(s, x, y, _, _, _, _, font) text(s, x - measure(font, s), y, font) end
function UI:drawTextCentre(s, x, y, _, _, _, _, font) text(s, x - measure(font, s) / 2, y, font) end
function UI:drawRect(x, y, w, h) boxes[#boxes + 1] = { x = x, y = y, w = w, h = h } end
function UI:drawRectBorder() end
function UI:drawTextureScaled() end
ISPanelJoypad, ISUIElement, ISPanel, ISModalDialog = UI, UI, UI, UI
local loaded = {}
local realRequire = require
function require(n)
    if n == "SableLuz_FuerzaBarra" then loaded[n] = loaded[n] or dofile(DIR .. "/SableLuz_FuerzaBarra.lua"); return loaded[n] end
    return true
end

-- a module that answers every question with a number
local function numbers(own) return setmetatable(own or {}, { __index = function(_, k) if k == string.upper(k) then return 12.5 end return function() return 12.5 end end }) end
local function power(own)
    own = own or {}
    own.datos = function() return setmetatable({ rango = 2, todos = false }, { __index = function() return 12.5 end }) end
    own.autoTexto = function() return "2 / 3" end
    return numbers(own)
end
local POWERS = { "empujon", "velocidad", "caos", "rayos", "telequinesis", "congelar", "sentir", "control" }
local NAMES = { empujon = "IGUI_SL_PowerPush", velocidad = "IGUI_SL_PowerSpeed", caos = "IGUI_SL_PowerChaos", rayos = "IGUI_SL_PowerLightning",
    telequinesis = "IGUI_SL_PowerTelekinesis", congelar = "IGUI_SL_PowerFreeze", sentir = "IGUI_SL_PowerSense", control = "IGUI_SL_PowerControl" }
-- the attacks of the second tab: id, blade, its "how" text
local ATTACKS, BY_ID = {}, {}
for w in ("combo suelo estocada giro comboDoble:doble sueloDoble:doble giroDoble:doble salto hojas:doble lanzar agil fuerte dash:fuerza saltoJedi:fuerza"):gmatch("%S+") do
    local id, blade = w:match("^(%w+):?(%w*)$")
    ATTACKS[#ATTACKS + 1] = { id = id, sable = blade ~= "" and blade or "simple", nivel = 4, como = "IGUI_SL_AtqComoDash" }
    BY_ID[id] = ATTACKS[#ATTACKS]
end
Keyboard = { getKeyName = function() return "R" end }
function getKeyName() return "R" end
function getScriptManager() return { FindItem = function() return nil end } end
local worst = 0
for _, case in ipairs({ { 19, 2560, 1440 }, { 26, 2560, 1440 }, { 33, 3840, 2160 }, { 38, 3840, 2160 }, { 33, 1920, 1080 } }) do
    local s = case[1]
    size = { S = s, M = math.floor(s * 1.2), L = math.floor(s * 1.45) }
    SW, SH = case[2], case[3]
    loaded, start = {}, {}
    local list = {}
    for i, id in ipairs(POWERS) do list[i] = { id = id, icono = id } end
    SableLuz = {
        Nivel = numbers({ PODERES = POWERS, RANGO_MAX = 5, NIVEL_MAX = 10,
            datos = function() return { nivel = 7, xp = 120, puntos = 2, rangos = {} } end, listo = function() return true end, necesaria = function() return 900 end,
            titulo = function() return TR.IGUI_SL_Title7 or "绝地武士" end, rangoDe = function(_, id) return id == "rayos" and 0 or 2 end, mejorable = function() return true end,
            faltaNivel = function() return nil end, soloOscuro = function() return false end, puedeMejorar = function() return true end }),
        Poderes = { LISTA = list, ICONO_MEDITAR = "x", equipado = function() return "empujon" end, nombre = function(id) return getText(NAMES[id]) end },
        Fuerza = power({ esJedi = function() return true end }), Velocidad = power(), Caos = power(), Rayos = power(), Tele = power(), Congelar = power(),
        Sentir = power(), Control = power(), ControlesVentana = {}, Meditacion = { activa = function() return true end, enfoque = function() return 0.5, true end },
        Ataques = { LISTA = ATTACKS, POR_ID = BY_ID, COSTO = 1, tiene = function(_, id) return id ~= "comboDoble" and id ~= "agil" end, opcionOn = function() return true end,
            maestra = function(_, id) return id == "agil" and "jefa" or nil end, ensenado = function() return false end, problema = function(_, id) return id == "agil" and "jefa" or nil end },
        Balanza = { texto = function() return 0.3, TR.IGUI_SL_BalanceDark or "黑暗面", { 1, 1, 1 } end },
    }
    dofile(DIR .. "/SableLuz_FuerzaPanel.lua")
    dofile(L .. "client/MZTSableLuzWrap.lua")
    start[#start]()
    local Panel = SableLuz.FuerzaPanel
    for _, mode in ipairs({ "poderes", "rayos", "chico", "combo", "comboDoble", "agil", "giro" }) do
        local p = Panel:new()
        p.tieneDoble = function() return false end
        p.selAtq = BY_ID[mode] and mode
        p.alpha, p.pestana, p.chico, p.sel = 1, BY_ID[mode] and "ataques" or "poderes", mode == "chico", mode == "rayos" and "rayos" or "empujon"
        -- twice: the first drawing sets the height
        for _ = 1, 2 do texts, boxes = {}, {}; p:prerender(); p.alpha = 1; p:render() end
        local where = mode .. " at " .. s .. " on " .. SW .. ": "
        check(#texts >= (mode == "chico" and 4 or 30), where .. "only " .. #texts .. " texts")
        check(p.x >= 0 and p.x + p.width <= SW and p.alto <= SH, where .. "leaves the screen: " .. p.x .. " " .. p.width .. " " .. p.alto)
        check(getTextManager() == realTm and rawget(p, "drawText") == nil and rawget(p, "getHeight") == nil, where .. "everything is put back")
        for i, a in ipairs(texts) do
            check(a.x >= -1 and a.x + a.w <= p.width + 1 and a.y >= 0 and a.y + a.h <= p.alto + 1, where .. "out of the window: " .. a.s)
            for j = i + 1, #texts do
                local b = texts[j]
                local ox, oy = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x), math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
                -- a few pixels of the empty edge of a line do not show
                if ox > 1 and oy > 0 then worst = math.max(worst, oy / a.h) end
                check(ox <= 1 or oy <= 0.2 * math.min(a.h, b.h), where .. a.s .. " / " .. b.s .. " overlap " .. ox .. " x " .. oy)
            end
        end
        for _, z in ipairs(p.zonas) do check(z.x >= -5 and z.x + z.w <= p.width + 5 and z.y + z.h <= p.alto, where .. "button out of the window: " .. tostring(z.tipo)) end
    end
    -- the power bar
    local bar = setmetatable({ x = 0, y = 0, width = 130, height = 25 }, loaded.SableLuz_FuerzaBarra)
    texts, boxes = {}, {}
    bar:dibujar(1, TR.IGUI_SL_SenseBar0, 1, 1, 1, 1)
    check(texts[1].y + texts[1].h <= boxes[1].y, "the text at " .. s .. " runs into the bar")
end
require = realRequire
print(string.format("sableluz_force_panel: OK (worst touch %.2f of a line)", worst))