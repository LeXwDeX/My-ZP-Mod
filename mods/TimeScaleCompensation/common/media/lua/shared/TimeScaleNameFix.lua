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

Newspapers are the same pattern: ItemCodeOnCreate.onCreateOldNewspaper builds
"Old Newspaper: <title>" with the server's language and stores it as a custom
name. The file maps the baked English title back to the CN IGUI_NewspaperTitle_*
text, rewrites the name on creation, and refreshes inventory panes so existing
items show Chinese too.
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

-- Old newspapers are special too: ItemCodeOnCreate.onCreateOldNewspaper picks a
-- random title, formats IGUI_Newspaper_Name with the server's language and
-- stores the result as a custom item name. The stored title is English, so map
-- the baked EN title back to the CN IGUI_NewspaperTitle_* text and keep the
-- item's own name Chinese. collectibleKey is left untouched so reading works.
local newspaperTitleCN = {
    ["Bowling Green Post"] = "鲍林格林邮报",
    ["Brandenburg Bugle"] = "勃兰登堡号角",
    ["Christian Bulletin"] = "基督公报",
    ["Evansville Post"] = "埃文斯维尔邮报",
    ["The Kentucky Herald"] = "肯塔基先驱报",
    ["Kentucky Observer"] = "肯塔基观察家",
    ["Knox Frontline"] = "诺克斯前线",
    ["Knox Knews"] = "诺克斯新闻",
    ["Louisville Student"] = "路易斯维尔学生报",
    ["Louisville Sun"] = "路易斯维尔太阳报",
    ["Louisville Sun Times"] = "路易斯维尔太阳时报",
    ["Muldraugh Messenger"] = "马尔德劳消息报",
    ["The National Dispatch"] = "国家快报",
    ["National Finance"] = "国家财经",
    ["Owensboro Outsider"] = "欧文斯伯勒局外人报",
    ["Paducah Post"] = "帕迪尤卡邮报",
    ["The Cincinnati Times"] = "辛辛那提时报",
    ["The Kentucky Defender"] = "肯塔基卫士",
    ["The Knox Frontline"] = "诺克斯前线",
    ["The Lexington Voice"] = "列克星敦之声",
    ["The London Post"] = "伦敦邮报",
    ["The Louisville Bear"] = "路易斯维尔熊报",
    ["The Louisville Student"] = "路易斯维尔学生报",
    ["Wall Street Insider"] = "华尔街内幕",
    ["Washington Herald"] = "华盛顿先驱报",
}


