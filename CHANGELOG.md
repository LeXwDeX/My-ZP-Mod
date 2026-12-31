# Changelog

## 0.3.89（2026-12-31）

- 修复：光剑模组“修复通讯器”任务要去的飞船残骸不见了。用旧版模组开局的角色，残骸只存在于自己的电脑上，重新进服就没了；现在走近时由服务端在原处补上，原处被占就放到旁边，任务地点跟着改（光剑模组 2.95.1-mz2）。用户报告。
- 文字：该任务的提示不再让玩家把通讯器装给机器人（联机没有机器人），改成实际做法。
- 验证：任务自动测试通过；没有在游戏里实测。

## 0.3.88（2026-12-31）

- 修复：安瑞斯军营里有两个房间一直没电、灯的开关按不动。0.3.87 的判断不对：不是地图漏登记房间，而是地图作者把房子往南挪了 3 格，存档里的房子还在原处，两边对不上。现在按存档里的房子对回 24 个房间，地面层和地下层都包括（`MyZombieTweaks.jar` 1.2.9，服务端和客户端都要更新）。重置世界后要去掉这一项。上线后第一次启动，日志会有约 23 行军营房间编号对不上的提示，只出现这一次；军营里还没配过锁的门会用新的钥匙编号，旧钥匙可能开不了。用户报告。
- 修复：Zamazon 包裹有时落在墙里或墙后面，玩家走不到。现在只放在走得到的格子上；投放点走不到时，改放到最近的能走到的露天空地，没有就放在玩家脚下。用户报告。
- 修复：几种技能书放在一起时，右键没有打包选项。原版会把不同技能的分册混着凑，凑不成就不显示。现在每种技能各有一个打包配方，例如“打包木工技能书套装”，暗处也能打包。用户报告。
- 验证：Java 补丁用真实游戏类和当前工坊地图核对；包裹和书籍有自动测试；没有在游戏里实测。

## 0.3.87（2026-12-30）

- 安瑞斯军营围栏内的院子（12339,11653 一带，地面层）接上市电：地图没把这里登记成房间，原版不供电（`MyZombieTweaks.jar` 1.2.8，需要更新客户端和服务端）。用户报告。
- 为自己维护的光剑模组（MyZombieSaber，私有，不在本仓库）提供 `MZTNative.keepZombie`：模组在本机生成的决斗对手、枪手和 BOSS 联机时不再几秒后消失。它不依赖物品名本地化，关掉后者仍然可用。用户要求。
- 修复：光剑嗡嗡声的联机补丁在掷出光剑时报错，飞行中没有声音。
- 验证：两项 Java 补丁对真实游戏 jar 校验，桩测试通过；没有在游戏里实测。
- 已知边界：本机生成的敌人只有触发它的玩家能看见和打到。

## 0.3.86（2026-12-30）

生化危机怪物（Resident Evil BOWs，3860548217）：

- 新增赏金：玩家亲手击杀怪物得到 Zamazon 货币，头顶显示“赏金 +$N”。寄生僵尸、红头僵尸 10，僵尸犬 20，地狱犬 30，吸血巨蚤 40，奇美拉 50，织网巨蛛、苍白僵尸 60，猎杀者 80，舔食者、猎杀者 β、常春藤怪 100，猎杀者 γ 250，G 成体 400，G 第一形态 500，黑虎巨蛛 600，G 第二形态 750，丽莎 800，X 先生、追踪者、G 第三形态、暴君 1000。普通僵尸、炮塔和火烧的击杀不给；会继续变身的 G 只在最后死亡时给。用户要求。
- BOSS 强化（`MyZombieTweaks.jar` 1.2.7，需要更新客户端）：近战一击的基础伤害封顶为最大生命的 8%～20%（打头和弱点武器另有加成），硬直后 8 秒内不再硬直（爆炸除外），倒地后 20 秒内不再倒地，光剑不能再一两下秒杀或一直压着打。枪械不封顶。生命和攻击力用该模组自己的沙盒选项提高，发布时改正式服设置。用户要求。

光剑模组（Sable de Luz，3854623190）：

- 修复：联机时看不到方尖碑和另外两座石柱。原模组在玩家本机放置石柱，联机客户端上游戏会直接丢弃；现在改由服务端放置，所有人可见并随存档保存。每个玩家仍有自己的一套地点，所以世界里会有多座石碑。用户报告。
- 修复：每次进服石柱都换地方、进度也丢。位置和进度现在随角色保存。
- 修复：光剑掷出并飞回后拿不到手里，快捷键也无法装备。原模组只在本机松手，服务端以为光剑还在手里，于是忽略之后的装备动作；现在服务端遇到这种情况会把手持状态重新发给玩家。用户报告。
- 原力窗口：随字号放大并加宽 15%（不超过屏幕），大字号下文字不再重叠；屏幕中央能力条的文字移到条的上方，不再被条穿过。用户报告。
- 汉化：通读全部 4118 条文本，修正 231 条不通顺、与现版英文不符或用词不一致的译文，部分物品和配方改名（如“滑轮”改为“轮滑鞋”）。用户报告。

## 0.3.85（2026-12-30）

- 安瑞斯地堡前哨站：尸群和 BOSS 只在东侧大门外刷新（正对大门的一段马路，以及大门对面往东的路），不再刷到大门南北两头。北、西、东三面是翻不过也砸不坏的铁丝网，南面是河，刷在别处只会在外面徘徊。尸群先到大门，过桥，再打据点；走远后重新加载的僵尸也按这条路走。用户报告。

## 0.3.84（2026-12-29）

- 前哨站面板（Dynamic Outposts，3791152383）改为 NeatUI 风格：原面板每行固定 18 像素，大字号下文字互相压住，窗口又大半是空的。现在行高随字号，窗口按内容自动调整大小（不再手动拉大小），状态放到名称下方，断电、缺箱子和感染用醒目颜色，受感染地点全部列出。显示的内容、按钮、快捷键、自动收起和位置记忆仍由原模组负责。面板上方的附近前哨站提示条也随字号放大。用户报告。
- 守住前哨站的奖励：原模组清光尸群后不发任何物资。现在每清光一次，补给箱额外得到一次定时补给的一半（同类物资，同样受感染和物资设置影响），不影响原来的倒计时。前哨站断电、缺箱子或没人在附近时先记着，恢复后补发，最多记 3 次；尸群自行散去、守不住或前哨站易主则没有。用户要求。

## 0.3.83（2026-12-29）

- 城镇地图素材并入：LiuDing_Tiles（3736154771）、Rocco's Tiles（3666137359）、Newburbs（3520263838）三个素材包改由 MyZombieTweaks 携带，仅本服务器自用，不分发，玩家不用再订阅。素材放在服务端的私有目录，打包时合入，不进本仓库。用户要求。
- 素材源码的改动：去掉 LiuDing_Tiles 自带的 246 组原版贴图形状和全部原版深度指定（旧副本，会盖掉游戏自己的数据）；地图上的固定物品改为只由服务端放一次；电视机和三种桶补上中文，三种桶缺的图标改用原版集雨桶图标；两人同时操作同一台饮水机时，后一个会被拒绝，不再多出水桶。
- 打包：`vendor_overlay.py` 可以合并 `tileGeometry.txt`，并拒绝只差大小写的目录。

## 0.3.82（2026-12-29）

光剑模组（Sable de Luz，3854623190）2026-12-29 的大更新：

- 修复：联机时“档案”提醒反复弹出、未读金点消不掉，任务、日记和剧情进度也会丢。原因与 0.3.76 修过的原力数据相同：原模组只改本机的数据，其他模组（Dynamic Traits）约每秒把服务端的旧数据整份发回来覆盖。原来只保护原力数据，现在保护该模组记在玩家身上的全部数据（`SL_*`、`SableLuz*`），被覆盖时在同一帧恢复，有变化就通知服务端保存。用户报告。
- 汉化：补上新增的 3094 条文本（任务日志、档案、日记、剧情台词、机器人、护甲、操作说明、选项和物品），并把新用词加入术语表。用户报告。
- 中文换行：该模组新加的任务、档案、提示和对话窗口也只在空格处换行，中文会冲出窗口；现在共用的断行函数都先量好中文再断行。
- 任务窗口：原窗口是固定大小，大字号下标题压线、页签和页脚文字与按钮重叠；现在窗口随字号放大（不超过屏幕），标题、分隔线、页签、按钮和奖励文字不再重叠。用户报告。

发布工具：

- 服务端 MOD 只保留 `data/mods` 一份：`steam/Zomboid/mods` 下的副本游戏不读，发布脚本和测试服重建脚本不再同步它（2026-12-29 验证后取消）。
- 发布同步改在服务端用 bash：新增 `tools/release/publish.sh`（经服务端挂载的 NAS 目录），删除 Windows 版 `publish.ps1`。
- 发布脚本：新增 `tools/release/`。`live.sh` 备份、部署、重启、验收、失败回滚，能进服时立刻报 `JOINABLE`，结束后与 Steam 核对工坊 MOD 是否都是最新。“无人时暂停”测试只在 `PZ_SKIP_PAUSE=0` 时运行。

## 0.3.81（2026-12-28）

- 汉化：Aftermath（暴乱余波，工坊 3861471562，mod id `RiotAftermath`）的开场提示、右键菜单、模组选项和沙盒设置全部补上中文。只加翻译键，不改上游文件。用户要求。
- 安瑞斯地堡前哨站：尸群和 BOSS 只在东侧的尖刺大道和正对入口的马路上刷新，刷出后先走到东侧路口，再进攻地堡。前哨站清单新增可选字段 `roads`，以后加的前哨站也能用。用户要求。
- 动态前哨站：右上角“前哨站被攻击”提示不再被状态图标挡住，改放到状态图标左边；可以按住左键拖动，位置记在本机，右键点它恢复默认；大字号下两行文字不再重叠。用户报告。
- 商店：通用枪械炮塔不带武器，标价由 38100 降为 27300，与最便宜的鱼叉炮塔相同；其他炮塔和回收价不变。用户要求。
- 商店：同一件物品换个戴法或左右成对的（腰包正面/背面、兜帽和雨披拉起/放下、头巾、左右护具等），标价和回收价统一；其中一面因材料成本标得更高的，另一面跟着它。防水布腰包 89，兽皮腰包 33，普通腰包仍为 14。用户报告。

## 0.3.80（2026-12-28）

- 修复：中文界面大量缺字（主菜单“单机模式”显示成“机模式”等）。安瑞斯镇 2026-12-28 更新自带 `media/fonts/CN/fonts.txt`，盖掉汉化模组 B42Trans_CN 的同名文件，改用缺少常用简体字的原版字体。本模组最后加载，放回 B42Trans_CN 的字体设置（字体文件仍由 B42Trans_CN 提供）。用户报告。

## 0.3.79（2026-12-28）

适配安瑞斯镇（3659676359）2026-12-28 的大更新：

- 修复：启动时报 “Object tried to call nil in pcall”（作者新增 `AnruisiChinookTrunk.lua`，会向我们的容量测试对象要 `getVehiclePart`）。只是日志报错，背包容量规则本来就正常。
- 修复：直升机仪表盘缺少作者新增的“自动驾驶”和“隐藏”按钮，起飞蓄力由 5 秒改为 3 秒，并显示“滑动模式”。
- 调整：飞行指南补上自动驾驶和吊挂，起飞时间改为 3 秒。
- 移除：安瑞斯街道中文名补丁（`client/MZTAnruisiStreetNames.lua`）。作者已自带可用的街道翻译，旧补丁对不上新街道名。

## 0.3.78（2026-12-28）

- 调整：安瑞斯地堡的尸群和 BOSS 只刷在围墙与河以外；BOSS 优先刷在东侧入口外，而且必须有路能走到地堡，否则不刷。其他有围墙的前哨站可在 `shared/MZTOutpostsExtra.lua` 的条目里填 `yard` 和 `gate` 使用同一规则。用户需求。

## 0.3.77（2026-12-28）

- 新增：安瑞斯地堡（12342, 11656）成为动态前哨站的弹药前哨站，固定出现，不占用也不改变原模组的随机选点。以后加新的只需在 `shared/MZTOutpostsExtra.lua` 的清单里添一条。用户需求。
- 新增：每次尸群进攻已占领的前哨站时，带 1 到 3 个不重复的生化危机 BOSS：第 1 个必出，第 2 个 50%，出了第 2 个后第 3 个 20%；它们不计入尸群剩余数量（`server/MZTOutpostBosses.lua`）。用户需求。

## 0.3.76（2026-12-27）

- 新增：噪音发生器响的时候，上方会像电台、电视那样往上飘“zzZZ”文字，声音停了或被拿走就不再出现；看不见该物品的玩家也能看到文字，便于找到它（`client/MZTNoiseMakerSound.lua`）。用户需求。
- 新增：听到噪音发生器时显示状态图标，悬停写明距离（用 MoodleFramework）；游戏的模组选项里可勾选“噪音发生器静音”，勾选后本机不出声，图标和文字照常，丧尸和其他玩家不受影响，默认不勾（`client/MZTNoiseMakerSound.lua`）。用户需求。
- 汉化：动态前哨站（Dynamic Outposts）补齐中文，包括世界设置、模组选项、菜单、前哨站面板、前哨站和感染地点的名称，以及服务端发来的提示；代码里写死的英文由 `client/MZTOutpostsCN.lua` 只在显示时替换，不改存档和联机数据。用户需求。
- 修复：联机时光剑收起或换武器后仍有微弱的嗡嗡声。每台电脑都会把别人光剑的嗡嗡声再广播一遍，晚到的那一声没人去停；现在嗡嗡声只在本机播放，手上没有点亮的光剑时会停掉残留的声音（`client/MZTSableLuzHum.lua`）。用户报告。
- 修复：联机时绝地的能力装备后又变回“推击”，原力经验也一直是 0。原模组只改本机的数据、不通知服务端，其他模组（Dynamic Traits）把服务端的旧数据整份发回来就覆盖了；现在本机数据被覆盖时会恢复，有变化也会通知服务端保存（`client/MZTSableLuzForceData.lua`、`server/MZTSableLuzForceData.lua`）。用户报告。
- 调整：第六感（工坊 2863908612）从服务器下线，它的 3 个补丁由总开关 `shared/MZTSixthSenseSwitch.lua` 关闭，代码、翻译和测试都保留，改为 `true` 即可恢复。用户需求。
- 清理：移除 0.3.75 的一次性清理脚本 `server/MZTStrayNoiseMaker.lua`，它已在正式服完成。

## 0.3.75（2026-12-27）

- 买卖模组：出售的东西里有贵重物品（标价 $2000 及以上，如炮塔、发电机、步枪）时先弹窗，列出名称、数量和卖得的钱；可以确认全部出售，也可以一键取出贵重物品、其余留在出售栏（`client/MZTZamazonShop.lua`、`client/MZTZamazonPopups.lua`）。起因：炮塔混在一批杂物里被误卖。用户需求。
- 买卖模组：通知从屏幕上方改到下方，贴着快捷栏往上叠，不再挡住上方的背包窗口（`client/MZTZamazonPopups.lua`）。用户需求。
- 买卖模组：武器背带全系列（各种背法，原标价 $8–73）统一标价 $200。裁缝能用约 $35 的材料做出来，因此回收价仍最多 $14。用户需求。
- 买卖模组：鼠标停在右侧商品的图片或文字上，会弹出游戏自带的物品详情（伤害、容量、防护、适配武器等），避免买错；购买、购物车、每周特惠等有商品的页面都有，车辆、家具和动物尸体除外（`client/MZTZamazonPopups.lua`）。用户需求。
- 修复：联机时布置的噪音发生器（感应、定时、遥控）触发后丧尸听得到，玩家却听不到。原因：游戏只在服务端触发，服务端不出声，发给玩家的通知又不起作用。现在服务端会通知附近玩家，由各自的游戏播放声音（`server/MZTNoiseMakerSound.lua`、`client/MZTNoiseMakerSound.lua`）。用户反馈。
- 修复：空托盘等没有专用图标的家具物品不能卖给商店。原因：商店窗口把没有图标的物品整个从目录里去掉，连卖出也认不出来。现在仍不在购买页列出，但可以卖（`shared/MZTZamazonPrices.lua`）。用户反馈。
- 买卖模组：睡袋标价 $30–34 → $220，高品质睡袋 $550，已打包的同价。兽皮睡袋能用便宜材料缝制，回收价仍最多 $13。用户需求。
- 修复：近战攻击倒地的生化危机丧尸犬等怪物时，游戏抛异常并退回主菜单（`MyZombieTweaks.jar` 1.2.6）。根因：原版按人形骨骼名找部位，怪物骨架没有该骨骼时得到 -1 并当成数组下标。现在改用根骨骼判断，仍打得中。
- 修复：Floor Attack Highlight Fix 在瞄准地面、旁边有动物或怪物倒地时每帧报错；非人形目标现在直接跳过。
- 改进：打开地上的商店包裹时，东西直接进背包，装不下的才掉在脚边（原来全部留在包裹那一格的地上）。
- 清理：删除一个玩家已看不见、要求删掉的已布置噪音发生器（12216,11569,0，只删这一个，一次性）。

## 0.3.74（2026-12-27）

- 买卖模组：丙烷喷灯只要用过，就按 $127 的标价卖出（没用过的仍为 $565），与没装满的丙烷罐同一比例；在出售页单独成一格并标“未满”，赌换与订单只收没用过的（`shared/MZTZamazonPrices.lua`）。用户需求。
- 买卖模组：垃圾袋标价 $110–115 → $2，一盒 20 个 $93 → $40。用垃圾袋做的东西随之下调：雨披 $305 → $50，长裙 $300 → $63，围裙、连衣裙 $180 → $61，头套 $140 → $62 等；需要垃圾袋的防水衣物最多降 $20。回收价仍不超过材料成本的四成。用户需求。
- 买卖模组：塑料袋（9 种，原标价 $36–39）和纸袋（含午餐袋共 4 种，原标价 $16）也改为 $2。用户需求。
- 修复：老虎机的“旋转”按钮中间、底边有缝，四角缺块。原因：按钮素材高 64 像素，放大后三段拼接处露缝，且拼接位置不是整像素。现在高于 64 像素的按钮改用同一张图切分绘制，并对齐整像素（`client/MZTZamazonShop.lua`）。用户反馈。
- 修复：抽奖页买宝箱没有购买音效；现在与普通购买一样，商店音效选项关闭时不响（`client/MZTZamazonPages.lua`）。用户反馈。
- 汉化：补上买卖模组 111 件物品的中文名（各色不锈钢武器、ZOOM 饮料、MRE 口粮、大师课、礼品卡、修理包、储物柜和货架等，以及空罐、优惠券）；背心和鸭舌帽改为颜色在前，卡片上不再单独折行一个括号（`Translate/CN/ItemName.json`）。打包时检查买卖模组的每件物品都有中文名，缺了就停止打包（`tools/vendor_overlay.py`）。用户反馈。
- 修复：服务端启动时 Dynamic Outposts（工坊 3791152383）偶尔报 `udpEngine is null`，启动检查因此判定失败并回滚（0.3.73 首次发布遇到，当天更早的两次启动也有）。原因：它的土匪模块在 `OnGameTimeLoaded` 时就向在线玩家同步，这时服务端网络还没建立。现在启动完成前查询在线玩家一律得到空列表，启动后恢复游戏原函数（`server/MZTPlayersBeforeStart.lua`）。
- 修复：车钥匙显示为“Vehicle Key - IGUI_VehicleNameModernCarSmashedRear”。原因：游戏自己漏了 10 种车的名字（飞驰·精英、骑士·普里马尼的各 4 种撞毁版，以及 `ModernCar_Martin`、`SportsCar_ez`），任何语言都没有。已补上 CN/CH/EN 名字，已拿到的钥匙也会显示中文；另补 11 种模组车辆（安瑞斯、液罐车、铁路车厢）的钥匙中文名。以后再遇到没有名字的车辆，只显示“车钥匙”（`shared/TimeScaleNameFix.lua`、`Translate/*/IG_UI.json`）。用户反馈。
- 修复：买卖模组的抽奖箱、储物箱放不到地上（`client/MZTZamazonCratePlace.lua`）。原因：联机时游戏把放置交给服务端完成，而箱子的放置代码只在玩家这边有，所以从来没有执行。现在直接走商店自己的放置流程，服务端仍检查距离、空位和安全屋。用户反馈。
- 修复：Junkyard Sentinel 的机枪炮塔不打 Resident Evil BOWs 的怪物（`server/MZTSentinelRECreatures.lua`）。原因：炮塔只在服务端的丧尸名单里找目标，而这些怪物不是丧尸。现在步枪、霰弹、狙击、鱼叉和通用炮塔都会瞄准并攻击它们，射程、视线、命中、弹药照旧，伤害按怪物模组自己的换算，护甲和韧性仍生效。遗留：炮塔的“一击必杀”对它们只算一次最高普通伤害，否则首领几枪就死；打怪物时没有激光线；特斯拉塔、迫击炮、弹簧板和无人机仍不打它们，尖刺路障单独也伤不到它们。用户反馈。
- 修复：Resident Evil BOWs 的怪物死后仍会把人推开，挡住去路（`client/MZTREBodiesPassable.lua`）。原因：尸体仍被当作站着的角色，所有种类都有。现在可以直接走过去，右键“移除尸体”不受影响。用户反馈。

## 0.3.73（2026-12-27）

