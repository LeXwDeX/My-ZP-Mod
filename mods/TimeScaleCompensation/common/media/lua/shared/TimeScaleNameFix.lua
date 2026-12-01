--[[
TimeScaleNameFix - server/client display-name fixes for names that the game
creates at runtime instead of reading from Translate/CN.

Vanilla fishing (Fishing/Fish.lua) builds "Big Channel Catfish - 26cm" with
getText()/getDisplayName() in the server's language, then stores it as a custom
item name. Foraging does the same for "Acorn (Wild)". A client translation pack
cannot change a custom name that was already serialized on the server, so this
file wraps the two creation functions and writes the Chinese name at creation
time. It only changes item display names; no item data, recipes or networking.

Fish names are keyed by full item type, including the HydeCo Underground albino,
pink and golden fish variants. The fish-size words match IGUI_Fish_*.
]]--

local fishCN = {
    ["Base.AligatorGar"] = "鳄雀鳝",
    ["Base.BlackCrappie"] = "黑莓鲈",
    ["Base.BlueCatfish"] = "蓝鲶",
    ["Base.Bluegill"] = "蓝鳃太阳鱼",
    ["Base.ChannelCatfish"] = "沟渠鲶",
    ["Base.FlatheadCatfish"] = "平头鲶",
    ["Base.FreshwaterDrum"] = "淡水石首鱼",
    ["Base.GreenSunfish"] = "绿太阳鱼",
    ["Base.LargemouthBass"] = "大口黑鲈",
    ["Base.Muskellunge"] = "北美狗鱼",
    ["Base.Paddlefish"] = "匙吻鲟",
    ["Base.RedearSunfish"] = "红耳太阳鱼",
    ["Base.Sauger"] = "加拿大梭鲈",
    ["Base.SmallmouthBass"] = "小口黑鲈",
    ["Base.SpottedBass"] = "斑点鲈",
    ["Base.StripedBass"] = "条纹鲈",
    ["Base.Walleye"] = "碧古鱼",
    ["Base.WhiteBass"] = "白鲈",
    ["Base.WhiteCrappie"] = "白莓鲈",
    ["Base.YellowPerch"] = "黄鲈",
    ["HydeCoUnderGround.AlbinoAligatorGar"] = "白化鳄雀鳝",
    ["HydeCoUnderGround.AlbinoBlackCrappie"] = "白化黑莓鲈",
    ["HydeCoUnderGround.AlbinoBlueCatfish"] = "白化蓝鲶",
    ["HydeCoUnderGround.AlbinoBluegill"] = "白化蓝鳃太阳鱼",
    ["HydeCoUnderGround.AlbinoChannelCatfish"] = "白化沟渠鲶",
    ["HydeCoUnderGround.AlbinoFlatheadCatfish"] = "白化平头鲶",
    ["HydeCoUnderGround.AlbinoFreshwaterDrum"] = "白化淡水石首鱼",
    ["HydeCoUnderGround.AlbinoGreenSunfish"] = "白化绿太阳鱼",
    ["HydeCoUnderGround.AlbinoLargemouthBass"] = "白化大口黑鲈",
    ["HydeCoUnderGround.AlbinoMuskellunge"] = "白化北美狗鱼",
    ["HydeCoUnderGround.AlbinoPaddlefish"] = "白化匙吻鲟",
    ["HydeCoUnderGround.AlbinoRedearSunfish"] = "白化红耳太阳鱼",
    ["HydeCoUnderGround.AlbinoSauger"] = "白化加拿大梭鲈",
    ["HydeCoUnderGround.AlbinoSmallmouthBass"] = "白化小口黑鲈",
    ["HydeCoUnderGround.AlbinoSpottedBass"] = "白化斑点鲈",
    ["HydeCoUnderGround.AlbinoStripedBass"] = "白化条纹鲈",
    ["HydeCoUnderGround.AlbinoWalleye"] = "白化碧古鱼",
    ["HydeCoUnderGround.AlbinoWhiteBass"] = "白化白鲈",
    ["HydeCoUnderGround.AlbinoWhiteCrappie"] = "白化白莓鲈",
    ["HydeCoUnderGround.AlbinoYellowPerch"] = "白化黄鲈",
    ["HydeCoUnderGround.GoldenAligatorGar"] = "金色鳄雀鳝",
    ["HydeCoUnderGround.GoldenBlackCrappie"] = "金色黑莓鲈",
    ["HydeCoUnderGround.GoldenBlueCatfish"] = "金色蓝鲶",
    ["HydeCoUnderGround.GoldenBluegill"] = "金色蓝鳃太阳鱼",
    ["HydeCoUnderGround.GoldenChannelCatfish"] = "金色沟渠鲶",
    ["HydeCoUnderGround.GoldenFlatheadCatfish"] = "金色平头鲶",
    ["HydeCoUnderGround.GoldenFreshwaterDrum"] = "金色淡水石首鱼",
    ["HydeCoUnderGround.GoldenGreenSunfish"] = "金色绿太阳鱼",
    ["HydeCoUnderGround.GoldenLargemouthBass"] = "金色大口黑鲈",
    ["HydeCoUnderGround.GoldenMuskellunge"] = "金色北美狗鱼",
    ["HydeCoUnderGround.GoldenPaddlefish"] = "金色匙吻鲟",
    ["HydeCoUnderGround.GoldenRedearSunfish"] = "金色红耳太阳鱼",
    ["HydeCoUnderGround.GoldenSauger"] = "金色加拿大梭鲈",
    ["HydeCoUnderGround.GoldenSmallmouthBass"] = "金色小口黑鲈",
    ["HydeCoUnderGround.GoldenSpottedBass"] = "金色斑点鲈",
    ["HydeCoUnderGround.GoldenStripedBass"] = "金色条纹鲈",
    ["HydeCoUnderGround.GoldenWalleye"] = "金色碧古鱼",
    ["HydeCoUnderGround.GoldenWhiteBass"] = "金色白鲈",
    ["HydeCoUnderGround.GoldenWhiteCrappie"] = "金色白莓鲈",
    ["HydeCoUnderGround.GoldenYellowPerch"] = "金色黄鲈",
    ["HydeCoUnderGround.PinkAligatorGar"] = "粉色鳄雀鳝",
    ["HydeCoUnderGround.PinkBlackCrappie"] = "粉色黑莓鲈",
    ["HydeCoUnderGround.PinkBlueCatfish"] = "粉色蓝鲶",
    ["HydeCoUnderGround.PinkBluegill"] = "粉色蓝鳃太阳鱼",
    ["HydeCoUnderGround.PinkChannelCatfish"] = "粉色沟渠鲶",
    ["HydeCoUnderGround.PinkFlatheadCatfish"] = "粉色平头鲶",
    ["HydeCoUnderGround.PinkFreshwaterDrum"] = "粉色淡水石首鱼",
    ["HydeCoUnderGround.PinkGreenSunfish"] = "粉色绿太阳鱼",
    ["HydeCoUnderGround.PinkLargemouthBass"] = "粉色大口黑鲈",
    ["HydeCoUnderGround.PinkMuskellunge"] = "粉色北美狗鱼",
    ["HydeCoUnderGround.PinkPaddlefish"] = "粉色匙吻鲟",
    ["HydeCoUnderGround.PinkRedearSunfish"] = "粉色红耳太阳鱼",
    ["HydeCoUnderGround.PinkSauger"] = "粉色加拿大梭鲈",
    ["HydeCoUnderGround.PinkSmallmouthBass"] = "粉色小口黑鲈",
    ["HydeCoUnderGround.PinkSpottedBass"] = "粉色斑点鲈",
    ["HydeCoUnderGround.PinkStripedBass"] = "粉色条纹鲈",
    ["HydeCoUnderGround.PinkWalleye"] = "粉色碧古鱼",
    ["HydeCoUnderGround.PinkWhiteBass"] = "粉色白鲈",
    ["HydeCoUnderGround.PinkWhiteCrappie"] = "粉色白莓鲈",
    ["HydeCoUnderGround.PinkYellowPerch"] = "粉色黄鲈",
}