-- English vehicle name -> CN IGUI_VehicleName* text (generated from EN/CN IG_UI.json).
local vehicleNameCN = {
    ["Ambulance"] = "救护车",
    ["Chevalier Nyala"] = "骑士·林羚",
    ["Bulletin Sheriff Chevalier Nyala"] = "骑士·林羚 (警长)",
    ["State Trooper Chevalier Nyala"] = "骑士·林羚 (州警)",
    ["LCPD Chevalier Nyala"] = "骑士·林羚 (LCPD)",
    ["Muldraugh Police Chevalier Nyala"] = "骑士·林羚 (马尔德劳)",
    ["Police Chevalier Nyala"] = "骑士·林羚 (警用版)",
    ["Ranger Chevalier Nyala"] = "骑士·林羚 (护林员)",
    ["Wrecked Chevalier Nyala"] = "损毁的骑士·林羚",
    ["Mercia Lang 4000"] = "麦西亚·朗 4000",
    ["Wrecked Mercia Lang 4000"] = "损毁的麦西亚·朗 4000",
    ["Wrecked Masterson Horizon"] = "损毁的马斯特·地平线",
    ["Wrecked Chevalier Dart"] = "损毁的骑士·飞镖",
    ["Chevalier Cerise Wagon"] = "骑士·樱桃旅行车",
    ["Wrecked Chevalier Cerise Wagon"] = "损毁的骑士·樱桃旅行车",
    ["Taxi"] = "出租车",
    ["Knox Distillery"] = "诺克斯酒厂",
    ["Lectromax"] = "极电制造",
    ["Mass-Genfac"] = "万民制造",
    ["McCoy Logging"] = "麦考伊伐木公司",
    ["Dash Elite"] = "飞驰·精英",
    ["Chevalier Primani"] = "骑士·普里马尼",
    ["Louisville Police Dash Elite"] = "飞驰·精英 (路易斯维尔)",
    ["Meade Sheriff Dash Elite"] = "飞驰·精英 (米德县警)",
    ["West Point Police Dash Elite"] = "飞驰·精英 (西点)",
    ["Dash Rancher"] = "飞驰·牧场主",
    ["Wrecked Dash Rancher"] = "损毁的飞驰·牧场主",
    ["Chevalier D6"] = "骑士·D6",
    ["JP Landscaping Chevalier D6"] = "骑士·D6 (园艺)",
    ["Airport Chevalier D6"] = "骑士·D6 (机场)",
    ["Airport Security Chevalier D6"] = "骑士·D6 (机场安保)",
    ["Fire Department Chevalier D6"] = "骑士·D6 (消防局)",
    ["Fossoil Chevalier D6"] = "骑士·D6 (福索石油)",
    ["Ranger Chevalier D6"] = "骑士·D6 (护林员)",
    ["Wrecked Chevalier D6"] = "损毁的骑士·D6",
    ["McCoy Chevalier D6"] = "骑士·D6 (麦考伊)",
    ["Dash Bulldriver"] = "飞驰·斗牛士",
    ["Bricking It Dash Bulldriver"] = "飞驰·斗牛士 (工程)",
    ["Builder's Dash Bulldriver"] = "飞驰·斗牛士 (建筑)",
    ["Calloway Landscaping Dash Bulldriver"] = "飞驰·斗牛士 (卡洛威园艺)",
    ["Helton Metalworking Dash Bulldriver"] = "飞驰·斗牛士",
    ["Kimbler Konstruction Dash Bulldriver"] = "飞驰·斗牛士",
    ["Carpenter's Dash Bulldriver"] = "飞驰·斗牛士 (木工)",
    ["Fire Department Dash Bulldriver"] = "飞驰·斗牛士 (消防局)",
    ["Fossoil Dash Bulldriver"] = "飞驰·斗牛士 (福索石油)",
    ["Kentucky Lumber Dash Bulldriver"] = "飞驰·斗牛士 (木材运输)",
    ["LCPD Dash Bulldriver"] = "飞驰·斗牛士 (LCPD)",
    ["Police Dash Bulldriver"] = "飞驰·斗牛士 (警用)",
    ["Ranger Dash Bulldriver"] = "飞驰·斗牛士 (护林员)",
    ["Wrecked Dash Bulldriver"] = "损毁的飞驰·斗牛士",
    ["State Trooper Dash Bulldriver"] = "飞驰·斗牛士 (州警)",
    ["March Ridge Construction Dash Bulldriver"] = "飞驰·斗牛士 (三月岭工程车)",
    ["McCoy Dash Bulldriver"] = "飞驰·斗牛士 (麦考伊)",
    ["Metalworker's Dash Bulldriver"] = "飞驰·斗牛士 (金工)",
    ["Welding by Camille Dash Bulldriver"] = "飞驰·斗牛士",
    ["Van Yings Wood Dash Bulldriver"] = "飞驰·斗牛士",
    ["Police"] = "警用车",
    ["Postal"] = "邮政运输车",
    ["Race Car"] = "赛车",
    ["Franklin All-Terrain"] = "富兰克林·全地形",
    ["Wrecked Franklin All-Terrain"] = "损毁的富兰克林·全地形",
    ["Chevalier Dart"] = "骑士·飞镖",
    ["Masterson Horizon"] = "马斯特·地平线",
    ["Chevalier Cossette"] = "骑士·珂赛特",
    ["Chevalier Step Van"] = "骑士·运输者",
    ["Airport Catering Chevalier Step Van"] = "骑士·运输者 (机场勤务)",
    ["Mail Chevalier Step Van"] = "骑士·运输者 (邮政)",
    ["Wrecked Chevalier Step Van"] = "损毁的骑士·运输者",
    ["Cereal Delivery Chevalier Step Van"] = "骑士·运输者 (谷物配送)",
    ["Citr8 Chevalier Step Van"] = "骑士·运输者 (商用版)",
    ["Complete Repair Shop Chevalier Step Van"] = "骑士·运输者 (汽修)",
    ["Genuine Beer Chevalier Step Van"] = "骑士·运输者 (啤酒运输)",
    ["KY Herald Chevalier Step Van"] = "骑士·运输者 (新闻)",
    ["Huang's Laundry Chevalier Step Van"] = "骑士·运输者 (洗衣店)",
    ["Jorgensen Chevalier Step Van"] = "骑士·运输者",
    ["Louisville Motorshop Chevalier Step Van"] = "骑士·运输者",
    ["Louisville SWAT Chevalier Step Van"] = "骑士·运输者 (SWAT)",
    ["Marine Bites Chevalier Step Van"] = "骑士·运输者 (海军陆战队)",
    ["Mechanic's Chevalier Step Van"] = "骑士·运输者",
    ["Plonkies Chevalier Step Van"] = "骑士·运输者 (蛋黄夹心卷)",
    ["Randi's Plants Chevalier Step Van"] = "骑士·运输者 (园艺)",
    ["Scarlet Oak Chevalier Step Van"] = "骑士·运输者 (赤橡酒厂)",
    ["South Eastern Hospitality Chevalier Step Van"] = "骑士·运输者",
    ["South Eastern Paint Chevalier Step Van"] = "骑士·运输者",
    ["USL Chevalier Step Van"] = "骑士·运输者 (USL)",
    ["Zippee Chevalier Step Van"] = "骑士·运输者 (兹裴便利店)",
    ["Trailer"] = "拖车",
    ["Horse trailer"] = "马拖车",
    ["Livestock Trailer"] = "牲畜拖车",
    ["Franklin Valuline"] = "富兰克林·瓦卢林",
    ["Beckman's Building Franklin Valuline"] = "富兰克林·瓦卢林 (建筑)",
    ["Brewster & Harbin Franklin Valuline"] = "富兰克林·瓦卢林 (Brewster & Harbin)",
    ["Builder's Franklin Valuline"] = "富兰克林·瓦卢林 (建筑)",
    ["Carpenter's Franklin Valuline"] = "富兰克林·瓦卢林 (木工)",
    ["Coast 2 Coast Franklin Valuline"] = "富兰克林·瓦卢林 (东西海岸轮胎)",
    ["Deer Valley Power Franklin Valuline"] = "富兰克林·瓦卢林 (鹿谷电力)",
    ["Fossoil Franklin Valuline"] = "富兰克林·瓦卢林 (福索石油)",
    ["Garden Gods Franklin Valuline"] = "富兰克林·瓦卢林 (花园仙人)",
    ["Gardener's Franklin Valuline"] = "富兰克林·瓦卢林 (园艺)",
    ["John McCoy Woodworking Franklin Valuline"] = "富兰克林·瓦卢林 (麦考伊)",
    ["Jones Fabrication Franklin Valuline"] = "富兰克林·瓦卢林 (琼斯制造)",
    ["Kerr Homes Franklin Valuline"] = "富兰克林·瓦卢林 (克尔置业)",
    ["Knob Creek Gas Franklin Valuline"] = "富兰克林·瓦卢林 (诺布溪燃气)",
    ["Knox Telecommunications Franklin Valuline"] = "富兰克林·瓦卢林 (诺克斯电信)",
    ["Korshunov's Car Center Franklin Valuline"] = "富兰克林·瓦卢林 (Korshunov 汽车中心)",
    ["Louisville Landscaping Franklin Valuline"] = "富兰克林·瓦卢林 (园艺)",
    ["Mail Franklin Valuline"] = "富兰克林·瓦卢林 (邮政)",
    ["McCoy Franklin Valuline"] = "富兰克林·瓦卢林 (麦考伊)",
    ["Mechanic's Franklin Valuline"] = "富兰克林·瓦卢林 (机械)",
    ["Melting Point Metal Franklin Valuline"] = "富兰克林·瓦卢林 (焊接)",
    ["Metalheads Franklin Valuline"] = "富兰克林·瓦卢林 (金属狂人)",
    ["Metalworker's Franklin Valuline"] = "富兰克林·瓦卢林 (金工)",
    ["Michele's Woodshop Franklin Valuline"] = "富兰克林·瓦卢林 (Michele 木工)",
    ["Mobile Mechanics Franklin Valuline"] = "富兰克林·瓦卢林 (移动机械)",
    ["Moore Mechanics Franklin Valuline"] = "富兰克林·瓦卢林 (Moore 机械)",
    ["Old Mill Water Company Franklin Valuline"] = "富兰克林·瓦卢林",
    ["Penn S. Ham Construction Franklin Valuline"] = "富兰克林·瓦卢林",
    ["Platt Auto Repair Franklin Valuline"] = "富兰克林·瓦卢林",
    ["Plugged In Electrics Franklin Valuline"] = "富兰克林·瓦卢林",
    ["LBMW Radio Van"] = "LBMW 卫星广播车",
    ["Triple-N Van"] = "3N 卫星广播车",
    ["Riverside Fabrication Franklin Valuline"] = "富兰克林·瓦卢林 (河畔制造)",
    ["Rosewoodworking Franklin Valuline"] = "富兰克林·瓦卢林 (罗斯伍德工业)",
    ["Schwab Sheet Metal Franklin Valuline"] = "富兰克林·瓦卢林",
    ["Airport Franklin Valuline"] = "富兰克林·瓦卢林 (机场勤务)",
    ["Creature Cruiser"] = "造物巡洋舰",
    ["The Lady Delighter"] = "淑女之悦",
    ["Prisoner Transport Franklin Valuline"] = "富兰克林·瓦卢林 (囚犯运输车)",
    ["Quantum Vessel"] = "量子飞船",
    ["Mesmer Wagon"] = "迷幻马车",
    ["Valkyrie's Spear"] = "女武神之枪",
    ["Spiffo Van"] = "斯皮福货车",
    ["Trey Baines Franklin Valuline"] = "富兰克林·瓦卢林",
    ["Uncloggers Franklin Valuline"] = "富兰克林·瓦卢林",
    ["Utility Franklin Valuline"] = "富兰克林·瓦卢林",
    ["Greenes Franklin Valuline"] = "富兰克林·瓦卢林",
    ["WP Carpentry Franklin Valuline"] = "富兰克林·瓦卢林",
    ["Bug Wipers Franklin Valuline"] = "富兰克林·瓦卢林 (除虫)",
    ["Knox Distillery Franklin Valuline"] = "富兰克林·瓦卢林 (诺克斯酒厂)",
    ["Lectromax Franklin Valuline"] = "富兰克林·瓦卢林 (极电制造)",
    ["Mass GenFac Franklin Valuline"] = "富兰克林·瓦卢林 (万民制造)",
    ["Transit Franklin Valuline"] = "富兰克林·瓦卢林 (客运)",
    ["Volt Mojo Franklin Valuline"] = "富兰克林·瓦卢林",
}
local function translateNewspaper(item)
    if not item then return end

    local full
    local ok = pcall(function() full = item:getFullType() end)
    if not ok or full ~= "Base.Newspaper" then return end

    local name
    ok = pcall(function() name = item:getName() end)
    if not ok or type(name) ~= "string" then return end

    local title = name:match("^Old Newspaper:%s*(.+)$")
    if not title then return end

    local cn = newspaperTitleCN[title] or title
    pcall(function() item:setName("报纸：" .. cn) end)
