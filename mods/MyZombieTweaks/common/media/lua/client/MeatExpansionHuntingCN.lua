--[[
MeatExpansionHuntingCN - Simplified Chinese for Meat Expansion 2.0 hunting & butchering UI.

Meat Expansion 2.0 (Workshop 3700009701) hardcodes English strings directly in
MEH_Definitions.lua, MEH_HuntContext.lua, MEH_ButcherContext.lua, and
MEH_ISHunt.lua instead of calling getText().

This client-only translation layer hooks into the rendered context menu options,
tooltips, weapon validation reasons, and hunting result speech lines without
editing the Workshop mod or touching hunting/butchering game logic.

The Chinese is written as escaped UTF-8 bytes: the game's Lua keeps only the low byte of a
character typed directly into a string ("狩猎灰熊" came out as "p"). The text is in the comment of each line.
]]--

if isServer and isServer() and not (isClient and isClient()) then
    return
end

local animalNames = {
    ["Beaver"] = "\230\181\183\231\139\184",  -- 海狸
    ["Bison"] = "\233\135\142\231\137\155",  -- 野牛
    ["Elk"] = "\233\186\139\233\185\191",  -- 麋鹿
    ["Grizzly Bear"] = "\231\129\176\231\134\138",  -- 灰熊
    ["Kangaroo"] = "\232\162\139\233\188\160",  -- 袋鼠
    ["Ostrich"] = "\233\184\181\233\184\159",  -- 鸵鸟
    ["Pheasant"] = "\233\135\142\233\184\161",  -- 野鸡
}