- 修复：捡到的可摆放物品（如外科医生学位证书、挂画、海报、窗帘）卖不出。原因：游戏把这类战利品的类型改成贴图名（`Base.Mov_DegreeSurgeon` 变成 `Base.location_community_medical_01_31`），商店目录里没有这个名字。现在按物品脚本里的原名识别、定价（`shared/MZTZamazonPrices.lua`），出售窗口与服务端用同一规则（`client/MZTZamazonShop.lua`）。用户反馈。
- 把不收的物品拖进出售窗口时，提示写明是哪件、为什么：里面还有东西、已收藏、正在使用、不在身上、商店不收等；同一原因合并成一条。原来只显示件数。日志同样写明“非空容器”（`notEmpty`）。
- 从地图上拆下的家具和装饰（`Moveables.*`）仍由沙盒选项“出售：家具”决定，服务端目前关闭；提示里会单独说明。
- 修复：搜寻时找到动物踪迹，右键菜单只显示“p”和“>p”。原因：自研的 Meat Expansion 狩猎汉化把中文直接写在 Lua 字符串里，游戏的 Lua 引擎只保留每个字符的低字节，“狩猎灰熊”变成“p”，“放弃狩猎灰熊”变成“>p”。现在写成转义字节，菜单、提示和角色台词都正常显示（`client/MeatExpansionHuntingCN.lua`）。What It Does 面板汉化有同样问题，一并修复（`client/WhatItDoesCN.lua`，共 429 处）。用户反馈。
- 修复：点了上梯子，角色没上去，之后所有动作都卡住，只能退出重进（`client/MZTLadderStuckFix.lua`）。原因：游戏先给角色记上“正在爬梯子”，再向动画系统申请爬梯；只有站定（idle）状态接受申请，角色还在走、跑或瞄准时申请会被丢掉，标记却一直留着。Queued Actions（3849813213）看到标记就扣住后面的每个动作。现在会重复申请直到开始爬；2 秒内没开始，或玩家走开、按了取消，就清掉标记，并在日志写 `[MZT:Ladder]`。用户反馈。
- 商店：购买、出售、下注等需要确认的按钮，只要还显示“确认购买”，第二次点击就生效。原来第一次点击后 0.4 秒内的点击会被忽略（防双击），点得快就要点三次。买物品、车辆或抽奖箱后 0.4 秒内多点的不算，不会接着买第二份（`client/MZTZamazonShop.lua`、`client/MZTZamazonPages.lua`）。用户反馈。
- 修复：背包里出现“Vehicle Key - IGUI_VehicleNameZamazonDrone”。原因：商店的配送无人机和空投箱在游戏里是车辆，每次送货时游戏都可能在附近（地上、箱子里、僵尸身上）放一把它们的车钥匙，这种钥匙没有用处。现在给这些车辆加上游戏自带的“不生成钥匙”设置（`shared/MZTZamazonVehicleKeys.lua`）；已经拿到的钥匙显示为“车钥匙 - Zamazon 配送无人机”（`shared/TimeScaleNameFix.lua`）。用户反馈。
- 买卖模组：动物尸体按体重定价，原来一律 $4：50 公斤以上（鹿、牛、猪、羊，以及较大的幼崽）$60，15 到 50 公斤（较小的幼崽）$40，1 到 15 公斤（兔、鸡、浣熊）$20；鼠类和雏鸟等 1 公斤以下的，以及已剖过的和骨架仍为 $4。商店出售的“动物尸体”是随机动物，按 $60 卖；是什么动物现在由服务端在发货时定好，否则玩家和服务端各自随机，会卖不出；也不会再抽到 Railroader 的火车车厢（游戏把它们也当动物）（`server/MZTShopCorpse.lua`）。遗留：买来剖肉再卖，平均可能仍略有赚头。订单和赌注只收 50 公斤以上的。用户需求。
- 丙烷罐标价改为丙烷喷灯的 2 倍：$665 → $1130（喷灯仍为 $565）；没装满的丙烷罐同比例提高，$150 → $255。
- Meat Expansion 的整只猎物尸体（原标价 $8）同样提价：麋鹿、野牛、灰熊、鸵鸟 $120，袋鼠 $80，海狸、野鸡 $40；切过肉的仍为 $8。
- 修复：右键“屠宰麋鹿”等动作被跳过，头顶显示“Skipped”（`client/MZTButcherCarcassFix.lua`）。原因有两个：刀在背包里时，原模组不先取出就去装备，游戏不接受；尸体拿在身上时，联机里放到地上后是一个新物件，动作还在找旧的。现在先把刀取到身上，并等地上的尸体出现再开始；从世界里右键时会先走过去。菜单乱码（“屠宰”显示成“`”）与狩猎菜单同一原因，已随上面的汉化修复解决。用户反馈。
- 修复：联机屠宰时，服务端每切一份肉都会报错，玩家收不到屠宰经验和剩余肉量（`server/MZTButcherCarcassServer.lua`）。
- Senators Silent Arts 的“警觉”拳头从左侧图标栏改为右侧状态图标（`client/MZTAwarenessMoodle.lua`，用 MoodleFramework），分三个，条件不成立就不显示，可同时出现：警觉（拳头，红底，暴露越多颜色越深，被发现时最深并抖动一下，僵尸搜索时最浅）、隐蔽（绿色拳头，扑入灌木躲藏且未被看见；只是蹲着走进灌木不算）、倾听（耳朵，蹲下静止时，听到脚步时写明方向）。悬停显示原模组的说明。缺少任一模组时保留原图标。遗留：“甩掉追击 / 被引开”的悬停说明随图标消失，简约和详细界面仍会提示；ModernStatus 开启“隐藏原版状态图标”时这三个图标也会隐藏（该选项默认关闭）。用户需求。
- `tools/verify.sh`：禁止在 Lua 字符串里直接写非英文字符；这两份汉化改用游戏自己的 Lua 引擎再测一遍（`tests/kahlua/CnTextsKahlua.java`）。以前只用 lua5.1 测，测不出来。
- 管理员对燃料容器设的“禁止收购 / 允许收购”同样适用于未装满的。
- 验证：`tests/zamazon_prices.lua`、`tests/zamazon_shop.lua`、`tests/zamazon_sell_slots.lua`、`tests/meat_expansion_hunting_cn.lua`、`tests/what_it_does_cn.lua`、`tests/ladder_stuck_fix.lua`、`tests/zamazon_vehicle_keys.lua`、`tests/awareness_moodle.lua`、`tests/butcher_carcass_fix.lua`、`tests/shop_corpse.lua`、`tests/name_fix_provider.lua`；测试服用真实游戏引擎逐个生成目录中的可摆放物品，核对识别结果。遗留风险：捡到的装饰摆放后再拆下就算地图家具，不能卖；这类物品仍不能交订单（可以用于赌物品）；未在游戏内实机点击。

## 0.3.72（2026-12-27）

- 修复：商店卖不出带标题的报纸（如《诺克斯新闻 - 1993年7月1日》）。原因：中文里 7 种报纸都叫“报纸”，商店窗口把它们并成一张卡并只上报 `Base.Newspaper`；服务端按英文名比对（Old Newspaper / Newspaper），找不到就以 `noItems` 拒绝。现在窗口仍显示一张卡、占一个格子，但按每件物品的真实类型逐行上报（`client/MZTZamazonShop.lua`）；同一张卡的几行仍只算一个格子（`server/MZTZamazonSellSlots.lua`）。军用防护箱、小型军用防护箱、平底煮锅（意大利面）、发胶纸箱、部分宝可梦卡（尼多兰等）有同样的名称冲突，一并修复；赌物品同样改报真实类型，订单按同名表识别（`shared/MZTZamazonPrices.lua`）。
- 出售页搜索能按每份报纸的标题找到；同一张卡里标题不同时，卡片显示商品名。只卖其中几份时，会指明卖的是哪几份。
- 批量卖出只成功一部分：整批是“要么全卖、要么全不卖”，篮子里有一份上述报纸就会让整批被拒。正式服日志里的拒绝时间与捡到报纸的时间吻合。报纸问题修复后这个已知原因消失；是否还有别的原因待日志确认。
- 自制物品的脏污、打开等变体与原物品用同一卖价上限，请求里写变体类型也不能绕过。
- 新增买卖日志，双端统一前缀 `[MZT:ShopDiag]`（`shared/MZTZamazonTradeLog.lua`、`server/MZTZamazonTradeLogServer.lua`）：买、卖、抽奖箱、赌物品、交订单的每次请求与结果（同一编号）、逐项类型与数量、扫描器剩余次数；拖入 / 加入篮子的成功、超上限、被拒件数及原因；服务端缺货时写明缺哪种、每件为什么不算。只加日志，不改交易结果。
- 光剑模组（Sable de Luz）的机器人伙伴只支持单人：原模组已把该特质标为“联机禁用”，但游戏建人界面不检查这个标记，联机仍能选到；联机里机器人只存在于本人电脑上，服务端不保存，所以会显示“这个机器人不是你的”。现在联机建人不再列出带此标记的特质，联机里启动机器人会提示只支持单人（`client/MZTSableLuzDroidGuard.lua`）。
- 验证：`tests/zamazon_shop.lua`、`zamazon_sell_slots.lua`、`zamazon_prices.lua`、新增 `zamazon_trade_log.lua`、`sableluz_droid_guard.lua`。遗留风险：每种物品一次最多卖 200 件（沙盒 `MaxSellQuantity`），超出部分留在左边，这次只记日志；以后若有新的中文同名、英文不同名的物品，出售和赌物品不受影响，订单需要补进同名表；已选机器人特质的老角色不会自动退回点数；未在游戏内实机点击。

## 0.3.71（2026-12-27）

- 生化危机怪物（Resident Evil BOWs，MOD ID `ResidentEvilBOWs`，工坊 3860548217）汉化：全部沙盒设置 537 条、音量选项与右键菜单 6 条（`Translate/CN` 的 `Sandbox`、`UI`，键含 `REBows`）。原模组只有英文。Boss 名保留半角“ (Boss)”后缀，模组靠它截出尸体菜单里的名字。
- 按翻译词典统一旧文字：待改清单 24 条全部改完并清空，另改胶带、武器分类、技能书等 13 条，以及 `WhatItDoesCN.lua` 里的胶带译名。僵尸（原“丧尸”，繁体为“殭屍”）、汽车电池、管道胶带、长棍 / 短棍、长刀 / 短刀、斧头。只改显示文字。
- 翻译词典新增生化危机怪物用词，禁用写法增加“长刃”“短刃”“强力胶带”。
- 验证：与原模组英文逐键比对，键齐全、无多余，`%%` 与 `%1` 一致，说明里的数字逐条核对。遗留风险：只有简体中文；管理员调试菜单的英文写死在原模组代码里，未汉化；未在游戏内实机查看排版。

## 0.3.70（2026-12-27）

- 光剑模组（Sable de Luz，MOD ID `sableluz`，工坊 3854623190，2.27.3）全部汉化：界面、选项、物品、配方、说明、沙盒设置、绝地与学徒职业、原力回响与水晶幻象（`Translate/CN` 的 `IG_UI`、`ItemName`、`Recipes`、`Tooltip`、`Sandbox`、`UI`，键前缀 `IGUI_SL_`、`SL.`、`Tooltip_SL_` 等）。原模组只有英文和西班牙文。需求：用户反馈没有汉化。
- 统一用词：Push 推击、Speed 加速、Chaos 混沌、Lightning 闪电、Telekinesis 念力、Freeze 冰冻、Sense 感知、Control 控制；Padawan 学徒；kyber 凯伯水晶。部件安装说明按游戏中文菜单写作“安装配件 / 移除配件”。
- 中文换行（新增 `client/MZTSableLuzWrap.lua`）：原模组的幻象框和原力窗口只在空格处换行，中文没有空格，会整段冲出窗口。现在先按实际字体量好每行，再在断行处补空格；幻象的停留时间按中文长度折算。英文不受影响。能力和招式说明也压缩到窗口能显示的 2 行 / 3 行以内。测试 `tests/sableluz_wrap.lua`：四档模拟字宽下全部 126 条不超宽、不丢字；`tests/kahlua/` 用游戏自己的 Lua 引擎再跑一遍（引擎按字符而不是字节处理字符串，只用 lua5.1 测不出来）。
- 验证：与原模组英文逐键比对，键齐全、无多余，占位符 `%1`–`%3` 一致。遗留风险：只有简体中文；原模组更新后新增的文字会先显示英文；未在游戏内实机查看排版。

## 0.3.69（2026-12-27）

- 宝可梦卡按稀有度重新定价：Common $10、Uncommon $25、Rare $80、Holo Rare $300、Promo $800、EX Rare $1,000、Reverse Holo Promo $1,500、Holo Rare Promo $2,000、R.H Winner Promo $3,000、Secret Rare $5,000、Gold Star $10,000。同一稀有度价格相同，只有草、火、水、雷、超、斗六种基本能量卡例外，一律 $10（预组卡组里每种有十多张）。需求：用户要求按稀有程度从 $10 到 $10,000 划分。
- 卡包、卡盒、预组卡组改为内含卡牌平均标价的 1.5 倍（卡包 $335–$575，按各系列实际抽取概率计算），避免拆包卖卡获利。
- 世界里的卡牌售货机原来卖 $20–$30 一包，低于拆出卡牌的卖价；现与商店同价（`shared/MZTZamazonPrices.lua`）。
- 修复：拆开卡盒、预组卡组后留下的空盒原来分别标价约 $4,600 与 $500，可以卖钱；现为 $2。
- 验证：`tests/zamazon_prices.lua`。遗留风险：抽奖箱奖品含宝可梦卡，奖品平均标价上升（低级箱约两到三倍，其余约四至七成），按最有利的卖出加成折算约为箱价的 64% 以内（不计头奖车辆）；售货机只收单张 $1 钞票，买一包要带 335–575 张，且不随商店的价格倍率与管理员定价变化；未在游戏内实机查看。

## 0.3.68（2026-12-27）

- 商店便宜商品的价格拉开距离（`shared/MZTZamazonPriceTable.lua`，由私有生成器重新生成）：$50 以下的商品重新分布（调整的商品之间高低顺序不变，原来 $2 与 $3 的杂物并为 $2），例如老鼠屎 $3→$2、T 恤 $11→$16、长裤 $18→$26、白衬衫 $37→$43；$50 及以上不变。子弹、素材、种子、宝可梦卡与成箱拆分的零件价格不变，否则整箱价格会跟着上涨，或成品比材料便宜。制成品的卖价上限按新价格重新计算。需求：用户反馈最便宜的几档挤在一起。
- 验证：`tests/zamazon_prices.lua`；新旧价格表逐项对比。遗留风险：成品价低于材料价的由 24 种增至 44 种，新增的约一半只差 $8 以内；卖价上限仍按材料成本计算，按 25% 与 38% 卖出比例核对配方，没有新增可获利的配方。

## 0.3.67（2026-12-27）

- 修复：安瑞斯直升机在高空模式飞到约 78 米以上时，客户端每帧报错、画面不绘制（`client/MZTAnruisiCeiling.lua`）。根因：高空模式限高 40.82 层（100 米），而游戏只有 -32 至 31 层；到第 32 层时 `FBORenderLevels.getNLevels` 数组越界（`FBORenderCutaways.checkExteriorWalls`）。证据：用户 2026-12-27 的客户端日志。现在高空模式最高停在第 31 层，从平地起飞约 75 米；17 米普通模式不变。界面里的“100 米”改为“75 米”，悬停说明的“默认限高 20 米”按实际改为 17 米（覆盖原模组 `IGUI_AnruisGuide_L7`、`IGUI_AnruisHUD_HELP_5`、`_HELP_6`、`_HIGHALT` 四个键；本模组最后加载，以本模组为准）。
- 修复：直升机飞在高处仍撞坏地面 1、2 楼的东西、撞到地面的人和丧尸（`MyZombieTweaks.jar` 1.2.5）。根因：引擎在载具悬空时把它的层数记为 0，碰撞扫描按第 0 层查格子；多人时由服务端破坏物体，原模组的规避只在客户端生效。现在离脚下地板超过 1 层（2.45 米）就不再碰撞地面。需求：用户反馈飞到 100 米仍撞坏地面。
- 修复：飞到一定高度后看不到机身（同一 jar）。根因：引擎判断载具是否在画面内时固定按地面位置计算，镜头随高度上移后判定为画面外。现在空中的载具不再因此被跳过（脚下格子未加载或被剖切隐藏时，仍可能短暂不画）。
- 验收新增检查：启动日志必须有 `Patched BaseVehicle`。首次测试服验收发现 `PZOServerEngine` 先加载了载具类，补丁没有装上却无任何提示；现在会对已加载的类重新转换。
- 两项对所有载具生效；地面行驶不变。`-Dmzt.airborneVehicles=0` 可关闭。
- 安瑞斯直升机的飞行指南窗口重新设计（`client/MZTAnruisiFlightGuide.lua`）：原窗口固定 580×440、行距 20 像素，字体较大时各行叠在一起并超出边框。现在按实际字体与文字计算窗口大小，操作改为“动作 / 按键 / 说明”三列，仪表盘说明与注意事项分开显示。需求：用户截图反馈文字挤在一起。
- 直升机仪表盘重新设计（`client/MZTAnruisiDashboard.lua`）：原面板固定 660×158，大字体下读数、标签与按钮重叠。现在读数、进度条、按钮和小地图都按字体排位；“?”说明改用游戏自带的提示框。
- 两个界面只换外观：何时显示、读数、按钮功能、“不再提醒”与单机暂停仍走原模组代码；新布局计算出错时自动显示原界面。接入点是共用的 `client/MZTPanelRestyle.lua`。
- 验证：`tests/anruisi_flight_ui.lua`、`tests/anruisi_ceiling.lua` 用原模组真实文件，在三种语言、五种字体与分辨率组合下核对无重叠、不出界，并模拟不同起飞高度与帧率的爬升、松开与再次按住空格；`airbornetest/` 用真实转换器改写桩类后运行，并对游戏本体的 `BaseVehicle` 做字节码校验；`pzopt` 覆盖版另手工校验过一次。遗留风险：未在游戏内实机查看画面与高空飞行。

## 0.3.66（2026-12-27）

- 商店按钮样式统一（`client/MZTZamazonShop.lua`）：两个字的按钮（如“订阅”）宽度差一两个像素就会改用方形按钮的底图，被拉宽后边框发虚。原因：方形与长条底图的分界设在宽为高的 1.6 倍，正好落在两字按钮的宽度上；现改为 1.2 倍，只有接近正方形的按钮用方形底图。
- 出售页的排序与分类按钮改为按自身最长文字定宽，省出的宽度让给搜索框。
- 全部商店界面逐页检查后修正：金额写法统一为“$2,500”（原来“2 $”“$2.500”“$150,000”混用），包括优惠券与赠送订阅的右键菜单；特惠剩余时间补上“分钟”；出售页左栏说明不再被截断，数量输入的提示移到底部；老虎机“旋转”按钮文字居中；赠品窗口的关闭按钮改为红色按钮；自动售货机与老虎机残留的蓝色改为同一套灰色与橙色（`client/MZTZamazonMachines.lua`）。
- 验证：`tests/zamazon_shop.lua`；用真实商店数据按两种分辨率渲染全部页面与弹窗，核对截断与重叠。遗留风险：未在游戏内实机查看画面。

## 0.3.65（2026-12-27）

- 商店价格重做：11355 种物品与 105 种载具按价格表定价（`shared/MZTZamazonPriceTable.lua`，由脚本生成；`shared/MZTZamazonPrices.lua` 接管定价），稀有度不再加价。需求：用户确认的价格表草案 1。原因：BetterSorting 改了物品分类名，商店不认识，九成以上物品按“杂物”统一定价。
- 商店分类修正：把 BetterSorting 的分类名译回游戏分类，衣物、武器、工具、食物等回到各自分类；宝可梦等收藏品留在“杂物”。开箱奖池随之变化，奖品价值约为箱价的 80%（原作者设计值）。
- 能制作的物品另设卖价上限（约为素材标价的 40%），订单与赌换也按该上限估值，避免买素材加工后倒卖。残留：约 140 种拆分类操作单次最多可赚约 $10，原因是商店每件最低付 $1。
- 丙烷罐、丙烷瓶、汽油罐、大汽油桶：只要不是完全装满，卖出时一律按空罐价（150 / 40 / 65 / 140），装的不是汽油也按空罐；在出售页单独成一格并标“未满”。赌换与订单只收满罐。
- 同名同图标但标价或卖价上限不同的物品（如同名的普通卡与稀有卡）不再合并成一张卡片，服务端也不会互相替代。
- 之后新增、价格表里没有的物品，取同分类的中位价。管理员手动定价与沙盒 `PriceMultiplier` 仍有效。
- 出售页新增排序：数量最多/最少、价格最贵/最便宜、破损优先；破损优先时显示耐久百分比，只卖一部分时卖出指定的那几件（`server/MZTZamazonSellSlots.lua`）。
- 安装家具（`client/MZTPlaceMoveable.lua`）：右键炮塔等家具选“安装家具”时，直接从点中的那件开始，不再先摆出随身的 Zamazon 武器（商店自带的家具工具把自家武器排在最前），按 R 仍可切换；放在随身背包里或拿在手上的家具也有“安装家具”选项，会先自动取到主背包。
- 每日次数旁显示恢复所需的现实时间；修正选中的按钮橙色底露出边框。
- 验证：`tests/zamazon_prices.lua`、`tests/zamazon_shop.lua`、`tests/zamazon_sell_slots.lua`、`tests/place_moveable.lua`。遗留风险：未在游戏内实机查看画面；腐烂食物、改过的衣物仍按同一种物品定价。

## 0.3.64（2026-12-27）

- 商店界面补全为完整替代，原界面不再使用。新增页签：购物车、每周特惠、抽奖（箱子与老虎机）、物品赌换、订单、订阅、无人机、配送地点、银行、收购清单；购买页补上家具、独家商品、子分类、优惠券、静音配送、载具外观、市场与节日价格，管理员可在此下架、改价（`client/MZTZamazonShop.lua`、`MZTZamazonPages.lua`、`MZTZamazonPopups.lua`、`MZTZamazonMachines.lua`）。需求：用户要求 NeatUI 完全承载原界面能力。
- 确认框、便条、问卷、提示、订单与市场通知、老虎机、赠品选择、自动售货机、送货点评与无人机便条改为 NeatUI 绘制；规则、点击区域与服务端逻辑沿用原模组。
- 图标全部用游戏自带物品图标，不再用原作者的图片；载具没有游戏图标，统一用车钥匙，拖车用轮胎；无人机涂装用色条区分。
- 配色与底图对齐其他 NeatUI 模组（Neat Crafting / Building / Equipment / Mechanics）：近黑标题栏、深灰底、选中橙、确认绿、关闭红；布局不变。原模组自带物品仍显示它自己的物品图标，地图与世界里的烟雾、信号弹、空投标记不变。
- 搜索：购买、出售、特惠、抽奖、物品赌换、收购清单都有搜索框，带提示文字与清除按钮；按名称或类型名，多个词须同时匹配；购买页搜索不受普通分类限制（管理员的“已下架”“手动定价”两类内搜索仍只查该类）。
- 出售：左键整堆、右键一个、Shift+左键输入数量，可按分类筛选，左右两栏可互相拖动；凹槽显示“已用/可用”，按身上最好的扫描器计算。超出的凹槽盖红色遮罩，不计入合计也不出售，卖出后留在待出售里；“全部放入”优先放总价高的。
- 规则变更：基础扫描器批量出售时，每种物品占当日 1 次（`server/MZTZamazonSellSlots.lua`）；原来整批只占 1 次。其他扫描器不限次数，点一次“出售”就把整个待出售队列一次卖完，不再二次确认；基础扫描器仍需确认一次。跨过游戏内一天后，服务端主动把恢复的次数通知客户端。
- 有危险附加费时购买始终要求确认；市场事件或特价日开始、结束时商品卡价格会刷新；买卖恢复原模组的提示音选项。
- 验证：`tests/zamazon_shop.lua`（购买、出售、特惠、无人机、对话框）、`tests/zamazon_sell_slots.lua`；其余页签、弹窗、老虎机与售货机只在脱机模拟里用原模组代码跑过，不在仓库测试内。遗留风险：未在游戏内实机查看画面；不支持手柄。

## 0.3.63（2026-12-26）

- 商店界面重做（`client/MZTZamazonShop.lua`，NeatUI）：页签、分类、全局搜索、商品卡片网格、右侧详情与购买、凹槽式出售区，可把背包物品拖进窗口出售；购买与出售都要点两次确认。需求：原界面在大字体下文字重叠，用户认可 HTML 样板后照做。
- 商店模组并入本模组：它是他人作品，仅本服务器自用，不进本公开仓库；`tools/package.sh` 经 `tools/vendor_overlay.py` 从服务端私有目录合入。模组 ID 列表与创意工坊订阅需去掉原条目。
- 价格、运费、服务端校验与配送仍走原逻辑；抽奖、订单、订阅等经“抽奖 / 订单 / 订阅”按钮进原界面。
- 验证：`tests/zamazon_shop.lua`；代码复查发现的连点多卖、价格缓存、车辆图标、拖放状态已修复。遗留风险：未在游戏内实机查看画面；不支持手柄；同类型物品出售时由服务端任选一件。
- 新增商店控制接口（`server/MZTShopControl.lua`）：服务端代码调用 `MZTShop.apply(行列表)`，或把指令写进服务器的 `Zomboid/Lua/MZTShopControl.txt`（游戏内每分钟读取），即可不重启改价、下架、恢复。指令见文件头；默认没有任何指令。验证：`tests/zamazon_control.lua`。
- 待办（本版不改）：部分价格明显不合理，例如死老鼠与满桶汽油同价 281，需要重新设计定价。

## 0.3.62（2026-12-26）

- 汉化：ZAMAZON TRADING [B42]（工坊 3816080102，作者未提供中文）简体中文 3438 条，并入 `shared/Translate/CN/`（UI、Sandbox、ItemName、Recorded_Media、Moveables、Recipes、Tooltip、IG_UI、Fluids），只新增键，不改原有键。需求：用户要求在本模组内汉化。
- 验证：逐文件键集合与英文原文一致、占位符与标记 0 处不匹配、与原有键 0 冲突、JSON 有效。遗留风险：机器翻译，未在游戏内逐页检查；模组 Lua 里写死的英文（如有）不会被翻译。
- 版本号随 `mod.info` 提升到 0.3.62。

## 0.3.61（2026-12-26）

- 修复：取消弹匣的枪在服务器重启或重新进服后又变回弹匣枪，背包里有弹匣时按 R 走原版弹匣流程（`shared/MZTCombatTuning.lua`）。根因：弹匣类型来自物品脚本、不写入存档，而“已处理”标记会保存，再次装备时不再取消。现在已标记的枪也会重新取消。测试：`tests/combat_tuning.lua` 通过。遗留风险：问题存在期间插进枪里的弹匣物品不会返还（子弹保留）；枪拿在主手后才修正；未做游戏内实机验证。
- 版本号随 `mod.info` 提升到 0.3.61。

## 0.3.60（2026-12-26）

- 修复：联机时在加油机右键灌油桶（单个或全部灌满），油桶在背包里时仍会被跳过（显示 SKIP）（`client/MZTVehicleItemTransferFix.lua`）。0.3.55 只修了车辆菜单，漏了世界物体菜单。
  - 根因：原版 `ISWorldObjectContextMenu.onTakeFuelNew` 对每个桶先用 `ISWorldObjectContextMenu.transferIfNeeded` 排队一次物品事务，紧接着 `equipWeapon` 又触发 YetAnotherInstantItemTransfer 让服务端立即搬走同一个桶；如果事务开始时客户端还没收到搬走的消息，服务端会拒绝这次事务，Queued Actions 把整次选择跳过。
  - 证据：用户 2026-12-26 的客户端日志（当时已装 0.3.56）里三次出现同一帧内逐个发出的 4～5 条单件搬运命令，与“全部灌满”的代码路径吻合。日志不记录点了哪个菜单，也没有拒绝记录，这一对应关系是推断，未在游戏内复现。
  - 修复：世界物体菜单保留原版事务，随后的 `equipWeapon` 只等物品到位，不再重复发送。全部灌满时逐个取出、灌油、放回，不需要主物品栏一次装下所有桶。
  - 灌满的桶比空桶重得多，放回原来的包时可能被拒绝，同样显示 SKIP。装了 Void Storage（工坊 3815888665，包无限容量，正式服已启用）时它按空桶重量选搬运方式，会漏判；现在一律用它的无限容量搬运放回。没有该模组时，放不下的桶留在主物品栏、不报错（按灌满后的重量判断，没灌满的桶也可能留下）。
  - 物品事务被拒绝时，后面的等待从最多 900 tick 缩短到 60 tick。
  - 同类一并修复：撬棍撬门窗、漂白剂/清洁剂清洁（同一个函数后接 `equipWeapon`）；车辆菜单里从后备箱取物、主物品栏放不下时改走原版事务的物品（0.3.55 仍会重复发送）。
  - 不变：加油机没油、主物品栏已满时仍会跳过，这是原版规则。
  - 测试：`tests/vehicle_item_transfer_fix.lua`。
- 包含未单独上线的 0.3.57、0.3.58、0.3.59。
- 版本号随 `mod.info` 提升到 0.3.60。

## 0.3.59（2026-12-26）

- 调整：第六感已是被动，建角色界面不再列出这个特质（原来花 4 点），也不再有达成条件后的解锁和“第六感”弹字（`client/MZTSixthSenseRange.lua`）。已经拥有特质的角色不受影响。测试：`tests/sixthsense_range.lua`。
- 包含未单独上线的 0.3.57、0.3.58。
- 版本号随 `mod.info` 提升到 0.3.59。

## 0.3.58（2026-12-26）

- 调整：第六感（工坊 2863908612）改为被动：装了模组的玩家直接生效，不用在建角色时选特质，也不用达成解锁条件（`client/MZTSixthSenseRange.lua`）。不给角色添加特质、不改存档。测试：`tests/sixthsense_range.lua`。
- 包含未单独上线的 0.3.57。
- 版本号随 `mod.info` 提升到 0.3.58。

## 0.3.57（2026-12-26）

- 调整：第六感（工坊 2863908612）的感知范围从 8 格缩短到 6 格（`client/MZTSixthSenseRange.lua`），并且只感知角色所在的这一层（之前上下各 1 层也能感知）。测试：`tests/sixthsense_range.lua`。
- 版本号随 `mod.info` 提升到 0.3.57。

## 0.3.56（2026-12-26）

- 调整：第六感（工坊 2863908612）的感知范围从 16 格缩短到 8 格（`client/MZTSixthSenseRange.lua`，新文件）。上游没有范围设置项，扫描范围同步从 17 格降到 8 格。测试：`tests/sixthsense_range.lua`。
- 包含未单独上线的 0.3.55。
- 版本号随 `mod.info` 提升到 0.3.56。

## 0.3.55（2026-12-26）

- 修复：联机时抽油、加油、装零件等车辆菜单动作，物品在背包里时会随机被跳过（队列面板显示 SKIP）（`client/MZTVehicleItemTransferFix.lua`，新文件）。
  - 症状：桶在背包里时点“抽油”，时好时坏；失败后再点一次通常成功。
  - 根因：原版 `ISVehiclePartMenu.toPlayerInventory` 排队一次物品事务，随后 `equipWeapon` 触发 YetAnotherInstantItemTransfer 立即让服务端搬走同一件物品；事务到达时物品已不在背包，被拒绝，整串动作取消。根据代码与客户端日志推断，未在游戏内复现。
  - 修复：两步共用 YAII 的一次搬运，再等物品到位；同一次点击里不重复发送。不在玩家背包里的物品、主物品栏放不下的物品仍走原版。
  - 测试：`tests/vehicle_item_transfer_fix.lua`。
- 版本号随 `mod.info` 提升到 0.3.55。

## 0.3.54（2026-12-26）

- 数值：金属盔甲和塑料/金属的外置护具（护肘、护膝、护腿、护肩、头盔等）防水值统一为 1.0，原版与模组都包括（`shared/MZTHardArmorWaterproof.lua`，新文件）。用户需求：“防水的衣服是 0.8，金属的是 1.0”“护肘 护腿 等塑料/金属外置的，都一律按照 1.0”。
  - 判定：物品脚本里的受击音效为金属、锁甲或运动护具；音效不符合材质的物品用名单排除或补充。
  - 不变：皮、木、骨、轮胎、杂志、凯夫拉护具，皮质护肘护膝，冰球手套等软质件；裁缝模组的防水款本来就是 0.8。
  - 影响：这些护具不再变潮，也会替盖住的部位完全挡住雨水；已有物品同样生效。
  - 测试：`tests/hard_armor_waterproof.lua`。
- 版本号随 `mod.info` 提升到 0.3.54（0.3.52、0.3.53 没有单独发布，随本版一起上线）。

## 0.3.53（2026-12-26）

- 数值：角色变湿的速度由 0.3.52 的 ×0.5 改为 ×0.2，即原版的 1/5（`shared/MZTWetness.lua`，`WetnessIncrease` 0.015 → 0.003）。用户需求：“调低到1/5吧”。出汗和淋雨一起变慢，变干速度不变；影响范围同 0.3.52。
  - 测试：`tests/wetness_rate.lua` 改为核对 ×0.2。
  - 残余风险：手感未在游戏内实测；淋雨也很难湿透，淋湿着凉的威胁明显变小。
- 版本号随 `mod.info` 提升到 0.3.53（0.3.52 没有单独发布，随本版一起上线）。

## 0.3.52（2026-12-26）

- 数值：角色变湿的速度减半（`shared/MZTWetness.lua`，新文件）。用户需求：“随便动一下就湿润度爆表”，要求调低一半，淋雨也一起变慢。
  - 原因：不是故障，是原版出汗。正式服存档里，穿得厚的玩家活动时体温 37.7、出汗值 1.0，约 3 分钟湿润度从 0 到约 30%；报告者的一份存档身体湿润 39% 而衣服全为 0%，与淋雨、下雪、下水（先湿衣服）不符。没有抓到报告者湿润度上升的过程，这一点是推断。
  - 改动：加载时把 `ZomboidGlobals.WetnessIncrease` ×0.5（原版 0.015 → 0.0075）。引擎的出汗和淋雨共用这个常量（42.23.0 字节码 `ClothingWetness.updateWetness`）。变干速度（`WetnessDecrease`）不变。没有逐帧代码。
  - 连带：Railroader（3774360904）在车厢里自己计算湿润时读同一个常量，同样减半。
  - 不受影响：ImmersiveSnow 的落雪、RealWater 的下水、洗衣服、动态特质的健身/噩梦加湿，它们各用自己的数值。
  - 测试：`tests/wetness_rate.lua`（减半、变干与其他常量不变、常量缺失或不是数字时跳过）。
  - 残余风险：只是变慢，一直出汗或淋雨最终仍会湿透；减半后的手感未在游戏内实测。
- 版本号随 `mod.info` 提升到 0.3.52。

## 0.3.51（2026-12-24）

- 修复：技能达标就自动学会的配方，客户端学会了，服务端没学会，制作走完却没有成品（`server/MZTAutoLearnSync.lua`，新文件）。用户报告：制作 MadCrafter（工坊 3418701509）的电砍刀，动作做完，背包里还是原来的大砍刀。
  - 证据：正式服存档里 rssss 是电工 7 级，配方要求 4 级，但已学配方里没有 `MakeElectricMachete`；原来那把大砍刀（同一物品 ID）还在，周围和身上都没有电砍刀；服务端没有报错。另一客户端的 `console.txt` 在进服时有 16 行 `Recipe AutoLearned AnySkills - Make…`（全是 MadCrafter 的配方），该角色在服务端的存档里同样一个都没有。
  - 根因（42.23.0 字节码）：引擎只在升级时（`XpUpdate.lua`）和 `IsoWorld.init` 末尾检查 `AutoLearnAny` / `AutoLearnAll`，后者只查 `IsoPlayer.getInstance()`：联机客户端每次进服都会查，专用服务器从不查。中途加模组、技能早已达标的角色就只有客户端学会。制作由服务端执行，`CraftRecipeData.perform` 先问 `isValidRecipeForCharacter`，配方没学会就直接返回，不扣材料、不出成品，也不报错。
  - 改动：服务端每游戏分钟看一次在线玩家，对每个新上线的角色（重新登录、新角色都算）执行一次引擎在 `IsoWorld.init` 里做的那两个检查（`checkAutoLearn`、`checkMetaRecipes`），学到了就用 `sendSyncPlayerFields` 同步配方。门槛仍由各配方自己规定，学到的不会比客户端进服时自己学会的多。对所有模组的这类配方都有效，不只电砍刀。
  - 测试：`tests/auto_learn_sync.lua`（技能达标、不达标、每个角色只查一次、重新登录和换角色再查、死亡角色跳过、单个角色出错不影响其他人）。
  - 残余风险：上线后第一个游戏分钟之内制作这类配方仍会失败。某个角色检查时出错就不再重试（重新登录才会），日志只记第一次。只在建造菜单里的配方（`getAllBuildableRecipes`）引擎的这项检查本来就不管，这里也不管。
- 版本号随 `mod.info` 提升到 0.3.51（0.3.50 没有单独发布，随本版一起上线）。

## 0.3.50（2026-12-24）

- 汉化：AnruisiTown（安瑞斯镇，工坊 3659676359）的街道名在世界地图、小地图和地图搜索里显示中文。用户需求：这张地图的街道名全是英文。
  - 根因：作者写了中文（`Translate/CN/Streets.json`），但引擎不读这个文件：`Translator` 只读固定分类；`WorldMapStreet.getTranslatedText()` 把原名直接交给 `Translator.getText()`，没有已知前缀的文字原样返回（42.23.0 字节码）。原版区域的街道是中文，是因为 B42Trans_CN 整份替换了原版 `streets.xml`。
  - 改动：新文件 `client/MZTAnruisiStreetNames.lua`，把 32 个街道名和对应翻译键交给已启用的 Minidoracat 小地图（3763913359）的 `registerMaps`，由它在生成显示副本时换成中文；原名、导航和作者文件都不动。没有替换 `streets.xml`：那样作者改路后会一直显示旧路。译文沿用作者的 CN；CH 为对应繁体；EN 为原名。地图搜索结果的来源显示“安瑞斯镇”。已有别的地图包描述这张地图时让给它（两份同时登记会让 Minidoracat 两份都不用）。
  - 翻译：新增 33 个键 `UI_MZT_Map_AnruisiTown`、`UI_MZT_Street_*`（CN/CH/EN）；`CH/UI.json`、`EN/UI.json` 为新文件。
  - 同类检查：正式服启用的模组里，自带 `streets.xml` 的只有 AnruisiTown 和 B42Trans_CN（已是中文）。
  - 测试：`tests/anruisi_street_names.lua`；`tools/verify.sh` 用正式服装着的真实街道表和 Minidoracat 源码跑：每条街道都有译文、登记通过它的校验、能查到中文；作者新增或改名街道时会失败提醒。
  - 残余风险：客户端未实机验证。验收看 `console.txt` 有 `AnruisiTown street names: 32 names registered` 和 `street data prepared: AnruisiTown (CN, N display changes)`（N 大于 0），地图上街道名是中文。`registerMaps` 必须填图片名，而我们没有图片，所以每次打开世界地图或重建小地图，日志会多出 `map pack MyZombieTweaks missing AnruisiTown.pyramid.zip`（第一次打开约三行），无其他影响。作者以后新增的街道在补译之前仍是英文。
- 版本号随 `mod.info` 提升到 0.3.50。

## 0.3.49（2026-12-23）

- 修复：推车超重保护（`MZTCartLoadGuard`，0.3.32 起按字节估算）在正式服从未生效，每次估算都报错并放行。
  - 症状：正式服日志 `Object tried to call nil in itemBytes`（`MZTCartLoadGuard.lua:192`），随后 `CartLoadGuard: estimating a cart failed, guard skipped`；只剩 12,000 件的件数上限有效。
  - 根因（42.23.0 字节码）：`LuaJavaClassExposer.exposeMethods` 跳过带 `@HiddenFromLua` 的方法，`InventoryItem.getByteData()` 带这个注解，所以 Java 里是 public、Lua 里是 nil（`MapItem.getSymbols` 同样）。`itemBytes` 用到的其他方法都可用，已用真实 Kahlua 逐个核对。旧测试的桩自带 `getByteData`，测不出来。
  - 改动：
    - 不再调用 `getByteData`。带这种数据的只有尸体和收起的人体模型（只有 `IsoDeadBody`、`IsoMannequin` 写这个字段），改为按类型和贴图识别，每件按 16 KB 计；里面装了多少在 Lua 里看不到。
    - 每个物品方法都经 `read` 调用：Lua 里没有或调用失败时，按这一项平常的大小（`M.UNREADABLE` 表）计并只记一行日志，不再让整个估算失效。整件物品都无法估算时按 1024 字节计。
    - 估算常数用真实物品重新核对：原值对 5092 种原版物品中的 4330 种偏低（如罐头、收音机、带液体的容器）。普通物品 20 → 40 字节，并补上引擎写入的名字、液体/属性组件、收音机、地图、武器配件、衣服补丁、笔记本文字、调料与厨师名、受精蛋的基因（每枚约 880 字节，1,500 枚就超过 1 MB）、图纸随机带的配方、家具的贴图名与灯泡、动物；用过一部分的物品不再按“相同物品”合并。12,000 件普通物品仍可拿起；上限（600,000 字节 / 12,000 件）不变。
  - 测试：新增 `tests/cartguard/`，在一次性容器里只读挂载正式服游戏文件，用真实 Kahlua、脚本和物品跑守卫：方法不可用、多传参数都会失败，5092 种原版物品以及改名、写字、炖菜、受精蛋、存满频道的收音机等的估算都不低于 `InventoryItem.save` 实际写出的字节，超限推车拒绝、正常推车放行；旧版守卫在此测试下失败。已接入 `tools/verify.sh`（只在 cat-server 运行）。`tests/cart_load_guard.lua` 的桩去掉 `getByteData`、多传参数报错，并对守卫读取的每个方法，用真正带有该数据的物品测“隐藏”“抛错”和“不该为空却返回 nil”，估算都不低于正常值。
  - 测试服实测（正式服同一套 144 个模组，临时探针，不进包）：13,043 种物品（含全部模组）的估算都不低于实际写出的字节，其中 4,268 种带外观的衣物在满身血污、破洞、补丁后也是；尸体实际约 300 字节（随身物品多少不影响）、动物 1.1–1.3 KB、人体模型（12 种）0.6–1.5 KB，都远低于固定值。先前版本在这一步查出图纸和两种贩卖机偏低，已补。
  - 残余风险：估算比实际偏高，全是食物的推车约 4,600 件就会被拒（引擎会合并完全相同的物品，守卫只合并相邻的普通物品）；尸体、人体模型每件按 16 KB 计，一车第 37 具起就会被拒。没有自带配方的杂志按脚本里的配方表计（引擎不写），最多偏高约 800 字节，同一种要几百本才会受影响。Java 方法在内部抛异常时 Lua 只得到 nil：配方、调料、厨师名、外观、家具贴图（人体模型靠它识别）这些本来就可能为空的项会被当作没有，其他项仍按固定值计。画满标记的地图内容看不到，单件可能超过固定值。估算 12,000 件约需 0.3–0.5 秒，只在拿起推车时算一次。
- 修复：AnruisiTown（工坊 3659676359）让背包和推车失去 Void Storage 的无限容量（`shared/MZTAnruisiBagRoom.lua`，新文件）。
  - 症状（读代码发现，未在游戏内复现）：装了 AnruisiTown 后，背包、推车按自身容量拒收；箱子等世界容器不受影响。
  - 根因：它的 `MilitaryStorageBackpackCapacity.lua` 只想改 `Base.MilitaryStorageBackpack`，却在 OnGameStart / OnServerStarted 替换 `ItemContainer.hasRoomFor`，对所有属于某件物品的容器都自己比重量，不再调用之前的函数；Void Storage（3815888665）、Unified Carts 的停放推车处理和原版规则一起失效。
  - 改动：属于物品的容器重新由 AnruisiTown 之前的函数回答；军用背包由之前的函数或 AnruisiTown 任一允许即可；其他容器不变，`getEffectiveCapacity` 不动。没有启用 AnruisiTown 时什么都不装。
  - 顺序不靠假设：加载文件时和 OnInitGlobalModData（42.23.0 字节码：在 `IsoWorld.init` 里触发，早于上述两个事件）各把自己的一层垫在下面，事件里再用两个探测对象查清各层顺序；探测到 AnruisiTown 压在我们这层上面时才改，其余情况（Void Storage 在它上面、中间夹着自己回答的模组、它没有替换）保持原样并记一行日志。日志同时写明取回的函数里有没有 Void Storage。
  - 测试：`tests/anruisi_bag_room.lua`，客户端与服务端各跑：两种包装顺序、Void Storage 晚装或没装上、中间夹层、加载顺序颠倒、单独 AnruisiTown、停放的推车、事件重复触发、没有 AnruisiTown；`tools/verify.sh` 另用正式服装着的三个真实工坊文件跑同样的用例。
  - 残余风险：若有模组紧挨着 AnruisiTown 包装同一函数、只对自己的背包有特殊规则而其余放行，探测不到，那条规则对背包会失效（目前启用的模组里没有）。客户端未实机验证；验收看客户端 `console.txt` 有 `AnruisiTown bag room: bags and carts are asked the way they were before AnruisiTown again` 和 `Void Storage is in the restored function`。
- 版本号随 `mod.info` 提升到 0.3.49。
- 新增服务端 `PzoBridgeGuardAgent` 1.0.0（2026-12-24，0.3.49 发布之后；只改服务端 agent 与验收脚本，MOD 与客户端 jar 不变，所以版本号不变、客户端不用更新）：不让 PZOServerEngine 4.7.3 从自己的线程执行 Lua。
  - 症状：2026-12-23 16:39 UTC 那次启动 `acceptance.sh` 通过，但末日铁道 `S.init` 报 `attempted index of non-table`（`IR_Rail.lua:56`），铁路功能到再次重启才恢复。
  - 根因（4.7.3 字节码）：`PZOEngineBridge.initialize()` 启动线程 `PZO-Kahlua-Bridge-Hook`，把 `attemptAttach(true)` 交给 `GameThreadQueue`；专用服务器没有客户端主循环去取，60 秒后就在该线程里直接执行 Lua。启动超过 60 秒（工坊更新、机器忙）时主线程正好在加载模组，两个线程同时用一个 Lua 虚拟机，出错的位置是随机的。正式服容器日志里 190 次完成的启动有 12 次在启动期报 Lua 异常，12 次都在桥接执行的同一秒；其余 178 次为 0 条。
  - 改动：`patches/pzo-bridge-guard/` 把该线程的线程体换成直接返回。它给服务端加的只有客户端主菜单界面；`PZOEngine` 全局变量仍由 `onLuaEnvCreated()` 在主线程绑定。4.7.3 没有开关；官方在 5.0.3 修复（PZO-Launcher issue 107），升级到该版本或更高时去掉本 agent。没有直接升级，因为 5.0 是大改版，12-20 之后两天内连发 7 版，风险比去掉一个线程大。
  - 验收：新增 `server/scripts/check-lua-errors.py`，由 `acceptance.sh` 最后运行，启动期有 Lua 异常或任何时候有错误线程的 Lua 都判失败（见 `server/README.md`）。`acceptance.sh` 等待 `SERVER STARTED` 时改为只看本轮日志：容器重启后旧日志还在，原来会立刻误以为已启动（测试服第二次启动时发现）。
  - 测试：`patches/pzo-bridge-guard/test/`（桩类先重现、再证明修复；改名或形状不同时不改；对真实 `PZOServerEngine.jar` 转换、校验，且只有这一个方法变化）和 `tests/check_lua_errors_test.py`，都由 `tools/verify.sh` 运行。检查脚本对正式服修复前那次启动判失败。
  - 残余风险：PZO 换版本后若类的形状变化，只打一行 `[PzoBridgeGuard] PZOEngineBridge left unchanged` 并恢复原行为，由上面的验收检查发现。PZO 还有一处同样会退回自己线程的代码（`LuaModGuard` 的 `PZO-LuaModNotice`），只在 PZO 判定自己的 Lua 模组没装而整体停用时才走，正式服从未发生，没有处理，同样由验收检查发现。启动后 65 秒内就进服的玩家触发的 Lua 异常也会被算作启动失败。

## 0.3.48（2026-12-22）

- 修复：物品名使用中、移动中变回英文；汉化改为“引擎写入名字的那一刻替换”，不再靠每 2 秒扫描补救。用户需求：汉化在使用/移动时会变回英文，希望加载 Lua 完成时就替换，减少开销。
  - 根因（42.23.0 字节码）：正式服 `language=EN`，英文名会反复推给客户端——(1) `ItemStatsPacket` 对每个食物无条件带上服务端 `getDisplayName()`，客户端 `applyItemStats` 不看 `isCustomName` 直接 `food.setName(英文)`，变质更新、吃一部分、烹饪、加料都会触发；(2) `InventoryItem.save/load` 在名字不等于默认名时传写死的英文名（杂志、书、报纸、铭牌、车钥匙、鱼、家具、成品餐），每次转移/重新同步都覆盖一次；(3) `SyncItemFieldsPacket` 对自定义名物品写回英文名。旧做法只在物品栏刷新前和 2 秒扫描时改回来，中间和其他界面会看到英文。
  - Java（`MyZombieTweaks.jar` 1.2.4，仅联机客户端）：`InventoryItem.setName` 入口与 `load` 返回前调用 `localizeItemName`：等于该类型英文默认名 → 客户端默认名；（类型, 英文名）已解过 → 直接用记住的中文；没见过 → 保留原文并排队（上限 4096，弱引用）。英文默认名表用引擎自己的 `Translator` 读取函数，在连接服务器加载 Lua 时读一次。`LuaManager.init` 返回前放入 `MZTNative.prepare/poll/remember/text/englishName`；每次 Lua 重置清空。服务端、单机不生效；`-Dmzt.localizeNames=0` 可关闭。两处钩子独立于原有的重量/收藏补丁，任一失配不影响另一项。
  - Lua：`client/MZTL10nHook.lua` 每 tick 最多取 40 个未解名字交给原有 Provider，结果（含“没有译文”）交还给 Java；兜底扫描从 2 秒降到 30 秒。没有新 jar 或单机时与旧版完全相同。`shared/MZTL10n.lua` 新增 `lookup`/`englishName`（查上述英文表）、`onRenamed` 回调与 Provider 选项 `memo = false`（结果不只由类型和英文名决定时使用）。
  - `Translate/EN/ItemName.json`（新文件，228 条）：这些物品（主要是 Meat Expansion 2.0 的变质肉）没有英文翻译键，英文名只写在脚本 `DisplayName` 里；补成同样的英文，供上面的英文默认名表识别，显示不变。
- 汉化：补齐引擎在服务端用英文拼出来的名字（审查发现：原来没有译法，会一直是英文）。
  - 食物（`TimeScaleMealNameFix.lua`）：装碗 `Bowl of X`、切片 `X Slice`、`X with <调料>`、`Coffee Beverage`；屠宰肉的等级 `Beef (Prime Cut)` 以前被当成引擎状态去掉、只剩“牛肉”，现在保留为“牛肉 (上等肉块)”。
  - 其他（新文件 `client/MZTEngineNames.lua`）：证件、名片（职业）、传单、照片、食谱剪报、图纸、股票、雪花球、吊坠、带鱼饵的鱼竿、刮刮乐、钥匙圈、信件。不写死词表：Java 在读英文默认名表时，顺带用引擎的 `Translator` 读 IG_UI/Print_Media/Print_Text/Recipes/ContextMenu 的英文文本，`MZTNative.text` 按英文反查客户端译文；人名保留原文；玩家自己命名的物品（`isCustomName`，引擎自己设此标记的股票除外）不动。
- 修复：`MZTL10n.hasCJK` 在游戏里一直返回 false（审查发现，早于本版）：Kahlua 把 `\ddd` 按 UTF-8 解码，`[\228-\233]` 变成无效字符范围；标准 lua5.1 按字节匹配，测试看不出来。改为完整字符范围，名字已是中文时不再逐个询问只处理英文的 Provider；名牌 Provider 显式 `allowCJK`，行为不变；已是中文的杂志/书名不再被改写。`TestMyZombieTweaksAgent` 用真实 Kahlua 执行这个函数。
- 汉化：按正式服 `Mods=` 顺序合并原版与全部模组的 EN/CN 翻译逐键比对，新增 1357 条 CN（ItemName 486、IG_UI 278、Recipes 239、Tooltip 153、Sandbox 131、UI 57、ContextMenu 13），不改动 MZT 已有键；其中 14 个 UI 键覆盖其他模组 CN 文件里仍是英文的文本。
  - 覆盖：Tomb's Stockings、Kenshi Arsenal、Constelar Motorhome、Simple Suppressors、Cye's Push Doors、Whose Key Is This（含 Light Keys）、Julle's Portable Ladders、Skully's Zombie Collision、Visible Item Storage、Tomb's Goth Makeup、Meat Expansion 2.0、ZombieBuddy、Unified Carts、Zombie Visibility Fix、Neat Crafting、Queued Actions、Sixth Sense Moodle、Livestock Panel Plus、Sentinel Turrets、Minidoracat 自动驾驶/小地图等。占位符 `%1`、`%%`、`<…>`、换行逐条与英文核对一致。
  - 没有翻译：ImmersiveSnow / HydeCoUnderGround 的内部贴图与地块名、Unified Carts 水管分段、人名、品牌；少数直接写在上游 Lua 里的英文（见残余风险）。第三方模组的新增条目只有 CN，没有 CH。
- 测试：新增 `tests/engine_names.lua`（上述各种拼接名、玩家命名不动、没有译文不动、没有新 jar 时不报错）。新增 `tests/l10n_native.lua`（取队列→改名→交还、无译文只记一次、排队后已改名的不动、每 tick 上限、坏物品隔离、面板改名也交还、30 秒/2 秒扫描间隔、单机不用、`memo = false`）。`TestMyZombieTweaksAgent` 新增物品名用例，用真实 `LuaManager.init` + Kahlua 从 Lua 调用桥，并去掉 42.23 已不存在的 `RandStandard.init()` 调用；对原版 `projectzomboid.jar` 和本机 pzopt 覆盖类各跑一遍均通过。
- 残余风险：实机联机客户端未验证。验收：客户端日志有 `names localized on setName/load`、`MZTNative bridge`、`English item names: N loaded`；吃一部分食物、烹饪、在容器间移动杂志/成品餐时名字始终是中文；无 Lua 报错。某个英文名在本次会话中第一次出现时，通常晚 1 个 tick 变中文（每 tick 处理 40 个，一次涌入更多时顺延；队列满 4096 时由面板刷新或兜底扫描补上）。绕过物品栏面板、又没有经过 `setName`/`load` 的名字（如 `Moveable.ReadFromWorldSprite` 直接写字段）最长 30 秒才改（原 2 秒）。玩家给物品起的名字若与引擎的英文名逐字相同，可能被当成引擎名显示为中文。传单标题约一半在各汉化包里没有中文，仍为英文。以下上游硬编码英文仍为英文：Water Pipes 信息窗标题、Manage Containers 的 `<No category set>`、Mini Health Panel 的 `No action available`、Shelter Hold 蜂箱的 `Stop`、HydeCo 日志选项、Julle's Liquid Tankers 预览窗。
- 版本号随 `mod.info` 提升到 0.3.48。
- 新增服务端 `SnowRampAgent` 1.0.0（2026-12-23，0.3.48 发布之后；只改服务端 agent，MOD 与客户端 jar 不变，所以版本号不变、客户端不用更新）：积雪逐步变厚。用户反馈：雪地过一阵子就整片突然变成新的样貌。
  - 根因（42.23.0 字节码）：`ClimateManager.updateSnow` 把一小时的降雪攒到整点才一次性加进 `snowFracNow`，客户端按它画整片地面，所以每个游戏小时（现实约 75 秒）整片跳一次。ImmersiveSnow 只分档显示减少，增加时立即跟随。
  - 改动：`patches/snow-ramp/` 在 `updateSnow` 末尾把增量分到 :10–:50 共 5 步；服务端本来就每 10 个游戏分钟同步一次，客户端直接按新值画。不在客户端用 Lua 改雪量：客户端原版每帧都写雪量，pzopt 又把 Lua 限到每秒 60 次，会重现两种雪量来回闪。真实雪量 `snowStrength`、融雪、强制下雪不变。
  - 测试：`patches/snow-ramp/test/`（五步、融雪立即、小变化步数更少、重启续接、时间快进、方法改名或换类型时不改），并对真实 `ClimateManager` 转换和校验字节码；已接入 `tools/verify.sh`。
  - 残余风险：画面未实机验证。显示的雪比真实雪量最多晚一个游戏小时；下大雪时每小时由重画 1 次变为最多 5 次，低配电脑可能感到轻微卡顿。游戏更新后若 `updateSnow` 用到的字段、方法变化，只打一行日志并恢复原版行为；验收时要看启动日志有 `[SnowRampAgent] Patched`。每小时涨幅小于约 6% 时步数少于 4（每步至少 2%）；全员睡觉快进时这几次重画会挤在很短的现实时间里。
- 测试服验收脚本 `server/scripts/test-pause.py`：正式服现为 `PauseEmpty=false`，测试服继承后验收报 `Unexpected PauseEmpty setting, expected true`。改为继承到 false 时在测试服内先打开再测，测完还原；不改正式服设置。

## 0.3.47（2026-12-20）

- 调整：第六感（SixthSense，2863908612）图标固定为红色，悬停只显示“第六感”和一句固定的话（“你感觉附近有动静……”），不再显示方位。用户需求（0.3.46 之后）：图标显示仍在变化；提示只要“第六感”加一句固定的话；只显示红色，不显示其他颜色。另外去掉 0.3.46 悬停框里的空白行。
  - 改动：`client/MZTSixthSenseDirection.lua` 改名为 `client/MZTSixthSenseHint.lua` 并简化：不再包装 `SquareUpdate`/`resetCycle`、不再计算方位；保留游戏开始时替换 `OnPlayerUpdate` 处理函数、按 42.13 `hasSixthSense` 判断天赋。第六感图标实例的 `setValue` 把所有“显示”值固定为 0.0（MF 默认阈值下“坏 4 级”，全红；MF 42.20 的 `getMoodleARGB` 按 等级/4 把坏色混入灰色，而 `MF_Config` 把灰色设为白色，坏 1 级只是淡粉色，审查发现后改为 4 级；上游自己“近在咫尺”也用 0.0），“隐藏”值 0.5 照常通过（范围与抑制不变）；每次更新后清除箭头与抖动；当前等级的标题写 `IGUI_MZT_SixthSense_Title`（第六感），描述写 `IGUI_MZT_SixthSense_Hint`，两行都有内容，没有空白行。
  - 翻译：删除 12 条方位键 `IGUI_MZT_SixthSense_{N,…,Unknown}`，新增 `IGUI_MZT_SixthSense_Title`、`IGUI_MZT_SixthSense_Hint`（CN/CH/EN）。
  - 测试：`tests/sixthsense_direction.lua` 换成 `tests/sixthsense_hint.lua`（MF 形状的图标桩与 42.13 形状的上游桩；0.2–15 格各距离档与来回变化都是坏 4 级（全红）、同一级、固定标题与描述、无箭头、无抖动；超出范围与抑制时隐藏，隐藏/再出现不抖；已有绿色档位首次固定为红色、重复固定不再设值；重生后新图标实例、分屏两名玩家各自处理；无天赋不动作；`hasSixthSense` 缺失时退回 `Trait`；图标尚未创建时不报错；文本缓存；只替换不重复注册；无第六感、服务端不加载；三语两键齐全且旧方位键已删）。
  - 残余风险：实机未验证。验收：靠近/远离时图标始终同一红色、不抖、无箭头；悬停两行“第六感 / 你感觉附近有动静……”；`console.txt` 有 `SixthSense: moodle is always red with a fixed hint` 且无 Lua 报错。上游在距离档变化时每帧仍会调一次 `setValue` 与 `getText`（值被固定后与它算出的档位不同），开销很小。图标出现/消失本身仍表示约 16 格内有没有人（天赋本身）。玩家若在 MoodleFramework 选项里关闭背景颜色，图标不显示红色（客户端个人设置）。
- 版本号随 `mod.info` 提升到 0.3.47。
- 服务端制品（不进客户端包、不改正式服任何文件）：仓库 `server/manifest.json` 与 bundle 对齐正式服。
  - 症状：带 `--bundle dist/server-bundle` 重建测试服时 `prepare.py` 报 `sha256 mismatch: .../server/PZOServerEngine.jar`；若用该 bundle 部署，会把正式服 PZOServerEngine 降回 3.0，并把 GeneratorWearAgent 换成在 42.23 上 `Disabled` 的旧版（jar 与 manifest 自洽，`prepare.py` 拦不住）。
  - 根因：2026-12-15 游戏升到 42.23.0 时，正式服在仓库外升级了 PZOServerEngine 3.0 → 4.7.3（备份 `manual-pzo473-20261215T122145Z`），并按 42.23 的 `IsoGenerator.class` 指纹（`38e28010…`）以 `--release 25` 重编 GeneratorWearAgent（备份 `manual-generatorwear-42.23-20261215T122548Z`），都没回收入库；`verify.sh` 只核对仓库内部一致，不看正式服。
  - 改动：`server/manifest.json` 内容改为正式服 `deploy/server-manifest.json`（`pz_build` 42.23.0、PZO 4.7.3、GeneratorWear 哈希 `5ac57ab7…`）；`patches/generator-wear/` 入库正式服 jar 原件，源码指纹改为 42.23，`--release 25` 重编与 jar 的 class 逐字节一致，`MANIFEST.MF` 与 jar 一致（不需要也没有 `Can-Retransform-Classes`：agent 只 `addTransformer`、不 retransform）；`server/build.sh` 每个 agent 单独指定 `--release`；`tools/verify.sh` 新增断言：仓库 manifest 与正式服 manifest 逐字段相同、正式服各 jar 实际哈希等于仓库 manifest，不同即 FAIL（仓库领先待部署时 `MZT_MANIFEST_AHEAD=<理由>` 降为 WARN）。正式服 `deploy/CarryWeightAgent.jar` 是改名前遗留，不在 vmArgs/`java-tool-options.env`，不入 manifest。
  - 验证（回读命令 → 输出）：
    - `bash server/build.sh` → 4 个 agent “class 一致”（nutrition-scale 按原标记仅打包），`manifest 哈希核对：通过`。
    - `sha256sum dist/server-bundle/deploy/*.jar` 对 `sudo -n sh -c 'sha256sum /DATA/AppData/ProjectZomboid/deploy/*.jar'` → FoodRot `7baaef90…`、GeneratorWear `5ac57ab7…`、MyZombieTweaks `1b7b25d1…`、NutritionScale `6c979d52…` 逐个相同；`sudo -n sha256sum .../server/PZOServerEngine.jar` → `0472272c…` = manifest。
    - `diff <(python3 -m json.tool server/manifest.json) <(sudo -n python3 -m json.tool .../deploy/server-manifest.json)` → 无输出。
    - `unzip -p .../server/java/projectzomboid.jar zombie/iso/objects/IsoGenerator.class | sha256sum` → `38e28010…e9dd` = 源码指纹；`javac --release 25` 重编 class 与入库 jar `cmp` 相同。
    - `docker logs --since <StartedAt> projectzomboid-pz-1 | grep -E 'GeneratorWear|PZO-Server\] Version'` → `[PZO-Server] Version: 4.7.3`、`[GeneratorWear] Enabled: hourly wear roll 1/10000000`。
    - `sudo -n bash server/scripts/rebuild-test.sh --yes --keep --bundle dist/server-bundle` → `ACCEPTANCE PASSED`；测试容器日志同样两行，Lua ERROR 与正式服本轮相同（13 条 PZO `assertOwnerThread`、1 条原版 Mannequin zone），0 条 checksum 不匹配；随后 `docker compose down` 并清空测试根。
    - `bash tools/verify.sh` → `仓库 manifest 与正式服一致（6 个 jar 哈希相同）`；改仓库 manifest 版本号 / 哈希、正式服 jar 变化或缺失、正式服 manifest 多 agent 或非法 JSON 均 FAIL。
  - 未覆盖边界：断言只在服务端运行 `verify.sh` 时生效（在 cat-server 上读不到正式服即 FAIL，别处 WARN 跳过）；NutritionScaleAgent 仍是“源码超前于 1.0.2 jar”，沿用原标记。

## 0.3.46（2026-12-20）

- 调整：第六感（SixthSense，2863908612）图标不再透露任何远近，只剩方位。用户需求（0.3.43 之后）：把图标标题和远近箭头也去掉，也不显示抖动。
  - 现状（0.3.43）：悬停描述已改为方位，但上游仍按距离档改变图标：等级（背景深浅、好/坏两种颜色）和对应标题（如“有个人在我周围”“有人近在咫尺了”）、接近/远离箭头（`setChevronCount(2)`），以及每次换档时 MoodleFramework `setValue` 触发的抖动（`MoodleOscilationLevel = 1`）。
  - 改动（`client/MZTSixthSenseDirection.lua`）：在第六感图标实例上包一层 `setValue`，凡是“显示”的值一律固定为 0.6（MF 默认阈值下的“好 1 级”），“隐藏”值 0.5 原样通过，所以感知范围（约 16 格）和抑制照旧，只是感知期间等级、颜色不再变化；首次包装时若图标停在别的档位，移到固定档。每次更新后清除箭头（`setChevronCount(0)`）和抖动（`MoodleOscilationLevel = 0`）。悬停只显示一行方位（写在标题位置），描述置空，不再显示等级标题。
  - 翻译：同格时的“有人就在我身边”会透露距离，改为与“说不清方向”相同的文字（CN/CH/EN）。
  - 测试：`tests/sixthsense_direction.lua` 的心情图标桩改为 MF 的形状（阈值、类方法、换档抖动），上游桩按真实距离档设值并画箭头；新增：0–9 格各距离档都固定为好 1 级、无箭头、出现和消失时都不抖动、无目标时隐藏、已有档位首次固定、重复固定不再设值、悬停描述为空。
  - 残余风险：实机未验证。验收：悬停图标只显示方位一行；靠近/远离时图标颜色不变、不抖动、没有箭头；`console.txt` 无 Lua 报错。图标出现/消失本身仍表示“约 16 格内有人/没有人”（这是天赋本身）。
- 版本号随 `mod.info` 提升到 0.3.46。

## 0.3.45（2026-12-20）

- 修复：技能页悬停提示有的技能显示描述、有的显示 `IGUI_perks_Running_Description` 这类键名（用户截图：冲刺）。
  - 根因：中文翻译工坊模组 B42Trans_CN（3556544454，`ISSkillProgressBar_Fix.lua`）替换了 `ISSkillProgressBar:updateTooltip`，先把技能映射成它自己的键名（Sprinting→Running、Husbandry→Animal Care、Farming→Agriculture、Doctor→First Aid、FlintKnapping→Knapping、MetalWelding→Welding、Blacksmith→Blacksmithing、SmallBlunt/SmallBlade/Blunt/LongBlade→Short/Long Blunt/Blade，按显示名反查时还得到 Carpentry、Foraging、Lightfooted、Sneaking），以便显示它的分级说明；这些键名没有基础 `_Description` 文本，`getText` 原样返回键名。原版按 `perk:getId()` 取的描述键是齐的。
  - 全量核对（按正式服 `Mods=` 顺序合并原版与各模组 CN/CH/EN `IG_UI.json`，模拟该模组的映射，35 个技能）：修复前每种语言 15 个缺描述（长棍、短棍、长刀、短刀、木工、急救、石器、锻造、金工、搜寻、轻巧、冲刺、潜行、耕作、畜牧），修复后 0 个。
  - 改动：新增 `client/MZTSkillTooltipDescription.lua`，不改工坊文件：包装最后生效的 `updateTooltip`（加载时与 `OnGameBoot/OnGameStart` 各装一次，幂等），只修已生成的提示文本：描述键确实缺失时换成原版 `IGUI_perks_<getId()>_Description`；原版也没有（无描述的模组技能）则去掉这一空段。该模组的分级说明（如“+15%冲刺速度”）保留。修复出错时保留原文并只打印一次 `[MZT] skill tooltip description fix failed`；服务端不加载。
  - 测试：新增 `tests/skill_tooltip_description.lua`（别名键替换、带空格键名与含 % 的描述、已有描述不动、无描述段落删除、`getId` 缺失/出错、幂等、模组晚于本文件替换函数、类晚出现、修复出错回退且只警告一次、服务端不安装）。
  - 残余风险：实机未验证；验收为悬停上述 15 个技能均显示中文描述、`console.txt` 无相关报错。
- 版本号随 `mod.info` 提升到 0.3.45。

## 0.3.44（2026-12-20）

- 调整：废车场哨兵（Junkyard Sentinel，工坊 `3810406718`，mod id `SentinelTurrets`）“设施”（电力）页按字号与窗口大小重排（界面重排第三批，0.3.31 留下的“设施”页）。
  - 症状（用户截图，字号档 6、窗口放大）：页面只占窗口左边一块，右边露出游戏画面；左侧列表停在半高；顶部三块卡片里“日照 46% - 风速 40 km/h”“12:34 / 40 件设备开启”压在大数字上，汇总行压在电量条上；“部件”框里“4 / 12”“0.084 kW”“充电中”叠在一起；电池格里的“59%”挤成一串；“今天”栏标签与数值重叠；24 小时图的时间刻度挤在一起，曲线在陡的地方成了虚点。
  - 根因：① 上游 `SNT_PowerClient.lua` 的 `SNTPowerPanel` 只在 `createChildren` 读一次面板宽度（`rx/rw`、列表尺寸、ON 与“显示范围”按钮），而 `MZTSentinelTurretsFix` 每帧按窗口改面板尺寸，`render` 又用实时高度，于是宽度停在旧值、下面两个框被拉长；② 所有偏移按 16 像素小号字写死（卡片高 92、三行在 y+9/+36/h−22，部件行按 15 像素居中、列在框宽 40%/53%，电池格在柜名下 18 像素，“今天”标签与数值相隔 17 像素，图表单位在坐标轴上方 18 像素，刻度不防重叠）；曲线每 2 像素画一个 2×2 小块，竖直方向不补线。
  - 改动：新增 `client/MZTSentinelPowerPage.lua`，不改工坊文件，只包装 `SNTPowerPanel` 自己的 4 个方法：
    - `prerender`：每帧按面板实时宽高与小/中/大号字高重排子控件并缓存（键：宽、高、三档字高）：列表宽 = 面板宽 × 0.26，限制在 300–420，高度铺满；列表行高与已有行按字高同步；ON、“显示范围”、“重命名/保存”按钮高 max(26, 字高+10)、宽按文字；改名输入框给“保存”与最宽的状态标签留位置。
    - `render`：整页按字高与文字宽度重画（数据与辅助函数仍用上游 `SNT.PowerUI`）：标题行（名称至少保留 3 个字，状态标签、“未加载”提示依次让位并截断）；提示行常驻；三块卡片高度 = 内边距 + 图标/标题/标签行 + 大号字 + 说明行（说明最多折两行，用 `MZTSentinelTurretsFix.wrap` 断中文）；汇总行与电量条按字高下移；“部件”框列宽按实际文字算，放得下时保持上游 40%/53% 列位；电池格百分比放不下时去掉“%”、再放不下不画；用电行与“今天”栏按字高；24 小时图的单位、刻度、时间标签按字高留位，时间标签按宽度隔一个或只留两端（放不进坐标轴宽度的不画），纵轴刻度按高度隔一个或只留两端，曲线每一步补齐与上一步之间的高度，不再断成虚点；图例放不进标题栏时放到下一行。
    - `drawRow`（列表行）：行高、名称与距离、电量条按字高；名称与距离不重叠。
    - `onMouseDown`：双击名称改名的判定区按实际名称宽度和标题行高；部件行点击区用重排后的行。
    - 框放不下：上排两框只有整框放得下才画，下排同上游规则（高度不够时不画），框不会压住“显示范围”按钮；窗口拉大即可看到全部。
    - 出错回退：布局、整页绘制、列表行、点击四处各自 `pcall`，失败只打印一次 `[MZT] SentinelTurrets Power page layout|drawing|list row|click fix disabled: ...`，之后该处永久回到上游函数（整页绘制回退后按钮不再随窗口移动，避免压住上游固定位置的页脚文字；布局出错时整页回到上游）；`install()` 幂等，`OnGameBoot/OnGameStart` 再装一次；服务端直接返回。
  - 未改：上游文件、翻译文本、服务端电力逻辑。“今天 0.0 kWh”与曲线停止更新是上游设计：系统所在区块未加载时（标题旁“未加载 - 上次已知数据”）服务端不推进该系统，跨日后今日电量清零，回到附近加载后按平均日照/风力补算，不属于显示问题。
  - 布局预算（`MZT_BUDGET=1 lua5.1 tests/sentinel_power_page.lua`，中文、满数据）：
    - 字高 16、面板 1040×650：列表 300、行高 48、按钮 26、标题行 29、框标题 22；上排框 y=227 高 162，下排高 219，框底 ≤ 616（按钮上方 8 像素）。
    - 字高 38（字号档 6）、面板 2497×1655（窗口默认 2517×1852）：列表 420、行高 71、按钮 48、标题行 51、框标题 44；上排框 y=398 高 340，下排高 853，框底 ≤ 1599。
    - 字高 38、面板 1040×650（窗口最小尺寸）：顶部占到 y≈398+，剩余不够上排框所需 264，只画顶部；字高 26 同尺寸只画上排。
  - 测试：新增 `tests/sentinel_power_page.lua`：字高 14/16/26/38 四档 × CN、EN（英文字母按 0.6 和 1.0 倍字高两种宽度）× 面板 1040×650、1040×583、1040×1000、1040×1655（窗口最小宽度就是创建宽度，高而窄的页面也会出现）、1480×950、1880×1000、2497×1655、2497×1700 × 6 种数据状态（满数据：长名称、2 条提示、2 个电池柜、10 种用电、48 点历史；普通；无电池/无历史/关闭；耗电大于发电的夜间；未选中系统；改名中），共 576 个用例，断言子控件跟随面板（列表宽高、行高含已有行、`rx/rw`、ON 贴右、“显示范围”贴底、按钮高度与文字宽度）、每段文字在所属框和面板之内、任意两段文字不重叠、文字不压按钮/输入框、框底不越过按钮、列表行文字在行内且不重叠；字高 38 默认窗口下各区都画出（今日数值、图表“当前”与刻度、电池百分比）；陡峭曲线无竖向断口；双击名称改名、部件行点击点亮对应部件、其他点击交给 `ISPanel`；同尺寸多帧布局不变、改尺寸/改字号重算；截断不切半个汉字；绘制出错回退上游且只打印一次、回退后按钮不再移动；列表行出错、布局出错各自回退上游且只打印一次；重复安装不叠加；无上游类时不动作；服务端不加载。
  - 残余风险：实机未验证；`tests` 用的是按字数估算的字宽，真实字体（尤其英文比例字体）与 Large 字号高度以截图为准。安装后检查点（字号档 6）：① 窗口默认大小打开“设施”页：列表铺满左侧整高、右侧内容铺满到窗口右边，ON 在右上、“显示范围”在左下；② 三块卡片、汇总行、电量条互不重叠；③ “部件”四行四列、电池格百分比、用电行与“今天”栏不重叠；④ 24 小时图刻度与时间标签不重叠、曲线连续；⑤ 拖大/拖小窗口布局跟着变；⑥ 双击名称能改名，点部件行能在世界里点亮；⑦ 列表滚动条随列表加宽仍贴在列表右边；窗口太矮只画顶部时，部件行无法点击点亮，拉大窗口即可；⑧ `console.txt` 不应出现 `[MZT] SentinelTurrets Power page ... fix disabled`；⑨ 字号档 14/16 下与升级前基本一致。

## 0.3.43（2026-12-20）

- 调整：第六感（SixthSense，2863908612，mod id `SixthSenseMoodle`）不再显示距离，只显示大概方位。用户需求：悬停第六感图标时显示的“有人离我不到8.7米”改为只看大概方位。
  - 现状：`SixthSense.MoodleSixthSenseUpdate`（`OnPlayerUpdate`）每次把描述写成 `getText("Moodles_SixthSense_Custom", "%.1f" 距离)`，精确到 0.1 米。
  - 改动：新增 `client/MZTSixthSenseDirection.lua`（服务端直接返回），不改工坊文件。包装 `SixthSense.SquareUpdate`：找到更近的目标时记下该格相对玩家的偏移；包装 `SixthSense.resetCycle`：把本轮偏移移到上一轮；显示时与 `getSixthSenseDistance` 同样取“本轮更近则本轮，否则上一轮”。游戏开始时把原 `OnPlayerUpdate` 处理函数换成包装版：原逻辑（等级、箭头、抑制）照常执行，之后把当前等级的描述改为方位：8 个方向（北/东北/…，括号内注明等距视角画面上的方向，北=画面右上），同格时为“就在我身边/楼上/楼下”。方位文本按键缓存，每次更新只多一次表写入。
  - 新增 CN/CH/EN 翻译 `IGUI_MZT_SixthSense_*`（12 条，均不含数字）。
  - 未改：心情图标的等级标题（如“有个人在我周围”“有人近在咫尺了”）与远近箭头仍由原模组按距离档显示，属于模糊感受，不显示数值。
  - 测试：新增 `tests/sixthsense_direction.lua`（8 个方向与 22.5° 边界、同格/楼上/楼下、浮点误差、最近目标优先、随玩家移动更新、本轮/上一轮取舍与重置、无天赋/图标隐藏时不写、玩家对象没有 `HasTrait` 时仍正常、`hasSixthSense` 缺失时退回 `Trait`、文本缓存、只替换不重复注册处理函数、重复安装、无第六感时不动作、服务端不加载、三种语言 12 个键齐全且无数字）。
  - 天赋判断用上游 42.13 的 `SixthSense.hasSixthSense`（`hasTrait(SixthSense.Trait)`，特质注册名 `SixthSenseMoodle:SixthSense`），其缺失时退回 `hasTrait(SixthSense.Trait)`；42.23 没有 `HasTrait(string)`（审查发现初稿用了它，已改，测试桩按 42.23 只提供 `hasTrait`）。memo 用上游 `SixthSense.getMemo`。
  - 残余风险：实机未验证；验收以悬停图标显示方位文字、游玩期间 `console.txt` 无 Lua 报错为准（`SixthSense: moodle shows a rough direction instead of the distance` 只说明已安装）。第六感模组若改名或改结构（`SquareUpdate`/`resetCycle`/`MoodleSixthSenseUpdate`），本补丁静默不生效，恢复为原样显示距离。
- 版本号随 `mod.info` 提升到 0.3.43。

## 0.3.42（2026-12-20）

- 新增：动态尸潮事件（Dynamic Horde Events，3716405632）的大灾变分波刷出，大灾变期间刷出的丧尸更强。用户需求：大灾变那一晚“一波一波”打过来，丧尸更强悍。
  - 现状：DHE 的大灾变只刷一次（`spawnCataclysmHorde`），刷完 `DynamicHordeEvents.Server.Update` 调 `Scheduler.MarkSuccess("cataclysm")`，把下一次截止时间写进全局 ModData `DynamicHordeEventsB42_Scheduler` 的 `events.cataclysm.nextHour`；没有分波的设置。
  - 分波：新增 `server/MZTCataclysmWaves.lua`（客户端直接返回），只包装三个对外入口，不改 DHE 文件。`Scheduler.MarkSuccess`：第 1 波完成后记下刚触发的截止时间（锚点）和 DHE 由它算出的正常下一次时间，把截止时间改为 `CataclysmWaveIntervalHours` 小时后；最后一波完成后恢复正常时间。凡需要 DHE 重新算正常时间时（正常时间已过去，或序列中断），先把锚点写回再调原函数，固定模式的“每天几点”不漂移。`DynamicHordeEvents.GetNumber`：`CataclysmMinZombies`/`CataclysmMaxZombies` 按即将刷出的波次缩放（第一波 `CataclysmFirstWavePercent`，逐波平均增加到 100%）。默认 4 波、每 2 游戏小时、40% 起：服务器当前设定 1000 只时为 400/600/800/1000。某波刷怪失败重试时规模不变。中断的序列（连续失败或无人在线，超过 3 个间隔 + 2 小时）由下一次大灾变收尾并恢复正常时间。波数为 1 时与原模组完全相同；序列进行中把波数调小时，当前这一波按最后一波收尾。
  - 强化：大灾变“窗口”（读取大灾变数量时打开，持续到最后一波 + `CataclysmPursuitHours` + 1 小时）内，包装全局 `addZombiesInOutfit`（DHE 在联机服务端唯一的刷怪调用），把返回的丧尸（返回为空时取刷怪格上调用后新出现的丧尸）按 `getPersistentOutfitID()` 连同刷出时刻记入全局 ModData `MyZombieTweaks_Cataclysm` 并传给客户端。42.23 联机中丧尸由拥有它的客户端模拟，生命值/移动类型由该客户端上报服务端（`NetworkZombiePacker.parseZombie`）再转发（`NetworkZombieSimulator.parseZombie`），只在服务端改会被覆盖，所以新增共享 `shared/MZTCataclysm.lua` 在服务端和每个客户端对同一批丧尸做同样的改动：生命值×`CataclysmHealthPercent`（默认 200%；只在刷出后 0.5 游戏小时内（30 分钟一天约 37 秒）、生命值仍处于服务器韧性设定的“未受伤”范围时改，每台机器每个外观 ID 只改一次，所以打残后换一个客户端接管也不会回血，收到已加倍的值也不会再加倍；韧性为随机时不改）；冲刺者（外观 ID 模 100 小于 `CataclysmSprinterPercent`，默认 30%，各端结果一致，调用 `doZombieSpeed(1)`）。每个丧尸对象每 120 tick 检查一次。力量没有改：42.23 的 `IsoZombie.DoZombieStats` 只在 `strength == -1`（仅构造与 `resetForReuse` 内）时设置力量，且没有 setter，Lua 无法改已刷出丧尸的力量。
  - 新增沙盒页“大灾变波次与强化（MyZombieTweaks）”6 项（`media/sandbox-options.txt`），CN/CH/EN 翻译。
  - 测试：新增 `tests/cataclysm_waves.lua`（无 DHE 不动作、4 波数量与时间、恢复正常时间、其他事件不受影响、失败重试规模不变、中断序列不漂移、正常时间已过时按锚点重算、波次总时长超过周期时不连发、窗口过期清空并广播、单波不变、刷怪参数原样转发含 nil、不调用 DoZombieStats、受伤不加血、空返回时只取新出现的丧尸、窗口外不标记、关闭强化、同一丧尸不重复加血、刷出很久后不加血、随机韧性不改、客户端收状态后只强化一次、打残后在新对象上不回血、服务端文件在客户端不动作）。
  - 残余风险：联机实机未验证（测试服没有玩家，无法触发大灾变），首次大灾变时看服务端日志 `[MyZombieTweaks:Cataclysm] wave 1/4 done`、`window opened`/`window closed ... marked zombies N`。`addZombiesInOutfit` 若在联机下既不返回丧尸、刷怪格上也找不到，则该批不会强化（日志 marked 为 0）。窗口内其他模组经 `addZombiesInOutfit` 刷出的丧尸也会被强化；外观 ID 可能与少数普通丧尸重复。DHE 调试命令 ForceCataclysm 也会打开窗口并按下一波规模刷。每次广播整张标记表（数千条）。一次大灾变 2800 只加追击，服务器负载明显增加。
- 版本号随 `mod.info` 提升到 0.3.42。

## 0.3.41（2026-12-20）

- 修复（根因）：区域任务“移至容器”搬尸体，抓起尸体一走动就停，提示“已完成0，已跳过0，受阻N。拖拽过程中无法到达选定的尸体目的地”；手动拖尸体时队列里的动作也会被清掉。
  - 现象（0.3.40 诊断日志，2026-12-20 19:3x 实机）：尸体 23198 抓起后 f:2109 排上走向容器的 `ISWalkToTimedAction`（drag=true），f:2118 队列被重置，此时 drag=false、grapAnim=true，寻路仍是 Working，没有 Queued Actions 清队列；同一会话第二个任务的 `ISDropCorpseAction` 也以“尸体不再被拖拽”取消。
  - 根因：42.23 的 `IsoGameCharacter.isDraggingCorpse()` 除了 `isGrappling()`、拖拽对象是带 `reanimatedForGrappleOnly` 的僵尸，还要求动画变量 `isDraggingCorpse`（字段，由动画节点的 `FlagWhileAlive` 事件按引用计数设置，计数归零即置 false）。原版 8 个拖尸体节点（`draggingBody-*` 的 Idle/Walk）都带这个事件；工坊 DBFaster25（3393821407，拖尸体加速 25%）覆盖了 4 个 Walk 文件，除把 `SpeedScale` 改为 1.00 外还缺了这个事件（按旧版原版改的）。于是人物一走动、Idle 节点淡出后标记归零，`PlayerDraggingCorpse.execute` 判定没在拖尸体，调用 `StopAllActionQueue()`，正在走的动作被取消，Area Tasks 对 storageApproach 阶段的取消一律判“受阻”。手动拖时队列为空，看不出来。0.3.40 的被拖尸体过滤对本机玩家也用了 `isDraggingCorpse()`，走动时尸体会回到僵尸列表。
  - 修复：MyZombieTweaks 自带这 4 个 Walk 动画（`common/media/AnimSets/player/draggingBody-{HeadEnd,LegsEnd}-{onBack,onFront}/GrappleBwdDrag*Walk.xml`），内容为原版 42.23 文件，只把 `SpeedScale` 改为 1.00：保留 DBFaster25 的加速，补回 `FlagWhileAlive isDraggingCorpse`。MZT 最后加载，覆盖 DBFaster25 的版本。不改工坊文件，不改 Java。
  - 修复：`MZTDraggedCorpse` 判断“谁在拖”改用 `isGrappling()` + 拖拽对象带标记，不再依赖动画标记。区域任务诊断增加 `grappling=` 字段。
  - 测试：新增 `tests/drag_walk_animsets.lua`，逐行比对 MZT 的 4 个文件与 `tests/fixtures/vanilla-42.23-dragwalk/` 原版快照，只允许 `SpeedScale` 一行不同，并断言带 `FlagWhileAlive isDraggingCorpse`；`tests/dragged_corpse_filter.lua` 增加“走动时动画标记为 false 仍隐藏”。变异：删去事件或改回 `isDraggingCorpse()`，对应测试失败。
  - 验证：`tools/verify.sh` VERIFY_OK 0.3.41（43/0）；独立审查两轴 PASS（无 hard finding；核对了 4 个副本与客户端原版逐字节只差速度一行、DBFaster25 只有这 4 个 Walk 文件丢了事件、`ZomboidFileSystem` 后加载的模组覆盖同路径文件、安装脚本对全部文件做哈希）；新增 `.gitattributes` 让 XML 保持 LF。实机待确认：客户端与服务端日志出现 `mod "MyZombieTweaks" overrides media/AnimSets/player/draggingBody-...Walk.xml`；区域任务搬尸体时 `[MZT-ATDiag]` 在 storageApproach 阶段 drag=true，任务完成。
  - 残余风险：游戏更新后原版若改动这 4 个文件，会被 MZT 副本盖住，需用新原版刷新快照并重跑测试；若移除 DBFaster25，须同时删除这 4 个文件（否则加速仍在）；原版骷髅拖拽的 1.2 倍速在 DBFaster25 下本就丢失，此处保持一致。
- 版本号随 `mod.info` 提升到 0.3.41。

## 0.3.40（2026-12-20）

- 修复（底层）：被拖拽的尸体被各个模组当成活僵尸。
  - 现象：拖着丧尸尸体时，第六感（SixthSense）提示“有人离我不到0.2米”；此前 0.3.37 处理过哨兵炮台瞄准被拖的尸体；区域任务“移至容器”抓起第一具尸体走一格就停，提示“已完成0，已跳过0，受阻10。拖拽过程中无法到达选定的尸体目的地”（2026-12-20 18:5x 实机，尸体 18565 在 12067,2208 抓起、12066,2208 松手）。
  - 根因：B42 原版拖尸体时把尸体临时变成一个 `reanimatedForGrappleOnly = true` 的 IsoZombie，松手再变回尸体（每抓一次就是一个新僵尸编号，松手时客户端与服务端各记一次“死亡”，日志 `SQTailorCorpse` 的 18556/18557/18564/18565）。它在 `IsoCell.getZombieList()` 和格子的移动对象里，未死亡、直立，任何按“附近有没有僵尸”扫描、又不检查这个标记的代码都会当它是活僵尸。服务器 114 个工坊条目里有 26 个读僵尸列表或格子移动对象。0.3.37 只补了炮台一个入口，还漏了“射击所有 NPC”立场（`SNT_Server.lua:774`，在询问 NPC 之前就决定射击）、尖刺路障（`SNT_Server.lua:2387`，不经过任何豁免）和客户端 4 处扫描。
  - 修复：新增 `shared/MZTDraggedCorpse.lua`，作为“是否被拖的尸体”的唯一判断（`isReanimatedForGrappleOnly()`），并替换 Lua 方法表里的 `IsoCell.getZombieList`（`__classmetatables[IsoCell.class].__index`）：所有 Lua 调用方拿到的僵尸列表不含被拖的尸体；引擎 Java 代码不走这张表，拖拽、渲染、碰撞、服务端模拟不变。没人拖尸体时原样返回原列表（不复制、不产生垃圾）；有人拖时每个 tick 最多复制一次。被拖的尸体由各玩家 `isDraggingCorpse()` + `getGrapplingTarget()` 得出；本端没有这名玩家的拖拽关联时（服务端看远程玩家、客户端看别人拖），改查该玩家周围 3×3 格里带标记的僵尸（每 tick 最多每人 9 格，不扫僵尸列表）。炮台、迫击炮、尖刺、弹簧、特斯拉塔、无人机、传感器都从这个列表取僵尸，上面三个漏口一并覆盖。游戏开始/服务端启动时自检一次调用是否真的经过方法表，结果写日志（`filter active` / `NOT reached`）。
  - 修复：新增 `client/MZTSixthSenseDraggedCorpse.lua`：SixthSense 经 `IsoGridSquare.getMovingObjects` 找僵尸（这个列表表示“格子上有没有东西”，放篝火、喂食槽等检查要用，不做全局过滤），对被拖的尸体 `SixthSense.getDistance` 返回它自己的“没找到”距离 1000。
  - 新增诊断：`client/MZTAreaTasksCorpseDiag.lua`，区域任务搬尸体期间在 `console.txt` 记录 `[MZT-ATDiag]`：任务开始/结束（计数与受阻原因）、每次决策变化（阶段、结果、原因）、每个完成/取消的原生动作（类型、pathFailed、targetStillValid、actionStarted）、Queued Actions 清空队列与队列重置、被拖尸体被击中/死亡，以及人物坐标、拖拽状态、队列头、当前动作与寻路结果。不改行为，用于确认“受阻”是谁打断的。
  - `shared/MZTSentinelDraggedCorpse.lua` 保留作为第二道防线，只改注释。
  - 测试：新增 `tests/dragged_corpse_filter.lua`（无人拖时原列表、拖拽时副本去掉尸体且原列表不变、同 tick 缓存、下 tick 重建、无拖拽关联时查周围 3×3 格（只隐藏相邻的带标记僵尸）、同一玩家每 tick 只查一次、拖动物不隐藏、引擎调用报错、过滤失败回退原列表、方法表自检通过/被绕过/无 cell 时延后、重复加载不重复包装、缺少类表时不动作、单机本地玩家、无 OnTick 时不缓存）、`tests/sixthsense_dragged_corpse.lua`、`tests/areatasks_corpse_diag.lua`。
  - 验证：`tools/verify.sh` VERIFY_OK；三个新测试均做过变异（去掉移除尸体、去掉 tick 缓存、去掉 SixthSense 距离判断，对应测试失败）；独立审查两轴 PASS（无 hard finding），按其建议补了无拖拽关联时的周围格探查与事件回调的 pcall。实机未验证，验收看：客户端与服务端 `console.txt` 有 `dragged-corpse filter active`、拖尸体时有 `dragged corpse hidden from getZombieList`、没有 `filter failed`/`NOT reached`，第六感不再提示，区域任务搬尸体的 `[MZT-ATDiag]` 行。
  - 残余风险：PZ_Optimization 的 luaJit 若绕过 Lua 方法表直接链接 Java 方法，客户端侧过滤不生效（日志会出现 `NOT reached`），需实机确认；读僵尸列表的 21 个模组里，需要看到被拖尸体的会受影响（已核对：跟踪尸体衣物的 SuQingTailorCorpseCoop 与尸体装车的 UnifiedCarts 都不读僵尸列表；TerziMasasi 衣物修正、ImmersiveSnow 积雪对被拖尸体暂停，松手后恢复），待实机验收。
- 版本号随 `mod.info` 提升到 0.3.40。

## 0.3.39（2026-12-20）

- 修复：联机时 Area Tasks 的任何区域任务（例如“移至容器”搬运尸体）一开始执行就中止，屏幕提示“移至容器因错误而停止. 详情请查看console.txt.”，`console.txt` 里是 `AreaTasks native action left the queue without a terminal callback`。
  - 根因：Area Tasks 在联机客户端把动作的 `perform()` 当作“完成”回调，`perform()` 一返回就检查该动作是否已离开队列，已离开才报完成；Queued Actions 把 `ISTimedActionQueue.onCompleted`（负责把动作移出队列）推迟到它包装的 `perform()` 返回之后，于是 Area Tasks 检查时动作还在队列里、没有发出完成回调，随后动作被移出，Area Tasks 发现自己的当前动作不见了就判定任务出错。单机用 `complete()` 回调，不受影响。
  - 修复：新增 `MZTAreaTasksQueuedActions`（客户端）。Queued Actions 安装完队列钩子后，对被 Area Tasks 以 `perform()` 方式观察的动作，在 `onCompleted` 前放开 Queued Actions 的延迟，让动作在 `perform()` 内移出队列，与原版一致；其他动作仍保持延迟。不修改创意工坊文件，缺少任一模组时什么都不做。
  - 测试：新增 `tests/areatasks_queuedactions.lua`（复现缺陷、安装时机、被观察动作回调一次、其他动作保持延迟、单机观察方式不受影响、缺少模组时不动作）。
- 版本号随 `mod.info` 提升到 0.3.39。

## 0.3.38（2026-12-20）

- 重构：VHS 批量播放控制台（`VHSQueueControlPanel`）改用系统窗口框架 `ISCollapsableWindow`，可拖动标题栏移动、折叠、调整大小，列表用 `ISScrollingListBox`，分类用 `ISTabPanel`。
  - 分类标签：全部 / 娱乐 / 全部技能 / 配方，以及当前录像带里出现的每个技能（电工、技工、烹饪、木工……）。分类依据是录像带每行经验码（`ELC`、`MEC`、`CRP`……），一盘带训练多个技能时同时出现在每个技能标签下；`BOR`/`STS` 等只影响状态的算“娱乐”；含未知效果码的带不算娱乐。
  - “播放当前分类”只播放当前标签的录像带；已看过的带仍然列出（灰色），当前/下一盘高亮。
  - 新增复选框“无书籍加成时播放途中自动暂停”：开启后，技能录像带在玩家对该技能没有技能书经验加成（`getXp():getMultiplier(perk) > 0`）时不会开始播放，播放途中加成消失也会停下并把带放回收纳箱；点击“继续”会强制播放被暂停的那一盘。娱乐、配方和无法归类的带不受影响。服务端（`VHSQueueServer`）按会话执行，客户端本地模式有同样逻辑，开关可在批次运行中切换。
  - 服务端 `startBatch` 的 `category` 现接受 `all` / `learn` / `relax` / `recipe` / `skill:<码>`；旧的 `learn` / `relax` 仍可用。已有批次运行时再次点击播放会提示先停止。
  - 标签和列表标签取名走原版 `IGUI_perks_*`，翻译缺失时回退英文名，不会再把键名当文字显示。
  - 顺带修复：服务端批次里“上一曲”在播放中被当成“下一曲”（`pendingJump` 存的是 `previous`，弹出阶段只认 `prev`），现在会回到上一盘。
  - 测试：新增 `tests/vhs_queue_categories.lua`（分类、加成判断、服务端暂停/继续/上一曲下一曲/停止）、`tests/vhs_queue_local.lua`（单机模式暂停原因与继续豁免）和 `tests/vhs_queue_panel.lua`（面板结构、标签、列表过滤、复选框绑定、锚点、联机当前曲目行）。
- 补充：中文 / 繁体 / 英文 `IG_UI.json` 增加 `IGUI_perks_Electrical_Description`，避免该键缺失时界面直接显示键名（未能复现具体出处，属预防性补充）。
- 版本号随 `mod.info` 提升到 0.3.38。

## 0.3.37（2026-12-20）

- 修复：废车场哨兵（SentinelTurrets）把被拖拽的尸体当成活僵尸瞄准射击，导致区域任务（AreaTasks）“移至容器/地面”刚抓起尸体就停止，提示“拖拽过程中无法到达选定的尸体目的地”（受阻 N）。
  - 根因：B42 里被拖拽的尸体是一个 `reanimatedForGrappleOnly = true` 的 IsoZombie，在 cell 僵尸列表里、未死亡、直立，哨兵的目标筛选当它是僵尸，炮塔转向并开火，打断拖拽；区域任务随后判定目的地不可达而停止。
  - 新增 `shared/MZTSentinelDraggedCorpse.lua`：包装上游已有的“NPC 豁免”入口 `SNT.NPC.isNpc` / `SNT.NPC.hostile`，被拖拽的尸体视为“不敌对的 NPC”；炮塔默认立场（豁免非敌对 NPC）以及迫击炮、弹簧、特斯拉塔、无人机共用的 `Server._spared` 都会跳过它。传感器网络仍按原判断（`SNS.isNpc` 指回原函数），拖拽的尸体对传感器仍是僵尸。
  - 未改：管理员把某个炮塔的“NPC 立场”设为“射击所有 NPC”时，上游在询问 `isNpc` 之前就决定射击，该炮塔仍会打被拖拽的尸体。
  - 测试：新增 `tests/sentinel_dragged_corpse.lua`。
- 修复：区域任务框选时绿色/蓝色选区矩形拖动时闪烁，鼠标停下后常常消失，需要反复拖动才能看到范围。
  - 根因：选区面板（`AreaTasks.SelectionUI`，屏幕外 1×1 的面板）在 `prerender()` 里每个 UI 帧调用 `addAreaHighlightForPlayer` 画矩形；引擎只保留“本 UI 帧添加”的高亮（`FBORenderAreaHighlights` 丢弃时间戳不等于 `UIManager.uiRenderTimeMS` 的项）。PZ_Optimization 的 `uiRetained` 在窗口自认没变化时回放上一帧画面、不执行它的 Lua；选区面板什么都不画，鼠标不动时被判为“没变”，`prerender()` 被跳过，矩形随即消失，拖动时窗口偶尔刷新所以闪烁。
  - 新增 `client/MZTAreaTasksSelectionHighlight.lua`：在每个 UI 帧都会触发、不被回放的 `OnPreUIDraw` 里，对每个活动选区面板调用它自己原来的 `prerender()`；同一帧引擎随后的 `prerender()` 调用被跳过，矩形不会重复叠加；`OnPostUIDraw` 清标记；原函数报错时保持引擎调用以便照常记日志。不改工坊文件，AreaTasks 未启用时不加载。
  - 测试：新增 `tests/area_tasks_selection_highlight.lua`。
- 版本号随 `mod.info` 提升到 0.3.37。

## 0.3.36（2026-12-20）

- 新增：废车场哨兵（SentinelTurrets）对所有玩家开放，不再区分物品所属人。
  - 需求：服务器只有自己和朋友在玩，不需要所有权/分组限制；沙盒 `SNT.ControlAccess=3` 只覆盖炮塔开关、设置和弹药，改名、拆除、门、维修、建造等仍受分组限制，没有配置项能关闭。
  - 新增 `shared/MZTSentinelOpenAccess.lua`：包装上游唯一的权限判断 `SNT.Roles.may`，对任何已登录玩家返回允许，覆盖全部权限（门、炮塔、弹药、维修、改名、建造、拆除、传感网络）；包装 `SNT.Roles.buildAllowed`，只解除“不能在他人基地范围内建造”，“只能在基地内建造”等沙盒规则不变。
  - 未改：邀请成员与编辑分组表（仍仅限所有者/管理员）、建造物的所有者归属、每人炮塔数量上限。文件头 `OPEN = false` 可恢复上游规则。
  - 测试：新增 `tests/sentinel_open_access.lua`（全部权限、无玩家时保持上游结果、基地范围解除而其他拒绝保留、重复加载不叠加、SentinelTurrets 晚加载、上游布局变化只警告一次）。
  - 服务端配套（不在仓库内，随部署改 `MyZombie_SandboxVars.lua`）：`SNT.ControlAccess` 1 → 3；`ZombieLore.Speed` 3 → 4、`SprinterPercentage` 0 → 15。

## 0.3.35（2026-12-20）

- 重构：所有时间缩放统一到一个因子 `MZTTimeScale.FACTOR = 1/5`（放慢 5 倍），每个使用者在自己的函数里乘它；因子是常量，不再读沙盒、不再由服务端下发。
  - 需求：此前各项口径不一（饥饿口渴 1/5、卡路里 0.15、其他营养 0.05、食腐/火/食疗约 1/6），客户端系数在登录时冻结，火和食疗还除以游戏倍率，水泵比例依赖发电机油耗（现值 0.0，水泵实际不损耗）。要求全局一个因子、与游戏时间逻辑一致、代码结构清晰。
  - 新增 `shared/MZTTimeScale.lua`：`SLOW = 5`、`FACTOR = 1/SLOW`，文件头列出所有使用者。
  - `shared/TimeScaleGlobals.lua`：饥饿/口渴 5 个常量 × FACTOR（数值与原来相同）。
  - `server/TimeScaleFire.lua`：改为只处理火源，每游戏分钟消耗 FACTOR（不再除以游戏倍率）；删除参数请求/下发、服务端营养校正（专用服上是死代码，营养由 agent 负责）、调试日志。
  - `server/TimeScaleWaterPumpFix.lua`：滤芯与效率损耗 = 沙盒值 × FACTOR，且不超过 0.01；不再依赖发电机油耗，因此水泵不会再因为 `GeneratorFuelConsumption=0` 而永不损耗，也不会坏得快。当前沙盒值 1e-4 → 2e-5 每游戏分钟。
  - `client/TimeScaleStats.lua`：只做食疗计时器，每次更新把下降量 × FACTOR；删除与服务端的参数握手，游戏速度变化（睡觉加速）时下降量随倍率同步变化。
  - 删除沙盒选项 `ReferenceDayMinutes`、`GlobalScalePercent`、`DebugLog` 及其三语翻译（`sandbox-options.txt` 整个删除，MOD 此后没有沙盒页）；服务端 `SandboxVars.lua` 里遗留的 `MyZombieTweaks` 块无影响。
  - Java agent：`server/manifest.json` 的 `tsc.nutritionScale` / `tsc.calorieScale` 0.05 / 0.15 → 0.2 / 0.2；`FoodRotAgent` 1.0.1 腐烂常量 0.4 → 0.08（原 0.0667）。**这两项要部署到正式服（改 `ProjectZomboid64.json` 的 `vmArgs`、替换 `FoodRotAgent.jar`、`prepare.py` 随 manifest）后才生效**；营养消耗会比现在快（卡路里 ×1.33，碳水/脂肪/蛋白质 ×4），食腐略快（×1.2）。
  - 新增校验：`tools/verify_checks.py --check timescale`（`MZTTimeScale.SLOW`、manifest 的 `tsc.*`、食腐常量必须同源；MOD 里不得再有第二份缩放常量），`tests/verify_checks_test.py` 反向用例。
  - 测试：新增 `tests/time_scale.lua` 取代 `tests/time_scale_food_healing.lua`（因子、全局常量、火燃料（不随游戏速度变）、水泵（上限、不为 0、只应用一次、缺 WaterPipes 不报错）、食疗（逐 tick 单调、随速度、进食回填、死亡重置））。
  - 未改：疲劳常量（原来就没缩放）、车辆电瓶 3 倍充电、Zombita 护甲油耗 ×0.1、`GeneratorWearAgent`（经 `JAVA_TOOL_OPTIONS` 注入，生效中）。

## 0.3.34（2026-12-20）

- 修复：食疗（`HealthFromFoodTimer`，Modern Status 里的“食疗”）倒计时来回抖动（`client/TimeScaleStats.lua`）。
  - 根因：客户端每 250 ms 才采样一次再把消耗按系数回拨；原版每次更新都扣一次，采样之间显示值按原版速度下掉，到采样点又被拨回，形成锯齿。另有一处：系数为 1（不缩放）的时段直接返回、不更新基线，之后恢复缩放时旧基线偏高，第一次差值被当成大额消耗而把计时器往上推。
  - 改动：去掉 250 ms 节流，每次 `OnPlayerUpdate` 都校正（两次 getter，仅在计时器下降时多一次 setter）；系数为 1 时也刷新基线。
  - 测试：新增 `tests/time_scale_food_healing.lua`（逐 tick 单调不升、每 tick 消耗恰为原版 × 系数、进食回填保留、不缩放时段后不上跳；旧代码下断言失败）。
  - 未改：饱腹/饥饿由 `TimeScaleGlobals` 在加载时一次性改常量，客户端没有逐帧代码，不会自己抖；若饱腹感仍抖，需要抓客户端 `console.txt` 的 `foodHealing=` 调试行（`DebugLog=true`）和现象截图再查服务端同步覆盖。

## 0.3.33（2026-12-20）

- 修复：废车场哨兵“基地 → 成员”页（`SNTMembersPanel`）在大字号下标题、说明、邀请行、列头、按钮、底部说明互相重叠。
  - 根源：上游全按 16 px 字写死坐标（标题 y=6、说明 y=34、邀请行 y=59、列位置 0/170/380/520、按钮 24 高、底部说明 4 行各 17 px、邀请条 28 px 一行），页面创建后也不随基地页尺寸变化。
  - 改动（新增 `client/MZTSentinelMembersPage.lua`，不改工坊文件，由 `MZTSentinelTurretsFix.install()` 与 `OnGameBoot/OnGameStart` 幂等安装）：
    - 页面实时跟随父面板尺寸；控件高 = max(24, 字高+8)，行高 = max(22, 字高+8)；标题（中号字）、下拉、说明（按宽度换行）、邀请行（放不下拆两行）、列头、按钮、邀请条全按真实字高和文字宽度重排。
    - 列宽按列头与最长内容分配；“在你的基地建造”勾选框和点击命中区同步按新列位置与真实行高。
    - 底部“建造说明”四行按宽度换行；页面太矮放不下 3 行列表时省略这块，保证列表空间。
    - 邀请条底色改按新行高画在 `prerender`（上游 26 px 条被屏蔽）。
    - 失败回退：布局、绘制、行、点击各自 `pcall`，出错只打印一次 `[MZT] SentinelTurrets Members page ... fix disabled` 并回到上游。
  - 文字全部走上游翻译键，Lua 无中文。
  - 测试：新增 `tests/sentinel_members_page.lua`（字高 14/16/26/38 × 中英三种宽度 × 7 种页面尺寸 × 6 种状态，共 525 例：控件在页内、不重叠、文字不压控件、列内文字不越列、缓存稳定、点击命中、回退一次）。
  - 版本串：`MZTCombatTuning.VERSION` 等同步为 `0.3.33`。
  - 未改：设施（能源）页、建造页复查、管理员页 4 个子页，留到后续批次。

## 0.3.32（2026-12-19）

- 改进：推车守卫（`MZTCartLoadGuard`）改按字节预算拒绝，并给提示加上占用与需拿出的件数；Java 补丁 jar 升到 1.2.3，服务端存角色遇到“序列化数据为空”时不再把数据库里的角色写成 `NULL`。
  - 需求：0.3.30 的守卫只数件数（4000），而推车装得下多少取决于物品大小，不是件数：事故车 18,593 件占 1,077,407 字节（约 58 字节/件），带 `customName` 的废铁实测 61~112 字节/件（多为 66~73）。要“按字节”判断，并且守卫失效（估算出错）时不能把所有推车都挡住；服务端也要在守卫之外多一道兜底，别再把角色存成 `NULL`。
  - 分析（调研报告 `cart/report.md`，估算依据对 Build 42.23.0 重新核对：服务端 `projectzomboid.jar` 12-15 更新，68,781,008 字节，sha256 `88987df1947615122ef2e565f16ea61ad8c090e32107efed7511416ca45e436f`，日志 `version=42.23.0 bda9fe80f6`。旧调研里的 “42.22.2” 是过期标注，`ServerPlayerDB.serverUpdateNetworkCharacterInt` 的签名与开头字节码在两个版本一致，42.23.0 只在方法末尾的异常处理里多了一次 `rollback`）：
    - 引擎序列化物品（含内容）、发给客户端和保存角色的缓冲区在 1,000,000~1,048,576 字节；整个角色登录时还要塞进一个 1,000,000 字节的网络包，角色身上其他数据实测最大约 185,000 字节，所以单辆推车给 600,000 字节预算，留约五分之一余量。
    - 推车里的物品也会随登录包整条下发，因此预算是“上限”不是“目标”：估算偏高只会早一点拒绝，偏低才危险。
  - 改动 A（`server/MZTCartLoadGuard.lua`、`client/MZTCartLoadGuardClient.lua`）：
    - 判定：件数超过 `maxItems`（4000 → 12,000，只作硬上限，防止一个超大推车拖慢客户端列表）**或**估算字节超过 `maxBytes`（600,000；配置值不会超过 `HARD_MAX_BYTES` 700,000，配成 0 或非法值回到 600,000）就拒绝，其余不变（三个入口、嵌套 6 层、不放大缓冲区）。
    - 估算（按 `InventoryItem.save` / `CompressIdenticalItems.save` 的存档布局，偏高取值）：每件 20 字节（记录头 16 + 第二个位头 4）；与上一件同类型且除类型外没有任何特殊的“纯物品”只写 id，折中按 8 字节计（真实 4~16 字节，宁高勿低，且受 12,000 件上限约束：最多多算约 12×12,000 = 144 KB）；带 modData 的物品 = 20 + modData 表（8 + 每个键值：字符串 = 文字长度 + 3，数字 9，布尔 2，嵌套表递归，最深 4 层、最多 2000 个键）+ 8，且不少于 75（实测 61~112、典型 66~73；一个只有 `customName` 键的物品按布局是 61，75 是典型取值）；改名物品另加名字长度 + 3；衣物外观 +130、字节数据（地图、照片）+2048、食物 +40、武器 +64、可消耗 +16（以上未实测，故意取高）；嵌套背包 +30，再加里面每一件；超过 6 层的部分按每件 75 计。
    - 事故车（14,049 件改名废铁 + 4,544 件杂物）本地估算约 1.14 MB，比实测 1,077,407 字节偏高约 6%；约 1 万件改名废铁估算 750,000 字节，超过预算，被拒（与 600,000 的预算一致）；8,000 件改名废铁刚好 600,000 字节，放行；8,001 件被拒。
    - 估算过程中任何一步出错（物品接口改了、modData 读不出）都放行，服务端日志只打一条 `[MZT] CartLoadGuard: estimating a cart failed, guard skipped (...)`（同一类问题只打一次，换了错误内容也不再重复）；此时件数硬上限仍然生效。
    - 提示：被拒时服务端把 `{count, limit, reason, remove, bytes, budget, percent}` 发给客户端；按字节拒绝时客户端显示新 key `IGUI_MZT_CartTooHeavy`（“这辆推车太大了，拿不起来（%4 件，占用约 %1 KB，上限 %2 KB）。先拿出约 %3 件。”，KB 向上取整，需拿出件数 = 件数 − 按本车平均大小放得下的件数）；按件数拒绝时仍是旧 key `IGUI_MZT_CartTooFull`。CN / CH / EN 各一份。日志行：`refused <类型> with N items (bytes: est X bytes = P% of budget B, max items M) for <用户>`。
    - 单人游戏与服务端用同一份判定，客户端直接显示。§4.2.1：提示走头顶文字（`HaloTextHelper`），不是窗口，没有布局预算要求。
  - 改动 B（`patches/myzombietweaks-agent`，jar 1.2.2 → 1.2.3，仅服务端生效）：在 `zombie/savefile/ServerPlayerDB.serverUpdateNetworkCharacterInt(NetworkCharacterData)` 开头判断 `data.buffer == null`，为空就打一行服务端日志（用户名、玩家名）并直接返回，不执行 `UPDATE`/`INSERT`，数据库里原来的那一行保持不变；`buffer` 不为空时与原版完全相同。只在方法名、描述符精确匹配且方法体读过 `NetworkCharacterData.buffer` 时才改，否则只打日志、保持原类，绝不抛异常。退出统计新增 `characterSaveSkipped=N`。不放大引擎缓冲区（不做 P2/P3/P4）。
  - 改动 C（翻译）：补 CH 的 14 个 `IGUI_MZT_QA_*` 键（`Queue` / `Clear` / `More` / `Walk` / `GetUp` / `SitGround` / `SitRest` / `LadderDown` / `LadderUp` / `Door` / `Build` / `Read` / `Eat` / `Move`，繁体）和 EN 的 `IGUI_MZT_SNT_NoLineStart`（英文的行首禁排标点，`,.;:!?)]}'`）。CN 里 MZT / MyZombieTweaks / VHSQueue 自有键共 176 个，CH、EN 现在都齐全。
  - 改动 D（`tools/verify.sh` 新增三条断言，脚本 `tools/verify_checks.py`，白名单 `tools/cjk-literal-allowlist.txt`）：版本一致（`mod.info` modversion = `CHANGELOG.md` 首条 = `MZTCombatTuning.VERSION`，验收日志 `server tuning active (版本)` 的来源）；Lua 中文字面量白名单（词法扫描，不看注释，识别 `"…"`、`'…'`、`[[…]]`、`[=[…]=]` 与十进制转义字节串；含中文的文件必须在白名单里，名单里已不含中文的文件报“白名单过期”；当前 5 个：`WhatItDoesCN.lua`、`MeatExpansionHuntingCN.lua`、`VHSQueueControlPanel.lua`，以及用转义字节串写中文名的 `TimeScaleNameFix.lua`、`TimeScaleMealNameFix.lua`）；自有键三语齐全且 EN 无中文（PTCG 前缀豁免 EN）。`verify.sh` 同时新增第 5a 段运行 `ServerPlayerDB` 补丁的行为测试、第 6 段运行 `tests/*.py`；原有检查和 `VERIFY_OK` 输出行不变。
  - 版本串：`mod.info` `modversion`、`MZTCombatTuning.VERSION`、`MZTCartLoadGuard.VERSION`、各 `FIX_VERSION`（`MZTSentinelMapWindow` / `BasePage` / `NetPage` / `TurretsFix` / `MinePage`）及对应 `tests/sentinel_*.lua` 断言 → `0.3.32`；jar `Implementation-Version` → `1.2.3`。
  - 测试：重写 `tests/cart_load_guard.lua`（默认值与硬上限；估算的精确数字、嵌套、同类相邻物品、衣物/字节数据/武器；8,000 件放行、8,001 件拒绝；约 1 万件改名废铁拒绝；事故车按件数拒绝，放开件数后按字节拒绝且估算不低于实测；12,000 件相同物品放行、12,001 和 5 万件拒绝；嵌套内容计入两种上限；`maxBytes` 配置、硬上限、非法值；计数出错与估算出错放行且各只打一条日志；单人游戏与服务端数字一致；三个入口都拒绝；客户端两种文本、KB 向上取整）；新增 `patches/myzombietweaks-agent/p1test/`（桩类 + 真 transformer + `ClassFile.verify` + 加载运行：`buffer==null` 不写库、非 null 照常、`INSERT` 分支同样跳过、其他读 `buffer` 的方法不受影响、形状不符只跳过并打日志、乱字节不抛异常）；新增 `tests/verify_checks_test.py`（版本不一致、CJK 字面量、白名单过期、缺键、EN 含中文都会让 `verify_checks.py` 返回非零）。
  - 未改：已在身上或地上的推车继续往里塞没有限制；不放大引擎缓冲区；不改上游和工坊文件；其他背包与原版地面→背包路径。
  - 残余风险：估算常数里衣物外观、字节数据、食物、武器、可消耗是未实测的保守值，可能让带大量衣物的推车比实际早被拒；带 `customName` 之外大 modData 的物品按表内容计，没有实机对照；服务端 `serverUpdateNetworkCharacterInt` 的 `buffer == null` 分支没有在真实游戏里触发过，只有桩类行为测试和测试服的补丁加载日志；12,000 件硬上限下“纯物品”最多多估 144 KB。另有两处估算可能偏低：可消耗物品（`DrainableComboItem` 等）的 `getCategory` 不返回 `Drainable`，实际按普通纯物品 8 字节计；带液体容器等实体组件的物品存档里多出的字节没有建模，装液体的瓶子可能被估低。预算留的余量要覆盖这两处误差，推车里这类物品很多时要关注。`verify.sh` 第 5c 段已改为取 `verify_checks.py` 的退出码，脚本崩溃也会判失败。
  - 兼容：服务端 0.3.32 配旧客户端（0.3.31）：被拒时旧客户端仍收到 `count` 和 `limit`（按字节拒绝时 `limit` 是按本车平均大小放得下的件数），显示旧文本“拿不起来”，不报错。旧服务端配新客户端：不带 `bytes` 时显示旧文本。jar 1.2.3 只影响装了它的服务端；客户端不更新 jar 不受影响（`ServerPlayerDB` 不在客户端用到）。
  - 安装后检查点：服务端日志出现 `[MZT] CartLoadGuard installed (0.3.32), limit 12000 items / 600000 bytes`、`[MyZombieTweaks:Combat] server tuning active (0.3.32)`、`Patched ServerPlayerDB.serverUpdateNetworkCharacterInt: skip save when buffer is null (keep previous row)`；0 条 `Expected 1 match in ServerPlayerDB` / `Could not patch ServerPlayerDB`；退出统计 `characterSaveSkipped=0`。
## 0.3.31（2026-12-19）

- 调整：废车场哨兵（Junkyard Sentinel，工坊 `3810406718`，mod id `SentinelTurrets`）界面按字号重排，第二批：“网络”页、“基地”页、独立的“基地地图”窗口。
  - 需求：延续 0.3.30（窗口框架、标签栏、“我的物体”页），用户确认逐页打补丁、每批请用户截图验收；本版做默认打开的“网络”页、“基地”页和“基地地图”窗口。“设施”（能源）页、“建造”页复查、管理员页另外 4 个子页留到后续批次。
  - 分析：上游 `SNS_Window.lua` / `SNS_Base.lua` / `SNS_Map.lua` 的位置和尺寸全是 16 像素字的像素常量，模块级 `local` 改不了；做法同 0.3.30：只在 MyZombieTweaks 里包装类方法、改实例字段或自己重画，不改 Steam 工坊文件，不替换 `SNTBasePanel` / `SNSMapWindow` 之间共用的方法。三个页面补丁互相独立（基地页、地图窗口不依赖框架补丁；网络页必须叠在框架补丁之上，由框架 `install()` 调用）。
  - 改动 A（新增 `client/MZTSentinelNetPage.lua`，“网络”页，哨兵窗口默认打开的页）：上游 `SNS_Window.lua` 的网络页是 1060×780、16 像素字的写死坐标（排序行 y=th+49、列表宽 330、行高 24、控件高 24、详情栏 x=352、示意图高由创建时的窗口高算出、页脚横线画在创建时的 `H-46`、提示在 `H-72`），字号变大或窗口放大后控件互相压住、页脚停在窗口中部。本补丁只改 `SNSNetWindow` 自己的方法，不动 `SNTBasePanel` / `SNSMapWindow` 的共享方法：
    - 包装 `prerender`：按真实字高、文字宽度和窗口尺寸重排所有控件，布局由纯函数 `layout(m, w, h)` 算出，结果按（宽、高、小号/中号字高、标题栏高、缩放条高、邀请按钮是否可见、排序选项数、排序标签、是否管理员）缓存，没变就不重算，位置没变的控件不再 `set`；把页面所需最小宽高写到 `mztNetMinW/mztNetMinH` 交给窗口框架抬升窗口最小尺寸（不超过屏幕）。
    - 替换 `render`（仅 `tab == "nets"`，且布局已就绪）：整页自己画，其余标签仍走框架的 `otherTabRender`；替换 `drawSketch`（图例 5 项自动换行、指北针放在“视角”按钮下方、提示文字贴示意图底边）和列表行 `drawRow`（行高 `max(24, 小号 + 8)`，文字按列宽截断，列宽按列表宽等比）。
    - 排序行：标签宽按文字，下拉框宽 = 最长选项 + 40（至少 100），“网络/散件”切换和“邀请”按钮按文字宽，红色邀请计数块宽按两位数字，边长 `max(18, 小号 + 2)`；列表宽 `max(220, min(330 × max(1, 字高/16), 窗口宽 × 0.45))`，列头一行，行高 `max(24, 小号 + 8)`，已有行同步行高。
    - 详情栏：标题（中号字）+ 状态点 + 状态文字 + 开关按钮一行，信息一行（行宽不够截断），示意图、4 个主按钮（编辑线路 / 地图 / 成员 / 设置，按文字宽，放得下就把余量均分，放不下等比压缩）、警报条（“停止”“静音”靠右，文字在左不压按钮）、历史（“显示全部”放在标题行右端）；有人遇袭时状态文字和“遇袭中”挤不下，状态保留不超过一半的宽度，其余给“遇袭中”，不再压到开关按钮。
    - 散件模式：详情框内的标题、四行属性和说明文字按框宽换行，“建造”按钮和管理员的“传送”“移除”按钮按文字宽排；页脚：横线、提示文字、“关闭”行和管理员筛选提示按窗口真实尺寸画，不再停在创建时的位置。
    - 窗口框架（`MZTSentinelTurretsFix.lua`）：在网络页时窗口最小宽高取框架需求与 `mztNetMinW/mztNetMinH` 的较大者，窗口比它小就自动放大（不超过屏幕）；换行缓存键增加字高和整段文字宽度，字号选项改变后不会命中旧的换行结果；`install()` 依次调用网络页、基地页、基地地图窗口三个页面模块的 `install()`。
    - 出错回退：布局、整页绘制、示意图、列表行四处各自 `pcall`，失败只打印一次 `[MZT] SentinelTurrets Networks page layout|drawing|sketch|row fix disabled: ...` 并回退上游函数；补丁必须在框架补丁之后装（框架 `install()` 负责），否则只等待不安装。
    - 测试：新增 `tests/sentinel_net_page.lua`：小号/中号字高 14/20、16/23、26/33、38/45 × 窗口 1060×780、1500×1100、2517×1852、1900×1040、1060×780（大字号）等 8 种尺寸 × 中英混排与纯英文 × 7 种状态（平静、警报+遇袭+静音+显示全部、测试模式、管理员（12 封邀请 + 筛选）、无选中、散件、散件+管理员），共 154 个窗口状态；逐控件断言在窗口内、高度够字高、宽度够标题、互不重叠，逐段文字（`drawText` 记录）断言在窗口内、不压控件、互不重叠，列表行文字在行内、不压色点；另测最坏字宽（每个英文字母按汉字满宽）、多帧布局缓存不变、缩放 / 改字号后重算、小屏（1366×768）不超屏幕、旧窗口的列表被换成新行绘制、其他标签不画网络页、四处回退日志只打一次、Lua 文件无中文无裸 `next(`；`NET_DUMP=1` 打印下面预算用的数字。
    - 布局预算（AGENTS.md §4.2.1；数字来自 `tests/sentinel_net_page.lua`，标题栏高 `th` 在测试里取小号字高 + 1，文字宽度中英混排时拉丁字母按 0.6 倍字高、中文满宽，最坏情况每字满宽；真实 `MeasureStringX` 与标题栏高要实机核对）：
      - 字高档（小号/中号）14/20、16/23、26/33、38/45；`ctlH = max(24, 小号 + 8)` = 24/24/34/46；行高同值；标签栏高 `tabH = max(36, 中号 + 13)` = 36/36/46/58（与框架标签 `max(30, 中号 + 7)` + 6 像素空隙对齐）。
      - 14/20、窗口 1060×780：列表宽 330、详情 x = 352、宽 698；示意图 y = 148、高 387（最小 126）；主按钮 y = 545；警报条 y = 577；历史 y = 623；内容底 702；提示 y = 710；页脚线 y = 732；关闭行 y = 740；页面最小 725×519（英文 786×519）≤ 1060×780。16/23：列表 330，示意图 y = 151、高 371，主按钮 y = 532，警报条 y = 564，历史 y = 610，内容底 699，页脚线 731；最小 765×539（英文 825×539）。
      - 26/33、窗口 1500×1100：列表 536、详情 x = 558、宽 932；示意图 y = 201、高 546；主按钮 y = 757；警报条 y = 799；历史 y = 855；内容底 994；页脚线 y = 1036；最小 1205×704（英文 1235×704）。
      - 38/45、默认窗口 2517×1852：列表 783、详情 x = 805、宽 1702；示意图 y = 261、高 1124；主按钮 y = 1395；警报条 y = 1449；历史 y = 1517；内容底 1716；页脚线 y = 1770；关闭行 y = 1778；最小 1733×902。1080p 屏的 1900×1040：详情宽 1085，示意图 y = 261、高 312（最小 174），主按钮 y = 583，警报条 y = 637，历史 y = 705，内容底 904，页脚线 958。
      - 38/45 档的最小窗口 1060×780 放不下网络页（页面最小 1733×902）：窗口会自动放大到 1733×902，屏幕再小则只放大到屏幕边（`screenW - 20`、`screenH - 40`），此时页面仍能画出来（测试用 1366×768 屏验证无报错），但下部（历史、页脚）可能被窗口下沿截掉。
  - 改动 B（新增 `client/MZTSentinelBasePage.lua`，“基地”页）：上游 `SNS_Base.lua` 的基地页坐标全是 16 像素字的常量（左列 330、行高 22、按钮高 24、画布 = 页面 − 76、信息两行相隔 18、北向箭头 18），而且只在创建时读一次页面宽高；窗口放大后（`MZTSentinelTurretsFix` 每帧改页面尺寸）画布、按钮、信息行都停在原位。本补丁每帧按当前宽高和字号重排并缓存（缓存键含宽、高、字高、基地选项、各按钮标题），只改 `SNTBasePanel` 自己的方法，不替换 `SNSMapWindow` 的共享方法（`drawBuildings/drawNames/drawInfo/drawAreas/...`）。
    - “基地：”标签宽按文字实测，下拉框从标签右边 8 像素开始，宽度取列宽余下的部分（至少 40），高度 `ctlH = max(24, 小号字高 + 8)`；下拉框宽度需求（最长选项 + 40）参与左列宽度计算。
    - 左列宽 `max(330 × max(1, 字高/16), 标签 + 下拉需求)`，上限 `max(330, 面板宽 × 0.45)`；某个按钮的文字更宽时可放大到面板宽的 55%。列表行高 `max(22, 字高 + 8)`，已存在的行同步改高度并重算滚动高度，右键行号按各行真实高度算（上游写死 22）；行内文字按列宽截断（`...`，按字符截断，不会切坏中文），状态色块边长 `max(8, 字高/2)`，缩进随字号放大。
    - 左列 5 个按钮（成员、重命名基地 / 新建、移动、移除）宽度按文字，一行放得下就等宽一行（和上游一样），放不下自动换行并拉满列宽；列表高度 = 页面高 − 顶部下拉 − 按钮块。
    - 画布右侧：地图高 = 页面高 − 信息区；信息区 = 6 + 2 × (字高 + 3) + 6 + 按钮行数 × ctlH + 行间距 + 2；右侧按钮（建筑按钮 1~3 和“基地地图”/“保存”“取消”）按文字宽度从右往左排，一行放不下换到上一行，隐藏的按钮也放在合理位置。信息两行文字沿用上游内容和颜色，行距取 `字高 + 3`，宽度超出画布时截断。
    - 北向箭头：上游 `Client.drawNorth` 的箭头固定 18 像素长、字母固定偏移（-4, -7），大字号时字母落在箭头旁边。补丁自己画：箭头长 `max(18, 字高 × 1.1)`，“北”字居中放在箭头尖后面，整体占一个方框（边长 2R），放在画布右上角，并作为避让矩形传给 `drawNames`；帮助文字放在方框左边，放不下时截断；空组提示（`BaseNone`/`MineWait`）放在帮助文字下方，位置随字号。
    - 默认字号（14/16）下也有细小变化：下拉框和按钮高度 24（上游下拉 22）、列表比上游矮约 2 像素、14 档画布高 578（上游 574，信息区 72 而不是 76）、16 档不变。
    - 布局或绘制出错时回退上游原样，并分别只打印一次 `[MZT] SentinelTurrets Base page layout|drawing|info lines|list rows|list click fix disabled: ...`（回退是“出错那一帧起”换回上游函数，已经重排过的控件位置不复原）。
    - 测试：新增 `tests/sentinel_base_page.lua`：字高 14/16/26/38 四档 × 文字三种宽度模式（中文每字满宽；英文原文 ASCII 按 0.6 倍字高；英文最坏宽度每字满宽，译文取自上游 EN `IG_UI.json`）× 窗口 1060×780、1500×1100、2517×1852、1900×1040（页面尺寸按 `MZTSentinelTurretsFix` 的版式推算：宽 W−20，高 H−(标题栏+10+标签栏)−(缩放条+关闭按钮+20)）及下面的页面尺寸；窗口各测一次普通标题和一次“成员 (12) - 邀请: 3”长标题，共 195 个页面用例；联合加载测试：与 `MZTSentinelTurretsFix.lua`、`MZTSentinelNetPage.lua` 按 6 种加载顺序一起加载并触发 OnGameBoot/OnGameStart 两遍，确认无输出、安装幂等、基地页补丁只装一次。页面尺寸：1040×650、1040×583、1480×950、1480×1000、2497×1655、2497×1700，断言标签、下拉、列表、5 个按钮、画布、信息两行、建筑按钮、“基地地图”正常态互不重叠且不越过面板边界；移动态（保存/取消）同样断言；控件高度、按钮宽度（最坏字宽）、文字不被画布裁剪规则丢掉、北向字母和箭头在自己的方框内（8 个方向）、帮助文字与北向框不重叠；信息行 6 种状态（基地、遇袭炮塔、栅栏段、移动、移动大安全屋、结果行）文字在画布宽度和信息区内；列表 8 种行（基地、分类、建筑、子栅栏、遇袭闪烁、网络）文字不越出列表且左右文字不重叠；右键行号（含不同高度的行和滚动）；多帧布局不变、窗口缩放/字号/文字变化后重算、已有行高随字号同步；5 种出错回退日志只打印一次；子元素未创建时不报错；服务端不加载。
    - 布局预算（AGENTS.md §4.2.1；数字来自 `tests/sentinel_base_page.lua` 的字高模拟，文字宽度按“字高 × 字数”模拟，是中文最坏宽度，不是真实 `MeasureStringX`；真实窗口标题栏高要实机核对）：
      - 字高档（小号/中号）14/20、16/23、26/33、38/45；控件高 `ctlH = max(24, 小号 + 8)` = 24/24/34/46；列表行高 `max(22, 小号 + 8)` = 22/24/34/46；信息行距 `小号 + 3` = 17/19/29/41；放大系数 `max(1, 小号/16)` = 1/1/1.625/2.375。
      - 页脚（地图下方）：`INFO_H = 6 + 2 × 行距 + 6 + 右侧按钮行数 × ctlH + 行间距 6 + 2`；右侧一行按钮时 72/76/106/142，右侧换成两行时 26 档 146、38 档 194；北向方框边长 2R = 72/76/116/166。
      - 页面尺寸来源：14/16 档默认页 1040×650；38/45 档最小窗口 1060×780 的页 1040×583；26 档默认窗口约 1500×1100 的页按 1480×950（近似）；38/45 档默认窗口 2517×1852 的页 2497×1655。
      - 14/16 档（1040×650）：左列 330，列表 y = 30、高 556（14 档 25 行 / 16 档 23 行），地图 698×578（16 档 698×574）起于 x = 342，信息行 y = 584 / 580。
      - 26/33 档、1480×950：左列 536，列表 y = 40、高 826（24 行），地图 932×844，信息行 y = 850，信息区 106；左列按钮 2 行，右侧 1 行。
      - 26/33 档、1040×650：左列 468（面板宽的 45%），列表高 526（15 行），地图 560×504，信息区 146（右侧按钮 2 行）。
      - 38/45 档、2497×1655（默认窗口）：左列 783，列表 y = 52、高 1495（32 行），地图 1702×1513 起于 x = 795，信息行 y = 1519，信息区 142；左列按钮 2 行，右侧 1 行。
      - 38/45 档、1040×583（最小窗口，最挤的情况）：左列 468，列表 y = 52、高 319（6 行），地图 560×389，信息区 194；左列按钮 4 行（文字放不下一行），右侧按钮 2 行；地图高 389 ≥ 北向框 166，帮助文字在北向框左边（宽 ≥ 40，放不下就截断）。
      - 最长文本：成员按钮带邀请时标题“成员 (12) - 邀请: 3”按最坏字宽需要 15 × 字高 + 28 = 238/268/418/598；2497 宽面板上限 55% 放得下，1040 宽面板的 38 档放不下（上限 572），按钮文字会被按钮边框截断（真实字体比最坏宽度窄，通常放得下，见残余风险）。
  - 改动 C（新增 `client/MZTSentinelMapWindow.lua`，“基地地图”窗口，上游 `SNSMapWindow`，`SNS_Map.lua`）：上游窗口 `resizable = false`，默认 980×700（屏幕小则收缩到不低于 760×560），画布 = `14, th+40, W-28, H-th-40-84`，顶部 7 个按钮固定 24 高、`y = th+8` 一行排开，底部面板固定 64 高、两行文字相距 26 且按钮压在第二行文字上，帮助行盖到指北针和“没有网络”，图例越出窗口。本补丁只替换 `SNSMapWindow` 自己的 `new / createChildren / prerender / render` 四个方法，与 `SNTBasePanel` 共用的 `drawGrid / drawBuildings / drawSelection / drawNames / drawInfo` 原样调用，`SNTBasePanel` 不动：
    - 窗口改为可缩放；字号放大时首次尺寸按字号放大（不超屏幕，14/16 档尺寸不变）；最小窗口 `minimumWidth/Height` 随字号抬高，窗口小于布局需要时自动长到需要（不超过屏幕）。
    - 每帧按真实字高和文字宽度重排并缓存（字号、窗口尺寸、按钮可见性变化才重算）：控件高 `max(24, 小号 + 8)`，工具栏一行放不下自动折成多行，按钮宽取各状态标题的最宽值；画布随工具栏高度下移；帮助文字按宽度折行（最多 3 行，`IGUI_MZT_SNT_NoLineStart` 里的标点不放行首），指北针按字高放大并让开帮助行；“没有网络”和受攻击提示放在帮助行下方并让地名避让；图例从画布底向上按宽度折行；底部面板高度随字号增长，选中网络文字最多两行、建筑文字两行，按钮在文字下面，缩放手柄上方留空。
    - 悬停框随字高放大并限制在画布内，过长的行截断，放不下的行（含条件条）省略；灯提示限制在画布内；网络标题框随字高。
    - 上游 64 像素底部面板在 `prerender` 里随 `panelY` 绘制：补丁暂时隐藏 `panelY` 并改画自己的面板。
    - 出错回退：布局、绘制、预渲染三处 `pcall`，失败打印 `[MZT] SentinelTurrets Map window layout|drawing fix disabled: ...`，恢复上游按钮位置和画布并取消可缩放，之后窗口完全走上游代码。
    - 新增翻译：无；只用上游 `IGUI_SNS_*`、`IGUI_SNT_*` 和已有的 `IGUI_MZT_SNT_NoLineStart`（本批补上 CH 版，之前只有 CN）。
    - 测试：新增 `tests/sentinel_map_window.lua`：小号字高 14/16/26/38 × 窗口 1060×780、1500×1100、2517×1852、1900×1040（1080p 屏）、760×560 等 × 中英混排与纯英文 × 11 种状态（未选择、网络、警报经桥、警报线和灯、炮塔受攻击、门、炮塔悬停、没有网络、悬停、地图视图和大量问题、管理员），共 264 个窗口状态，每个检查两帧：控件在窗口内、高度不低于字高 + 8、宽度够标题、互不重叠、避开缩放条；帮助行、指北针、“没有网络”、受攻击、图例、面板文字、悬停框和条件条在各自区域内且互不相交，地名不压固定区域；多帧布局稳定，改尺寸、改字号、切换选择后重算；另测最坏字宽、14/16 档默认窗口不变、窗口不超屏、`install` 幂等、事件只注册一次、三处失败回退、源码无中文无裸 `next(`、只替换四个方法；做过突变验证（把控件高改回 24，26 号用例按预期失败）。
    - 布局预算（AGENTS.md §4.2.1；窗口按 980×700 打开，数字来自 `tests/sentinel_map_window.lua`，文字宽度按拉丁字母 0.6 倍字高、中文满宽模拟，括号内为纯英文；真实 `MeasureStringX` 要实机核对）：
      - 小号字高 14：控件高 24，工具栏 1 行，面板 64，帮助行 1（2），图例 1（2）行，最小窗口 640×240（274）。
      - 16：24，1 行，64，帮助 1（2），图例 1（2），最小 640×251（289）。
      - 26：34，2 行，面板 120（160），帮助 2，图例 2（3），最小 840×470（540）。
      - 38：46，2（3）行，面板 208，帮助 2（3），图例 2（3），最小 1080×672（806）；字号 38 新开窗口宽 1080；屏幕装不下时窗口取屏幕上限，仍能画出，画布内文字可能被迫与地名避让区重叠。
  - 版本串：`MZTCombatTuning.VERSION` 同步为 `0.3.31`。
  - 未改（本批留下的）：“设施”（能源）页、“建造”页复查、管理员页另外 4 个子页（概览与玩家、权限、角色、日志）的内部布局；基地页和地图窗口里与 `SNTBasePanel` 共用的绘制方法（`drawBuildings / drawNames / drawInfo / drawAreas / drawGateFrame`）里的字号相关常量（建筑名标签、悬停提示框、区域标签偏移、门框半径），大字号下地图内的小字仍偏小；基地页的“成员”子页（`membersPanel` 创建时定尺寸、不在框架的 `PANEL_FIELDS` 里，窗口放大后不铺满）；上游文件；翻译文本。
  - 残余风险：没有在真实游戏里实测界面。三页的布局、示意图图例、指北针和绘制都由字高、文字宽度和窗口尺寸算出，测试用模拟字宽（拉丁字母 0.6 倍字高、中文满宽，另有“每字满宽”的最坏情况），不是真实 `MeasureStringX`；窗口标题栏高、缩放条高、下拉框箭头区和按钮内边距要实机核对；38/45 档的最小窗口 1060×780 放不下网络页（窗口自动放大，屏幕再小则下部会被截掉），也放不下基地页里带邀请数的“成员”按钮标题（会被按钮边框截掉）；出错回退是“出错那一帧起换回上游函数”，已经重排过的控件位置不复原；每页的布局缓存键每帧都要计算，有少量开销。
  - 安装后检查点（用户截图，字号档 6、窗口默认大小）：① “网络”页：排序行（排序、网络/散件、邀请和红色计数块）、列头、列表行（名称、状态、位置）、详情标题和开关按钮、信息行、示意图（图例、视角按钮、指北针、悬停提示）、4 个主按钮、警报条（造成警报时停止/静音）、历史、提示、页脚横线、“关闭”按钮都完整、不重叠；② 选一个有警报或被攻击的网络、测试模式、散件模式（有管理员权限时的“传送”“移除”）各看一次；③ 把窗口拖小、拖大、拖到最小，看布局跟着变、窗口不被压到比页面需要还小；④ “基地”页：“基地：”标签与下拉框、左列 5 个按钮、列表行、地图、信息两行、北向箭头和“北”字、右键菜单出现在被点的行，新建/移动基地时的“保存”“取消”，点“成员”再返回；⑤ “基地地图”窗口：顶部工具栏（放不下会折行）、帮助行、指北针、图例、底部面板文字和按钮、悬停提示框，拖动右下角缩放；⑥ `console.txt` 里不应出现 `[MZT] SentinelTurrets ... fix disabled`；⑦ 14/16 档字号下三页与升级前基本一致（网络页、基地页的控件高 24、列表比上游略矮几像素）。
- 新增：汉化第三方 MOD「Pokemon Trading Cards Game」（工坊 `3795218213`，v3.2.0，mod id `PokemonTradingCardsGame`）的菜单和道具名，简体（CN）和繁体（CH）。
  - 范围：只做菜单和道具名；招式、效果、风味文字、Tooltip 等卡牌内容不翻。新增键（追加到 MyZombieTweaks 的 `Translate/{CN,CH}/` 现有文件，旧键值与顺序逐字节不变；CH 新增 `Recipes.json`、`Moveables.json`）：`ItemName.json` 3729（卡牌名 3484 + 非卡牌道具 244 + 1 个修正键）、`IG_UI.json` 46、`Recipes.json` 10、`Sandbox.json` 29（15 个选项名 + 14 条说明）、`Moveables.json` 35（对战垫 33 款 + 卡牌相框 + 卡牌贩卖机）。键与上游 EN 源逐一对等，占位符 `%1 %2 $` 数量一致；与仓库已有键没有冲突。
  - 译名来源：宝可梦卡名用 PokeAPI `species_names` 的官方简中/繁中物种名，再按规则拼前后缀（邪恶、R队、小刚的、ex、☆、δ 等）共 961 个，唯一手工覆盖“多边兽Ⅱ / 多邊獸Ⅱ”；训练家、能量、物品、场地等非宝可梦卡 346 个，按“系列代号 + 编号”对神奇宝贝百科（52poke）各系列卡表取 302 个，与游戏道具同名的 26 个用 PokeAPI `item_names`，全站检索 4 个，自拟 14 个；系列名取 52poke 系列页标题（相册里去掉“EX ”前缀）；CH 的宝可梦名一律用 PokeAPI 官方繁中，其余文字用 OpenCC `s2twp` 简转繁并套术语覆盖（“補充包”→“擴充包”，纠正“回收 / 循环 / 回复 / 岩 / 高级 / 回归”的误转）。
  - 上游 EN 源的两个问题：`ItemName.json` 里 `ItemName_PokemonTCG.PTCGCardFrame` 多了 `ItemName_` 前缀（3728 个键里唯一一个，引擎查不到，回退英文脚本名），CN/CH 保留原键并紧接着加有效键 `PokemonTCG.PTCGCardFrame`（卡牌相框），EN 不动，可向作者反馈；`IGUI_PTCG_Rarity_EXRare` 经核对是正确的 `Pokémon-ex`，不是乱码。
  - 未做：相册窗口左侧系列列表和右侧标题用的是 `PTCGAlbumWindow.lua` 里写死的 32 个英文系列名（`SET_NAME`，作者注释“nombres de set en ingles a proposito (son marcas)”，故意用英文），只靠翻译文件显示不了中文；做法已有备选的最小运行时补丁（包装 `PTCGAlbumWindow:drawText / metrics`，32 个新键 `IGUI_MZT_PTCG_Set_<代号>`），没有并入，等用户确认要不要翻系列名（见下面“待确认”）。包装类道具名里的系列名（如“EX 火箭队回归补充包”）已按 52poke 口径翻译，因此相册里仍是英文系列名与包装道具名并存。
  - 待确认（自拟或推定的译名，实机看过再定）：稀有度用词（`Uncommon` 非普通、`Holo Rare` 闪卡稀有、`Secret Rare` 秘密稀有、`Gold Star` 金星、`Pokémon-ex` 宝可梦-ex）；`Ancient Mew` 古代梦幻、`Computer Error` 电脑错误、`Birthday Pikachu` 生日皮卡丘、`Celio's Network` 锦辉的网络、`Pokédex` 宝可梦图鉴、`Double Colorless Energy` 双重无色能量、`Super Energy Removal 2` 超级能量消除2、`Holon Energy FF / GL / WP` 合能能量等；主题牌组（70 个道具）和对战垫（33 个）的款式名多数是作者自起的英文名，按意译或沿用 52poke 主题牌组名；CH 的非宝可梦卡名是简转繁，没有逐条对过台版官方卡名；Sandbox 的 14 条 `_tooltip` 属设置说明，已翻，只要选项名可删。
  - 校验：`validate.py` 输出 `VALIDATE_OK`（JSON 可解析且无重复键、无 BOM/LF/末尾单换行/2 空格缩进、无 `\uXXXX` 转义、键与 EN 源对等、占位符一致、CH 无简体残留、CN 无繁体、与仓库现有键不冲突、同一英文名译名一致）；警告 1 条：CN 里 4 条含连续拉丁字母，均有意保留（`HANDY909`、`EX 熔岩队VS海洋队…` 的 `EX`、`VS`）。MOD 清单不用改（`PokemonTradingCardsGame` 已在基线 `配置备份/mod加载顺序.txt`，服务端 `WorkshopItems=` 含 `3795218213`，`MyZombieTweaks` 固定在末尾）。
  - 安装后检查点：卡牌、补充包、对战垫的道具名；相册窗口（系列名仍为英文）；卡牌贩卖机菜单；放一块对战垫看悬停名是否中文（`Moveables` 键按 `PTCGTiles.tiles` 的 `CustomName` 核对过，但没在游戏里看过）；沙盒设置页；CH 语言再看一遍。
- 修复：`IGUI_MZT_SNT_NoLineStart`（换行时不能放在行首的标点表）补上 CH 版，之前只有 CN，繁体语言下的换行没有行首禁则。
- 调研（无代码改动，供后续版本）：推车守卫（`MZTCartLoadGuard`，`maxItems = 4000`）能否放大、如何做到“超大也不销毁角色”。结论（均为读字节码/反编译和事故区块实测，补丁原型只通过类校验，没在真实游戏里跑过）：
  - 销毁的直接原因：角色存档缓冲 `ServerPlayerDB$NetworkCharacterData` 从 32 KiB 起步、每次 +32 KiB、上限 1,048,576，超限后 `buffer` 保持 `null`，`serverUpdateNetworkCharacterInt` 不判空就 `UPDATE … data = NULL`；世界存盘、RCON `save`、下线、关服都会走这条路。
  - 更紧的上限是单包 1,000,000 字节（`UdpConnection.bb`、`UdpEngine.buf`、`RakNetPeerInterface.sendBuf/receiveBuf`）：登录时整个角色存档放进一个包，存档超过 1,000,000 字节登不进去；每个容器的“物品组数”用有符号 16 位，上限 32,767。
  - 每件物品：互相相同的叠在一起只多 4 字节，普通小物品 16 字节，带 `customName` 的废铁 61~112 字节（事故车 18,593 件占 1,077,407 字节，约 57.9 字节/件）。按件数没有“理论安全上限”（单件大小无界）；现有引擎约能放 8,000~10,000 件废铁、4,000 件服装。
  - 5 万件技术上可行（放大角色存档缓冲、4 个网络缓冲、修组数计数，共 4 个补丁），但服务端和所有客户端都要带补丁，3.65 MB 的整车会在 `Equip` 时广播给周围玩家，客户端物品栏可能卡顿；没有用户明确要求不建议先做。
  - 推荐：jar 加“存档写失败时保留旧记录、不写 NULL”（只改服务端，把“拿起大推车→角色没了”降级为“回到上次存档”）+ 守卫改按估算字节（预算约 600,000 字节，扣除玩家身上已有物品）并在提示里显示占用/上限 + 保留件数硬上限 12,000；再加“插入时检查”补上拿起后再塞满的缺口。待用户拍板（容量目标、超限体验、是否限制已在身上/地上的车）后另起版本。

## 0.3.30（2026-12-19）

- 修复：Unified Carts（工坊 `3841311674`）推车里物品太多时，拿起后推车“消失”，并且玩家下线后角色存档被写成空。
  - 现象（2026-12-19 玩家 `rssss` 报告）：拿起红色小推车后地上没有、身上也搜不到。
  - 根因（读服务端日志、`players.db`、地图区块与启动备份，不是显示问题，也不是 MOD 更新）：
    - 推车所在区块 `map/1504/274.bin` 在拿起前 1,095,875 字节（约 1.4 万条物品记录，多为废铁、钢条、煤块等小物品），拿起后 18,468 字节；引擎序列化一个物品连同其内容用固定缓冲区，缓冲区上限 1 MiB。
    - 06:55:09 拿起：上游 `ISUnifiedCartTake` 的 `toHands()` 先把推车从地面取走并放进背包（服务端），再 `sendAddItemToContainer`，包写入缓冲区溢出（日志 `BufferOverflowException ... Packet AddInventoryItemToContainer send error`，随后 `Packet Equip send error`）。客户端没有收到推车，服务端物品也已脱离地面，推车只存在于内存里的背包。
    - 06:56:56 玩家下线：`ServerPlayerDB$NetworkCharacterData` 保存角色同样溢出（缓冲区从 32 KiB 起，每次失败加 32 KiB，最多 1 MiB），`players.db` 里该玩家的 `data` 变成 `NULL`；该玩家再次登录时服务端读不到数据，会删除该角色记录（读 `serverLoadNetworkCharacter` 字节码确认）。
    - 该时段没有 Lua 报错；上游和 MOD 的版本在服务端与客户端一致。
  - 改动（新增 `server/MZTCartLoadGuard.lua`、`client/MZTCartLoadGuardClient.lua`）：在推车离地之前数里面的物品（含嵌套背包，深度最多 6 层），超过 `MZTCartLoadGuard.maxItems`（4000）就拒绝，不动推车，每次被拒都提示玩家一次。覆盖三个入口：定时动作 `ISUnifiedCartTake:complete`（服务端执行）、`UnifiedCarts.CartMove.toHands` 与 `toInventory`（骑乘抓取；`ISUnifiedCartTake.toHands/toInventory` 同名别名一并换掉）。拒绝时服务端用 `sendServerCommand(player, "MyZombieTweaks", "cartTooFull", {count, limit})` 通知，客户端用头顶提示显示；服务端日志 `[MZT] CartLoadGuard: refused <类型> with <数量> items (limit 4000) for <玩家>`。单人游戏直接提示。守卫自己出错（数物品、找地面物品、发提示）时放行或照常拒绝，并按种类各只打印一次 `[MZT] CartLoadGuard: ... guard skipped`，避免守卫自己挡住正常拿车，也让上游改名后的失效能在日志里看到。
  - 阈值：按本次实测约 77 字节/条，4000 条约 0.3 MB，加上角色身上其他物品（现有玩家最大约 0.18 MB）仍在 1 MiB 内，有余量。上限可由 `MZTCartLoadGuard.maxItems` 调整。注意阈值是“条数”不是字节：77 字节/条只是废铁、钢条这类小物品的实测，带 modData、自定义名、装弹或配件的物品更大，平均超过约 205 字节/条（1 MiB 扣掉角色其他物品约 0.18 MB 后）时 4000 条也会溢出；发现推车里有这类物品时把上限调低。
  - 新增翻译 key：`IGUI_MZT_CartTooFull`（CN / CH / EN 各一份）。
  - 测试：新增 `tests/cart_load_guard.lua`（没有 Unified Carts 不报错；不重复包装；别名一致；计数含嵌套；小推车放行；刚好上限放行、多一件拒绝；事故规模的推车三个入口都拒绝；找不到地面物品交给上游；嵌套深度限制 6 层；计数出错、找地面物品出错放行并只记一次；发提示出错仍拒绝并只记一次；单人游戏直接提示；上限可配置；客户端命令变提示、只处理本 MOD 命令、没有头顶提示时改用 `Say`）。
  - 未改：已经在玩家身上的推车往里继续塞物品没有限制（超过缓冲区仍会触发同样的保存失败）；地上的推车被塞满时上游会把整辆车连同物品重发给所有玩家（`Compartments.lua` 的 `UnifiedCarts.replant`），同样可能超缓冲区；把一辆推车放进另一辆推车（`self.into`）只检查被拿起的那辆；原版地面→背包的转移路径（loot 面板拖拽、“全部拾取”走 `ISInventoryTransferAction`，守卫拦不到，上游代码里也没有对应拦截，未实机核对）；原版和其他 MOD 的大背包；上游文件。守卫在多人客户端也会装上，但上游在多人下只经定时动作和 `grabRiding` 命令走服务端，客户端上的包装基本不起作用，无功能影响。
  - 数据修复（不在 MOD 内）：`rssss` 角色数据和推车所在区块从启动备份还原，见运维记录；还原前备份在服务端 `manual-rssss-cart-20261219T0720Z/`。
  - 残余风险：没有在真实游戏里用 4000 件以上的推车验证拒绝提示；头顶提示的位置和中文文本长度需要实机看一眼。
- 调整：废车场哨兵（Junkyard Sentinel，工坊 `3810406718`，mod id `SentinelTurrets`）界面按字号重排，第一批：窗口框架、标签栏、“我的物体”页。
  - 需求：游戏设置大字号后，哨兵窗口里的文字互相重叠、被截断（用户本机字号档 6、屏幕高 2019，小号字高 38 像素、中号 45 像素；上游界面按 16/23 像素的字写死坐标）。用户确认逐页打补丁，常用页顺序为基地/设施、建造、我的物体、网络，管理员页最后；本版只做窗口框架、标签栏和“我的物体”页，其余页在后续版本逐批处理，每批都请用户截图验收。
  - 分析：上游 `SNS_Window.lua`、`SNS_Mine.lua` 的位置和尺寸全是像素常量（窗口最大 1060×780、标签 140×30、控件和行高 22~24、筛选标签 x=0/240/476/726），模块级 `local`（`W`、`H`、`ROW_H`、`TAB_H` 等）无法从外部改写，只能包装类方法、改实例字段，或自己重画。
  - 改动 1（`client/MZTSentinelTurretsFix.lua`，窗口框架）：
    - 默认窗口尺寸随字号放大（按小号字高除以 16 倍放大，不超过屏幕）；记住本次游戏里上次关闭时的尺寸；最小尺寸不低于上游的 1060×780，最小宽度随标签栏增大（见下），有管理员页时最小高度随字号增大（见改动 3）。尺寸适配有 `pcall` 保护，出错时按上游原尺寸并打印一次 `[MZT] SentinelTurrets window size adaptation failed`。
    - 标签栏：6 个标签按中号字实测文字宽度（至少 140）从左排，高度取 `max(30, 中号字高 + 7)`；窗口过窄时等比压缩，最小窗口宽度不小于标签栏所需宽度。标签变高时，把“网络”页控件、各页面板和相关布局字段下移同样的距离。
    - 关闭按钮高度、宽度跟字号，放在右下角缩放条上方（不压缩放条和缩放角）；除“网络”页外，页脚横线和各页面板底边跟随窗口真实尺寸和字号（上游横线按创建时的高度画，窗口放大后位置不对）。“网络”页（默认打开的页）仍走上游 `render`：页脚横线画在创建时的 `H-46`，提示文字在 `H-72`，管理员筛选文字在 `H-34`，窗口放大后这些会停在窗口中部（本批未改）。
  - 改动 3（`client/MZTSentinelTurretsFix.lua`，管理员页框架）：
    - 5 个子标签按钮（概览与玩家、所有物体、权限、角色、日志）高度取 `ctlH`，宽度取 `max(上游宽度, 文字宽 + 24)`，总宽放不下时等比压缩（间距 6）；子页起点 y = `max(32, ctlH + 8)`。
    - “所有物体”子页（`SNTMinePanel`，与“我的物体”同一个类）跟随管理员页的宽高，用改动 2 的布局。其余 4 个子页（概览与玩家、权限、角色、日志）的布局是上游写死的像素，只随子标签下移，保持创建时的尺寸（约 1040×609），不跟窗口放大，也没有按字号重排：它们在大字号下仍可能重叠，留到管理员页那一批。
    - 这 4 个子页不能缩，所以有管理员页时窗口最小高度抬到 `页面 y + 创建时页高 + 子标签下移量 + 底边距`：38/45 档 107 + 641 + 22 + 90 = 860；窗口当前低于它时自动加高。14/16 档按模拟标题栏高 16/17 算是 782/783，比上游最小高度 780 高 2~3 像素（只在管理员页存在时）。
  - 改动 2（新增 `client/MZTSentinelMinePage.lua`，“我的物体”页）：筛选行（显示、排序、搜索、玩家）的标签宽度和下拉框宽度按文字实测，一行放不下自动换到第二行；下拉框、输入框、按钮高度取 `max(24, 小号字高 + 8)`；列头、列表、底部按钮按新坐标重排，列表行高同样取 `max(24, 小号字高 + 8)`（上游行内文字本来就按列宽截断，直接沿用）；列头文字超出列宽时直接截断（不加省略号）；底部按钮宽度按文字；摘要和提示文字不压按钮、不互相重叠，放不下时截断。布局或绘制出错时回退上游原样并只打印一次 `[MZT] SentinelTurrets ... disabled`（回退是“出错那一帧起”换回上游函数，已经重排过的控件位置不复原，可能一半新一半旧）。
    - 默认字号（14/16）下也有可见变化：摘要文字从上游位置移到页脚（与按钮分开一行，非管理员摘要靠右、提示靠左，管理员页只显示摘要），放不下时用 `...` 截断，提示可用宽度不足 60 像素时不显示；页面底边距从上游 54 变为 56/57，关闭按钮位置随之上移几个像素。
  - 版本串：`MZTCombatTuning.VERSION` 同步为 `0.3.30`。
  - 测试：新增 `tests/sentinel_ui_font.lua`：字高 14/16/26/38 四档（含 38/45 档真实最小窗口 1060×780、1080p 默认窗口 1900×1040，管理员页的子标签、子页边界和最小高度，英文标签抬高最小宽度；页面高度、关闭按钮靠右按精确值断言），窗口框架（默认尺寸、标签栏、关闭按钮、页脚横线、记住尺寸、标签下移）和“我的物体”页（普通、管理员、最小窗口放大字号时筛选行换行），断言各控件互不重叠、不越过面板边界、列头文字不互相压；布局缓存、窗口缩放后重排、出错回退。`tests/sentinel_turrets_fix.lua` 里原来的窗口断言并入新测试，建造页断言不变。
  - 布局预算（AGENTS.md §4.2.1；数字来自 `tests/sentinel_ui_font.lua` 的字高模拟，窗口标题栏高 `th` 在测试里取小号字高 + 1，真实值要实机核对；文字宽度用“字高 × 字数”模拟，不是真实 `MeasureStringX`）：
    - 字高档（小号/中号）14/20、16/23、26/33、38/45；控件高 `ctlH = max(24, 小号 + 8)` = 24/24/34/46；标签高 `tabH = max(30, 中号 + 7)` = 30/30/40/52；缩放条 `rw = ceil((小号 + 6) / 2 + 2)` = 12/13/18/24；窗口底部预留 `bottom = rw + ctlH + 20` = 56/57/72/90。
    - 窗口默认尺寸：14/16 档 1060×780；26 档 1500×1100（测试用）；38/45 档 2517×1852（`floor(1060 × 38 / 16)`、`floor(780 × 38 / 16)`），在用户屏 3840×2019 内且留 ≥20/40 像素边；1080p 屏上钳到 1900×1040 以内。
    - 38/45 档、窗口 2517×1852：`th = 39`，标签 y = 45~97（`tabH` 52），页面 y = 107、高 1655、底 1762；关闭按钮 x = 2403、y = 1778、104×46、底 1824；缩放条 24，窗口底到按钮底 28 ≥ 24；页脚横线 y = 1852 − 28 − 46 − 8 = 1770 ≥ 页面底 1762。
    - 38/45 档、最小窗口 1060×780（上游最小值）：标签栏（中文，模拟字宽）10~981 ≤ 1050；页面 y = 107、高 583、底 690；关闭按钮 y = 780 − (24 + 4) − 46 = 706、底 752 ≤ 756；页脚横线 y = 698 ≥ 页面底 690。英文标签更宽，测试里最小宽度会被抬到超过 1060。
    - 38/45 档、1080p 屏默认窗口 1900×1040（受屏幕限制）：页面高 843，“我的物体”页一行筛选，列表 y = 104，可见 14 行。
    - 管理员页，38/45 档：最小窗口高度 860，页面高 663；子标签 46 高，子页 y = 54，4 个固定子页底 54 + 609 = 663 ≤ 663；“所有物体”子页高 609。
    - “我的物体”页，38/45 档：面板 2497×1700 筛选行一行，列头 y = 58、列表 y = 104、行高 46、列表高 1534、底部按钮 y = 1648、高 46、底 1694 ≤ 1700；面板 1040×583（最小窗口的页面）筛选行换行，列头 y = 110（管理员 162）、列表 y = 156（208）、可见 7（6）行、底部按钮底 577 ≤ 583。16 档面板 1040×650：列头 y = 36、列表 y = 60、按钮 y = 620、底 644 ≤ 650（与上游一致）。
  - 安装后检查点（用户截图）：① 字号档 6 进游戏，打开哨兵窗口，6 个标签文字完整、不重叠、不压标题栏；② “我的物体”页：筛选行（显示、排序、搜索，管理员多一个玩家）、列头、列表首行、摘要文字、底部按钮、右下“关闭”都完整可见；③ 把窗口拖到最小再看一次；④ 切到“网络”页，看控件下移后是否压住标签栏；⑤ 切到管理员页，确认 5 个子标签文字完整、“所有物体”子页没有重叠，并看另外 4 个子页（概览与玩家、权限、角色、日志）有没有越过页脚横线；⑥ 字号档 6 把窗口拖到最小，再看管理员页底部。
  - 未改：“网络”页内部布局和页脚（仍是上游固定像素，大字号下仍会重叠；38/45 档下标签栏下移 22 像素后，“排序”标签（th+49~th+87）压住标签栏（栏底 th+58）约 9 像素，列表底 722 压住提示文字 y = 708，也就是这一批让网络页在大字号下更挤，要留到下一批处理）；基地、设施、建造页内部；管理员页里除“所有物体”外的 4 个子页内部布局；上游文件；翻译文本。
  - 残余风险：没有在真实游戏里实测界面。下拉框箭头、输入框和按钮在大字号下的实际显示，窗口标题栏高度（取决于游戏的标题字体）和缩放条高度，都只能按公式推算；放大后的默认窗口在“网络”页里内容只占左上角（该页本批未适配）；文字宽度只按模拟字宽验算，真实中文宽度要看截图；屏幕高度不足时窗口高度可能低于最小高度（低分辨率边缘情况）；摘要和提示的截断、布局缓存键每帧都会计算，有少量开销，未做缓存。

## 0.3.29（2026-12-19）

- 调整：废车场哨兵（Junkyard Sentinel，工坊 `3810406718`，mod id `SentinelTurrets`）在沙盒 `SNT.UnlimitedAmmo` 开启时，隐藏标准炮塔的管理员“无限弹药”菜单项。
  - 需求：原则上所有塔默认“是”，管理员对单塔改“否”要保持有效；做不到的塔，就应该隐藏管理员的“是/否”菜单。
  - 分析（读上游 v0.17.0）：无人机塔和迫击炮在 0.3.28 已符合（单塔设置 `u` 默认读沙盒，管理员显式“否”生效）。标准炮塔（步枪、霰弹、狙击、鱼叉、通用）的服务端是 `rec.unlimited = cfg.unlimited or d.unlimited == true or <权限>`（`SNT_Server.lua`），沙盒开启时无论单塔值如何都无限。管理员菜单“无限弹药”只切换 `d.unlimited`（`SNT_Client.lua` 的 `addAdminMenu`、服务端 `Admin` 的 `unlimited` 分支），勾选框也读 `d.unlimited`：沙盒开启时点它对弹药没有效果（只会切换并保存单塔标记，沙盒关掉后才起作用），还显示“未勾选”，和实际（无限）相反。要让“单塔否”生效，得拦截上游服务端的局部变量判断并给每座塔另存“显式否”标记，改动面大、风险高，不做。
  - 改动：新增 `client/MZTSentinelUnlimitedMenu.lua`。沙盒 `UnlimitedAmmo` 为 `true`（只认布尔 `true`）时，用原版 `ISContextMenu:removeOptionByName` 删掉该项，两处：① 右键炮塔的管理员子菜单：在 `OnFillWorldObjectContextMenu` 里整棵菜单建好后递归删除（本 MOD 最后加载，处理在上游之后；`test == true` 的探测调用不处理）；② 传感器网络“我的物品”面板：包装 `SNTMinePanel:openMenu`，原函数建完菜单后删除（管理员“对象”窗口复用同一个面板类，一并覆盖）；包装透传原函数的返回值。沙盒关闭时与上游一致。无人机塔和迫击炮用的是另一个键 `IGUI_SNT_DR_SetUnlimited`，不受影响。每次读沙盒选项，中途开关立即生效。
  - 日志与失效提示：首次删除时打印 `[MyZombieTweaks] SentinelTurrets: admin unlimited-ammo menu entry hidden (sandbox UnlimitedAmmo is on)`；游戏就绪时若已装 SentinelTurrets 但 `SNTMinePanel.openMenu` 不存在（上游改名后），打印一次 `... hide NOT applied to the My objects panel`；删除过程出错只打印一次 `hide failed`，不影响菜单本身。
  - 版本串：`MZTCombatTuning.VERSION` 同步为 `0.3.29`。
  - 测试：新增 `tests/sentinel_unlimited_menu.lua`（未装 SentinelTurrets 不报错；沙盒开启时嵌套管理员菜单里的项被删、其余项顺序与编号不变；沙盒关闭、选项缺失、非布尔值都保持上游；`test == true` 不处理；重复项全部删除；无人机/迫击炮的键保留；按翻译后的文本匹配；子菜单环和缺失实例不死循环；删除失败只报一次；读选项出错按关闭处理；“我的物品”面板的包装、不二次包装、原函数报错不被吞、缺 `getPlayerContextMenu` 不报错；类晚于加载时在启动事件补装、一直缺失时只警告一次；服务端不注册）。
  - 未改：服务端行为和沙盒文件；上游文件；其他管理员菜单项；无人机塔和迫击炮的单塔设置；沙盒关闭时，拥有 `ammo` 权限的所有者的炮塔实际无限但勾选框仍显示未勾选（上游原行为，不在本次范围）。
  - 残余风险：没有在真实游戏里实测菜单；`removeOptionByName` 不重算宽度，管理员子菜单可能比必要的宽几个像素；匹配按翻译后的菜单文本，世界菜单整棵遍历，其他 MOD 若在同一棵菜单里有同名条目，沙盒开启时也会被删（概率很低，原版删除函数只能按名字删，无法再收窄）；隐藏后沙盒开启期间管理员无法预设单塔标记，沙盒关掉才可设。纯客户端改动，但 MOD 版本要与服务端一致，客户端需整包更新（运行 `安装或更新MyZombieTweaks.cmd`）。

## 0.3.28（2026-12-19）

- 新增功能：废车场哨兵（Junkyard Sentinel，工坊 `3810406718`，mod id `SentinelTurrets`）的无人机塔和迫击炮，默认跟随沙盒选项 `SNT.UnlimitedAmmo`（免弹药）。
  - 需求：用户希望新建的机枪炮塔、无人机等默认都不需要子弹。
  - 分析（读上游 v0.17.0）：炮塔（步枪、霰弹、狙击、鱼叉、通用炮塔）的服务端直接读 `SNT.opt("UnlimitedAmmo")`（`SNT_Server.lua` 的 `cfg.unlimited`，`rec.unlimited = cfg.unlimited or ...`），沙盒选项本身对它们有效。无人机塔和迫击炮不读这个选项：各自有管理员单塔设置 `u`（`DR.SETTINGS` / `MO.SETTINGS`，取值 0/1，默认 0），服务端只判断 `DR.get(d, "u") == 1` / `MO.get(d, "u") == 1`，所以沙盒开了它们仍要弹药，要管理员逐个手动开。
  - 改动：新增 `shared/MZTSentinelUnlimitedDefault.lua`，包装 `SNT.Drone.get` 和 `SNT.Mortar.get`：键 `u` 没有被设置过（没有设置表、没有 `u`、值非法，管理员点“重置”之后也是这种状态）且沙盒 `UnlimitedAmmo` 为 `true` 时返回 1。管理员显式选过“是”或“否”的塔按存储值，不被覆盖；其他键、存档数据、管理员菜单代码、沙盒文件都不动（管理员菜单里 `u` 的当前值显示会变：沙盒开启且这座塔没显式设置过时显示“是”）。每次调用现读沙盒选项，所以已建好的塔也生效，选项关掉后恢复默认 0。放在 `shared/` 是因为服务端决定是否扣弹药，迫击炮客户端也通过 `MO.get` 显示“无限”。
  - 失效提示：游戏就绪（`OnGameStart` / `OnServerStarted`）时若已装 SentinelTurrets，但 `SNT.Drone` / `SNT.Mortar` 的 `get` / `valid` 结构不符（上游改名后），打印一行 `[MyZombieTweaks] SentinelTurrets ammo-free default NOT applied to: ...`（只打一次）；没装该 MOD 时静默。工坊更新后要在服务端日志里确认没有这一行。
  - 范围：沿用上游语义，无人机“无限”同时免掉炸弹无人机的管状炸弹、维修无人机的木板和钉子，不只是子弹；迫击炮免炮弹。
  - 配套运维（不在 MOD 内）：炮塔免弹药靠沙盒 `SNT.UnlimitedAmmo`，正式服 `MyZombie_SandboxVars.lua` 里它此前是 `false`，需要改为 `true`；与本版在 0 人时一起上线，并先在测试服验证。
  - 版本串：`MZTCombatTuning.VERSION` 同步为 `0.3.28`（验收靠服务端日志 `server tuning active (<版本>)` 核对）。
  - 测试：新增 `tests/sentinel_unlimited_default.lua`（未装 SentinelTurrets 不报错；沙盒关闭时与上游一致；沙盒开启时无数据、无设置表、缺 `u`、非法值、非表设置都返回 1；管理员显式“否”不被覆盖；其他键与固定键不变；沙盒中途关闭恢复默认；只有布尔 `true` 才算开启；重复加载不二次包装；读选项失败时退回上游默认；模块晚加载或只出现一个时钩子补装；结构不符的模块不动；结构不符时就绪后只警告一次、启动时不警告、没装该 MOD 时不输出）。已对关键逻辑做变异验证（忽略管理员显式选择、忽略沙盒开关、警告不去重、启动时就警告），测试都会失败。
  - 未改：炮塔的免弹药逻辑（上游已支持）；上游文件；管理员单塔菜单。
  - 残余风险：没有在真实游戏里放置无人机塔和迫击炮实测；上线后要在游戏里放一个无人机塔（不放弹药）确认机枪无人机照常开火，并看迫击炮界面显示“无限”。该补丁在服务端和客户端都生效，旧客户端需整包更新。

## 0.3.27（2026-12-15）

- 修复：车辆「抽取燃料 → 灌满全部」补丁（`MZTVehicleFuelChainFix`）的 `ISTakeGasolineFromVehicle:new` 参数表与 B42.23 原版不一致。
  - 事实：B42.23 原版 `new(character, part, item, otherItems, unequipSecondary, unequipPrimary)` 是 6 个参数，菜单 `ISVehiclePartMenu.onTakeGasoline` 和 `runAgain` 都按 6 个传；补丁（0.3.16，按 42.22.2 写）只声明了前 4 个，后两个被丢弃。
  - 联机机制（读服务端 jar `zombie.core.NetTimedAction`）：游戏按 `new` 的参数名从动作对象取字段打包发给服务端，补丁覆盖了 `new` 就等于改了同步用的参数表。
  - 改动：`new` 改为与原版完全相同的 6 个具名参数并全部转发；`runAgain` 转发全部参数；抽油量改为按创建动作那一刻的 `min(容器剩余容量, 可携带重量)` 计算，不再用抽完后的携带重量。新增 `[MyZombieTweaks:VehicleFuel]` 诊断日志（每个抽油动作创建时的油量/容量/时长、链路停止原因），用于定位“灌满全部”只走到车边不抽油的问题。
  - 测试：`tests/vehicle_fuel_chain_fix.lua` 的原版桩改为 6 参数版本，新增 `new` 参数表断言、`unequip*` 沿链路保留、携带容量逐步减少时链路停止。
  - 未确认：“灌满全部”走到车边后不抽油的根因尚未实机确认；本版先对齐签名并加日志，实测后若仍无动作，按日志继续定位。
## 0.3.26（2026-12-14）

- 新增功能：区域任务（Area Tasks，工坊 `3793163745`）里加入「移除矿物沉积」。
  - 需求（玩家截图）：右键单格有「移除矿物沉积」，但「区域任务」菜单里没有对应的区域版本。
  - 分析：原版入口是 `ISPickAxeGroundCoverItem:new(player, square:getOre())`（`CFarming_Interact.lua`、`ISWorldObjectContextMenu.onRemoveGroundCoverItemHammerOrPickAxe`）；工具判定为 `PICK_AXE` / `STONE_MAUL` / `SLEDGEHAMMER` / `CLUB_HAMMER`。Area Tasks 内置的树桩任务也是复用同一个动作，且提供公开接口 `AreaTasks.registerTask`（API 1，见其 `42/API.md`），不需要改它的文件。
  - 改动：新增客户端补丁 `client/MZTAreaTasksRemoveOre.lua`，通过 `AreaTasks.registerTask` 注册顶层任务 `mzt.removeOre`（菜单名直接用原版 `ContextMenu_Remove_Ore`，排在「清理灰烬」附近）。目标收集只扫选区内 `square:getOre()` 仍存在的格子；每个目标走到相邻格、双手装备最合适的工具（已装备的优先，否则取背包里耐久最高的），再排入原版 `ISPickAxeGroundCoverItem`，矿石掉落、石工经验和联机同步全部沿用原版；工具丢失则中止并提示；另有「工具损坏且有替换品则重试」的防御处理（原版 `complete()` 实际不会损耗工具，该分支基本触发不到）。
  - 兼容：先用 `getActivatedMods()` 判断 `AreaTasks` 是否启用，再 `pcall(require, "AreaTasks/API")`，没启用 Area Tasks 或 `API_VERSION ~= 1` 时什么也不做、不写错误日志；服务端不加载；重复加载不会重复注册。新增 `IGUI_MZT_AT_RequiresOreTool`、`IGUI_MZT_AT_RemoveOreDescription` 两个翻译 key（CN/CH/EN 各一份）。
  - 测试：新增 `tests/area_tasks_remove_ore.lua`（服务端不注册；缺 Area Tasks / API 版本不符不报错；只注册一次；工具判定；选区边界与已失效的矿；装备与走位；无工具中止；取消分类）。
  - 未改：Area Tasks 本体、原版动作。本任务只处理 `square:getOre()` 返回的矿物沉积，其他模组自定义的矿点不在范围内。
  - 残余风险：没有在真实游戏里验证区域选择、走位和装备过程；需实机框选一片矿物沉积确认：菜单出现「移除矿物沉积」、缺工具时灰显并给出提示、框选后逐个走过去开采。

## 0.3.25（2026-12-13）

- 稳定性修复（Java 补丁 `MyZombieTweaks.jar` 1.2.1 → 1.2.2）：玩家可见性判断遇到空贴图物体时不再让整帧渲染中断。
  - 现象（玩家反馈，同服其他玩家也偶发）：画面上 UI 和丧尸偶发消失，过一会儿恢复。
  - 根因（客户端日志）：2026-12-13 23:00:22–23:01:14 共 815 次 `FBORenderCell.pzoptRenderInternal> Exception thrown` / `IsoWorld.renderInternal> Exception thrown`，全是同一个 `NullPointerException: ... IsoObject.getSprite() is null at IsoPlayer.checkCanSeeClient(IsoPlayer.java:6626)`。该方法在渲染另一名玩家时逐格检查两人之间格子上的物体，读取 `getSprite().getProperties()`，只要一个物体的贴图为空就抛异常；异常在渲染玩家时抛出，后续要画的 UI 和丧尸整帧都没画。
  - 改动：`MyZombieTweaksAgent` 对 `IsoPlayer.checkCanSeeClient(IsoPlayer)Z` 整个方法体加 `NullPointerException` 异常处理，捕获后返回 `true`（可见）。只改这一个方法的字节码，不增删方法/字段，不影响其他重载（服务端用的 `checkCanSeeClient(UdpConnection)` 不动）。`MyZombieTweaksRuntime.noteCanSeeFailure` 记录首次触发的日志，退出统计新增 `canSeeSuppressed=N`。
  - 测试：`TestMyZombieTweaksAgent` 新增用例（空目标、两个未初始化玩家都返回 `true`，计数器 +2）；`-Xverify:all` 字节码校验通过。
  - 未改：产生空贴图物体的来源。日志里没有任何一行指向具体模组，无法确认是哪个模组或物体；这个补丁只让渲染不再中断。
  - 与 `pzopt` 的关系：`IsoPlayer` 被 `pzopt` 整类覆盖。独立评审用真实 transformer 在原版类和 `pzopt` 覆盖版上都得到 1 处匹配、异常表为一条 `NullPointerException` 覆盖整个方法体；`-Xverify:all` 下原版类链接通过。未在真实客户端上验证，部署后要看客户端日志里有没有 `Patched IsoPlayer.checkCanSeeClient`。
  - 残余风险：测试用的是「抛 NPE 就返回可见」的机制验证，没有在真实游戏里复现过空贴图物体；没有构造出完整的两玩家 + 带空贴图物体的格子场景。被吞掉的异常不会再出现在日志里，只会有首次触发的一行提示和退出统计。该补丁需要客户端和服务端都更新 `MyZombieTweaks.jar`（服务端用 JVM 参数加载，生效需重启）。

## 0.3.24（2026-12-13）

- 兼容修复：末日铁道（Iron Roads，工坊 `3844124759`，mod id `IronRoads`）的右键菜单、子菜单、提示框和沙盒下拉框改用游戏自带字体。
  - 现象（玩家截图）：「铁道生存」菜单及其子菜单的字体比邻近的原版条目更大、字形不同，看起来很怪。
  - 根因（读上游 `IR_Cab.lua` 与 `IR_MenuText.lua`）：模组语言为中文时，`IR_MenuText` 通过 `R.CabTypeface(false, choice)` 取到自带的位图字体 `CabChinese.fnt`，用它接管菜单行、子菜单、提示框和下拉框的绘制，理由是原版字体缺简体字形。中文客户端上原版字体本来就有这些字，菜单就变成了另一种字体。
  - 改动：新增客户端补丁 `client/MZTIronRoadsMenuFont.lua`。包装 `IR_Core` 表上的 `CabTypeface`，只在 `forName == false`（菜单调用）时返回 nil，`IR_MenuText` 随即走原版绘制路径；`forName == true`（驾驶室仪表名称、地图标签）和无参调用（座位界面）原样透传。文字仍是中文，只换字体，不改模组的语言选项。找不到 `IR_Core` 或 `CabTypeface` 时不做任何事，并在 `OnGameBoot` / `OnGameStart` 再试一次；重复加载不会二次包装。
  - 测试：新增 `tests/ironroads_menu_font.lua`（未装 IronRoads 不报错；菜单调用返回 nil 且不触达原函数；`true`、无参、`nil + choice` 原样透传并转发 choice；重复加载不二次包装；晚加载时钩子触发后生效；缺少 `CabTypeface` 时原样不动）；把条件改成 `forName == true` 的变异会失败。
  - 未改：驾驶室仪表、座位界面、地图标签的字体；IronRoads 的语言选项和翻译；Railroader。
  - 残余风险：没有在真实游戏里验证。若某些生僻字在原版字体里缺字形会显示成方框，届时可去掉这个补丁；上游是否使用私有字体取决于服务端沙盒 `IronRoads.Language`（默认中文），与客户端游戏语言无关，所以非中文客户端会用原版字体画中文菜单（本服玩家均为中文客户端，未做语言判断）；`IR_Core` 需能被 `require`（它在上游 `shared/`，应当可以）。

## 0.3.23（2026-12-13）

- 汉化补充：成品餐名里的食材、菜式补全，带状态后缀的成品餐名也能翻译。
  - 现象（玩家截图）：`Game, Onion and Egg Roast` 一类成品餐在背包里仍是英文。
  - 根因一：`Food:getName()` 每次都把状态拼在烘焙名后面（`IGUI_FoodNaming` = `%2 (%1)`），中文客户端上状态词已经是中文，整串名字含 CJK，被 `MZTL10n` 的“含中文就跳过”挡掉，英文主体没人翻。
  - 根因二：食材表只覆盖 Project Cook 的物品名，没有覆盖原版 `ContextMenu_FoodType_*` 的食材类别（海鲜、禽肉、香肠、酱汁、坚果、种子、汤底等 27 类）；菜式表缺 `Savory Pie`、`Sweet Pie`、`Stir-fry`、`Fruit Salad`、`Burrito`、`Muffin`、`Pancakes`、`Waffles`、`Toast`、`Bagel`、`Hotdog` 等 15 个。
  - 改动：`MZTL10n` provider 新增可选 `allowCJK`，设为 true 的 provider 才会收到含中文的名字（核心其余行为不变）；`TimeScaleMealNameFix` 的 `meal` provider 开启它，`match` 先去掉尾部 `(状态)`，主体已是中文或物品不是 Food 则直接放过，key 用主体名，所以各种状态共用一条缓存；`setName` 只写翻译后的主体，状态由引擎再拼，不会重复；`ISAddItemInRecipe.checkName` 的补丁同样先去状态再翻。补入 32 个食材词（含复数）和 15 个菜式词；菜式后缀按长度排序，`Savory Pie` 先于 `Pie`、`Fruit Salad` 先于 `Salad`。
  - 测试：新增 `tests/meal_state_names.lua`（中文/英文/无状态后缀、已翻译不重复改名、状态不被写进名字、已是中文或未知名字不动、不同状态共用翻译、新增食材与菜式）；两次变异（关掉 `allowCJK`、translate 改用完整名）均会失败。`tests/l10n_layer.lua` 仍通过。
  - 未改：营养、配方、物品数据、联网数据；服务端生成名字的方式；`(Wild)`、杂志、家具等其他 provider。
  - 残余风险：没有在真实游戏里对照截图验证状态后缀的拼法；饮品类菜式（`in a Glass` / `in a Cup` / `in a Tumbler`）没有补。

## 0.3.22（2026-12-13）

- 兼容修复：Zombita Armor（工坊 `3815663564`）的装甲额外耗油降为服务端当前设置的 1/10。
  - 现象（玩家反馈）：车辆开一小会儿就掉十几升油，预期只应有 1–2 升；车上装了装甲、进气口、撞角。
  - 根因：Zombita 在 `Vehicles.Update.GasTank` 外面再包一层 `extraGas()`（`ZArmor_Server.lua` 564–611 行），对每件已装部件按 `entry.gasUsage` 累加额外扣油。这部分**不乘** `SandboxVars.CarGasConsumption`，也没有按游戏日长度缩放。服务端 `CarGasConsumption` 已调到 0.0016667（默认 1.0），原版油耗几乎为零，装甲车就只剩 Zombita 这部分在烧油。沙盒里 `protection*GasUsage` 是默认值（轻甲 10、重甲 20、强化甲 40、大/中/小保险杠 10/5/1、犁 20、进气罩 4/3/2/5、snorkel 1），单件累加后装满的车远高于原版油耗。
  - 改动：新增 `server/MZTZombitaArmorGasScale.lua`。包装全局 `ZArmor.entry()`（返回带沙盒值的缓存副本），对每个缓存副本的 `gasUsage` 只乘一次 `0.1`，并在副本上打 `mztGasScaled` 标记；`ZArmor.clearCache()` 后新副本重新缩放一次。结果 = 沙盒值 × 0.1，改沙盒数值仍然生效。其他字段不动；不改工坊文件；未加载 Zombita 时打印一行跳过信息并退出；重复加载不叠加。
  - 范围：`gasUsage` 只被 `extraGas()` 读取（`ZArmor_Server.lua` 第 570 行），客户端 UI 不读，所以只放在 `server/`。
  - 测试：新增 `tests/zombita_armor_gas_scale.lua`（无 Zombita 时不报错不建全局；0.2→0.02、0.4→0.04；缓存副本只缩一次且多次调用不叠加；无 `gasUsage` 的条目与未知条目原样；`clearCache` 后新副本缩放一次；重复加载不二次包装；累加后的总用量为 1/10）。
  - 未改：服务端沙盒 `protection*GasUsage` 和 `CarGasConsumption`；原版与 AutoDrive 的耗油；Zombita 对 `Vehicles.Update.GasTank` 的包装本身。
  - 残余风险：没有在真实游戏里量过装甲车每分钟的实际耗油，需要部署后实车跑一段对比；若仍嫌多，可继续调低 `GAS_USAGE_SCALE`，或在沙盒里调整 `protection*GasUsage`。

## 0.3.21（2026-12-13）

- 兼容修复：Queued Actions（工坊 `3849813213`，mod id `QueuedActions`，v0.2.0）的队列面板排版和汉化。
  - 现象（玩家截图）：条目文字被截成 `打开盒装子弹 (…`；边框只框住标题和第一行，第二行和红色 x 露在框外；`Clear` 按钮戳出面板右边；`Queue (2)`、`Clear` 是英文。
  - 根因（读上游 `Client.lua` 第 974–1118 行）：面板宽度固定 260、文字区 `width-36`；`fit()` 用 `text:sub(1, #text-1)` 按**字节**截断，会把 3 字节的中文切成半个字；行高 20、标题区 26 都是写死的像素，不随字体；`Clear` 按钮位置 `width-50`、宽 46 写死；删除用的 x 点击区只有右侧 30 px；`Queue (n)`、`Clear`、`+N more` 以及 `Walk`、`Get up`、`Sit on ground`、`Sit and rest`、`Climb up/down ladder`、`Open or close door`、`Build/Read/Eat/Move <名>` 都是写死的英文。
  - 改动：新增客户端补丁 `client/MZTQueuedActionsUI.lua`。不改工坊文件，只在运行时替换面板类（`QueuedActionsPanel`）的 `prerender` / `onMouseDown`，并包装 `QueuedActions.describeAction`；找不到 QueuedActions、或上游接口变了（类型名、`groupRows` / `allPending` / `removeRow` / `describeAction` 缺失）时不做任何事，退回上游原面板。
    - 宽度跟最长条目走：`max(标题行, 最长条目 + x 槽位)`，下限 200，上限 `min(480, 屏幕宽 45%)`；面板显示期间只增不减，队列清空再出现时重新计算，避免完成一项就抖一下。
    - 行高 = 字体高 + 4，标题区 = 按钮高 + 6，按钮高 = 字体高 + 4；边框和背景用同一帧算出的高度绘制，不再依赖上一帧的 `self.height`。
    - `Clear` 按钮宽度按文字宽度 + 16 计算，右对齐、右边距 8，垂直居中在标题区内。
    - 截断按 UTF-8 字符进行，结果带 `...`；结果按（文字，宽度）缓存。
    - 删除用的 x 改成整行右侧一个 `max(24, x 宽 + 16)` 宽的槽位，每行高度都可点；当前正在执行的第一行没有 x；`+N more` 行不可点；其余位置仍然是拖动面板。
    - 汉化：`Queue (n)`→`队列 (n)`、`Clear`→`清空`、`+N more`→`还有 N 项`，以及上面列的固定英文标签；14 个键 `IGUI_MZT_QA_*` 写入 `Translate/CN/IG_UI.json` 与 `Translate/EN/IG_UI.json`（英文文本与上游原文一致）；键缺失时回退到英文原文。
  - 布局预算（`UIFont.Small`，字高 14 时）：row 18；header = 18 + 6 = 24；按钮高 18、`y = 3`；height = 24 + 行数 × 18 + 4；字高 28 时 row 32、header 38、按钮 `y = 3`、底边 35 ≤ 38。
  - 测试：新增 `tests/queued_actions_ui.lua`（UTF-8 截断、翻译与回退、宽度上下限和屏幕占比上限、只增不减与重置、高度与背景/边框一致、按钮在标题区内、字高 28 无溢出、x 点击区命中与误触、`+N more`、接口变化时退让、安装幂等、无 QueuedActions 时不挂钩、翻译键在 CN/EN JSON 中存在且占位符一致）。已对两处关键逻辑做变异验证（字节截断、按钮纵向位置），测试会失败。
  - 未改：`Skipped: …` 飘字（上游 `say()` 是本地函数，不能挂钩）、ModOptions 里的 `Highlight waiting builds`、队列 `humanize()` 兜底出来的 `Transfer`/`Craft` 等类型名；这些仍是英文。
  - 残余风险：没有在真实客户端里看过效果（Hermes/开发机无法启动游戏），需要玩家安装后截图确认；`QA.frame` 用于判断面板是否隐藏过，若上游改掉该字段，则宽度只增不减直到重进游戏（不影响显示）。

## 0.3.20（2026-12-13）

- 汉化用词：玩家看不懂的两个生硬音译改成直白叫法。
  - “卡宾枪”（Carbine）→“**短步枪**”：153 条生效文本，含枪名（M1/M2/M4/MK18/L92 等）、弹药（`.30 卡宾枪子弹`）、弹匣、护木/枪托等配件、配方、提示、沙盒选项。同时处理了 `步枪卡宾枪`→`短步枪`、`短卡宾枪`→`短步枪`、落单的 `卡宾`→`短步枪`。英文原文里保留的 `.30 Carbine` 不动。
  - “宾治 / 水果宾治 / 什果宾治”（Fruit Punch）→“**什锦果汁**”：27 条生效文本（含热带宾治、威利乐园宾治饮、各种整箱/纸箱/木箱变体）；`水果宾治果汁` 合并为 `什锦果汁`，避免“果汁果汁”。
  - 做法：扫描 vanilla 与已启用 MOD 的最终生效 CN 文本（按 `mod加载顺序.txt` 后者覆盖前者，并以 MZT 自己的文件为准），对含这两个词的 key 在 MZT 的 `Translate/CN` 固定分类文件里写同名覆盖：`ItemName.json` +130、`Recipes.json` +25、`Tooltip.json` +16、`Sandbox.json` +18、`UI.json` +2、`ContextMenu.json` +3、`IG_UI.json` +2（其中 `IGUI_SNT_InsertHint` 是 MZT 自带，原地改）、`Fluids.json` +3。每条写入后 JSON 解析回读，断言不再含旧词。第三方工坊文件不改，对方更新后同名 key 仍由 MZT 覆盖。
  - 未改：`水果趣饮`（VFX 食物包里的另一个 Fruit Punch 译名）、英文里的 `.30 Carbine`。
- 测试：新增 `tests/term_overrides.lua`（MZT 的 CN 文件里不再出现旧词；关键物品/液体/菜单名为新叫法）。

## 0.3.19（2026-12-13）

- 修复：客户端日志里反复出现 `Translator.reportMissingArgumentsFromPastAbuse`（`UnknownFormatConversionException` / `MissingFormatArgumentException`）。
  - 根因一（第三方汉化里的裸 `%`）：B42 对译文做 `String.format`，没有转义的 `%` 会被当成格式符；`%）`、`% 之间` 这类写法抛 `UnknownFormatConversionException`，整条文本回退成 key 或英文。扫描了 128 个已启用 MOD 的 `Translate/CN|EN` JSON（30 万余条），排除正常占位符（`%1`..`%9`、`%s`、`%d`、`%.1f`、`%%`）后，实际生效且含裸 `%` 的共 159 条：`PZOptimizationChinese` 99、`UnifiedCarts-CN` 52、`CSNStorageNetwork` 2、`KenshiArsenal` 2（工坊 EN 原文）、`Waterpipes` 3、`DynamicHordeEvents` 1。
  - 修复：第三方工坊内容不能改，改为在 MZT 的 `Translate/CN`（EN 同理）里用 `%%` 覆盖同名 key（MZT 在加载顺序最后）：`UI.json` +99、`Sandbox.json` +40（含 `KenshiArsenal` 两条补成中文）、`Tooltip.json` +13、`ContextMenu.json` +2，`EN/Sandbox.json` +7；每条写入后用 JSON 解析回读，并断言去掉 `%%`/占位符后不再剩下裸 `%`。覆盖不改变其它 MOD 的文件，该 MOD 更新后若仍用同名 key，MZT 的转义版本继续生效。
  - 根因二（MZT 自己的预热）：`TimeScaleLiteratureFix` 的预载用无参数的 `getTextOrNull` 预热 `IGUI_MagazineName` / `IGUI_MagazineNameNoIssue`，这两条含 `%1..%3`，每次客户端启动就记一次 `MissingFormatArgument`。改为带占位参数调用 `getText`。
  - 不属于本次修复：`ContextMenu_HS_DismantleFmt`、`ContextMenu_InsertBulletsInMagazine`、`UI_PZOptZH_Tip_luaPatternFast` 的缺参数来自对应 MOD 自己的调用，不是译文问题。
- 重构：`shared/TimeScaleNameFix.lua` 的显示端迁移为 `MZTL10n` Provider `name-fix`（priority 20，客户端）。
  - 删除该文件私有的 `ISInventoryPane.refreshContainer` 包装与每 10 秒一次的 `OnPlayerUpdate` 背包扫描；已存在物品（旧报纸、黄铜铭牌、车钥匙、甘草糖）改由 `MZTL10n` 在面板分组前改名，结果按（物品类型 + 原名）缓存，并随背包嵌套扫描。
  - 创建端钩子保留（`Fish.createFish`、`forageSystem.doWildFoodSpawn`、`ItemCodeOnCreate.onCreateIDCard` / `onCreateOldNewspaper`）：它们在服务端执行，保证新生成的物品名在存档里就是中文。
  - 新增能力：旧存档里已烘焙成英文的鱼名（`Big Channel Catfish - 26cm`，含 HydeCo 白化/粉/金变种）和采集物（`Acorn (Wild)`）也会在显示时译成中文。
  - 词表仍是转义字节串，没有移到 Translate JSON：创建钩子运行在服务端，服务端语言不是中文，读不到 CN 译文；这是 `MZTL10n` 规则里写明的唯一例外。
  - 行为差异：已含中文的名字由核心层直接跳过，因此旧版本留下的 ASCII 冒号形式 `黄铜铭牌:xxx` 不再被规范成全角冒号（只影响显示的标点）。
- 测试：新增 `tests/name_fix_provider.lua`（各类型显示端改名、未映射/无关物品不改、已含中文跳过、缓存命中、创建钩子、无私有面板包装与周期扫描、专用服务端不注册显示端）。

## 0.3.18（2026-12-13）

- 汉化 + 兼容修复：废车场哨兵炮塔与防御系统（工坊 `3810406718`，mod id `SentinelTurrets`，v0.17.0）。
  - 汉化：该 MOD 只带 EN/DE，工坊汉化包 `B42ModTrans_CN` 只覆盖了一部分。补全后写入 `Translate/CN` 固定分类文件：`IG_UI.json` +1298（窗口标签页、建造分类、配方名/描述、材料/工具/技能行、缺料提示、传感器网络/基地/我的物品/设施/管理各界面）、`Moveables.json` 新建 16 条、`ItemName.json` +7、`Recipes.json` +7、`Tooltip.json` +1、`Sandbox.json` +55；对照 EN 全量比对后无遗漏 key，占位符（`%1`、`<LINE>`、`<RGB:>` 等）逐条校验一致；原工坊汉化包已有的 key 不覆盖。
  - 窗口不能拖拽缩放：`SNSNetWindow` 写死尺寸且 `resizable=false`。新增 `client/MZTSentinelTurretsFix.lua`：开启右下角缩放；只能放大不能缩小（“网络”标签页是固定坐标布局）；建造/基地/我的物品/设施/管理面板与关闭按钮随窗口大小；本次游戏内记住上次尺寸。
  - 打开窗口卡成幻灯片：根因是建造页的列表 `doDrawItem` 每帧对**全部**配方（不只是屏幕可见行）都调用 `B.check`，而 `B.check` 对每条配方的每种材料扫描整个背包含所有背包内容（`getAllTypeRecurse`），且“可建造”判断与缺料计算各扫一遍。修复：行级检查结果缓存 1.5 秒，每帧最多重算 2 条，屏幕外的行直接跳过；选中项的“还能做几个”改用已缓存的检查结果，不再每帧调用 `B.maxCount`。
  - 文字重叠/越界：行高、名称与分类行的位置原本按固定像素写死，大字号下互相重叠；详情区的描述、缺料提示按空格折行，中文没有空格就整段溢出面板。改为按字体高度计算布局，折行支持逐字断行并避免标点落在行首（禁则字符放在 `IGUI_MZT_SNT_NoLineStart`），列表宽度随窗口放大。
  - 兜底：新实现用 `pcall` 隔离，任何一段出错会自动退回上游原实现并打印一条日志。
- 服务端配置（非 MOD 代码，随正式服下次重启生效）：`MyZombie_SandboxVars.lua` 的 `CarGasConsumption` 0.005 → **0.0016667**（汽车油耗降为原来的 1/3，即减少 2/3）。备份：`MyZombie_SandboxVars.lua.bak-cargas-20261213`。服务端启动时会重写该文件，写入的是新值。
- 测试：新增 `tests/sentinel_turrets_fix.lua`（折行、禁则、缓存、每帧预算、屏幕外跳过、窗口可缩放与面板跟随、尺寸记忆）。
- 残余风险：窗口内“网络”标签页等固定坐标布局未改动，放大后右下留白；需玩家实机确认字体较大时各标签页显示、以及打开窗口时帧率。

## 0.3.17（2026-12-13）

- 汉化：补全 zRe Better Lockpicking（工坊 `3623784989`，mod id `zReBetterLockpickingb42mp`）的中文。
  - 现象：背包里发夹显示成原始 ID `zReBL.BetLockBobbyPin`，悬停提示的说明行显示成 key `Tooltip_BetLockBobbyPin`。
  - 根因：该 MOD 只带旧版 `Translate/*/*_CN.txt`（`ItemName_zReBL.X = ...` 写法），B42 只读 JSON，整套文本都没有加载，不止物品名；它自带的 CN 还把发夹译成了“锁器”。
  - 修复：写入 `Translate/CN` 固定分类文件——`ItemName.json`（`zReBL.BetLockBobbyPin` 发夹、`zReBL.BetLockHandmadeBobbyPin` 自制发夹、`zReBL.LockpickingMag` 开锁入门杂志）、`Tooltip.json`（2 条）、`Recipes.json`（2 条制作发夹）、`UI.json`（33 条开锁界面/难度/警报/提示）、`IG_UI.json`（`IGUI_zreIsReinforced`、`IGUI_perks_Lockpicking`）。key 数量：ItemName 1286→1289、Tooltip 21→23、Recipes 66→68、UI 1→34、IG_UI 425→427，原有 key 未丢。
  - 不含：`Base.AlarmMag`（原版与该 MOD 脚本里都没有这个物品，是遗留死 key）；CH/EN 未补（CH 此前也只有少量 key，玩家使用 CN）。

## 0.3.16（2026-12-13）

- 新增运行时汉化层 `MZTL10n`（`shared/MZTL10n.lua` + `client/MZTL10nHook.lua`），并修复书本/杂志/漫画、可搬运物、成品餐的汉化“事后异步替换”：打开容器或联机内容到达时先显示英文名，要等下一次刷新才变中文。
  - 根因：`ISInventoryPage:refreshBackpacks()` 先调用 `inventoryPane:refreshContainer()`（面板按 `item:getName()` 分组并把名字存进行数据），随后才触发 `OnRefreshInventoryWindowContainers("end")`；`TimeScaleLiteratureFix` / `TimeScaleMoveableNameFix` / `TimeScaleMealNameFix` 各自挂在 `"end"` 上 `setName`，此时面板已经建好，改名后又没有标记重绘；三者各带 2 秒节流和一份重复的扫描代码，联机里容器内容异步到达时可能整轮被丢弃；书本改名完全没有缓存，翻不出来的条目每次都重试。
  - 设计：改名器抽象为 Provider（`match` 给出缓存键、`translate` 仅在未命中时调用、可选 `preload`、`priority`、`cacheLimit`、`source` 标明来源 vanilla / `mod:<id>` / `patch:<name>`）。核心层统一负责：按 Provider 分表的有上限缓存（失败结果也缓存）、已含中文名直接跳过、`pcall` 隔离、单次条目预算、统计（`MZTL10n.report()`）、预载。作用点（Surface）统一在 `MZTL10nHook`：包装 `ISInventoryPane.refreshContainer`，在原函数之前改名，首帧即为中文；`OnGameStart` 预载并扫描本机玩家；`OnCreatePlayer` 扫描；`"end"` 事件上的 2 秒节流扫描保留为兜底，改名后对容器 `setDrawDirty(true)`。以后新增 MOD / 补丁 / 原生内容的汉化只需注册一个 Provider。
  - 迁移：三个改名器改为 Provider（literature 10、moveable 20、meal 30）；删除各自重复的扫描、节流与事件代码。书本结果按（物品类型、`literatureTitle`、期号）缓存；12 个月份名与 `IGUI_MagazineName*` 在 `OnGameStart` 预载；Moveables 查询按名字缓存，无译文物品不再每次刷新都调用 `Translator`；成品餐缓存放宽到 4000 条。
- 发布脚本：`server/scripts/rebuild-test.sh` 覆盖候选 MOD 时改用 `rsync --checksum`，并在覆盖后 `diff -rq` 断言两处目录与候选完全一致。根因：`package.sh` 把所有 mtime 固定为 2026-01-01，0.3.15 → 0.3.16 这类等长改动对 rsync 的“大小 + 时间”快检看起来没变，旧文件被保留，测试服因此以 0.3.15 版本横幅 + 0.3.16 新文件混合运行（被门禁 `candidate version not observed in startup log` 拦住）。正式服部署同样必须使用 `--checksum`。
- 测试：三条测试用例去掉写死的 `/home/suntao/...` 路径，改为相对仓库根目录；新增 `tests/l10n_layer.lua`（预载、刷新前改名、钩子只装一次、重复刷新零 `getText`、失败缓存、兜底扫描重绘、已含中文不改写、新 Provider 即插即用、异常 Provider 隔离、缓存有上限、统计）。
- 残余风险：地面/悬停提示等不经过 `ISInventoryPane` 的界面仍靠兜底扫描；报纸/车钥匙/铭牌/鱼名等 `TimeScaleNameFix` 的改名器尚未迁移到 Provider（仍走它自己的刷新前钩子）；需玩家实机确认首帧不再闪英文。
## 0.3.15（2026-12-12）

- 继续修复地面背包/大背包批量转移的卡顿与幽灵行：批次内不再对每个物品重复构建源/目标容器索引，改为每批只建一次索引并按阈值复用；`AddItem` 返回值校验失败时立即回滚并标记 `uncertain`，不再把“已静默跳过”当作成功。
- 去掉“每个批次都整页重同步”的保守路径：仅在 `force`、背包无法定位、或就地刷新真实失败/零刷新时才完整重同步；地面背包删除物品后用物品数量变化确认，避免幽灵行残留。
- 回归：补齐 `tests/batch_move_index.lua`（大批量建索引一次、阈值以下线性查找、批量移动不丢物品）与 `tests/floor_bag_sync_fix.lua`（地面背包删除、强制重同步、`AddItem` 合并/拒绝）。
- 验证：`tools/verify.sh` 13/13；测试服候选验收 `ACCEPTANCE PASSED`，日志出现 `server tuning active (0.3.15)`，0 Lua Error/checksum。
- 残余风险：首次批次仍需构建一次大容器索引；真实游戏内 FPS 收益需玩家实测，回归测试只能证明 Lua 调用次数与不丢物品。

## 0.3.14 + MyZombieTweaks.jar 1.2.1（2026-12-12）

- 修复从地面背包把物品（如丙烷罐）拖到地上后背包界面不刷新、物品残留为“幽灵物品”，以及反复拖动时地面出现同 ID 重复物品的问题。
  - 根因 1：`dest=floor:x:y:z` 原本整批交给 YAII。物品第一次掉到地面后，客户端界面仍显示在背包里；再次拖动时 YAII 在 `srcHint` 中找不到该 ID，转而用 `findItemNearPlayer` 找到**已在地上**的同一物品，又把 `src` 误设为 `srcHint`（背包），于是对同一个地面物品再次 `transferItem(..., floor)`，同一 ID 被多次 `AddWorldInventoryItem`（日志中同一 `MOVED id=925956768` 出现 4 次）。
  - 根因 2：客户端 `applyRemovedBags` / `requestBagSync` 只在人物物品栏与当前拾取窗口容器**内部**查找背包；当地面背包本身就是当前打开的拾取容器时（背包不会包含自己），或背包未打开只躺在地上时，都找不到背包，服务端下发的定向删除失效。
  - 根因 3：服务端 `findBag` 先深度遍历人物物品栏，一个 4,300 件的大背包即可耗尽 `VISIT_BUDGET=6000`，导致旁边地面背包被判 `unresolved bag ...; forcing resync` 并缓存 5 秒。
  - 根因 4：委托 YAII 的批次若全部被 YAII 跳过（`SKIP same=true` / `not_found`），服务端不发任何增删包且 `force=false`，客户端直接忽略本次 `containerResync`，幽灵物品永不清理。
  - 改动（`TimeScaleInventoryServer.lua`）：
    - 新增 `bag:`/`inv`/`veh:` → `floor:` 的自有掉落路径：只处理**确实位于源容器内**的物品，拒绝已有 `getWorldItem()` 的物品与收藏物品，按 `floor:x:y:z`（限玩家 ±1 格且 `canDropOnFloor`）或玩家脚下格子调用原版 `ISTransferAction:transferItem` 掉落；不再回退到附近物品搜索，从根上杜绝重复掉落。
    - `findBag` 改为两阶段：先查人物物品栏顶层与周围 ±2 格的地面物品/容器（不递归），再分别用独立预算深搜人物嵌套背包与世界容器。
    - 源容器中缺失的请求 ID 作为 `removedBags` 回传（最多 32 个），客户端据此删除幽灵物品；委托 YAII 且无任何增删包时强制 `force=true`。
  - 改动（`TimeScaleInventoryFix.lua`）：背包定位改为：根容器自身 `getContainingItem():getID()` 匹配 → 人物物品栏、人物栏与拾取栏全部背包按钮容器内递归查找 → 玩家周围 ±2 格地面背包（含嵌套）；`applyRemovedBags` 删除后调用 `setDrawDirty(true)`。
- `MyZombieTweaks.jar` 1.2.1：新增 `ContainerID.findObject()` 客户端兜底（服务端行为不变，`pzopt` 未覆盖该类）。
  - 远端玩家背包内物品变化的广播包（本地本就不持有其背包内容）不再刷 `ERROR: sendItemsToContainer: can't find inventory container with id=...`。
  - 本机玩家 `InventoryContainer` 包找不到背包时回退查脚下及 ±2 格地面背包；`WorldObject` 包找不到地面背包时回退查本机物品栏（刚捡起）与包坐标 ±1 格。
