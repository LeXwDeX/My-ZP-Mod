--[[
MeatExpansionHuntingCN - Simplified Chinese for Meat Expansion 2.0 hunting & butchering UI.

Meat Expansion 2.0 (Workshop 3700009701) hardcodes English strings directly in
MEH_Definitions.lua, MEH_HuntContext.lua, MEH_ButcherContext.lua, and
MEH_ISHunt.lua instead of calling getText().

This client-only translation layer hooks into the rendered context menu options,
tooltips, weapon validation reasons, and hunting result speech lines without
editing the Workshop mod or touching hunting/butchering game logic.
]]--

if isServer and isServer() and not (isClient and isClient()) then
    return
end

local animalNames = {
    ["Beaver"] = "海狸",
    ["Bison"] = "野牛",
    ["Elk"] = "麋鹿",
    ["Grizzly Bear"] = "灰熊",
    ["Kangaroo"] = "袋鼠",
    ["Ostrich"] = "鸵鸟",
    ["Pheasant"] = "野鸡",
}

local reasonExact = {
    ["No firearm equipped."] = "未装备枪械。",
    ["Equip a firearm in your primary hand."] = "请在主手装备一把枪械。",
    ["The firearm is jammed."] = "枪械已卡壳。",
    ["There is no round chambered."] = "枪膛内没有子弹。",
    ["The firearm is empty."] = "枪械内没有弹药。",
    ["This firearm may be too weak for this animal."] = "这把枪威力可能不足以击杀该动物。",
    ["Cannot fire."] = "无法开火。",
}

local function translateAnimal(name)
    if type(name) ~= "string" then
        return name
    end
    return animalNames[name] or name
end

local function isKnownMEHAnimal(name)
    if type(name) ~= "string" then
        return false
    end
    if animalNames[name] then
        return true
    end
    local meh = MeatExpansionHunting
    if meh and type(meh.Animals) == "table" then
        for _, animal in pairs(meh.Animals) do
            if type(animal) == "table" and animal.displayName == name then
                return true
            end
        end
    end
    return false
end

local function translateReason(reason)
    if type(reason) ~= "string" then
        return reason
    end
    return reasonExact[reason] or reason
end

local function replacePlain(str, needle, repl)
    local startIdx, endIdx = string.find(str, needle, 1, true)
    if not startIdx then
        return str
    end
    return string.sub(str, 1, startIdx - 1) .. repl .. string.sub(str, endIdx + 1)
end

local function translateHuntTooltipDesc(desc)
    if type(desc) ~= "string" then
        return desc
    end
    local level, rest = desc:match("^Aiming (%d+)(.*)$")
    if not level then
        return desc
    end

    rest = rest:gsub(" | Estimated chance: (%d+)%%", " | 预计命中率：%1%%")
    rest = replacePlain(rest, " | WARNING: this shot may destroy usable meat.", " | 警告：此枪可能毁坏可用肉块。")
    rest = replacePlain(rest, " | WARNING: this firearm may be too weak.", " | 警告：此枪威力可能不足。")

    for en, cn in pairs(reasonExact) do
        rest = replacePlain(rest, " | " .. en, " | " .. cn)
    end

    return "瞄准 " .. level .. rest
end

local function translateButcherTooltipDesc(desc)
    if type(desc) ~= "string" then
        return desc
    end
    local remaining = desc:match("^Cut one portion at a time%. Meat remaining: (%d+)$")
    if remaining then
        return "每次切下一份肉。剩余肉量：" .. remaining
    end
    remaining = desc:match("^Requires a knife suitable for butchering%. Meat remaining: (%d+)$")
    if remaining then
        return "需要一把适合屠宰的刀具。剩余肉量：" .. remaining
    end
    return desc
end

local function translateSayLine(line)
    if type(line) ~= "string" then
        return line
    end
    if line == "Hit, but the shot wasn't enough to bring it down." then
        return "命中了，但威力不足以将其击倒。"
    end
    local hitAnimal = line:match("^Clean hit%. (.+) down%.$")
    if hitAnimal and isKnownMEHAnimal(hitAnimal) then
        return "精准命中！" .. translateAnimal(hitAnimal) .. "倒下了。"
    end
    local missedAnimal = line:match("^Missed the (.+)%.$")
    if missedAnimal and isKnownMEHAnimal(missedAnimal) then
        return "没打中" .. translateAnimal(missedAnimal) .. "。"
    end
    return line
end