end

local function translateVehicleKey(item)
    if not item then return end

    local full
    local ok = pcall(function() full = item:getFullType() end)
    if not ok or full ~= "Base.CarKey" then return end

    local name
    ok = pcall(function() name = item:getName() end)
    if not ok or type(name) ~= "string" then return end

    local en = name:match("^Vehicle Key%s*%-%s*(.+)$")
    if not en then return end

    local cn = vehicleNameCN[en]
    if not cn then return end
    pcall(function() item:setName("车钥匙 - " .. cn) end)
end

-- Vanilla EN names both licorice items "Licorice"; the item can arrive with that
-- plain name baked as a custom name (server-side creation or old save), so map
-- the full type back to the CN item name.
local licoriceCN = {
    ["Base.LicoriceBlack"] = "黑甘草糖",
    ["Base.LicoriceRed"] = "红甘草糖",
    ["Base.Licorice"] = "甘草糖",
}

local function translateLicorice(item)
    if not item then return end

    local full
    local ok = pcall(function() full = item:getFullType() end)
    if not ok then return end
    local cn = licoriceCN[full]
    if not cn then return end

    local name
    ok = pcall(function() name = item:getName() end)
    if not ok or name ~= "Licorice" then return end
    pcall(function() item:setName(cn) end)
end