local wildCN = {
    ["Base.Acorn"] = "橡实",
    ["Base.Apple"] = "苹果",
    ["Base.Pear"] = "梨",
    ["Base.Peach"] = "桃子",
    ["Base.Orange"] = "橙子",
    ["Base.Banana"] = "香蕉",
    ["Base.Cherry"] = "樱桃",
    ["Base.Grapes"] = "葡萄",
    ["Base.Watermelon"] = "西瓜",
    ["Base.Strawberry"] = "草莓",
    ["Base.Blueberry"] = "蓝莓",
    ["Base.Blackberry"] = "黑莓",
    ["Base.Raspberry"] = "覆盆子",
    ["Base.Lemon"] = "柠檬",
    ["Base.Lime"] = "青柠",
    ["Base.Mushroom"] = "蘑菇",
    ["Base.MushroomGeneric"] = "蘑菇",
    ["Base.WildGarlic"] = "野蒜",
    ["Base.WildOnion"] = "野洋葱",
    ["Base.Nettles"] = "荨麻",
    ["Base.Dandelion"] = "蒲公英",
    ["Base.CommonMallow"] = "锦葵",
}

local sizeCN = { Small = "小", Medium = "中", Big = "大" }

-- BrassNameplate is special: ItemCodeOnCreate.onCreateIDCard builds
-- "Brass Nameplate: <random survivor>" and stores it as a custom name. The
-- ordinary Base.BrassNameplate translation cannot replace that stored string.
-- Translate the prefix while keeping the generated person's name.
local function translateNameplate(item)
    if not item then return end

    local full
    local ok = pcall(function() full = item:getFullType() end)
    if not ok or full ~= "Base.BrassNameplate" then return end

    local name
    ok = pcall(function() name = item:getName() end)
    if not ok or type(name) ~= "string" then return end

    local suffix = name:match("^Brass Nameplate:%s*(.+)$")
    if not suffix then
        suffix = name:match("^Brass Nameplate%s*%((.+)%)$")
    end
    if not suffix then
        suffix = name:match("^黄铜铭牌[:：]%s*(.+)$")
    end
    if suffix and suffix ~= "" then
        pcall(function() item:setName("黄铜铭牌：" .. suffix) end)
    end
