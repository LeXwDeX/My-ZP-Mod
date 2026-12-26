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
UIFont = { Small = "S", Medium = "M" }
local function measure(font, s)
    local w = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b >= 0xE0 then w = w + wide[font] elseif b < 0x80 then w = w + wide[font] * 0.55 end
    end
    return w
end
function getTextManager() return { MeasureStringX = function(_, f, s) return measure(f, s) end } end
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
for _, size in ipairs({ { S = 13, M = 20 }, { S = 18, M = 23 }, { S = 23, M = 27 }, { S = 26, M = 31 } }) do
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
        elseif k:find("^IGUI_SL_Desc") or k:find("^IGUI_SL_AtqDesc_") then
            key = k
            SableLuz.FuerzaPanel.render({})
            check(shown[2] == TR.IGUI_SL_Locked, "other texts are not touched")
            fits(k, partir(shown[1], "S", 304), "S", 304, k:find("AtqDesc") and 3 or 2)
            panel = panel + 1
        end
    end
    SableLuz.Vision.mostrar("Someone was here.", 0, 0)
    check(shown[1] == "Someone was here.", "English is left alone")
    fail = true
    check(not pcall(SableLuz.FuerzaPanel.render, {}), "the error is passed on")
    check(getText == realGetText, "getText is put back")
end
check(vision == 4 * 108 and panel == 4 * 18, "texts checked: " .. vision .. " " .. panel)
SableLuz = nil; start = {}
dofile(ROOT .. "client/MZTSableLuzWrap.lua"); start[1]()
print("sableluz_wrap: OK")