local function scanInventoryForNameplates(inv, depth)
    if not inv or depth > 3 then return end

    local ok, items = pcall(function() return inv:getItems() end)
    if not ok or not items then return end

    for i = 0, items:size() - 1 do
        local item = items:get(i)
        pcall(translateNameplate, item)
        pcall(translateNewspaper, item)
        pcall(translateVehicleKey, item)
        pcall(translateLicorice, item)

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

local function installNewspaperCreate()
    if not ItemCodeOnCreate or not ItemCodeOnCreate.onCreateOldNewspaper then return end
    if ItemCodeOnCreate._tsNewspaperCreate then return end

    local ok = pcall(function()
        ItemCodeOnCreate._tsNewspaperCreate = true
        local original = ItemCodeOnCreate.onCreateOldNewspaper
        ItemCodeOnCreate.onCreateOldNewspaper = function(item)
            local result = original(item)
            pcall(translateNewspaper, item)
            return result
        end
    end)
    if not ok then
        ItemCodeOnCreate._tsNewspaperCreate = nil
    end
end

-- Existing newspapers already carry the English custom name. Rewrite them when
-- an inventory pane refreshes, which covers loot containers as well as the
-- player's own inventory. Only the display name changes; collectibleKey (used
-- for the readable newspaper text) is untouched.
local function translateContainerNewspapers(container)
    if not container then return end

    local ok, items = pcall(function() return container:getItems() end)
    if not ok or not items then return end

    for i = 0, items:size() - 1 do
        local item = items:get(i)
        pcall(translateNewspaper, item)
        pcall(translateVehicleKey, item)
        pcall(translateLicorice, item)
    end