- 回归：新增 `tests/floor_bag_sync_fix.lua`（`_G.next = nil`，含 7,000 件人物背包下的地面背包定位、重复拖动不重复掉落、收藏物品不掉落、打开/未打开的地面背包幽灵清理、YAII 空批次强制重同步）；Java 测试新增远端抑制、本机地面背包兜底、未知背包保持原版、捡起背包兜底 4 项，`-Xverify:all` 下默认/50 ms/关闭缓存三档全部通过。
- 残余风险：`floor:` 目标坐标超出玩家 ±1 格或不可放置时回落为玩家脚下格子；YAII 后续若改动 `floor:` 编码格式需复核。服务端与客户端 Lua 必须同为 0.3.14。

## MyZombieTweaks.jar 1.2.0（2026-12-12，Lua MOD 保持 0.3.13）

- 将原 `CarryWeightAgent.jar`（1.1.0）更名升级为 `MyZombieTweaks.jar`（1.2.0，源码迁至 `patches/myzombietweaks-agent/`），保留人物负重 ×12 与主物品栏拾取容量补丁。
- 新增容器树状重量缓存（`ItemContainer.getContentsWeight` / `getCapacityWeight`，18 个容器写钩子 + 3 个 `InventoryItem` 写钩子沿父容器链冒泡失效 + `items.size()` 校验 + `300 ms` TTL 兜底），解决超大背包/嵌套背包在物品栏重绘时每帧全量递归算重导致的掉帧卡顿；单测 4,800 件嵌套树 576 次查询由 49.4 ms 降至 0.57 ms。
- 新增 `InventoryItem.isFavouriteRecipeInput(IsoPlayer)` 缓存（按 `(scriptItem, player)` 缓存 `500 ms`，不修改 `pzopt` 覆盖的 `Item` 类），消除物品栏可见行绘制时的反复 `ScriptManager` 查找。
- 共享发布目录拆分为 `MyZombieTweaks_lua/` 与 `MyZombieTweaks_jar/` 两个目录，同步更新安装脚本、唯一最新 ZIP 结构及文档；Lua MOD 仍为 `0.3.13`，不改变服务端 Lua 校验和。

