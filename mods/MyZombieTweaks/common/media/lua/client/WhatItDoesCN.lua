--[[
WhatItDoesCN - Simplified Chinese for the What It Does panel.

What It Does (Workshop 3823732502) hardcodes its English lines in
WID_Info.lua and WID_Tags.lua. It builds the finished lines in WID.linesFor()
and both the vanilla crafting window and Neat Crafting render those lines, so
translating the returned table covers every What It Does panel without editing
the Workshop mod.

This file only changes display text. It does not touch recipe logic, items,
containers, networking or the server.
]]--

if not isClient() then
    return
end

local exact = {
    ["No extra info found for this recipe"] = "此配方没有额外信息",
    ["When placed:"] = "放置后：",
    ["Crafting station"] = "制作站",
    ["Crafting station, unlocks"] = "制作站，可解锁",
    ["Processes items on its own"] = "自行处理物品",
    ["Processes items on its own over time"] = "随时间自行处理物品",
    ["Dries items over time"] = "随时间干燥物品",
    ["Ferments liquids over time"] = "随时间发酵液体",
    ["Ferments / mashes"] = "发酵／捣碎",
    ["Furnace, smelts"] = "熔炉，可熔炼",
    ["Furnace: smelts metal inside it (needs fuel)"] = "熔炉：熔炼内部的金属（需要燃料）",
    ["Furnace: smelts and heats items with fuel"] = "熔炉：用燃料熔炼并加热物品",
    ["Fire: cooks food and boils water inside it (needs fuel)"] = "火源：烹饪食物并烧水（需要燃料）",
    ["Fire: heats the room, cooks food inside it (needs fuel)"] = "火源：给房间供暖并烹饪食物（需要燃料）",
    ["Fire: cooks food inside it (needs fuel)"] = "火源：烹饪食物（需要燃料）",
    ["Stove: heats the room, cooks food inside it (needs fuel)"] = "炉灶：给房间供暖并烹饪食物（需要燃料）",
    ["Grill: cooks food inside it (needs fuel)"] = "烤架：烹饪食物（需要燃料）",
    ["Grill: cooks food inside it (needs propane)"] = "烤架：烹饪食物（需要丙烷）",
    ["Oven: cooks food inside it (needs power)"] = "烤箱：烹饪食物（需要电力）",
    ["Microwave: cooks food inside it (needs power)"] = "微波炉：烹饪食物（需要电力）",
    ["Toaster: toasts food (needs power)"] = "烤面包机：烘烤食物（需要电力）",
    ["Coffee maker: brews coffee (needs power)"] = "咖啡机：煮咖啡（需要电力）",
    ["Keeps food cold (needs power)"] = "冷藏食物（需要电力）",
    ["Freezes food (needs power)"] = "冷冻食物（需要电力）",
    ["Turns rotten food into compost over time"] = "随时间把腐烂食物变成堆肥",
    ["Washes clothes (needs power and water)"] = "清洗衣物（需要电力和水）",
    ["Dries clothes (needs power)"] = "烘干衣物（需要电力）",
    ["Animal feed and water trough"] = "动物饲料与水槽",
    ["Shelter for a dog"] = "狗的庇护所",
    ["You can sleep in it"] = "可以睡在里面",
    ["You can sit on it"] = "可以坐在上面",
    ["Items can be placed on top (counts as a table)"] = "可在上面放置物品（视为桌子）",
    ["Counts as a crafting surface"] = "可作为制作台面",
    ["Collects rain water"] = "收集雨水",
    ["Gives off light"] = "发出光亮",
    ["Trash can: items put in it can be emptied"] = "垃圾桶：放入的物品可以被清空",
    ["Door: can be opened, closed and locked"] = "门：可以打开、关闭和上锁",
    ["Window: lets light in, can be climbed through"] = "窗户：可透光，可以翻越",
    ["Wall: blocks movement"] = "墙：阻挡移动",
    ["Wall: blocks movement and sight"] = "墙：阻挡移动和视线",
    ["Blocks movement"] = "阻挡移动",
    ["Blocks movement (you can see past it)"] = "阻挡移动（可以看透）",
    ["Tall: can be climbed over (slow, needs fitness)"] = "高：可以翻越（较慢，需要体能）",
    ["Low: can be vaulted over"] = "低：可以翻越",
    ["A sheet rope can be tied to it"] = "可以系上床单绳",
    ["Floor: can be walked on"] = "地板：可以在上面行走",
    ["Shelter: blocks rain"] = "遮蔽物：阻挡雨水",
    ["Can be picked up and moved"] = "可以拾起并移动",
    ["Can be disassembled for materials"] = "可以拆解获取材料",
    ["Light source"] = "光源",
    ["Can bandage wounds"] = "可以包扎伤口",
    ["Poisonous"] = "有毒",
    ["Food:"] = "食物：",
    ["Mood:"] = "心情：",
    ["Storage:"] = "储物：",
    ["Water storage:"] = "储水：",
    ["Bag: holds"] = "背包：容量",
    ["Protection:"] = "防护：",
    ["Warmth:"] = "保暖：",
    ["Hits up to"] = "每次挥击最多命中",
    ["zombies per swing"] = "个僵尸",
    ["Used as:"] = "用途：",
    ["Stays fresh"] = "保鲜",
    ["days, rots after"] = "天，之后腐烂",
    ["days"] = "天",
    ["Crafting station, unlocks"] = "制作站，可解锁",
}

