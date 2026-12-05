--[[
GarmentHoleRed - colour the garment-panel damage/patch lines.

The vanilla clothing inspector (ISGarmentUI) paints every per-part status line
with the same near-white "bad" colour. This wrapper keeps the vanilla drawing
code and only swaps two colours:

  - Hole  line ("- 破洞" / "- Hole")                    -> red    (1, 0, 0)
  - Patch line ("- <fabric> 补丁" / "- <fabric> patch") -> yellow (1, 1, 0)

Blood, protection percentages, bars and every other UI stay untouched.
Client-side display change only; no item, condition or network data touched.
]]--

local function install()
    if not ISGarmentUI or not ISGarmentUI.doDrawItem or ISGarmentUI._tsHoleRed then
        return
    end
    ISGarmentUI._tsHoleRed = true

    local original = ISGarmentUI.doDrawItem
    local holeText = getText("IGUI_garment_Hole")
    -- "IGUI_TypeOfPatch" is "%1 补丁" in CN ("%1 patch" in EN); formatting it
    -- with an empty name gives the fixed suffix every patch line ends with.
    local patchSuffix = getText("IGUI_TypeOfPatch", "")

    local function isPatchLine(text)
        if type(text) ~= "string" or #text <= 2 then
            return false
        end
        if text:sub(1, 2) ~= "- " then
            return false
        end
        if patchSuffix and #patchSuffix > 0 then
            return text:sub(-#patchSuffix) == patchSuffix
        end
        return false
    end

    function ISGarmentUI:doDrawItem(y, item, alt)
        local ownDrawText = rawget(self, "drawText")
        local realDrawText = self.drawText

        self.drawText = function(ui, text, x, yy, r, g, b, a, font)
            if text == holeText then
                r, g, b = 1, 0, 0
            elseif isPatchLine(text) then
                r, g, b = 1, 1, 0
            end
            return realDrawText(ui, text, x, yy, r, g, b, a, font)
        end

        local ok, result = pcall(original, self, y, item, alt)

        if ownDrawText ~= nil then
            self.drawText = ownDrawText
        else
            self.drawText = nil
        end
        if not ok then
            error(result)
        end
        return result
    end
end

Events.OnGameStart.Add(install)
install()