## 0.3.13（2026-12-10）

- 新增仅客户端补丁 `MZTContainerDropFix.lua` 与回归测试 `tests/container_drop_fix.lua`，修复客户端启用保留绘制 UI 缓存（如 `xD3I/PZ_Optimization` 开启 `uiRetained`/`uiRetainedChildren`/`uiRetainedMods` 且关闭 `uiVerify`）时，拖动物品到背包/容器图标不显示 hint 且松手转移无效的问题。
  - 根因：原版与 CleanUI 仅在 `ISButton:prerender()` 中调用 `updateTooltip()`、在 `ISButton:render()` 中通过 `onmouseover` 写入 `page.mouseOverButton`，而 `ISInventoryPage:dropItemsInContainer(button)` 经由依赖 `self.mouseOverButton` 的 `canPutIn()` 与 `DraggedItems:getDropContainer()` 校验落点；按钮命中缓存重放跳过 Lua 绘制后，悬停提示与落点状态最长滞后至 `uiRetainedMaxMs`（1 秒）。
  - 改动：在容器按钮的 `onMouseMove`/`onMouseMoveOutside` 输入事件中即时同步 `onmouseover`/`onmouseoutfunction` 与 `updateTooltip()`（跳过按钮拖拽重排），在 `dropItemsInContainer(button)` 期间兜底对齐当前落点按钮并隔离对侧陈旧 `mouseOverButton`，同时补齐 CleanUI 锁定窗口在 `ISInventoryPage:onMouseMove` 取消移动时的 `setCapture(false)`，兼容 CleanUI 与原版双模式切换、按钮池复用及 UnifiedCarts 虚拟占位按钮。
  - 残余风险：背包图标本身的悬停背景亮度仍由 `prerender()` 绘制，关闭 `uiVerify` 时视觉高亮仍可能轻微滞后，但图标 hint 提示与拖放转移均即时生效。