local tags = {
    ["digging"] = "挖掘",
    ["removes stumps"] = "清除树桩",
    ["repair with glue"] = "用胶水修理",
    ["repair with tape"] = "用胶带修理",
    ["repair with epoxy"] = "用环氧树脂修理",
    ["removes barricades"] = "拆除路障",
    ["removes glass"] = "清除玻璃",
    ["digs graves"] = "挖墓",
    ["digs worms"] = "挖蚯蚓",
    ["cuts plants"] = "割植物",
    ["chops trees"] = "砍树",
    ["carves long sticks"] = "削长木棍",
    ["gives long stick"] = "可获得长木棍",
    ["starts fires"] = "生火",
    ["clears ashes"] = "清理灰烬",
    ["makes charcoal"] = "制作木炭",
    ["purifies water"] = "净化水",
    ["siphons gas"] = "抽取汽油",
    ["kills animals"] = "击杀动物",
    ["butchering"] = "屠宰",
    ["fleshing tool"] = "剥皮工具",
    ["knapping tool"] = "打制工具",
    ["cutting tool"] = "切割工具",
    ["heading tool"] = "制头工具",
    ["fishing rod"] = "钓鱼竿",
    ["fishing net"] = "渔网",
    ["fishing hook"] = "鱼钩",
    ["fishing line"] = "鱼线",
    ["fishing spear"] = "鱼叉",
    ["fish meat"] = "鱼肉",
    ["uncut fish"] = "未处理的鱼",
    ["cookable"] = "可烹饪",
    ["microwavable"] = "可微波加热",
    ["toastable"] = "可烘烤",
    ["grilled"] = "烤制",
    ["dried"] = "干燥",
    ["preserved"] = "腌制",
    ["smokable"] = "可熏制",
    ["alcoholic"] = "含酒精",
    ["low alcohol"] = "低酒精",
    ["herbal tea"] = "草药茶",
    ["common mallow"] = "锦葵",
    ["comfrey"] = "聚合草",
    ["plantain"] = "车前草",
    ["wild garlic"] = "野蒜",
    ["seed"] = "种子",
    ["fertilizer"] = "肥料",
    ["compost"] = "堆肥",
    ["compostable"] = "可堆肥",
    ["log"] = "原木",
    ["long stick"] = "长木棍",
    ["wood handle"] = "木柄",
    ["stone"] = "石头",
    ["flint piece"] = "燧石片",
    ["stone maul"] = "石锤",
    ["hammer stone"] = "锤石",
    ["charcoal"] = "木炭",
    ["concrete"] = "混凝土",
    ["glass"] = "玻璃",
    ["broken glass"] = "碎玻璃",
    ["glass bottle"] = "玻璃瓶",
    ["glass bottle small"] = "小玻璃瓶",
    ["jar"] = "罐子",
    ["bowl"] = "碗",
    ["bucket"] = "桶",
    ["metal bucket"] = "金属桶",
    ["tin can"] = "锡罐",
    ["empty can"] = "空罐",
    ["sealed beverage can"] = "密封饮料罐",
    ["can opener"] = "开罐器",
    ["bottle opener"] = "开瓶器",
    ["corkscrew"] = "开塞钻",
    ["screwdriver"] = "螺丝刀",
    ["pipe wrench"] = "管钳",
    ["wrench"] = "扳手",
    ["lug wrench"] = "轮胎扳手",
    ["vise grips"] = "锁定钳",
    ["pliers"] = "钳子",
    ["metalworking pliers"] = "金属加工钳",
    ["bolt cutters"] = "断线钳",
    ["light metal snips"] = "轻型金属剪",
    ["sheet metal snips"] = "金属板剪",
    ["saw"] = "锯子",
    ["metal saw"] = "金属锯",
    ["small saw"] = "小锯",
    ["crude saw"] = "粗制锯",
    ["saw blade"] = "锯片",
    ["repairable sawblade"] = "可修理锯片",
    ["hammer"] = "锤子",
    ["club hammer"] = "大锤",
    ["ball peen hammer"] = "圆头锤",
    ["smithing hammer"] = "锻造锤",
    ["sledgehammer"] = "大锤",
    ["mallet"] = "木槌",
    ["masons chisel"] = "石匠凿",
    ["carpentry chisel"] = "木工凿",
    ["metalworking chisel"] = "金属加工凿",
    ["crude chisel"] = "粗制凿",
    ["awl"] = "锥子",
    ["file"] = "锉刀",
    ["small files"] = "小锉刀",
    ["razor"] = "剃刀",
    ["scissors"] = "剪刀",
    ["shear"] = "剪刀",
    ["hand scythe"] = "手镰",
    ["scythe"] = "镰刀",
    ["pick axe"] = "镐",
    ["meat cleaver"] = "切肉刀",
    ["sharp knife"] = "锋利小刀",
    ["dull knife"] = "钝刀",
    ["fork"] = "叉子",
    ["spoon"] = "勺子",
    ["knife"] = "小刀",
    ["blade"] = "刀刃",
    ["full blade"] = "完整刀刃",
    ["large blade"] = "大型刀刃",
    ["crude blade"] = "粗制刀刃",
    ["forge crude blade"] = "锻造粗制刀刃",
    ["spear head"] = "矛头",
    ["spiked"] = "带刺",
    ["spiked behind"] = "后部带刺",
    ["weapon binding"] = "武器绑带",
    ["simple weapon binding"] = "简易武器绑带",
    ["inferior binding"] = "劣质绑带",
    ["binding"] = "绑带",
    ["firearm"] = "枪械",
    ["ammo"] = "弹药",
    ["ammo case"] = "弹药盒",
    ["shotgun shell"] = "霰弹",
    ["pistol magazine"] = "手枪弹匣",
    ["rifle magazine"] = "步枪弹匣",
    ["magazine"] = "弹匣",
    ["handguard"] = "护木",
    ["optics"] = "光学瞄具",
    ["fast draw"] = "快速拔枪",
    ["reload fast bullets"] = "快速装填子弹",
    ["reload fast shells"] = "快速装填霰弹",
    ["reload fast magazines"] = "快速更换弹匣",
    ["remove bullet"] = "取出子弹",
    ["tinder"] = "引火物",
    ["fire fuel"] = "燃料",
    ["lighter"] = "打火机",
    ["refillable lighter"] = "可补充打火机",
    ["lighter fluid"] = "打火机油",
    ["lit lantern"] = "点燃的提灯",
    ["unlit lantern"] = "未点燃的提灯",
    ["flashlight"] = "手电筒",
    ["flashlight pillar"] = "柱状手电",
    ["lightbar"] = "灯条",
    ["light when attached"] = "安装后发光",
    ["uses battery"] = "使用电池",
    ["car battery"] = "汽车电池",
    ["generator"] = "发电机",
    ["oxygen tank"] = "氧气瓶",
    ["blow torch"] = "喷灯",
    ["welding mask"] = "焊接面罩",
    ["gas mask"] = "防毒面具",
    ["improvised gas mask"] = "简易防毒面具",
    ["gasmask filter"] = "防毒面具滤芯",
    ["respirator"] = "呼吸器",
    ["respirator filter"] = "呼吸器滤芯",
    ["respirator no filter"] = "呼吸器（无滤芯）",
    ["gas mask no filter"] = "防毒面具（无滤芯）",
    ["hazmat suit"] = "防化服",
    ["scba"] = "自给式呼吸器",
    ["scbano tank"] = "自给式呼吸器气瓶",
    ["sewing needle"] = "缝衣针",
    ["knitting needles"] = "编织针",
    ["thimble"] = "顶针",
    ["thread"] = "线",
    ["heavy thread"] = "粗线",
    ["pick aramid thread"] = "拆取芳纶线",
    ["rope"] = "绳子",
    ["twine"] = "细绳",
    ["wire"] = "铁丝",
    ["tape"] = "胶带",
    ["fiberglass tape"] = "玻璃纤维胶带",
    ["glue"] = "胶水",
    ["epoxy"] = "环氧树脂",
    ["duct tape"] = "强力胶带",
    ["leather"] = "皮革",
    ["brain tan"] = "脑鞣皮",
    ["animal bone"] = "动物骨头",
    ["large animal bone"] = "大型动物骨头",
    ["small animal bone"] = "小型动物骨头",
    ["animal skull"] = "动物头骨",
    ["bird skull"] = "鸟头骨",
    ["animal head"] = "动物头",
    ["animal brain"] = "动物大脑",
    ["animal corpse"] = "动物尸体",
    ["feather"] = "羽毛",
    ["egg"] = "蛋",
    ["milk"] = "牛奶",
    ["cheese"] = "奶酪",
    ["flour"] = "面粉",
    ["salt"] = "盐",
    ["sugar"] = "糖",
    ["oil"] = "油",
    ["baking fat"] = "烘焙油脂",
    ["pasta"] = "意大利面",
    ["rice recipe"] = "米饭配方",
    ["pizza sauce"] = "披萨酱",
    ["vinegar"] = "醋",
    ["tobacco"] = "烟草",
    ["chewing tobacco"] = "嚼烟",
    ["rolling paper"] = "卷烟纸",
    ["newspaper"] = "报纸",
    ["newspaper new"] = "新报纸",
    ["newspaper read"] = "读过的报纸",
    ["fancy book"] = "精装书",
    ["picturebook"] = "图画书",
    ["hardcover"] = "精装",
    ["softcover"] = "平装",
    ["hollow book"] = "空心书",
    ["quick read"] = "快速阅读",
    ["write"] = "书写",
    ["pen"] = "钢笔",
    ["red pen"] = "红笔",
    ["blue pen"] = "蓝笔",
    ["green pen"] = "绿笔",
    ["pencil"] = "铅笔",
    ["eraser"] = "橡皮",
    ["paint"] = "油漆",
    ["paintbrush"] = "画笔",
    ["wallpaper"] = "壁纸",
    ["wallpaper paste"] = "壁纸胶",
    ["plaster bucket"] = "石膏桶",
    ["plaster trowel"] = "石膏抹刀",
    ["masons trowel"] = "石匠抹刀",
    ["mortar pestle"] = "研钵和杵",
    ["mixing utensil"] = "搅拌器具",
    ["rolling pin"] = "擀面杖",
    ["grater"] = "刨丝器",
    ["pizza cutter"] = "披萨刀",
    ["can be divided in bowls"] = "可分成碗装",
    ["wet beverage ingredient"] = "湿饮料原料",
    ["can be dyed"] = "可染色",
    ["can be washed"] = "可清洗",
    ["cleans stains"] = "清除污渍",
    ["muffles sneezes"] = "减弱喷嚏声",
    ["helps flu recovery"] = "帮助流感恢复",
    ["breaks when wet"] = "潮湿时损坏",
    ["can be sharpened"] = "可磨利",
    ["compostable"] = "可堆肥",
    ["smeltable"] = "可熔炼",
    ["iron ore"] = "铁矿石",
    ["copper ore"] = "铜矿石",
    ["iron source"] = "铁来源",
    ["copper source"] = "铜来源",
    ["iron material"] = "铁材料",
    ["steel material"] = "钢材料",
    ["scrap metal"] = "废金属",
    ["metal piece"] = "金属件",
    ["small sheet metal"] = "小金属板",
    ["ingot"] = "锭",
    ["bar stock"] = "棒料",
    ["bar stock half"] = "半根棒料",
    ["bar stock quarter"] = "四分之一棒料",
    ["quarter bar stock"] = "四分之一棒料",
    ["pierced bar stock"] = "穿孔棒料",
    ["pierced ingot"] = "穿孔锭",
    ["chunk"] = "碎块",
    ["pierced chunk"] = "穿孔碎块",
    ["block"] = "块",
    ["pierced block"] = "穿孔块",
    ["aluminum"] = "铝",
    ["limestone"] = "石灰石",
    ["clay tool"] = "黏土工具",
    ["tool head"] = "工具头",
    ["wood handle"] = "木柄",
    ["whole tire"] = "完整轮胎",
    ["brake"] = "刹车",
    ["petrol"] = "汽油",
    ["gas mask"] = "防毒面具",
    ["idcard"] = "证件",
    ["dog tag"] = "狗牌",
    ["key ring"] = "钥匙圈",
    ["fits key ring"] = "可挂在钥匙圈",
    ["fits wallet"] = "可放入钱包",
    ["fits toaster"] = "可放入烤面包机",
    ["fits clothing rack"] = "可放入衣架",
    ["building key"] = "建筑钥匙",
    ["car key"] = "车钥匙",
    ["lock"] = "锁",
    ["buckle"] = "带扣",
    ["button"] = "纽扣",
    ["camera"] = "相机",
    ["compass"] = "指南针",
    ["megaphone"] = "扩音器",
    ["harmonica"] = "口琴",
    ["whistle"] = "哨子",
    ["tvremote"] = "电视遥控器",
    ["thermometer"] = "温度计",
    ["tweezers"] = "镊子",
    ["magnifier"] = "放大镜",
    ["sprayer"] = "喷雾器",
    ["puppers"] = "小狗",
    ["vermin"] = "害虫",
    ["tent bed"] = "帐篷床",
    ["tent peg"] = "帐篷钉",
    ["burlap bag"] = "粗布袋",
    ["duffel bag"] = "行李袋",
    ["garbage bag"] = "垃圾袋",
    ["large sack"] = "大袋子",
    ["pillow"] = "枕头",
    ["normal pillow"] = "普通枕头",
    ["long johns"] = "秋裤",
    ["hazmat suit"] = "防化服",
    ["dice"] = "骰子",
    ["dice 2d6"] = "2d6 骰子",
    ["dog tag"] = "狗牌",
    ["jewellery"] = "珠宝",
    ["aerosol"] = "喷雾",
    ["alcoholic"] = "含酒精",
}

