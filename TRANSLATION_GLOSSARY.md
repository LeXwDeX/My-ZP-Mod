# 翻译词典

汉化统一用词的唯一来源。新写或修改任何中文文字（`Translate/CN`）前先查这里；词典没有的词，先查游戏自带中文，再把定下的叫法补进来。只管显示文字，不改物品 ID。

- **优先级**：游戏自带中文 > 本词典 > 自拟。物品名、技能名必须和游戏里显示的一模一样，玩家才能对上号。
- **“不要用”一栏会自动检查**：`tools/verify_checks.py` 的 `glossary` 检查扫描 `Translate/CN` 全部文字，出现就报错。多个词用“、”隔开，只写不会误伤别的词的写法。
- **改词**：改这张表，再把已有文字一起改掉。暂时改不了的旧文字，把键写进最后一节。

## 游戏通用

|英文|中文|不要用|说明|
|-|-|-|-|
|Zombie|僵尸|丧尸|游戏自带中文以“僵尸”为主|
|Horde|尸群|||
|Sprinter|冲刺者|||
|Safehouse|安全屋|||
|Inventory|背包|||
|Right-click|右键点击|右键单击||
|Options > Mods|选项 > 模组|||
|Add / Remove Weapon Upgrade|安装配件 / 移除配件||右键菜单原文|

## 技能

|英文|中文|不要用|说明|
|-|-|-|-|
|Long Blade / Short Blade|长刀 / 短刀|长刃、短刃||
|Long Blunt / Short Blunt|长棍 / 短棍|长钝器、短钝器||
|Axe / Spear|斧头 / 长矛|||
|Electrical|电工|||
|Welding|金工|||
|Mechanics|技工||车辆维修技能|
|Carpentry / Masonry|木工 / 石工|||
|Blacksmithing / Smelting|锻造 / 熔炼|||
|Tailoring|缝纫|||
|Foraging / Trapping|搜寻 / 诱捕|||
|Farming / Animal Care|农业 / 畜牧|||
|Maintenance|维护|||
|Aiming / Reloading|瞄准 / 装填|||
|Nimble / Lightfooted / Sneaking|灵活 / 轻巧 / 潜行|||
|Fitness / Strength|体格 / 力量|||

## 物品与材料

|英文|中文|不要用|说明|
|-|-|-|-|
|Scrap Electronics|电子废料|||
|Amplifier|扬声器||`Base.Amplifier`；游戏就这么叫，不写“放大器”|
|Radio Receiver|无线电接收器|||
|Door Hinge|门铰链||`Base.Hinge`|
|Duct Tape|管道胶带|布基胶带、强力胶带|`Base.DuctTape`；普通“胶带”是 `Base.Scotchtape`|
|Electrical Wire / Wire|电线 / 铁丝||`Base.ElectricWire` / `Base.Wire`，不能混用|
|Steel Sheet / Small Steel Sheet|金属板 / 小金属板|||
|Scrap Metal|金属废料||`Base.ScrapMetal`|
|Iron Pipe / Steel Rod|金属管 / 金属棒|||
|Car Battery|汽车电池|汽车电瓶|`Base.CarBattery1`|
|Screwdriver|螺丝刀|螺丝起子||
|Crowbar|撬棍|||
|Welding Torch|丙烷喷灯||`Base.BlowTorch`|
|Rag|碎布条||`Base.RippedSheets`|
|Shotgun|霰弹枪|散弹枪||

## 地图素材（LiuDing_Tiles、Rocco's Tiles）

|英文|中文|不要用|说明|
|-|-|-|-|
|Portable TV|便携电视机|||
|Vintage Television|老式电视机|||
|IBC Container|吨桶|||
|Oil Barrel|油桶|||
|Plastic Barrel|塑料桶|||

## 地名

|英文|中文|不要用|说明|
|-|-|-|-|
|Louisville|路易斯维尔|路易维尔||
|Muldraugh|马尔德劳|||
|West Point|西点|||
|Riverside|河畔镇|||
|Rosewood|罗斯伍德|||
|March Ridge|三月岭|||
|Fallas Lake|法拉斯湖|||
|Brandenburg|勃兰登堡|布兰登堡||
|Ekron|以革伦|||
|Irvington|欧文顿|||
|Echo Creek|回音溪|||
|Valley Station|山谷站|||
|Coalfield|煤田镇|||

## 光剑模组（Sable de Luz）