- 新增仅客户端补丁 `MZTVehicleFuelChainFix.lua` 与回归测试 `tests/vehicle_fuel_chain_fix.lua`，修复原版 B42.22.2 从车辆抽油【灌满全部】（`ISTakeGasolineFromVehicle`）及向车辆加油【加满全部】（`ISAddGasolineToVehicle`）在油箱抽空/加满或背包满载后仍持续取出并装备后续所有瓶子/油桶的问题。
  - 根因：原版 `ISTakeGasolineFromVehicle:nextItem()` 与 `ISAddGasolineToVehicle:nextItem()` 仅校验下一个容器自身状态，从未检查车辆油箱剩余油量/剩余容量或角色剩余负重；在多人联机下，客户端 `perform()` 触发瞬间 `part:getContainerContentAmount()` 还可能滞后于服务端 `transmitPartModData()` 同步包，导致 `runAgain()` 继续把剩余所有瓶子逐个从背包取出并装备、执行 0 秒空动作。
  - 改动：仅在客户端包装 `new`/`nextItem`/`runAgain`（不改动服务端 `getDuration()`、`update()` 与 `complete()`），沿动作链追踪预计油箱余量并与实时油箱读数、`self.tankTarget` 及角色负重联合判停，一旦油箱抽空/加满或负重已满立即中止链条，不再取出后续容器。
  - 残余风险：若单瓶抽油过程中有另一名玩家同时往同一辆车反向加油，本地链估算会保守以抽空判定提前停下，玩家重新点一次即可继续，不会丢失或误动容器。