local function translateTag(value)
    return tags[value] or value
end

local function translateTags(text)
    local body = text:match("^Used as: (.+)$")
    if not body then
        return nil
    end
    local out = {}
    for item in (body .. ","):gmatch("(.-),%s*") do
        out[#out + 1] = translateTag(item)
    end
    return "用途：" .. table.concat(out, "、")
end

local function translateFood(text)
    local body = text:match("^Food: (.+)$")
    if not body then
        return nil
    end
    local labels = {
        ["hunger"] = "饥饿", ["thirst"] = "口渴", ["calories"] = "卡路里",
        ["carbohydrates"] = "碳水化合物", ["lipids"] = "脂肪", ["protein"] = "蛋白质",
        ["boredom"] = "无聊", ["unhappiness"] = "不快乐", ["stress"] = "压力",
        ["weight"] = "重量", ["kcal"] = "千卡",
    }
    for en, cn in pairs(labels) do
        body = body:gsub("%f[%a]" .. en .. "%f[%A]", cn)
    end
    return "食物：" .. body
end

local function translateMood(text)
    local body = text:match("^Mood: (.+)$")
    if not body then
        return nil
    end
    for en, cn in pairs({ ["boredom"] = "无聊", ["unhappiness"] = "不快乐", ["stress"] = "压力" }) do
        body = body:gsub("%f[%a]" .. en .. "%f[%A]", cn)
    end
    return "心情：" .. body
end

local function translateLine(text)
    if type(text) ~= "string" then
        return text
    end

    local value = exact[text]
    if value then
        return value
    end

    local tagsLine = translateTags(text)
    if tagsLine then
        return tagsLine
    end

    local foodLine = translateFood(text)
    if foodLine then
        return foodLine
    end

    local moodLine = translateMood(text)
    if moodLine then
        return moodLine
    end

    local kind, rest = text:match("^(Ranged weapon: )(.*)$")
    if kind then
        local damage, range, crit = rest:match("damage ([%d%.%-]+), range ([%d%.%-]+), crit ([%d%.%-]+)%%")
        if damage then
            return "远程武器：伤害 " .. damage .. "，攻击距离 " .. range .. "，暴击率 " .. crit .. "%"
        end
    end

    kind, rest = text:match("^(Weapon: )(.*)$")
    if kind then
        local damage, range, crit = rest:match("damage ([%d%.%-]+), range ([%d%.%-]+), crit ([%d%.%-]+)%%")
        if damage then
            return "武器：伤害 " .. damage .. "，攻击距离 " .. range .. "，暴击率 " .. crit .. "%"
        end
    end

    local hits = text:match("^Hits up to (%d+) zombies per swing$")
    if hits then
        return "每次挥击最多命中 " .. hits .. " 个僵尸"
    end

    local w, h = text:match("^Size: ([%d%.]+) x ([%d%.]+) tiles$")
    if w then
        return "尺寸：" .. w .. " × " .. h .. " 格"
    end

    local bite, scratch = text:match("^Protection: bite ([%d%.]+), scratch ([%d%.]+)$")
    if bite then
        return "防护：咬伤 " .. bite .. "，抓伤 " .. scratch
    end

    local warmth = text:match("^Warmth: (.+)$")
    if warmth then
        warmth = warmth:gsub("insulation", "隔热"):gsub("wind", "防风"):gsub("water", "防水")
        return "保暖：" .. warmth
    end

    local cap, reduction = text:match("^Bag: holds ([%d%.]+), carried weight %-(%d+)%%$")
    if cap then
        return "背包：容量 " .. cap .. "，负重减少 " .. reduction .. "%"
    end

    local liquid = text:match("^Holds ([%d%.]+) L of liquid$")
    if liquid then
        return "可容纳 " .. liquid .. " 升液体"
    end

    local fresh, rotten = text:match("^Stays fresh ([%d%.]+) days, rots after ([%d%.]+) days$")
    if fresh then
        return "保鲜 " .. fresh .. " 天，之后 " .. rotten .. " 天腐烂"
    end

    local taught = text:match("^Teaches (%d+) recipe%(s?%)$")
    if taught then
        return "可教授 " .. taught .. " 个配方"
    end

    local pages = text:match("^(%d+) pages$")
    if pages then
        return pages .. " 页"
    end

    local recipes = text:match("^Crafting station, unlocks %((%d+) recipes?%):$")
    if recipes then
        return "制作站，可解锁（" .. recipes .. " 个配方）："
    end

    local storage, stored = text:match("^Storage %((.-)%): (.+)$")
    if storage then
        return "储物（" .. storage .. "）：" .. stored
    end

    return text
end

local function install()
    if not WID or not WID.linesFor or WID._cnInstalled then
        return
    end
    WID._cnInstalled = true
    local original = WID.linesFor
    function WID.linesFor(...)
        local lines = original(...)
        if type(lines) == "table" then
            for _, line in ipairs(lines) do
                if type(line) == "table" and type(line.text) == "string" then
                    line.text = translateLine(line.text)
                end
            end
        end
        return lines
    end
end

install()
if not WID or not WID._cnInstalled then
    Events.OnGameStart.Add(install)
end