local function translateContextOptions(context)
    if not MeatExpansionHunting or not context or type(context.options) ~= "table" then
        return
    end
    for i = 1, #context.options do
        local option = context.options[i]
        local name = option and option.name
        if type(name) == "string" then
            local huntAnimal = name:match("^Hunt (.+)$")
            if huntAnimal and isKnownMEHAnimal(huntAnimal) then
                local cnName = "狩猎" .. translateAnimal(huntAnimal)
                option.name = cnName
                local tooltip = option.toolTip
                if tooltip then
                    if type(tooltip.name) == "string" and tooltip.name == name then
                        if tooltip.setName then
                            tooltip:setName(cnName)
                        else
                            tooltip.name = cnName
                        end
                    end
                    if type(tooltip.description) == "string" then
                        local cnDesc = translateHuntTooltipDesc(tooltip.description)
                        if cnDesc ~= tooltip.description then
                            if tooltip.setDescription then
                                tooltip:setDescription(cnDesc)
                            else
                                tooltip.description = cnDesc
                            end
                        end
                    end
                end
            else
                local leaveAnimal = name:match("^Leave (.+)$")
                if leaveAnimal and isKnownMEHAnimal(leaveAnimal) then
                    option.name = "放弃狩猎" .. translateAnimal(leaveAnimal)
                else
                    local butcherAnimal = name:match("^Butcher (.+)$")
                    if butcherAnimal and isKnownMEHAnimal(butcherAnimal) then
                        local cnName = "屠宰" .. translateAnimal(butcherAnimal)
                        option.name = cnName
                        local tooltip = option.toolTip
                        if tooltip then
                            if type(tooltip.name) == "string" and tooltip.name == name then
                                if tooltip.setName then
                                    tooltip:setName(cnName)
                                else
                                    tooltip.name = cnName
                                end
                            end
                            if type(tooltip.description) == "string" then
                                local cnDesc = translateButcherTooltipDesc(tooltip.description)
                                if cnDesc ~= tooltip.description then
                                    if tooltip.setDescription then
                                        tooltip:setDescription(cnDesc)
                                    else
                                        tooltip.description = cnDesc
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

local function onPostFillSearchIconContextMenu(context)
    translateContextOptions(context)
end

local function onPostFillContextMenu(_, context)
    translateContextOptions(context)
end

local function install()
    local meh = MeatExpansionHunting
    if meh and not meh._mztCNInstalled then
        meh._mztCNInstalled = true

        if type(meh.weaponLoaded) == "function" then
            local origWeaponLoaded = meh.weaponLoaded
            function meh.weaponLoaded(...)
                local ok, reason = origWeaponLoaded(...)
                if not ok and type(reason) == "string" then
                    reason = translateReason(reason)
                end
                return ok, reason
            end
        end

        if type(meh.getWeaponProfile) == "function" then
            local origGetWeaponProfile = meh.getWeaponProfile
            function meh.getWeaponProfile(...)
                local profile = origGetWeaponProfile(...)
                if type(profile) == "table" and type(profile.reason) == "string" then
                    profile.reason = translateReason(profile.reason)
                end
                return profile
            end
        end
    end

    if MEH_ISHunt and type(MEH_ISHunt.perform) == "function" and not MEH_ISHunt._mztCNInstalled then
        MEH_ISHunt._mztCNInstalled = true
        local origPerform = MEH_ISHunt.perform
        function MEH_ISHunt:perform(...)
            local res = origPerform(self, ...)
            local character = self and self.character
            if character and character.getSayLine and character.Say then
                local ok, line = pcall(function()
                    return character:getSayLine()
                end)
                if ok and type(line) == "string" then
                    local cnLine = translateSayLine(line)
                    if cnLine and cnLine ~= line then
                        character:Say(cnLine)
                    end
                end
            end
            return res
        end
    end
end

install()

if Events then
    if Events.OnGameStart and Events.OnGameStart.Add then
        Events.OnGameStart.Add(install)
    end
    if Events.onFillSearchIconContextMenu and Events.onFillSearchIconContextMenu.Add then
        Events.onFillSearchIconContextMenu.Add(onPostFillSearchIconContextMenu)
    end
    if Events.OnFillInventoryObjectContextMenu and Events.OnFillInventoryObjectContextMenu.Add then
        Events.OnFillInventoryObjectContextMenu.Add(onPostFillContextMenu)
    end
    if Events.OnFillWorldObjectContextMenu and Events.OnFillWorldObjectContextMenu.Add then
        Events.OnFillWorldObjectContextMenu.Add(onPostFillContextMenu)
    end
end

MZTMeatExpansionHuntingCN = {
    translateAnimal = translateAnimal,
    translateReason = translateReason,
    translateHuntTooltipDesc = translateHuntTooltipDesc,
    translateButcherTooltipDesc = translateButcherTooltipDesc,
    translateSayLine = translateSayLine,
    translateContextOptions = translateContextOptions,
    install = install,
}
