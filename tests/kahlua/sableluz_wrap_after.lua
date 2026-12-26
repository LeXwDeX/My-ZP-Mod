install()
local checked = 0
for k, v in pairs(TR) do
    local font, width
    if string.find(k, "^IGUI_SL_EcoV_") or string.find(k, "^IGUI_SL_CrystalV_") then
        font, width = "M", 644
        SableLuz.Vision.mostrar(v)
    elseif string.find(k, "^IGUI_SL_Desc") or string.find(k, "^IGUI_SL_AtqDesc_") then
        font, width, key = "S", 304, k
        SableLuz.FuerzaPanel.render({})
    end
    if font then
        -- every piece between two spaces has to fit on a line
        for word in string.gmatch(shown, "%S+") do
            if measure(font, word) > width then error(k .. " too wide") end
        end
        checked = checked + 1
    end
end
if checked ~= 126 then error("texts checked: " .. checked) end
return "SABLELUZ_KAHLUA OK " .. checked
