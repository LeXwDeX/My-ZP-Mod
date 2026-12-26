UIFont = { Small = "S", Medium = "M" }
size = { S = 26, M = 31 }
function measure(font, s)
    local w = 0
    for i = 1, #s do w = w + (string.byte(s, i) < 128 and size[font] * 0.55 or size[font]) end
    return w
end
function getTextManager() return { MeasureStringX = function(_, f, s) return measure(f, s) end } end
function getText(k) return TR[k] or k end
function isServer() return false end
Events = { OnGameStart = { Add = function(f) install = f end } }
SableLuz = { Vision = { mostrar = function(t) shown = t end }, FuerzaPanel = { render = function() shown = getText(key) end } }