- 新增客户端补丁 `MZTBetterLockpickingFix.lua`、服务端同步模块 `MZTBetterLockpickingSync.lua` 与回归测试 `tests/better_lockpicking_fix.lua`，修复工坊模组 `zReBetterLockpickingb42mp`（`3623784989`）在 B42.22.2 多人联机下撬门/撬窗无反应及建筑门窗锁态不同步的问题。
  - 根因：`CrowbarWindow:createBuildingDoor`（`CrowbarWindow.lua:266`）、`CrowbarWindow:createBuildingWindow`（`CrowbarWindow.lua:221`）与 `BobbyPinWindow:createBuildingDoor`（`BobbyPinWindow.lua:286`）仍调用 B42 已移除的 `IsoPlayer:getPlayerMoveDir()`，在人物装备撬棍/螺丝刀并走近目标后触发 `Object tried to call nil`，导致小游戏窗口与撬锁动画根本未启动；同时原模组仅对车门与搭线提供了服务端 `OnClientCommand` 同步，建筑门窗仅在客户端修改本地锁态，联机下服务端仍判定为上锁，且 `BobbyPinWindow:doLock()` 对 `IsoThumpable` 玩家自建门调用不存在的 `setLocked()`。
  - 改动：在 3 处建筑门窗入口改用 B42 原生 `playerObj:faceThisObject(target)` 替代已移除的朝向 API（并保留原有距离、锁态、加固门 sprite 与 `LockpickLevel` 兜底）；包装 `CrowbarWindow:doUnlock` 与 `BobbyPinWindow:doUnlock`/`doLock`/`doBreakLock`，联机时通过 `MZTBetterLockpicking` 客户端命令交由服务端校验 4 格交互距离后同步单门/双开门/车库门及窗户的锁态、破坏状态与耐久；同时补齐 `CrowbarActionAnim:stop`、`BobbyPinActionAnim:stop` 的空引用保护及面板 `close()` 的 `removeFromUIManager()` 清理。
  - 残余风险：若上游 `zReBetterLockpickingb42mp` 后续重写了 `CrowbarWindow` / `BobbyPinWindow` 构造字段或改动 `MODE_*` 常量定义，升级工坊模组时需复核该兼容补丁。