end

local function installNewspaperUI()
    if not isClient() then return end
    if not ISInventoryPane or not ISInventoryPane.refreshContainer then return end
    if ISInventoryPane._tsNewspaperRefresh then return end

    local ok = pcall(function()
        ISInventoryPane._tsNewspaperRefresh = true
        local original = ISInventoryPane.refreshContainer
        function ISInventoryPane:refreshContainer()
            pcall(translateContainerNewspapers, self.inventory)
            return original(self)
        end
    end)
    if not ok or not ISInventoryPane._tsNewspaperRefresh then
        ISInventoryPane._tsNewspaperRefresh = nil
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
installNewspaperCreate()
installNewspaperUI()
if isClient() then
    Events.OnPlayerUpdate.Add(onPlayerUpdateNameplates)
end
if not Fish or not Fish._tsNameFix or not forageSystem or not forageSystem._tsNameFix
    or not ItemCodeOnCreate or not ItemCodeOnCreate._tsNameplateCreate
    or not ItemCodeOnCreate._tsNewspaperCreate then
    Events.OnGameStart.Add(install)
    Events.OnGameStart.Add(installNameplateCreate)
    Events.OnGameStart.Add(installNewspaperCreate)
end
if isClient() then
    Events.OnGameStart.Add(installNewspaperUI)
end