local reasonExact = {
    ["No firearm equipped."] = "\230\156\170\232\163\133\229\164\135\230\158\170\230\162\176\227\128\130",  -- 未装备枪械。
    ["Equip a firearm in your primary hand."] = "\232\175\183\229\156\168\228\184\187\230\137\139\232\163\133\229\164\135\228\184\128\230\138\138\230\158\170\230\162\176\227\128\130",  -- 请在主手装备一把枪械。
    ["The firearm is jammed."] = "\230\158\170\230\162\176\229\183\178\229\141\161\229\163\179\227\128\130",  -- 枪械已卡壳。
    ["There is no round chambered."] = "\230\158\170\232\134\155\229\134\133\230\178\161\230\156\137\229\173\144\229\188\185\227\128\130",  -- 枪膛内没有子弹。
    ["The firearm is empty."] = "\230\158\170\230\162\176\229\134\133\230\178\161\230\156\137\229\188\185\232\141\175\227\128\130",  -- 枪械内没有弹药。
    ["This firearm may be too weak for this animal."] = "\232\191\153\230\138\138\230\158\170\229\168\129\229\138\155\229\143\175\232\131\189\228\184\141\232\182\179\228\187\165\229\135\187\230\157\128\232\175\165\229\138\168\231\137\169\227\128\130",  -- 这把枪威力可能不足以击杀该动物。
    ["Cannot fire."] = "\230\151\160\230\179\149\229\188\128\231\129\171\227\128\130",  -- 无法开火。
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

    rest = rest:gsub(" | Estimated chance: (%d+)%%", " | \233\162\132\232\174\161\229\145\189\228\184\173\231\142\135\239\188\154%1%%")  -- | 预计命中率：%1%%
    rest = replacePlain(rest, " | WARNING: this shot may destroy usable meat.", " | \232\173\166\229\145\138\239\188\154\230\173\164\230\158\170\229\143\175\232\131\189\230\175\129\229\157\143\229\143\175\231\148\168\232\130\137\229\157\151\227\128\130")  -- | 警告：此枪可能毁坏可用肉块。
    rest = replacePlain(rest, " | WARNING: this firearm may be too weak.", " | \232\173\166\229\145\138\239\188\154\230\173\164\230\158\170\229\168\129\229\138\155\229\143\175\232\131\189\228\184\141\232\182\179\227\128\130")  -- | 警告：此枪威力可能不足。

    for en, cn in pairs(reasonExact) do
        rest = replacePlain(rest, " | " .. en, " | " .. cn)
    end

    return "\231\158\132\229\135\134 " .. level .. rest  -- 瞄准
end

local function translateButcherTooltipDesc(desc)
    if type(desc) ~= "string" then
        return desc
    end
    local remaining = desc:match("^Cut one portion at a time%. Meat remaining: (%d+)$")
    if remaining then
        return "\230\175\143\230\172\161\229\136\135\228\184\139\228\184\128\228\187\189\232\130\137\227\128\130\229\137\169\228\189\153\232\130\137\233\135\143\239\188\154" .. remaining  -- 每次切下一份肉。剩余肉量：
    end
    remaining = desc:match("^Requires a knife suitable for butchering%. Meat remaining: (%d+)$")
    if remaining then
        return "\233\156\128\232\166\129\228\184\128\230\138\138\233\128\130\229\144\136\229\177\160\229\174\176\231\154\132\229\136\128\229\133\183\227\128\130\229\137\169\228\189\153\232\130\137\233\135\143\239\188\154" .. remaining  -- 需要一把适合屠宰的刀具。剩余肉量：
    end
    return desc
end

local function translateSayLine(line)
    if type(line) ~= "string" then
        return line
    end
    if line == "Hit, but the shot wasn't enough to bring it down." then
        return "\229\145\189\228\184\173\228\186\134\239\188\140\228\189\134\229\168\129\229\138\155\228\184\141\232\182\179\228\187\165\229\176\134\229\133\182\229\135\187\229\128\146\227\128\130"  -- 命中了，但威力不足以将其击倒。
    end
    local hitAnimal = line:match("^Clean hit%. (.+) down%.$")
    if hitAnimal and isKnownMEHAnimal(hitAnimal) then
        return "\231\178\190\229\135\134\229\145\189\228\184\173\239\188\129" .. translateAnimal(hitAnimal) .. "\229\128\146\228\184\139\228\186\134\227\128\130"  -- 精准命中！ | 倒下了。
    end
    local missedAnimal = line:match("^Missed the (.+)%.$")
    if missedAnimal and isKnownMEHAnimal(missedAnimal) then
        return "\230\178\161\230\137\147\228\184\173" .. translateAnimal(missedAnimal) .. "\227\128\130"  -- 没打中 | 。
    end
    return line
end

local function translateContextOptions(context, playerIndex, worldObjects)
    if not MeatExpansionHunting or not context or type(context.options) ~= "table" then
        return
    end
    for i = 1, #context.options do
        local option = context.options[i]
        local name = option and option.name
        if type(name) == "string" then
            local huntAnimal = name:match("^Hunt (.+)$")
            if huntAnimal and isKnownMEHAnimal(huntAnimal) then
                local cnName = "\231\139\169\231\140\142" .. translateAnimal(huntAnimal)  -- 狩猎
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
                    option.name = "\230\148\190\229\188\131\231\139\169\231\140\142" .. translateAnimal(leaveAnimal)  -- 放弃狩猎
                else
                    local butcherAnimal = name:match("^Butcher (.+)$")
                    if butcherAnimal and isKnownMEHAnimal(butcherAnimal) then
                        local cnName = "\229\177\160\229\174\176" .. translateAnimal(butcherAnimal)  -- 屠宰
                        option.name = cnName
                        if MZTButcherCarcass and playerIndex then MZTButcherCarcass.prepare(playerIndex, option, worldObjects) end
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

local function onPostFillInventoryContextMenu(playerIndex, context)
    translateContextOptions(context, playerIndex)
end

local function onPostFillWorldContextMenu(playerIndex, context, worldObjects)
    translateContextOptions(context, playerIndex, worldObjects)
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
        Events.OnFillInventoryObjectContextMenu.Add(onPostFillInventoryContextMenu)
    end
    if Events.OnFillWorldObjectContextMenu and Events.OnFillWorldObjectContextMenu.Add then
        Events.OnFillWorldObjectContextMenu.Add(onPostFillWorldContextMenu)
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
