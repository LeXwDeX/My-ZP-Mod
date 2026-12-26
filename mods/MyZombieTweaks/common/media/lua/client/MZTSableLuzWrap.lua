--[[
MZTSableLuzWrap - line breaks for the Chinese texts of Sable de Luz (Workshop 3854623190, mod id sableluz).

The mod's vision box (SableLuz_Vision.lua) and Force window (SableLuz_FuerzaPanel.lua) break lines only at
spaces. Chinese has none, so a whole text became one line that ran out of the box. Here the lines are measured
first and a space is put at each break; the mod's own code then breaks there. Texts without CJK are not touched.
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
local function breakLines(s, font, width)
    if type(s) ~= "string" then return s end
    local tm = getTextManager()
    local id = tm:MeasureStringX(font, "0") .. s
    if done[id] then return done[id] end
    local list, cjk = pieces(s)
    local out = s
    if cjk then
        local lines, line = {}, ""
        for _, piece in ipairs(list) do
            if line ~= "" and tm:MeasureStringX(font, line .. piece.s) > width then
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

local function install()
    local S = SableLuz
    if type(S) ~= "table" or S.mztWrap then return end
    S.mztWrap = true

    local vision = S.Vision
    if vision and vision.mostrar then
        local show = vision.mostrar
        vision.mostrar = function(text, ...)
            local broken = breakLines(text, UIFont.Medium, VISION_W)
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
                if string.find(key, "^IGUI_SL_Desc") or string.find(key, "^IGUI_SL_AtqDesc_") then
                    return breakLines(text, UIFont.Small, PANEL_W)
                end
                return text
            end
            local ok, err = pcall(render, self)
            getText = real
            if not ok then error(err) end
        end
    end
end

Events.OnGameStart.Add(install)