## 0.3.12（2026-12-10）

- 新增客户端汉化 MeatExpansionHuntingCN.lua，补全 Meat Expansion 2.0 狩猎与屠宰菜单、提示框、枪械校验提示及角色狩猎台词中硬编码的英文文本。

## 0.3.11（2026-12-09）

- 修复 0.3.10 客户端联机移动背包物品后每 tick 报错 `Object tried to call nil in onTick`（`TimeScaleInventoryFix.lua`）：Project Zomboid 的 Kahlua 引擎未提供全局 `next()`，导致 `onTick` 判空抛错且无法注销监听。
- 同步修复服务端 `VHSQueueServer.lua` 中同一处 `next(batchSessions)` Kahlua 兼容隐患，统一改为基于 `pairs()` 的 `isEmpty()` 判空。
- 回归测试在模拟 Kahlua 环境（`_G.next = nil`）下补充验证。

## 0.3.10（2026-12-08）

- 联机库存修复先标记可见物品列表为待刷新，合并短时间内的拖拽。数据稳定后分两次 tick 重建人物栏和拾取栏，移除原版及 CleanUI 已经执行过的重复物品列表重建。
- 保留原有背包快照请求、强制重同步以及幽灵物品清理，兼容近邻库存和车辆合成页。
- Lua 5.1 回归覆盖合并连续拖拽、分帧重建、稳定等待上限、迟到背包、重连和隐藏面板，以及定向幽灵物品清理。

## 0.3.9（2026-12-08）

- 修正 0.3.8 换弹动画结束后重复播放 1–2 帧：服务端 `loadFinished` 在 1.4 秒目标上实际会被 tick 推迟到约 1.5 秒，而客户端动作和进度条已按 1.4 秒结束。
- 服务端事件改为提前一个 tick 调度（`targetMs - 100ms`），客户端动画、进度条、动作结束与服务端装填落点对齐。
- 保持 0.3.8 的动画长度计算和原版头顶进度条。

## 0.3.8（2026-12-08）

- 修正换弹动画被截断的根因：`ISReloadWeaponAction` 的服务端 `loadFinished` 使用 1 秒基础时间，而 `Bob_Reload_Handgun_Load` 动画原始长度是 1.5 秒；目标 1.4 秒时服务端事件先结束，客户端动画还在播放。
- 换弹计时改为按每种武器的**原生动画长度**计算速度：`ReloadSpeed = animMs / targetMs`，并把服务端 `loadFinished` 事件改到同一个目标时间，动画、事件和动作结束三者对齐。
- 恢复角色头顶的原版进度条：转换枪设置 `useProgressBar = true`，`maxTime = targetMs`，并跳过会拉伸进度的情绪/疼痛修正。
- 此时目标时间仍为 Reloading 0 级 3 秒、10 级 1 秒，线性过渡；等级越高换弹越快。

## 0.3.7（2026-12-08，诊断版）

- 0.3.6 实测换弹动画没有走完、动作在开始后立刻结束。此版不改变换弹逻辑，只在服务端/客户端记录 `ISReloadWeaponAction.initVars` 的目标时长、基础时间和 `animEvent` 前后弹数，用于判断是 `insertAll` 提前 `forceComplete`、动作时长计算错误，还是客户端动画被打断。
- 诊断日志前缀为 `[MyZombieTweaks:Reload]`；确认原因后发布正式修复版。

## 0.3.6（2026-12-08）

- 换弹改为**一次完整原版动画 + 一次填满**：转换弹匣枪重新使用 `setInsertAllBulletsReload(true)`，不再播放逐发循环；弹药仍在原版 `loadFinished` 中从背包散弹扣除。
- 换弹总时长按 `Reloading` 等级重规划：**0 级 3.0 秒，10 级 1.0 秒，中间线性**（5 级 2.0 秒），并夹在 1–3 秒。通过原版 `ReloadSpeed` 驱动 `m_SpeedScale`，动画速度与动作时长同步。
- 换弹经验继承原版机制并补足到 **每次弹匣换弹 = 3.5 颗子弹的经验值**：原版 `loadFinished` 已给 1 颗的经验，额外补 2.5 颗；低等级按每颗 4 XP，高等级按原版 1/3 概率 1 XP，避免直接写死不同等级的经验。
- 修复近邻库存/车辆合成页（ProximityInventory/CleanUI 的 `proxInv`/`local` 容器）普通物品拖拽后源行不消失：`TimeScaleInventoryFix` 在 `ISInventoryTransferAction.perform` 后按 12 tick 稳定窗口重建拾取页和背包。
- 回归：`COMBAT_TUNING_TEST_OK` 覆盖 1/3 秒目标、3.5 颗 XP 计算、`insertAll=true`、旧标记迁移、耐久不叠加；`INVENTORY_PANE_REFRESH_TEST_OK` 覆盖合成页延迟刷新。

## 0.3.5（2026-12-08）

- 换弹恢复原版**逐发装填**：不再对转换弹匣枪设置 `setInsertAllBulletsReload(true)`，每发由一个原版 `loadFinished` 回调装入，角色头顶 loading 条和换弹动画真实播放。
- 换弹总时长由原版 `ISReloadWeaponAction` 按 `Reloading` 技能计算：`ReloadSpeed = 0.8 + 等级×0.10`（再叠加恐慌/弹药带/驾驶位修正），每发时间 = 枪型基础时间 ÷ `ReloadSpeed`，总时间 = 需要装入的弹数 × 单发时间；技能越高，逐发动画和总时长越快。
- 0.3.4 已经写入 `insertAllBulletsReload=true` 的旧枪会在标记命中时恢复为 `false`，不重复缩放磨损/近战属性。
- 弹药扣除仍由原版 `ISReloadWeaponAction:loadAmmo()` 执行，每装一发从背包/嵌套容器移除一发同口径散弹；不生成弹匣物品。
- 回归：`COMBAT_TUNING_TEST_OK` 断言转换枪 `insertAll=false`、旧标记恢复、耐久不重复缩放、客户端副本一致；其余回归全绿。
- 修复近邻库存/车辆合成页（ProximityInventory/CleanUI 的 `proxInv`/`local` 容器）拖拽后源行不消失：普通物品转移完成后，若当前拾取页是合成容器，按 12 tick 稳定窗口延迟重建背包和拾取页；服务端已移动的物品不再显示为“未 loot”。

## 0.3.4（2026-12-08）

- 修复 0.3.3 对**旧武器**不生效的问题：0.3.2 已在枪械 modData 写入 `MZT_CT_Applied_server` / `MZT_CT_Applied_client`，0.3.3 的 `applyWeapon` 在标记存在时直接返回，导致已存在的枪没有补上 `setInsertAllBulletsReload(true)`，仍然逐发装填。0.3.4 在标记命中时只迁移原版一键填弹标志，不重复缩放磨损/近战属性。
- 新增 `tests/combat_tuning.lua` 回归：带 0.3.2 标记的旧枪得到 `insertAll=true`，耐久不重复缩放，第二次调用幂等。
- 仍走原版 `ISReloadWeaponAction` 与角色头顶 loading 条；不新增自定义换弹动画。
- 本轮不自动部署；需要服务端与客户端同时换 0.3.4。

## 0.3.3（2026-12-08）

- 转换弹匣枪（`MZT_CT_OrigMagazine` 存在）的换弹改为**一次 `loadFinished` 填满**：在 `MZTCombatTuning.applyWeapon` 中设置原版 `HandWeapon:setInsertAllBulletsReload(true)`，让原版 `ISReloadWeaponAction:loadAmmo()` 在同一次回调内递归填完所有可用散弹，不再逐个 `loadFinished` 补一发。
- 修复 `MZTInventoryBatchFix` 的 `sendClientCommand` 包装器：保留原版三参数重载 `sendClientCommand(module, command, args)` 与四参数重载；此前总是转发四参数，导致 `TimeScaleStats.requestParams` 的三参数调用每 10 秒抛 `No implementation found for function: sendClientCommand`。
- 仍只从玩家背包/嵌套容器扣除同口径散装弹药，不生成弹匣物品，不改变原版换弹动画和服务器同步；原本就没有弹匣的转轮/霰弹枪保持原版逐发行为。
- 原值保存在 `MZT_CT_OrigInsertAllBulletsReload`，转换枪只改一次，避免重复应用。
- 回归：`COMBAT_TUNING_TEST_OK`，断言转换枪 `insertAll=true`、原始值保存、客户端副本一致、原生无弹匣枪不被修改；`INVENTORY_BATCH_FIX_TEST_OK` 验证三/四参数重载和两参数批量分片；`luac5.1 -p` 通过。
- 本轮不部署正式服；正式服仍为 0.3.2，测试服待更新。

## 0.3.2（2026-12-08）

- 将 0.3.1 的 YAII 专用命令监听替换为**通用客户端事件事务**：`client/MZTContainerOverlayListener.lua` 监听原版 `Events.OnContainerUpdate` 与 `Events.OnRefreshInventoryWindowContainers`；`begin`/`beforeFloor` 开启事务，`end` 一次性提交；不使用 `OnTick` 轮询，不依赖 YAII 的模块名、命令名或 `args.src` 编码。
- 监听器只对**物品数量变化**的打开容器调用 `ItemPicker.updateOverlaySprite`；空/少于 7 件/7 件以上分别触发原版 `ContainerOverlays` 的空、`fewItems`、`manyItems` 外观，不修改容器内容或转移逻辑。事务内的多个事件合并为一次提交，事务外的 `OnContainerUpdate` 立即处理。
- 监听器同时覆盖当前拾取容器和 `backpacks` 列表中的容器，适配 ProximityInventory 等合并视图；首次观察到容器时刷新一次，之后仅在数量变化时刷新，避免重复发包。
- 移除 0.3.1 的 `server/MZTContainerOverlayFix.lua` 及 `tests/container_overlay_fix.lua`。回归：`luac5.1 -p` 通过；Lua 5.1 桩用例验证事务 begin/end、事务内合并、事务外事件、空/满转换和重复抑制，输出 `CONTAINER_OVERLAY_LISTENER_TEST_OK updates=3`。
- 仅测试服部署验证；正式服仍未部署 0.3.2。

## 0.3.1（2026-12-08）

- 修复 YAII 批量搜刮后货架视觉不刷新：原版 `ContainerOverlays` 在容器空时清除 overlay、少于 7 件切换 `fewItems`、7 件以上使用 `manyItems`，但 YAII 的 MP 批次直接调用 `ISTransferAction:transferItem`，绕过了 `ISInventoryTransferAction:perform` 中的 `ItemPicker.updateOverlaySprite`。
- 该版使用服务端 `YAIITransfer/batch` 监听；0.3.2 已改为不依赖 YAII 的通用客户端监听，并删除对应服务端文件。

## 0.3.0（2026-12-08）

- 战斗/弹药调整：所有枪械在装备时移除 `MagazineType` 门槛，保留原版换弹动作；换弹改为从背包/容器的同口径散装弹药扣除，不再需要弹匣物品。枪内已装弹药保留，旧弹匣物品不再被枪械使用。
- 新增客户端总弹药 HUD：显示当前枪内（含膛内一发）/备弹/总弹药，按 250 ms 刷新，不参与服务端判定。
- 近战武器装备时调整为：最大距离 ×1.35、`MaxHitCount` +2（上限 8）、命中角 `MinAngle` ×0.8、`PushBackMod` ×1.5、`KnockdownMod` ×1.5。
- 武器耐久：枪械 `ConditionLowerChanceOneIn` ×3（磨损率约 1/3），近战 ×4（磨损率 1/4）；`ConditionLowerChanceOneIn` 为 0 的不可损坏武器保持原值。
- SimpleSuppressors 的 `SuppressorDurability` 在运行期强制为 4（No wear）；测试服沙盒文件同步改为 4。
- 所有调整只在测试服验证；正式服仍为 0.2.11，未部署、未重启。
- 回归：Lua 5.1 纯逻辑用例验证枪械/近战倍率、不可损坏武器、命中数上限、总弹药计算和消音器无磨损设置。

## 0.2.12（2026-12-07）

- 修复传奇背包等大容量容器一次性转移大量轻物品时，YAII 把全部 item ID 拼成一个超长字符串；服务端 `ByteBufferReader.getUTF` 以有符号 short 读取长度，超过 32767 字节即抛 `NegativeArraySizeException`，导致转移命令解析失败、客户端显示残留或“无法转移”。
- 客户端新增 `client/MZTInventoryBatchFix.lua` 与 `shared/MZTInventoryBatchSplit.lua`：仅对 `YAIITransfer/batch` 的 `itemIds` 按 24000 字节 / 128 个 ID 分片，逐片发送；不改 YAII 文件、不改物品或容器数据，其他客户端命令原样通过。
- 回归：`luac5.1 -p` 通过；Lua 5.1 分片用例覆盖 3840 个 ID（42239 字节）切成 30 片、顺序与 ID 完整；小批次/空字符串保持原样。
- 测试服验证服务端加载与 `SERVER STARTED`；客户端实际转移待测试服复现确认。

## 0.2.11（2026-12-06）

- 合并 Zombita 车辆装甲的 342 条简体中文翻译。MyZombieTweaks 作为唯一维护的 MOD 提供这些翻译，原版 Zombita 车辆装甲仍由工坊提供。

## 0.2.10（2026-12-06）

- 修复 YAII 联机转移时普通货架残留已被其他玩家取走的物品。服务端核对精确的源容器，将仍残留在客户端的失效物品 ID 发给发起者，客户端仅从对应容器移除这些条目并重绘拾取面板。
- 通过 Lua 5.1 回归用例验证混合批次、拒绝转移、容器定位、重试限频与客户端重绘。Build 42.22.2 测试服已验证补丁注册及服务启动。


## 0.2.9（2026-12-06）

- CarryWeightAgent 1.1.0 将原版角色负重结果乘 12。原版 18 点对应新版 216 点，继续受力量、特质和状态影响。
- 负重补丁现作为 MyZombieTweaks 的内部组件交付，不再作为独立 MOD 或独立包维护。
- 玩家主物品栏拾取容量随新阈值提升，沿用其他容器的原有规则。
- 42.22.2 测试服验证了力量和特质结算、216 拾取边界及 217 超重，本机 Windows 游戏 JVM 验证两个补丁点均加载。

## 0.2.8（2026-12-06）

- 新增 CarryWeightAgent 1.0.0。原版结算力量、特质和状态后，人物负重阈值乘 1.5 并四舍五入，保留原版物品重量和容器容量。
- 42.22.2 测试服角色探针通过。基础值 12 → 18、20 → 30，含特质的 18 → 27，奇数 15 → 23。阈值为 27 时，26 和 27 正常，28 触发超重。重复计算保持同一结果。
- 本机客户端与 MyZombie 正式服已更新。正式服在空服保存并备份后重启，118 个模组和 101 项工坊内容就绪，RCON 正常。Windows 客户端游戏类通过 JVM 加载校验，实际联机界面和重连仍待验证。

## 服务端营养补丁 1.0.2

- 新增 `-Dtsc.calorieScale`，省略时沿用 `-Dtsc.nutritionScale`。MyZombie 设为 `0.15`，即卡路里自然消耗为原版速度的 15%（相对旧的 `0.05` 基线为 3 倍）；碳水、脂肪、蛋白质继续使用 `0.05`。
- 使用正式服的 `Nutrition.class` 验证了六个常量、旧配置的回退行为以及越界保护。此补丁随服务端启动加载，客户端无需更新。

## 0.2.7

- 修复 WaterPipes 水槽自动登记在多人服不生效：`shared/WaterPipesRefresh.lua`
  在共享 Lua 阶段就执行 `Events.OnBuildActionPerform.Add(...)`，但 WaterPipes
  只在客户端 Lua 的 `client/WPObjectHandlers.lua` 里
  `LuaEventManager.AddEvent("OnBuildActionPerform")`；共享阶段该事件仍为
  `nil`，注册直接报错（`attempt to index field 'OnBuildActionPerform'`），
  建造后的自动登记从未安装。
- 客户端改为在 `OnGameStart` 延迟注册（此时 WaterPipes 客户端 Lua 已加载），
  并用 `Remove` + `Add` 保证重复进入游戏不重复挂接。
- 服务端补上多人服家具放置实际经过的 `OnMoveablesActionComplete`：
  WaterPipes 的 `shared/Moveables/ISMoveablesActionPatch.lua` 在服务端也会
  `triggerEvent`，但事件同样只在客户端 Lua 创建；`OnServerStarted` 时补建
  事件并注册 `mode == "place"` 处理器。
- `WPRefresh.refresh` 增加 `GetWPModData()` / `Barrels` / `WPVirtual` 存在性
  检查；服务端直接调用 `WPServer.Commands.BarrelAdd` 后
  `TransmitWPModData()`，客户端继续走 `WPVirtual.BarrelAdd` 客户端命令。
- 验证：`luac5.1 -p` 通过；mock 复现旧版
  `LOAD_ERROR ... OnBuildActionPerform (a nil value)`，新版客户端
  `CLIENT_HANDLERS=1`、服务端 `SERVER_BARRELADD_CALLS=1` /
  `SERVER_TRANSMIT_CALLS=1`，`pickup` 不触发登记。
- 该文件是 shared Lua；部署后旧 0.2.6 客户端会
  `Lua/script checksums do not match`，必须整包替换。尚未打包、部署或重启。

## 0.2.6

- 将原先独立分发的客户端补丁 **ProjectCookMicrowaveFix** 合并进 `MyZombieTweaks`；
  不再单独维护第二个自研 MOD。
- 修复 Project Cook 1.4.15 的微波炉/炉具开关：它改用
  `ISToggleStoveAction`，但原版 `isValid()` 只检查 `getObjectIndex() ~= -1`；
  世界物品或柜台子对象的微波炉可能返回 `-1`，动作随即取消（进度条一闪而过）。
  新包装器仅在对象仍有有效 `getSquare()` 时放行，否则回退原版检查。
- **不覆盖**原版 `ISMicrowaveUI:onClick`：它仍通过服务端
  `setOvenParamsAndToggle` 提交计时器与温度，避免丢失设置。
- 仅客户端 Lua；不改物品数据、配方或服务端存档。
- 验证：`luac5.1 -p` 通过；mock 输出
  `PROJECT_COOK_MICROWAVE_MOCK_OK original_calls=1`。
- 2026-12-06 03:42 CST 已部署正式服并重启；线上版本 0.2.6。

