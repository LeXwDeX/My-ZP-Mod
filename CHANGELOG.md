# Changelog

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