|英文|中文|不要用|说明|
|-|-|-|-|
|Lightsaber|光剑|光刃剑||
|Double-bladed lightsaber|双刃光剑|||
|Blade / Hilt|剑刃 / 剑柄|||
|Emitter / Switch / Grip / Pommel|发射器 / 开关 / 握柄 / 柄尾||剑柄四个部件|
|Kyber crystal|凯伯水晶|开伯水晶、凯博水晶||
|Dormant / Cracked crystal|沉睡的 / 裂纹|||
|Attune / Purify|共鸣 / 净化|||
|The Force|原力|||
|Force echo|原力回响|||
|Jedi|绝地|杰迪||
|Padawan|学徒|帕达万||
|Jedi Knight / Master / Grand Master|绝地武士 / 绝地大师 / 绝地宗师|||
|Push / Speed|推击 / 加速|||
|Chaos / Lightning|混沌 / 闪电|||
|Telekinesis|念力|||
|Freeze / Sense / Control|冰冻 / 感知 / 控制|||
|Thrust / Spin / Force Leap|突刺 / 旋斩 / 原力跃击|||
|Finisher|终结技|||
|Scout droid|侦察机器人|||
|AI core / Power cell|AI 核心 / 能量电池|||
|Archive / Journal / Quest log|档案 / 日记 / 任务日志|||
|Sith / Sith Apprentice / Sith Lord|西斯 / 西斯学徒 / 西斯尊主|||
|Jedi Order / Inquisitorius|绝地武士团 / 审判庭|||
|Inquisitor / High Inquisitor|审判官 / 高阶审判官|||
|Ilen / Lord Karvoss / Naveth / Walter|伊伦 / 卡沃斯尊主 / 娜薇丝 / 沃尔特||娜薇丝是男性，用“他”|
|The Burned One / The Listener|焚身者 / 聆听者|||
|Temple Guard / Elder Temple Guard|圣殿守卫 / 圣殿长老守卫|||
|Sentinel / Elder Sentinel|哨卫 / 长老哨卫|||
|Hidden Temple / Buried Temple|隐秘圣殿 / 地下圣殿|||
|Heart / Holocron / Pillar|心核 / 全息仪 / 石柱|||
|Trials of the Knight / Rule of Two|武士试炼 / 二人法则|||
|Guard / Parry / Clash|格挡 / 招架 / 拼剑||perfect parry 是“完美招架”|
|Medium / Agile / Strong style|标准剑式 / 敏捷剑式 / 强力剑式|||
|Lightsaber pike|光剑长戟|||
|Blaster / Blaster cell|爆能枪 / 爆能枪能量匣|||
|Blaster rifle / carbine|爆能步枪 / 爆能短步枪|||
|Purge Trooper / Staff Trooper|清洗士兵 / 持杖士兵|||
|Locator / Onboard recorder / Comlink|定位器 / 舰载记录仪 / 通讯器|||
|Communicator (crafted)|通讯模块|||
|Skates|轮滑鞋|滑轮||
|The Tide / Feint|尸潮 / 佯攻|潮汐、假动作||
|One's own Master|师父||称呼自己的老师时不写成大师；等级“绝地大师”不变|

## 生化危机怪物（Resident Evil BOWs）

|英文|中文|不要用|说明|
|-|-|-|-|
|B.O.W.|B.O.W.||保留原文；选项页标题写“生化危机怪物”|
|Boss|Boss||名字后的“ (Boss)”必须是半角括号加前导空格，模组会按原样截掉它|
|Cerberus / Zombie Dog|地狱犬 / 僵尸犬|||
|Hunter / Beta / Gamma|猎杀者 / 猎杀者 β / 猎杀者 γ|||
|Chimera|奇美拉|||
|Tyrant / Mr. X / Nemesis|暴君 / X 先生 / 追踪者|||
|Lisa Trevor|丽莎·特雷沃|||
|Web Spinner / Black Tiger|织网巨蛛 / 黑虎巨蛛|||
|Licker|舔食者|||
|Ivy|常春藤怪|||
|G (stage 1) / G-Adult|G（第一形态） / G 成体|||
|Drain Deimos|吸血巨蚤|||
|Pale Head / Crimson Head|苍白僵尸 / 红头僵尸|||
|Parasite Zombie|寄生僵尸|||
|Bounty|赏金||击杀怪物得到的商店货币|
|Spawn chance / Spawn places|刷新几率 / 刷新地点|||

## 暴乱余波（Aftermath）

|英文|中文|不要用|说明|
|-|-|-|-|
|Aftermath|暴乱余波（Aftermath）||模组选项页的标题由上游写死为 Aftermath，所以保留英文名|
|Barricade（街上）|街垒||钉在门窗上的仍按原版译法|
|Roadblock|路障|||

## 动态前哨站（Dynamic Outposts）

|英文|中文|不要用|说明|
|-|-|-|-|
|Outpost|前哨站||模组名“动态前哨站”|
|Infested location / Satellite|感染地点 / 外围感染点|||
|Claim / Abandon|占领 / 放弃|||
|Loot (reward)|物资|||
|Supply crate|补给箱|||
|Bandits|土匪|||
|Rally point|僵尸集结点|||

## 末日铁道（IronRoads）

|英文|中文|不要用|说明|
|-|-|-|-|
|Train|火车|||
|Take apart / Dismantle|拆解||沿用模组自带中文|
|Wreck|残骸||同上|
|Hammer / Wrench|锤子 / 扳手||同上|
|Admin|管理员|||

## 待改的旧文字

这些键里还有“不要用”的词，下次发布时顺手改掉并从这里删除；不得新增。

目前没有。