## 0.2.5

- 修复水槽右键「刷新水槽」在部分客户端显示为 `74 (WaterPipes)`：不再把中文
  直接写进 Lua 源码字符串，改用 `ContextMenu_MyZombieTweaks_RefreshSink`
  翻译 key；CN/CH/EN 三语同时补齐。
- 水槽提示文字（没有水槽、已在管网中、已刷新）同样改用
  `IGUI_MyZombieTweaks_*` 翻译 key，避免 Lua 源文件非 ASCII 字符在客户端
  被渲染成字形编号。
- 仅文本/键名变更，不改水槽登记逻辑；服务端与客户端仍须同版本，部署需重启。

## 0.2.4

- 修复背包/容器移入车辆后备箱后内容不刷新：YAII 批量转移的服务端路径现在会
  记录本批次实际移动的 `Container` 物品，并在 `containerResync` 中带上
  `containers` 列表；客户端按物品 ID 找到背包后调用其 `InventoryContainer:requestSync()`，
  再重建玩家/战利品面板。
- 兼容原版 `ISInventoryTransferAction`：包装 `perform()`，移动的是容器物品时
  在下一 tick 和批次稳定后各刷新一次；覆盖 YAII 批量路径之外的普通拖拽/回退路径。
- 只请求容器快照和重绘 UI，不修改物品数据、堆叠或容器内容；服务端与客户端
  仍须同版本，部署需重启。
- 验证：`TimeScaleInventoryFix.lua` 与 `TimeScaleInventoryServer.lua` 均通过
  `luac5.1 -p`；容器客户端 mock 输出 `CONTAINER_SYNC_MOCK_OK`；服务端 YAII
  批次 mock 输出 `INVENTORY_SERVER_MOCK_OK containers=100`。

## 0.2.3

- 修复 CSN Storage Network 对普通物品显示假耐久：Build 42 的
  `InventoryItem` 构造函数默认 `conditionMax = 10`，`Mov_Microwave` 等脚本
  未写 `ConditionMax`，CSN 只要 `conditionMax > 0` 就显示「耐久 10/10」。
  新增 `server/CSNConditionFix.lua` 包装 `CSNInventory.describe()`：仅保留
  `HandWeapon`、`Clothing`、车辆部件（`getMechanicType() > 0`）和
  `SHOW_CONDITION` 标签物品的耐久字段，其余置 0；同时修复 CSN 的耐久排序。
- 不修改物品数据，只影响 CSN 行数据与 UI。
- 新增 `shared/WaterPipesRefresh.lua`：扩展 WaterPipes 水槽 sprite 名单（覆盖
  工业/家庭/悬挂式等 `Mov_*Sink`），扫描柜台等父对象的 `getChildSprites()`
  子贴图，并在水槽右键菜单加入「刷新水槽 (WaterPipes)」；建造动作后也会自动
  尝试登记。用于解决水槽放在台面上时 `GetBarrel()` 只扫 `square:getObjects()`
  导致 `gmd.Barrels` 永远写不进去的问题。
- 服务端 Lua 改动；服务端与客户端仍须同版本，部署需重启。

## 0.2.2

- 修复原版动物拖车右键菜单：Build 42.22.2 的
  `ISVehicleMenu.onRemoveAnimalFromTrailer` 收到选中的 `animal`，却调用
  `ISRemoveAnimalFromTrailer:new(playerObj, vehicle)`，动物参数丢失；
  `complete()` 执行 `vehicle:removeAnimalFromTrailer(nil)`，表现为点击
  「从拖车中移除动物 → 牛」没有任何反应。新增
  `client/AnimalTrailerFix.lua`，按原菜单参数重新构造动作，正确传入动物。
- 动物面板 `ISVehicleAnimalUI` 原本已正确传参，本次只修车辆右键子菜单。
- 纯客户端 Lua；服务端与客户端仍须同版本，部署需重启。
  2026-12-05 22:59 CST 已部署并重启；线上版本 **0.2.2**。

## 0.2.1

- 补齐 SimpleSuppressors 右键菜单缺失的 CN/CH 翻译：
  `ContextMenu_SimpleSuppressors_Menu`、`Attach`、`Remove`、`Replace`、
  `Attaching`、`Removing`。之前只翻了机油相关，拆除项显示为
  `Remove 5.56mm 消音器`。
- 新增 `client/SimpleSuppressorsFix.lua`：SimpleSuppressors 的
  `ISRemoveSuppressor:isValid()` / `start()` 只用
  `getInventory():containsID()` / `getItemById()` 查主背包，枪放在嵌套背包、
  枪背带/背部槽或附近容器时动作会被静默拒绝（点击无反应）。包装器保留
  螺丝刀、消音器部件和口径/启用状态检查，只增加递归背包与附近容器回退，
  并在 `start()` 查不到时保留原物品对象。挂载动作本轮不改，避免未验证的
  物品移动/复制风险。
- 纯客户端 Lua + 翻译改动；服务端与客户端仍须同版本，部署需重启。
  2026-12-05 22:55 CST 已部署并重启；随后被 0.2.2 覆盖。

## 0.2.0

- **更名**：MOD 显示名从 `Time Scale Compensation` 改为 **My Zombie Tweaks**，
  MOD ID 从 `TimeScaleCompensation` 改为 `MyZombieTweaks`；文件夹、`mod.info id`、
  Lua 网络模块名、沙盒命名空间、日志前缀统一更换。旧 ID 不再使用。
- **README 重写**：按「数值缩放、生存常量、车辆电瓶、WaterPipes、汉化与显示修复、
  库存同步、VHS 批量播放、调试日志」分类说明功能、配置、安装和旧 ID 迁移步骤。
- 新增 CH `Sandbox.json`，沙盒选项页补齐繁体中文；CN/EN 沙盒翻译键同步改名。
- `mod.info` 描述改为覆盖全部功能；版本升为 **0.2.0**。
- 启动日志改为 `[MyZombieTweaks:Inventory] YAII batch synchronization active (0.2.0)`；
  其余分组件前缀为 `[MyZombieTweaks:Globals]`、`[MyZombieTweaks:WaterPump]`。
- 修正注释中过时的「饥饿/口渴/疲劳由客户端缩放」说法：当前饥饿/口渴由
  `shared/TimeScaleGlobals.lua` 的五个常量 ÷5 处理，疲劳没有单独缩放。
- 行为逻辑不变；改名本身要求服务端与客户端整包替换，旧目录必须删除。
  2026-12-05 21:32 CST 已部署到正式服并重启，线上版本 **0.2.0**；旧 ID 目录已移入
  `/DATA/Backup/ProjectZomboid/hermes/MyZombieTweaks-rename-20261205T133248Z/`。

## 0.1.41

- 新增 `server/TimeScaleVehicleBattery.lua`：包装 `Vehicles.Update.Battery`，引擎运转时额外追加 2 个原版速率单位；无附件负载时名义总充电为原版 **3 倍**（`0.003/游戏分钟`），附件负载仍会折减原版部分。
- 保留车灯、收音机、暖风、GPS、自驾等原有耗电；不修改打火阈值、电池容量或
  `VehicleUtils.chargeBattery`，避免和 `Build42ConsoleFixes` 的 delta 修正叠加。
- 服务端 Lua 行为变更，客户端必须使用同一版整包；未部署、未重启。

## 0.1.40

- 修复 VHS 批量播放控制台 UI：页码 `< 1/6 >` 独立槽位，不再与箭头重叠；
  页脚增加实底分隔条，四个按钮使用可见背景/边框并保持可点击；控制台窗口
  背景移到 `prerender`，避免遮挡子按钮。
- 修正鼠标滚轮翻页方向，滚轮上下与上一页/下一页一致。
- 服务端消息统一增加 `messageKey`；客户端按玩家语言翻译聊天、诊断弹窗和
  安装/重连/队列错误，解决服务端返回英文 fallback 的问题。
- 修正 EN `ContextMenu` 中误写的 21 个中文值；CH 的 VHS 文案统一从 CN 转
  繁体，检查简体残留。
- 版本号、README、YAII 启动日志统一到 0.1.40。

## 0.1.39

- VHS 分类播放：右键菜单拆成“学习/加成类节目”和“解闷/娱乐类节目”。
- 分类依据录像带媒体行的 `codes`：技能经验或 `RCP=` 配方归为学习；
  只有 `BOR-1` 等状态效果归为解闷；空白、无媒体数据或未知代码显示
  `【其他】`，不进入两个播放队列。
- 新增“VHS 批量播放控制台”：显示录像带及分类标签，提供上一曲、下一曲、
  暂停/继续。暂停按队列方案执行：当前节目播完后暂停，再点继续从下一盘开始。
- 服务端增加 `batchControl` 命令和 `batchState` 同步；单人模式在本地控制，
  联机由服务端控制队列边界，避免客户端状态不一致。
- 版本号、README 和 YAII 启动日志统一到 0.1.39。

## 0.1.38

- 移除电视右侧 `PLAYBACK LIST` 面板（删除 `client/VHSTvPlaylist.lua` 及其翻译键），
  不再扩展原版电视窗口宽度，也不再需要翻页。
- VHS Queue 全部玩家可见文案汉化：安装/重连/主重置/开始/停止/故障提示、
  服务端回执、聊天前缀 `[VHS 批量播放]`，以及诊断窗口的标题、系统状态、
  故障码、链路状态和操作员提示。
- 新增 `IGUI_VHSQueue_*` 翻译键，写入 CN/CH/EN 的 `IG_UI.json`；菜单继续使用
  `ContextMenu_VHSQueue_*`。
- 版本号、README 和 YAII 启动日志统一到 0.1.38。
- 本轮未重启服务器，等待后续 VHS 内核需求一起处理。

## 0.1.37

- 新增 `server/TimeScaleWaterPumpFix.lua`：按发电机油耗相对参考日调整前
  基准值的比例，在服务器启动时缩放 WaterPipes 的水泵过滤器和效率消耗。
  发电机基准 `0.01`，当前 `GeneratorFuelConsumption=0.0016667`，比例为 **1/6**：
  - `PumpFilterUsage`：0.007 → **0.00116667** / 游戏分钟
  - `PumpEfficiencyLoss`：0.0012 → **0.0002** / 游戏分钟
- 只改服务器内存中的 `SandboxVars.Plumbing`，不重写沙盒文件；WaterPipes
  不存在时自动跳过。
- 版本号、README 和 YAII 启动日志统一到 0.1.37。

## 0.1.36

- 修复库存批量移动的丢物品风险：源容器移除后，如果目标容器 `AddItem`
  抛错，立即把物品放回源容器，并记录失败；不再静默 break。
- 修复 `TimeScaleInventoryServer` 对普通 moving object 调用
  `getPartCount()` 造成的 Java 异常刷屏：先检查方法存在再调用。
- VHS 安装条件的中文显示补全：插线板、无线电接收器/发射器、电线、
  电子废料、螺丝刀，以及电气等级、电视格储物、附近台式电脑。
- `VHSQueueServer.stopBatch` 不再在磁带未取回时谎报成功；失败时提示
  使用 MASTER RESET。
- `VHSQueueShared.inventoryItems` 增加深度/循环保护，避免异常嵌套容器
  递归过深。
- `TimeScaleMoveableNameFix` 按原版静态函数签名包装
  `ISMoveableSpriteProps.fromObject`；修正 `TimeScaleLiteratureFix`
  中永远不成立的杂志特殊分支。
- 版本号、README 和 YAII 启动日志统一到 0.1.36。

## 0.1.35-r4

- 修复 VHS 菜单仍英文的根因：PZ `Translator.getTextInternal` 按 key 前缀
  分派（`ContextMenu_`、`IGUI_` 等），无前缀的 `VHSQueue_*` 永远查不到。
  菜单/弹窗 key 改为 `ContextMenu_VHSQueue_*`，播放列表 key 改为
  `IGUI_VHSQueue_*` 并放入 `IG_UI.json`。
- PLAYBACK LIST：面板宽度 190 → 260，修复标题和条目被截断；增加分页
  （`<`/`>` 按钮 + 鼠标滚轮 + 页码），长列表不再超出面板。
- 列表去重改用物品 ID，避免同名录像带被误合并。
- 面板设置 `setWantMouseEvents(true)`，确保翻页按钮和滚轮能收到输入。

## 0.1.35-r2

- 修复 VHS 菜单仍显示英文：PZ 的 `Translator` 只加载固定分类文件名
  （`ContextMenu.json`、`IG_UI.json`、`ItemName.json` 等），自定义的
  `VHSQueue.json` 不会被读取，`getText` 取不到键就回退成英文。
- 翻译键移入 `Translate/CN|CH|EN/ContextMenu.json`；CN 文件已与原有
  SimpleSuppressors 键合并，未覆盖旧翻译。EN 文件也写入中文，兼容
  客户端语言为 English 的情况。
- 电视机 UI 右侧新增 `PLAYBACK LIST` 面板，仅在已安装 VHS 站点的电视上显示：
  未播放录像带在上（下一盘绿色高亮），已播放录像带灰色列在底部。数据来自
  链接存储容器，并用 `playerFinishedVHS` 区分已看/未看；面板随电视窗口宽度
  向右扩展，样式沿用原版深色面板。

## 0.1.35

- 把 VHS Queue 0.9.2 的 Lua 代码并入本 MOD（`shared/VHSQueueShared.lua`、
  `server/VHSQueueServer.lua`、`client/VHSQueue/VHSQueue.lua`），服务端
  `Mods`/`WorkshopItems` 中移除原 `VHSQueue` 和工坊 3781912830。
- VHS Queue 右键菜单改为通过 `VHSQueue_*` 翻译键显示中文（CN/CH 两份
  Translate JSON），不再用 Lua 直接注入中文。菜单项：
  - VHS 批量播放：检查安装条件 / 安装 VHS 批量播放程序
  - VHS 批量播放：开始播放 / 停止播放 / 取回录像带
  - VHS 批量播放：重新连接硬件 / 诊断 / 主重置（重新安装）
- 安装条件弹窗和诊断窗口标题同步中文化。

## 0.1.34

- 回退 VHS Queue 右键菜单汉化：`VHSQueueCN.lua` 已移除，VHS Queue 恢复原版
  英文菜单。该菜单由 Lua 动态注入中文，当前客户端字体无法正确显示这些
  字符，表现为 `VHS y>;n` 一类乱码；在拿到可用的字体/翻译方案前不再注入。
- 其余 TimeScaleCompensation 功能不变。

## 0.1.33

- VHS Queue 中文补丁加固：`VHSQueueCN.lua` 现在同时包装
  `ISContextMenu.addOption` 与 `allocOption`，并在 `OnGameStart` 再安装一次，
  避免 PZ 加载顺序或其他汉化包覆盖导致右键菜单仍显示英文。
- 新增 `VHS Batch: ` / `VHS-BATCH ` 前缀兜底：VHS Queue 后续新增的子项即使
  没有逐条词条，也会显示为“VHS 批量播放：…”。
- 客户端控制台会打印 `[VHSQueueCN] context-menu hook active`，便于确认补丁已加载。

## 0.1.32

- More client-side cost removed:
  - `TimeScaleInventoryFix` no longer rebuilds the inventory panes for ordinary
    drags; it only does so when the server marks a batch uncertain or reports
    items removed from a bag. This removes two full pane rebuilds per drag.
  - `TimeScaleStats` samples the food-healing timer 4 times per second instead
    of every frame and caches the username string.
  - nameplate scan interval 1 s → 10 s.

## 0.1.31

- `TimeScaleInventoryServer.lua`: stop calling `getPartCount()` on arbitrary
  moving objects. A non-vehicle moving object can throw an un-catchable Java
  exception (`KahluaUtil.fail`), aborting the whole drag with
  `unresolved bag`/Lua stack traces. Vehicle part containers are now scanned
  only for `BaseVehicle`; other moving objects are searched as containers.
- This is the 0.1.29/0.1.30 crash path seen at `searchSquare` line 288.

## 0.1.30

- Performance fixes after the PZO overlay showed TimeScaleCompensation at 15%
  of frame time:
  - meal / literature / moveable name scanners no longer run on every
    `OnContainerUpdate` or every minute; they run only when an inventory window
    finishes refreshing, throttled to once per 2 s, with an 800-item budget per
    pass;
  - meal translation results are memoised by original name (bounded cache);
  - `TimeScaleInventoryFix` only calls `container:requestSync()` when the
    server marks the batch uncertain; ordinary moves just redraw locally,
    avoiding a full container resend on every drag;
  - server resolver budget 20000 → 6000 items (spiral order keeps the nearby
    target first), so a drag cannot scan a whole warehouse.

## 0.1.29

- `TimeScaleInventoryServer.lua` resolver coverage:
  - search the player's own square first, then spiral outwards, so a cart at
    the player's feet is found before nearby shelves can exhaust the budget;
  - raise the visit budget to 20000 items;
  - duck-type `getPartCount()`/`getPartByIndex()` instead of relying on
    `instanceof(..., "BaseVehicle")`, covering modded carts and trailers;
  - resolve `veh:<id>:<part>:<index>` destinations ourselves (vehicle part
    containers), instead of depending on YAII's decoder;
  - when our bounded search still misses a `bag:` destination, fall back to
    the YAII handler instead of dropping the batch, so a miss cannot block a
    transfer that YAII can still complete.

## 0.1.28

- `TimeScaleMealNameFix.lua`:
  - translate Oxford-comma names such as
    `Rabbit, Vegetable and Mushroom Roast`;
  - rename already-created meals in place when a container is opened or
    refreshed, so roast names baked into old saves turn Chinese without
    recrafting them.

## 0.1.27

- `TimeScaleInventoryServer.lua` fixes for container resolution:
  - do not call `getInventory()` on ordinary world items; a non-container
    world item threw a Java exception that `pcall` did not catch, aborting the
    whole batch and spamming the console (this blocked dragging onto carts);
  - match vehicle-part / object containers by their containing item id, so
    `bag:<id>` destinations such as carts and trunks resolve even though the
    containing item is not stored inside any inventory;
  - guard nil `getObjects()` / `getMovingObjects()` / `getStaticMovingObjects()`
    and wrap vehicle part lookups.

## 0.1.26

- `TimeScaleInventoryServer.lua` hardening after code review:
  - one bounded resolver replaces the old shallow+deep double scan (radius 12,
    container depth 4, 3000-item visit budget), so a drag no longer walks 289
    squares twice;
  - unresolved bag ids are cached per player for 5 s, and the "unresolved bag"
    log is rate-limited, so a ghost container cannot cause a rescan loop;
  - `src` and `dest` are resolved symmetrically: dragging **out of** a bag that
    lives inside a freezer now works too;
  - two-phase transfer: every item is validated first (`contains`,
    `hasRoomFor`, `isItemAllowed`), then moved, so a failure cannot leave a
    half-applied batch;
  - Java-object identity check replaced with `container:contains(item)`;
  - corpse bags in `getStaticMovingObjects()` are searched as well.
- `TimeScaleInventoryFix.lua` (client): resync now calls
  `container:requestSync()` before rebuilding, so the server actually resends
  the container instead of only redrawing stale local data.

## 0.1.25

- `TimeScaleInventoryServer.lua`: fix drags into bags that live inside placed
  containers (freezer/fridge/cooler) or nested bags. YAII flattens the
  destination to `bag:<id>` and drops the parent chain, so its server decoder
  only looks in the player inventory and the top level of nearby containers;
  anything deeper aborts with `dest=nil` and the client keeps a ghost item.
  The wrapper now deep-searches containers within 12 squares (recursing into
  bags, world items, vehicles and corpses) and performs the move itself when
  YAII cannot reach the bag; if the bag does not exist server-side at all
  (client ghost), the batch is skipped and a container resync is forced.

## 0.1.24

- Add `TimeScaleLiteratureFix.lua` (client): rebuild baked literature names in
  Chinese from the item's `literatureTitle` modData. Magazines
  (`IGUI_MagazineTitle_GameZ_8_1987` -> `僵尸游戏: 八月 1987`), books
  (`IGUI_BookTitle_*` -> `<平装书>: 《...》`) and comics (`IGUI_ComicTitle_*#N`)
  are covered; names that already contain Chinese (localized by the pack, or
  renamed by the player) are left untouched. Scans the player inventory and any
  open loot container, including nested bags. Display only; modData and the
  server are not touched. Uses the same getText keys/format as CatLangFor42 so
  the two never fight over the name.
- Add `TimeScaleMoveableNameFix.lua` (client): Chinese names for moveables.
  Fixes vanilla placeholder tiles whose `CustomName` is the literal
  `CustomName` (`ValuTech CustomName` -> `ValuTech Radio` -> 廉科牌收音机),
  translates radio/TV window titles, and renames picked-up furniture items.
  Uses `Translator.getMoveableDisplayName`, so 昂科/廉科/极科 brand names and all
  other Moveables entries resolve from the game's own translation tables.
  Names containing Chinese are never touched.

## 0.1.23

- Complete the evolved-meal ingredient table. The previous list covered 74
  common words, so any recipe containing an unlisted ingredient (for example
  `Bacon Bits Rabbit and Potato Roast`) was left fully English because the
  matcher aborts the whole name on the first unknown word. The table now maps
  every `EvolvedRecipeName` shipped with Build 42 scripts (117 entries,
  extracted from `media/scripts` and translated through the official CN
  `ItemName.json`).
- Match compound ingredient phrases greedily by longest word, with a space
  boundary. `Bacon Bits Rabbit and Potato Roast` now renders as
  `烤培根碎兔肉和土豆` even though the name has no `and` between `Bacon Bits`
  and `Rabbit`; `Chocolate-Covered Coffee Bean` is no longer split into
  `Chocolate` + `Coffee`.
- Unknown names still fall through unchanged, and no recipe, nutrition, item or
  networking data is modified.
- Encode every non-ASCII character in Lua string literals as decimal UTF-8
  byte escapes (`\228\189\166`). On the Windows client the Chinese literal was
  mis-decoded at load time, so keys renamed by `TimeScaleNameFix` turned into
  junk such as `f - Qf` after pickup while vanilla Chinese names displayed
  correctly. Escaped bytes reach the runtime unchanged; comments stay ASCII.
- Add `GarmentHoleRed.lua` (client): the clothing inspector's "- Hole" line is
  drawn in red instead of the near-white bad-highlight colour, so a damaged
  body part is visible at a glance. Display only.
- Add CN translations for the SimpleSuppressors vehicle-oil series: context
  menu (`机油: x / y`, `补充机油`, `把机油排到地上`, filter install/remove),
  fluid and item names, tooltip, and the oil-service notifications. The
  Workshop translation pack covers these keys only in newer builds, so a
  slightly older client copy fell back to English; shipping the keys in this
  MOD keeps the menu Chinese regardless of pack version.

## 0.1.22

- Translate vehicle-key names. Vanilla `BaseVehicle.keyNamerVehicle` stores
  `"Vehicle Key - <model>"` at creation with the server's language, so
  dedicated-server keys keep the English model name. `TimeScaleNameFix.lua`
  now carries a generated 143-entry EN→CN `IGUI_VehicleName*` map, matches
  `^Vehicle Key - (.+)$` on `Base.CarKey`, and rewrites the display name to
  `车钥匙 - <中文车型>` in inventory panes and the player-inventory scan.
- Fix licorice items whose custom name is the plain English `Licorice`:
  `Base.LicoriceRed` → 红甘草糖, `Base.LicoriceBlack` → 黑甘草糖, and add a
  `Base.Licorice` CN ItemName fallback.
- Includes the 0.1.21 YAII drag/resync fix and the 0.1.19/0.1.20 entries.

## 0.1.21

- Fix the "drag does nothing / inventory does not refresh" recurrence when two
  players loot the same container. YAII's server batch handler skips stale item
  IDs (`not_found`) or sees them already in the destination (`src == dest`), so
  it sends no remove/add packets; the old code only sent `containerResync` when
  packets were captured, leaving every open loot pane stale.
- Always send `containerResync` after a YAII batch, including stack merges and
  moved=0/skipped batches, and send it to nearby players (within 15 tiles) as
  well as the actor. Each client gets its own `playerId` so its inventory and
  loot panes rebuild.
- Add `removedBags` to the resync payload: for each source bag container, the
  server sends its containing bag item ID plus the moved item IDs. The client
  finds that bag (player inventory or open loot container, nested up to depth 3)
  and deletes the moved IDs locally before refreshing. This clears the ghost
  item that `GameServer.sendRemoveItemFromContainer` never sends for bag
  containers with no parent/world object (vehicle coolers, nested bags).
- Client Lua changed: `TimeScaleInventoryFix.lua` now performs the local bag
  cleanup; both sides must update to 0.1.21.

## 0.1.20

- Translate the runtime newspaper names built by
  `ItemCodeOnCreate.onCreateOldNewspaper` (`Base.Newspaper`). The method calls
  `IGUI_Newspaper_Name` with the server's language and stores the result as a
  custom item name, so a normal CN `ItemName.json` entry cannot replace it.
  `TimeScaleNameFix.lua` now maps the 25 baked English newspaper titles
  (`Knox Knews`, `Wall Street Insider`, ...) back to their CN
  `IGUI_NewspaperTitle_*` text, wraps `onCreateOldNewspaper`, and rewrites
  existing items when an inventory pane refreshes. Only the display name is
  changed; `collectibleKey` is left untouched so reading still works.
- Add CN `ItemName.json` entries for the 15 visible armor items of
  ConstelarMotorhome (front/rear/cab/living-area grilles and plates), which the
  installed translation packs did not cover.
- Includes the 0.1.19 MakeFabricRoll recipe-name entries.

## 0.1.19

- Add Simplified Chinese recipe names for the MakeFabricRoll mod (Workshop
  3507621137). Its recipe script names are English sentences such as
  `Make Cotton Fabric Roll from Cotton clothes`, which the crafting queue and
  progress bar show verbatim because the translation packs do not cover them.
  Add all four CN `Recipes.json` entries: cotton clothes, sheet, whole roll from
  20 sheets, and denim clothes. No item, recipe, Lua or network changes.

## 0.1.18

- Fix the Brass Nameplate display name. `Base.BrassNameplate`
  (`BrassNameplate` in vanilla weapon scripts) uses
  `ItemCodeOnCreate.onCreateIDCard`, which builds a custom name such as
  `Brass Nameplate: Elliott Outerbridge` and stores it on the item. A normal
  `Translate/CN/ItemName.json` entry cannot replace that serialized name.
- Add a guarded wrapper around `ItemCodeOnCreate.onCreateIDCard` for newly
  created nameplates, plus a throttled client inventory scan for nameplates that
  already exist. Both only rewrite the `Brass Nameplate:` prefix to
  `黄铜铭牌：`; the generated survivor name is left unchanged. No item data,
  weapon stats, recipes, nutrition or networking changes.
- Add `Base.BrassNameplate` to the CN `ItemName.json` as a fallback for
  nameplates created without the custom OnCreate name.

## 0.1.17

- Add `common/media/lua/shared/TimeScaleMealNameFix.lua`: translates the
  ingredient-combination names generated by Project Cook / vanilla evolved
  cooking, such as `Rabbit and Vegetable Roast`, `Fish and Vegetable Roast`,
  `Potato and Game Roast` and `Lemon Rabbit and Vegetable`. It wraps
  `ISAddItemInRecipe.checkName` after Project Cook's own naming pass and maps
  ingredient words plus recipe suffixes to Chinese. No recipe, nutrition, item
  data or networking changes.
- Base remains the user-authored 0.1.11 code plus the 0.1.12–0.1.16 layers;
  no server or client deployment.

## 0.1.16

- Add `common/media/lua/shared/TimeScaleNameFix.lua`: translates the names the
  game creates at runtime, not names read from Translate/CN. Vanilla fishing
  builds "Big Channel Catfish - 26cm" with the server language and stores it as
  a custom name; foraging builds "Acorn (Wild)" the same way. The file wraps
  `Fish.createFish` and `forageSystem.doWildFoodSpawn` and writes Chinese names
  at creation. It covers 80 vanilla/HydeCo Underground fish types, including
  albino, pink and golden variants, plus common wild foods.
- Add Chinese `ItemName` entries for those fish, the Hold honey meat items and
  OCP food boxes; add `UI_foraging_WildFood` and `IGUI_Fish_*` labels.
- Base remains the user-authored 0.1.11 code plus the 0.1.12–0.1.15 layers;
  no server or client deployment.

## 0.1.15

- Add `common/media/lua/client/WhatItDoesCN.lua`, a client-only translation of
  the What It Does panel (Workshop 3823732502, mod ID `WhatItDoes`). That mod
  hardcodes its English lines in `WID_Info.lua` and `WID_Tags.lua`; this file
  wraps `WID.linesFor` and translates the returned display lines: weapon and
  protection stats, item uses/tags, food/mood, storage, crafting-station and
  placement facts. It changes no recipe, item, container, network or server
  logic.
- Base remains the user-authored 0.1.11 code plus the 0.1.12–0.1.14 layers;
  no server or client deployment.

## 0.1.14

- Add Simplified Chinese item-name coverage for every Tailor's Bench clothing
  item (the mod's 1,150 `Base.TM_*` entries), generated against the vanilla
  Chinese item names and Tailor's Bench's Summer/Winter lining, waterproof,
  reinforced, lightened and high-collar variants. Add the mod's 61 recipe
  names, 12 tooltips and 12 crafting-UI strings.
- Base remains the user-authored 0.1.11 code plus the 0.1.12/0.1.13 layers;
  no server or client deployment.

## 0.1.13

- Add Simplified Chinese `ItemName.json` and `Tooltip.json` entries for the
  Unified Carts item types that the existing UnifiedCarts-CN pack does not
  cover: `AcetyleneCylinder`, the horse travois harness and the horse/dog
  travois load containers.
- Base remains the user-authored 0.1.11 code plus the 0.1.12 VHS Queue layer;
  no server or client deployment.

## 0.1.12

- Add `common/media/lua/client/VHSQueueCN.lua`, a client-only Simplified
  Chinese layer for the VHS Queue mod. VHS Queue hardcodes English strings in
  its Lua, so a normal Translate/CN JSON pack cannot cover it. The file
  translates its world-context-menu labels and ISModalDialog title/body text
  with exact-string and line-prefix dictionaries; it does not alter VHS Queue
  data, items, networking or server logic.
- Base code is the user-authored 0.1.11 version; no server or client deployment.

## 0.1.11

- User-authored final version: shared-phase YAII handler interception,
  grouped remove/add packet forwarding, and player-id container resync.

## 0.1.10

- Add server-side diagnostics to `TimeScaleInventoryServer`: load marker, raw
  `src`/`dest`, decode result, resolved containers, resync counts, and pcall
  error text. Deepen `findBagItem` to search nested containers up to depth 3.
  This version is for diagnosing why the 0.1.9 resync did not change the UI;
  no behavior change beyond the recursive bag lookup.

## 0.1.9

- Replace the 0.1.8 fixed-delay client refresh with an **event-driven container
  resync**. The server watches `YAIITransfer/batch`, waits one tick for YAII's
  own handler to finish, resolves the source/destination containers, and calls
  the plural engine APIs `sendRemoveItemsFromContainer` /
  `sendAddItemsToContainer` for both directions. It then sends one
  `TimeScaleCompensation/containerResync` command; the client rebuilds its
  inventory pages once.
- This is the unified single-function route: no per-item whitelist, no polling,
  and it handles any stackable type (meds, powders, logs, tires, food, etc.).
- Remove the old `sendClientCommand` wrapper and 1/2/3.5s timers.

## 0.1.8

- Add `common/media/lua/client/TimeScaleInventoryFix.lua`: watches
  `YAIITransfer/batch` and rebuilds the inventory/loot pages after the MP
  Remove/Add packets have had time to arrive (1s, 2s, 3.5s). This is a client
  safety net for YAII stack-merge ghosts; it does nothing when no batch is
  pending and does not touch item data.

## 0.1.7

- Merge the separate `TimeScaleGlobals` server-only mod into this mod.
  `common/media/lua/shared/TimeScaleGlobals.lua` now divides the five
  `ZomboidGlobals` hunger/thirst constants by 5 before
  `ZomboidGlobals.Load()` copies them into Java. The file runs in the shared
  load phase; server-side stats remain authoritative in multiplayer.
- Remove the dead server `adjustStats` code. `OnPlayerUpdate` is client-only,
  so it never ran on the server; the constant layer is the actual server-side
  scaling. `needs` logging stays for monitoring.
- One local mod remains: `TimeScaleCompensation 0.1.7`. Clients no longer need
  the separate `TimeScaleGlobals` folder.

## 0.1.6

- Move hunger, thirst and fatigue scaling to the **server** side. In multiplayer
  `IsoGameCharacter.updateStats_Awake()` only runs on the server
  (`GameServer.server` branch); the client-side copy was overwritten by the next
  `SyncPlayerStats` packet, so hunger/thirst still advanced at the full
  fast-forward rate. `TimeScaleFire.lua` now scales the positive delta of all
  three stats in `OnPlayerUpdate`, after the vanilla update.
- The client keeps only the Food Healing timer scaling. Client-side
  hunger/thirst/fatigue scaling was removed to avoid double scaling.
- Server debug line now includes `hunger=`, `thirst=`, `fatigue=` along with
  nutrition values.

## 0.1.5

- Adjust server-side nutrition from `Events.OnPlayerUpdate` instead of
  `Events.OnTick`. `Nutrition.update()` runs inside `IsoPlayer.update()` shortly
  before `OnPlayerUpdate`; the old `OnTick` handler ran before that update, so
  the game immediately subtracted the full un-scaled delta again. This is why
  calories still fell ~4.5/min. No client code change from 0.1.4.
- Food rot: the server's `Food.getFoodRotSpeed()` case 5 constant is patched
  from 0.4 to 0.0666667 in `projectzomboid.jar` (server-only, backup kept as
  `.bak-foodrot-*`). `FoodRotSpeed=5` was already the slowest sandbox value but
  still 6x too fast for a 30-minute day; this makes it match the 180-minute
  reference. Clients do not need a different jar for this part.

## 0.1.4

- Slow the vanilla **Food Healing** timer (`BodyDamage:getHealthFromFoodTimer`)
  on the client by the same reference-day factor. Modern Status displays this
  as "Food Healing" / “食疗”; vanilla drains it by
  `1.0 * GameTime.getMultiplier()` per update, so on a 4.8x server the buff
  vanished about 4.8x too fast. Only the negative delta is scaled; eating food
  that refills the timer is not reduced.
- This is the timer shown by Modern Status; the four nutrition values
  (calories/carbs/lipids/protein) were already handled in 0.1.3.
- Client debug line now includes `foodHealing=`.

## 0.1.3

- Scale **calories, carbohydrates and lipids** on the server in addition to
  protein. `Nutrition.update` decreases all four only on the server, so calories
  were still draining at the full accelerated rate even though hunger was
  slowed. The negative delta of each field is now multiplied by the same
  reference-day factor; eating and admin edits are not reduced.
- Send the server-computed `factor` to the client in `setParams`; the client
  uses that exact value instead of recomputing it from its own
  `GameTime.getMultiplier()`. This keeps client-side hunger/thirst/fatigue and
  server-side nutrition on the same ratio.
- Escape literal `%` as `%%` in the Chinese and English sandbox translations;
  the unescaped `%` caused `UnknownFormatConversionException` warnings in
  `console.txt`.
- Debug log now includes calories, carbs and lipids alongside protein.

## 0.1.2

- Fix server-to-client parameter delivery in the shipped package: use
  `sendServerCommand`, not `sendClientCommand`. The 0.1.1 zip shipped the old
  server Lua, so its checksum did not match the running server and clients were
  kicked with `Lua/script checksums do not match`.
- Client code is unchanged from 0.1.1; replace the whole mod folder with 0.1.2
  so the checksum matches the server.

## 0.1.1

- Fix client parameter reception: server-to-client commands are handled by
  `Events.OnServerCommand`, not `Events.OnClientCommand`. Before this fix the
  client kept requesting parameters and never applied hunger compensation.
- Versioned release package: `TimeScaleCompensation-0.1.1.zip` (superseded by
  0.1.2 because its server Lua was stale).

## 0.1.0

- Initial test build.
- Reference-day compensation: `factor = actualDay / (referenceDay * timeMultiplier)`,
  capped at 1.0; default reference 180 minutes (3 real hours = human 24 hours).
- Client scales positive hunger/thirst/fatigue changes.
- Server scales campfire/BBQ/fireplace fuel and server-authoritative protein
  decrease.
- Server-owned sandbox parameters sent to clients; changing parameters does not
  require replacing the client mod.