end

local function scanInventoryForNameplates(inv, depth)
    if not inv or depth > 3 then return end

    local ok, items = pcall(function() return inv:getItems() end)
    if not ok or not items then return end

    for i = 0, items:size() - 1 do
        local item = items:get(i)
        pcall(translateNameplate, item)

        local child
        local childOK = pcall(function()
            if item and item.getInventory then
                child = item:getInventory()
            end
        end)
        if childOK and child then
            scanInventoryForNameplates(child, depth + 1)
        end
    end
end

local lastNameplateScan = -1
local function onPlayerUpdateNameplates(player)
    if not player then return end

    local now = os.time()
    if now == lastNameplateScan then return end
    lastNameplateScan = now

    local ok, inv = pcall(function() return player:getInventory() end)
    if ok and inv then
        scanInventoryForNameplates(inv, 0)
    end
end

-- Also fix items created after this file loads. This is server-authoritative in
-- MP, so future loot/nameplates get the Chinese prefix for every client.
local function installNameplateCreate()
    if not ItemCodeOnCreate or not ItemCodeOnCreate.onCreateIDCard then return end
    if ItemCodeOnCreate._tsNameplateCreate then return end

    local ok = pcall(function()
        ItemCodeOnCreate._tsNameplateCreate = true
        local original = ItemCodeOnCreate.onCreateIDCard
        ItemCodeOnCreate.onCreateIDCard = function(item)
            local result = original(item)
            pcall(translateNameplate, item)
            return result
        end
    end)
    if not ok then
        ItemCodeOnCreate._tsNameplateCreate = nil
    end
end

local function fishBase(item)
    local full = item:getFullType()
    if fishCN[full] then return fishCN[full] end
    return nil
end

local function fixFishName(item)
    if not item then return end
    local name = item:getName()
    if type(name) ~= "string" then return end
    local size, _, length = name:match("^(%a+) (.-) %- (%d+)cm$")
    if not size then return end
    local base = fishBase(item)
    if not base then return end
    local sz = sizeCN[size] or size
    item:setName(sz .. base .. " - " .. length .. "cm")
end

local function fixWildName(item)
    if not item then return end
    local full = item:getFullType()
    local base = wildCN[full]
    if not base then
        local name = item:getName()
        if type(name) ~= "string" then return end
        base = name:gsub("%s*%b()$", "")
    end
    item:setName(base .. "（野生）")
end

local function install()
    if Fish and Fish.createFish and not Fish._tsNameFix then
        Fish._tsNameFix = true
        local original = Fish.createFish
        function Fish:createFish(item)
            local result = original(self, item)
            local ok = pcall(fixFishName, result)
            return result
        end
    end

    if forageSystem and forageSystem.doWildFoodSpawn and not forageSystem._tsNameFix then
        forageSystem._tsNameFix = true
        local original = forageSystem.doWildFoodSpawn
        function forageSystem.doWildFoodSpawn(character, inventory, itemDef, items)
            local result = original(character, inventory, itemDef, items)
            if items then
                for i = 0, items:size() - 1 do
                    pcall(fixWildName, items:get(i))
                end
            end
            return result
        end
    end
end

install()
installNameplateCreate()
if isClient() then
    Events.OnPlayerUpdate.Add(onPlayerUpdateNameplates)
end
if not Fish or not Fish._tsNameFix or not forageSystem or not forageSystem._tsNameFix
    or not ItemCodeOnCreate or not ItemCodeOnCreate._tsNameplateCreate then
    Events.OnGameStart.Add(install)
    Events.OnGameStart.Add(installNameplateCreate)
end
