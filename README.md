# My Zombie Tweaks

`MyZombieTweaks` 是 MyZombie 僵尸毁灭工程（Project Zomboid Build 42）服务端的自用综合调整 MOD。

它把原来分散在 `TimeScaleCompensation` 里的数值调整、汉化补丁、运行时名称修复、库存同步修复、VHS 批量播放和调试日志收在同一个包里。**0.2.0 起正式更名为 My Zombie Tweaks，MOD ID 从 `TimeScaleCompensation` 改为 `MyZombieTweaks`。**

> 这是本地 MOD，不上 Steam Workshop。服务端和所有客户端必须使用**同一版本整包**；服务端 Lua 改动后旧客户端会因 `Lua/script checksums do not match` 被踢。

## 发布与安装

项目只维护 MyZombieTweaks。Windows 客户端从共享目录的安装入口更新当前正式版，无需安装独立 ZombitaArmorCN。共享目录拆分为 `MyZombieTweaks_lua/`（Lua MOD）与 `MyZombieTweaks_jar/`（Java 补丁 `MyZombieTweaks.jar`），并始终只保留 1 个最新正式 ZIP。

## 功能总览

| 分类 | 功能 | 主要位置 |
| --- | --- | --- |
| 数值缩放 | 参考日比例：火源燃料、食物治疗计时器；专用服营养补丁 | `server/TimeScaleFire.lua`、`client/TimeScaleStats.lua`、`patches/nutrition-scale/` |
| 数值微调 | 饥饿/口渴基础增量 ÷5；车辆电瓶 3 倍充电；WaterPipes 水泵消耗按发电机比例缩放 | `shared/TimeScaleGlobals.lua`、`server/TimeScaleVehicleBattery.lua`、`server/TimeScaleWaterPumpFix.lua` |
| Java 补丁 | `MyZombieTweaks.jar`（原 `CarryWeightAgent` 升级更名，不是 MOD）：玩家负重阈值 ×12 与拾取容量放宽、容器树状重量缓存（写时冒泡标脏 + 300ms TTL 兜底）、物品栏配方收藏星标缓存 | `patches/myzombietweaks-agent/`，随共享 `MyZombieTweaks_jar/` 交付 |
| 战斗/弹药 | 枪械免弹匣、有限散弹池、总弹药 HUD；近战范围/群攻/硬直增强；枪械磨损 ×3、近战 ×4；消音器无磨损 | `shared/MZTCombatTuning.lua`、`client/MZTCombatTuningClient.lua`、`client/MZTAmmoHUD.lua`、`server/MZTCombatTuningServer.lua` |
| 汉化补丁 | 物品/配方/流体/UI/右键菜单、What It Does、Zombita 车辆装甲、Project Cook 熟食、杂志书籍、鱼/采集物/报纸、可移动物件 | `shared/Translate/*`、`client/WhatItDoesCN.lua`、`shared/TimeScale*Fix.lua` |
| UI 修复 | 服装面板破洞红色、补丁黄色；库存拖拽后刷新；容器移入后备箱后背包内容刷新；动物拖车右键移除；消音器拆除位置兼容；CSN 普通物品假耐久隐藏；WaterPipes 水槽右键刷新；Project Cook 微波炉/炉具开关兼容 | `client/GarmentHoleRed.lua`、`client/TimeScaleInventoryFix.lua`、`client/AnimalTrailerFix.lua`、`client/SimpleSuppressorsFix.lua`、`server/CSNConditionFix.lua`、`shared/WaterPipesRefresh.lua`、`client/ProjectCookMicrowaveFix.lua` |
| 库存修复 | YAII 批量移动丢包/幽灵物品的服务端补偿与客户端重同步；大批量 item ID 自动分片，避免超过协议 UTF 长度 | `shared/TimeScaleInventoryServer.lua`、`client/TimeScaleInventoryFix.lua`、`client/MZTInventoryBatchFix.lua`、`shared/MZTInventoryBatchSplit.lua` |
| 货架视觉 | 通用监听打开的拾取容器，物品数量变化后刷新原版 `ContainerOverlays` 外观 | `client/MZTContainerOverlayListener.lua` |
| VHS | VHS 批量播放站点安装、分类队列、控制台、诊断、重置 | `client/VHSQueue/*`、`server/VHSQueueServer.lua`、`shared/VHSQueueShared.lua` |
| 调试 | 沙盒 `DebugLog`，每 60 秒输出状态；分组件日志前缀 | 全 MOD |

## 1. 参考日数值缩放

服务器把「参考日长」当作人类的一天。默认参考日是 **180 分钟**（现实 3 小时）；如果实际游戏日更短，按比例放慢相关消耗。

当前正式服配套值是 30 分钟一天、参考日 180 分钟，因此自动比例为 **1/6**：

```text
factor = min(1, (MinutesPerDay / (ReferenceDayMinutes × Multiplier)) × GlobalScalePercent / 100)
```

受影响的内容：

- **火源燃料**：营火、BBQ、壁炉每游戏分钟消耗的燃料按 factor 缩放；factor 为 0 时不消耗。
- **食物治疗计时器**（`Food Healing`）：客户端本地计时器的负增量按 factor 缩放；吃新食物重新填满计时器时不会被削减。

不受影响的内容：

- 饥饿/口渴/疲劳的数值同步机制、进食/饮水恢复、战斗与伤害。
- 火源点燃条件、燃料上限、火焰等级变化。
- 营养的正向增加和食物提供的卡路里/营养值。

服务端启动时替换 `SCampfireSystem:lowerFuelAmount()`，食物治疗计时器在客户端按 250 ms 采样。

专用服上的自然营养消耗由 `patches/nutrition-scale/` 中的 Java agent 控制。MyZombie 的卡路里消耗为原版的 15%，碳水、脂肪、蛋白质为原版的 5%。

## 2. 生存常量微调

`shared/TimeScaleGlobals.lua` 在 Lua 共享加载阶段、`ZomboidGlobals.Load()` 之前，把以下五个基础增量常量除以 **5**：

- `HungerIncrease`
- `HungerIncreaseWhenExercise`
- `HungerIncreaseWhileAsleep`
- `ThirstIncrease`
- `ThirstSleepingIncrease`

这是一次性的表修改，不是每帧修正，也没有逐玩家扫描。它和参考日 factor 是两套独立参数：饥饿/口渴固定按 1/5 基础速率，火源按参考日比例。

**疲劳：本 MOD 没有单独缩放 `FatigueIncrease` 常量**；调试日志会记录疲劳值，方便后续调参。

## 3. 车辆电瓶充电

`server/TimeScaleVehicleBattery.lua` 在 `Build42ConsoleFixes` 之后包装 `Vehicles.Update.Battery`：

- 引擎运转时，在原版充电速率之外额外追加 **2 个原版速率单位**；
- 无附件负载时名义总充电为原版的 **3 倍**（`0.003 / 游戏分钟`）；
- 车灯、收音机、暖风、GPS、自驾等原有耗电逻辑不变；
- 附件负载对原版部分的折减仍然生效，额外单位不会被折减；
- 不修改打火阈值、电池容量、`VehicleUtils.chargeBattery`，避免和已有 delta 修正叠加。

## 4. WaterPipes 水泵消耗

`server/TimeScaleWaterPumpFix.lua` 在服务器启动时读取 `SandboxVars.Plumbing`，按发电机油耗相对基准 `0.01` 的比例缩放两项：

| 项 | 原值 | 当前 1/6 比例 |
| --- | ---: | ---: |
| `PumpFilterUsage` | 0.007 | **0.00116667** / 游戏分钟 |
| `PumpEfficiencyLoss` | 0.0012 | **0.0002** / 游戏分钟 |

WaterPipes / `SandboxVars.Plumbing` 不存在时自动跳过。只改服务器内存中的值，不重写沙盒文件。

## 4.5 战斗与弹药调整

`shared/MZTCombatTuning.lua` 在客户端和服务端各自应用一次；物品 `modData` 分别记录 `client`/`server` 标记和原始值，避免联机同步后重复叠乘。

### 枪械

- 装备枪械时移除 `MagazineType` 门槛，枪械仍走原版换弹动作，但只从玩家背包/嵌套容器里的**同口径散装子弹**扣除，不再创建或消耗弹匣物品。
- 转换弹匣枪使用原版 `setInsertAllBulletsReload(true)`：一次完整 `loadFinished` 填满弹匣，保留原版换弹动画和角色头顶的原版 loading 进度条；转轮、霰弹枪等原生无弹匣枪保持原版行为。
- 换弹总时长由 `Reloading` 等级决定：**0 级 3.0 秒、5 级 2.0 秒、10 级 1.0 秒**，中间线性并夹在 1–3 秒。计时按每类武器的原生动画长度换算 `ReloadSpeed`（手枪/步枪 load 动画 1.5s，霰弹枪 0.7s，转轮 0.767s，栓动 1.767s，双管 2.133s），服务端 `loadFinished` 与动画、进度条使用同一个目标时间，避免动画被提前截断。
- 每次弹匣换弹给 **3.5 颗子弹的 Reloading XP**：原版 `loadFinished` 已给 1 颗，额外补 2.5 颗；低等级每颗 4 XP，高等级按原版 1/3 概率 1 XP。
- `getCurrentAmmoCount()` 的已装弹药保留；旧弹匣物品本身不会自动转换，仍可手动卸成散弹。自动转换需要额外物品操作，未纳入本版，避免丢物品。
- 客户端 HUD `client/MZTAmmoHUD.lua` 显示“枪内 / 备弹 / 总弹药”，数值为 `loaded + chamber + loose`，只显示当前手持枪械，按 250 ms 刷新。

### 近战

装备近战 `HandWeapon` 时按原始值应用：

| 属性 | 倍率/增量 |
| --- | ---: |
| `MaxRange` | ×1.35 |
| `MaxHitCount` | +2，上限 8 |
| `MinAngle` | ×0.8（更宽的命中角） |
| `PushBackMod` | ×1.5 |
| `KnockdownMod` | ×1.5 |

### 耐久

- 枪械 `ConditionLowerChanceOneIn` ×3，即磨损率约为原版 1/3。
- 近战武器 `ConditionLowerChanceOneIn` ×4，即磨损率约为原版 1/4。
- 原值为 0 的不可损坏武器保持 0。
- SimpleSuppressors 的 `SuppressorDurability` 在运行期设为 **4（No wear）**；测试服沙盒文件也同步为 4。

### 已知取舍

- `MagazineType` 被移除后，枪械不再接受弹匣，AttachmentsUI 的弹匣相关面板对该枪不再有意义；现有弹匣物品需要手动卸弹或作为遗留物处理。
- 近战增强作用于所有近战 `HandWeapon`，包括部分工具类武器；如果以后需要只作用于带 `Weapon` 标签的物品，可在 `MZTCombatTuning` 增加过滤。
- 这些是测试服候选值，正式服仍保持 0.2.11，确认后再部署。

## 5. 汉化与运行时显示修复

服务端生成、存档里已经写死的英文名，客户端翻译包改不到；以下文件在**创建或显示时**重建中文名，只改显示，不改物品 ID、属性、配方或存档数据。

| 文件 | 作用 |
| --- | --- |
| `shared/Translate/CN/ItemName.json` | 1286 个物品名（含本体与已启用模组） |
| `shared/Translate/CN/IG_UI.json` | 424 个通用 UI 文案 |
| `shared/Translate/CN/Recipes.json` | 66 个配方名 |
| `shared/Translate/CN/ContextMenu.json` | 34 个右键菜单项（含 SimpleSuppressors） |
| `shared/Translate/CN/Tooltip.json` | 21 个提示 |
| `shared/Translate/CN/Fluids.json` | 液体容器名 |
| `shared/Translate/CN/UI.json` | 采集「野生」标签 |
| `shared/Translate/CN/Sandbox.json` | 沙盒选项及 Zombita 车辆装甲选项 |
| `client/WhatItDoesCN.lua` | What It Does（Workshop 3823732502）面板简体中文 |
| `shared/TimeScaleMealNameFix.lua` | Project Cook / 原版 Evolved Recipe 熟食名（117 个配方词条） |
| `client/TimeScaleLiteratureFix.lua` | 杂志/书籍/漫画名（用 `literatureTitle` modData 重建） |
| `client/TimeScaleMoveableNameFix.lua` | 可移动物件名；修复 `ValuTech CustomName` 占位符 |
| `shared/TimeScaleNameFix.lua` | 鱼名、采集物（如橡果）、旧报纸名、黄铜铭牌、车钥匙、甘草糖（创建时改名 + `MZTL10n` 显示端 Provider `name-fix`） |
| `client/VHSQueue/*` + `Translate/*` | VHS 菜单、控制台、诊断、服务端消息（CN/CH/EN） |

CH 覆盖自定义 UI 与沙盒页；EN 作为兜底，不含中文值。CN 是主语言。

## 6. 库存同步修复（YAII）

B42 服务端在源容器是「没有父物体的背包」（车辆后备箱冷藏箱、嵌套包）时会丢弃 `RemoveInventoryItemFromContainer` 包，客户端留下幽灵物品，后续拖拽使用过期 ID，表现为 YAII 返回 `not_found` 或 `src == dest`。

本 MOD 的处理：

- 服务端在 YAII 处理器外层做批量拦截，按 16 个一组发送；分组失败时退回逐件发送。
- 服务端找不到目标背包时，在有限半径/深度/访问预算内做一次性回退解析，并短期缓存未解析背包，避免重复全图扫描。
- 客户端收到 `containerResync` 后，从对应背包删除已移动的物品 ID，刷新背包页和容器页；需要时请求服务器完整重同步。
- 0.2.4 起，服务端把本批次实际移动的 `Container` 物品 ID 一并下发；客户端调用该背包 `InventoryContainer:requestSync()`，解决「背包放进后备箱后，打开背包内容不刷新，必须丢到地上再捡起」的嵌套容器缓存问题。
- 0.2.4 同时包装原版 `ISInventoryTransferAction.perform()`，覆盖 YAII 批量路径之外的普通拖拽；只对容器物品触发，下一 tick 和批次稳定后各刷新一次。
- 日志限流，避免玩家反复拖拽刷屏。

### 6.1 货架视觉刷新

B42 原版货架外观由 `zombie.iso.ContainerOverlays` 控制：容器空时清除 overlay，少于 7 件使用 `fewItems`，7 件及以上使用 `manyItems`。原版 `ISInventoryTransferAction:perform()` 会在转移后调用 `ItemPicker.updateOverlaySprite()`；YAII 的 MP 批次直接走 `ISTransferAction:transferItem()`，绕过这条调用，所以物品已被拿走但货架外观仍是旧的。

`client/MZTContainerOverlayListener.lua` 不依赖 YAII 的命令名或模块名，使用原版客户端事件组成一次性事务：

- `Events.OnRefreshInventoryWindowContainers` 的 `begin` / `beforeFloor` 开启事务，`end` 一次性提交；
- 事务期间 `Events.OnContainerUpdate` 只登记当前打开的拾取页，不立即发包；
- 事务外的 `OnContainerUpdate` 直接做一次合并刷新；
- 同时检查 `inventoryPane.inventory` 和 `backpacks` 列表，兼容 ProximityInventory 等合并视图；
- 只对物品数量发生变化的容器调用 `ItemPicker.updateOverlaySprite`，首次观察刷新一次，之后抑制重复刷新；不使用 `OnTick` 轮询。

它不修改容器内容、转移逻辑或其他 MOD；如果以后某个转移 MOD 更新了容器但打开页面的容器对象没有更新，仍需要单独适配。监听器是客户端文件，所有客户端必须使用同一版本包。

## 7. VHS 批量播放

VHS 部分基于 VHS Queue 0.9.2 的 Lua 代码并入本 MOD，服务端不再单独加载工坊 `VHSQueue` / `3781912830`。

### 安装站点

对 **Premium Technologies 电视**右键安装，需要：

- 玩家电气等级 ≥ 1；
- 电视同一格有储物容器；
- 三格内有台式电脑；
- 消耗品各 1 件：电源条、无线电接收器、无线电发射器、电线、电子废料；
- 螺丝刀 1 把（可重复使用，不消耗）。

### 播放

- 右键菜单分「学习/加成类」和「解闷/娱乐类」两个队列；分类依据录像带媒体行的 `codes`：技能经验或 `RCP=` 配方归学习，只有 `BOR-1` 等状态效果归解闷，无法识别的归「其他」，不进入队列。
- 「VHS 批量播放控制台」显示队列与分类标签，支持上一曲、下一曲、暂停/继续。
- 暂停语义：当前节目播完后暂停，再点继续从下一盘开始。
- 联机由服务端控制队列边界和会话，只有发起者能停止/控制；单人模式本地执行。
- 支持重新连接硬件、诊断窗口和 MASTER RESET（恢复电视出厂状态）。

## 8. 调试日志

沙盒选项 `DebugLog` 打开后，每 60 秒输出一行状态：

- 客户端：`factor`、日长、时间倍率、饥饿/口渴/疲劳、食物治疗计时器；
- 服务端：每名在线玩家的饥饿/口渴/疲劳与四项营养；
- 火源：点燃数量与总燃料；
- 库存：限流的批量同步诊断。

日志前缀：

```text
[MyZombieTweaks]              # 参数、火源、营养、客户端状态
[MyZombieTweaks:Globals]      # 饥饿/口渴常量
[MyZombieTweaks:Inventory]    # YAII 库存同步
[MyZombieTweaks:WaterPump]    # WaterPipes 水泵
[VHSQueue]                    # VHS 诊断
```

## 配置

沙盒选项页：`My Zombie 综合调整`（EN: `My Zombie Tweaks`）。

| 选项 | 范围 | 默认 | 说明 |
| --- | --- | --- | --- |
| `ReferenceDayMinutes` | 15–1440 | 180 | 代表人类 24 小时的日长；180 = 游戏内一天相当于现实 3 小时 |
| `GlobalScalePercent` | 0–200 | 100 | 在自动比例上再乘的百分比；100 = 使用自动比例，50 = 再慢一半，0 = 不消耗 |
| `DebugLog` | 布尔 | false | 每 60 秒输出状态；正常游玩关闭 |

当前正式服使用 `ReferenceDayMinutes=180`、`GlobalScalePercent=100`、`DebugLog=true`，实际一天 30 分钟，自动比例为 1/6。最终 factor 上限为 1.0（原版速度），不会加速到比原版更快。

## 安装与部署

### 客户端

1. 解压后确认路径为 `Zomboid\mods\MyZombieTweaks\common\mod.info`。
2. 在游戏 Mods 列表启用 **My Zombie Tweaks**。
3. 版本必须与服务端一致；服务端 Lua 改动后客户端必须整包替换。
4. **升级或改名迁移时，先删除旧的 `Zomboid\mods\TimeScaleCompensation` 文件夹**，避免两个 ID 同时加载、重复注册钩子。

### 服务端

两个位置都要放：

```text
/DATA/AppData/ProjectZomboid/data/mods/MyZombieTweaks
/DATA/AppData/ProjectZomboid/steam/Zomboid/mods/MyZombieTweaks
```

在 `MyZombie.ini` 的 `Mods=` 中加入 `MyZombieTweaks`；这是本地 MOD，不写入 `WorkshopItems`。文件属主保持 `999:982`。部署后需要重启服务端才会加载新 ID。

### 从 TimeScaleCompensation 迁移

1. 客户端删除 `Zomboid\mods\TimeScaleCompensation`，安装 `MyZombieTweaks`。
2. 服务端把两处 `TimeScaleCompensation` 目录改名为 `MyZombieTweaks`，或移走旧目录后放入新目录。
3. `MyZombie.ini` 的 `Mods=` 把 `TimeScaleCompensation` 改为 `MyZombieTweaks`，位置保持在原处。
4. 沙盒命名空间从 `SandboxVars.TimeScaleCompensation` 变为 `SandboxVars.MyZombieTweaks`；启动前把旧值（`ReferenceDayMinutes`、`GlobalScalePercent`、`DebugLog`）写入新块，或在游戏内重新设置。
5. 旧目录不能留在 mods 扫描路径里，否则同功能会重复加载。
6. 存档和 `players.db` 不引用该 MOD ID；VHS 的 modData 键是 `vhsQueue*`，不随 MOD ID 变化。

## 版本与兼容

- 当前正式服版本：**0.2.12**（MOD ID `MyZombieTweaks`，显示名 `My Zombie Tweaks`）；以正式服两处 `common/mod.info` 与当前 `MyZombie.ini` 为最终基准。
- 仓库源码：**0.2.12**，与正式服同版。正式服于 2026-12-06 23:58 CST 部署 0.2.11，当前 118 个 Mods / 101 项 WorkshopItems；0.2.7 WaterPipes 水槽登记、0.2.8/0.2.9 负重 Java agent、0.2.10 普通货架残留物品修正、0.2.11 Zombita 车辆装甲 342 条 CN 汉化、0.2.12 YAII 大批量转移分片均已包含。
- 目标游戏版本：Build 42（`versionMin=42.0`），当前正式服 42.23.0（revision bda9fe80f6，2026-12-19 核对）。
- 服务端与客户端必须同版本；服务端 Lua 改动会导致旧客户端校验失败。
- `0.1.x` 为原名 `TimeScaleCompensation` 的历史版本；历史 CHANGELOG 保留旧名。
- 本仓库的 `patches/nutrition-scale` 是独立 Java agent，**不是**本 MOD 的一部分。它与本 MOD 都会改营养消耗，**不要同时启用**，否则会双重缩放。

## 代码结构

```text
mods/MyZombieTweaks/
  common/mod.info
  common/media/sandbox-options.txt
  common/media/lua/
    client/
      TimeScaleStats.lua              # 客户端参数接收 + 食物治疗计时器
      TimeScaleInventoryFix.lua       # 背包/容器重同步
      TimeScaleLiteratureFix.lua      # 杂志/书籍/漫画名
      TimeScaleMoveableNameFix.lua    # 可移动物件名
      GarmentHoleRed.lua              # 服装面板破洞/补丁颜色
      AnimalTrailerFix.lua            # 原版动物拖车右键移除修复
      SimpleSuppressorsFix.lua        # 消音器拆除位置兼容
      ProjectCookMicrowaveFix.lua     # Project Cook 微波炉/炉具开关兼容
      WhatItDoesCN.lua                # What It Does 面板中文
      VHSQueue/                       # VHS 客户端：菜单、控制台、播放
    server/
      TimeScaleFire.lua               # 参数、火源燃料、服务端营养
      TimeScaleVehicleBattery.lua     # 车辆电瓶充电
      TimeScaleWaterPumpFix.lua       # WaterPipes 水泵
      VHSQueueServer.lua              # VHS 服务端会话与安装
      CSNConditionFix.lua             # CSN 普通物品假耐久隐藏
    shared/
      TimeScaleGlobals.lua            # 饥饿/口渴基础常量 ÷5
      TimeScaleInventoryServer.lua    # YAII 批量拦截与回退解析
      WaterPipesRefresh.lua           # 水槽 sprite 兼容 + 右键刷新
      TimeScaleMealNameFix.lua        # Project Cook 熟食名
      TimeScaleNameFix.lua            # 鱼/采集物/报纸名
      VHSQueueShared.lua              # VHS 共享常量与分类
      Translate/{CN,CH,EN}/*.json     # 翻译表
```

内部 Lua 文件名保留历史 `TimeScale*` 前缀，避免无谓改名改变加载顺序；MOD ID、显示名、网络模块和沙盒命名空间已统一为 `MyZombieTweaks`。

## 开发与验收

改 MOD 前先读 [AGENTS.md](AGENTS.md)。交付前至少执行：

```bash
find mods/MyZombieTweaks -name '*.lua' -exec luac5.1 -p {} \;
find mods/MyZombieTweaks -name '*.json' -exec python3 -m json.tool {} /dev/null \;
git diff --check
```

交付物必须包含版本号、CHANGELOG、客户端整包 zip（根目录为 `MyZombieTweaks/`）、SHA-256、部署位置和是否重启。详细流程见 `AGENTS.md` 第 5、7 节。

## 相关文档

- [AGENTS.md](AGENTS.md)：MOD 开发、汉化、CODE_REVIEW、FIX 和交付规范
- [CHANGELOG.md](CHANGELOG.md)：逐版本变更
- `~/projects/ZombieProject/AGENTS.md` 与 `skills/project-zomboid-ops/SKILL.md`：服务端运维与发布 Runbook
- `patches/nutrition-scale/README.md`：独立营养缩放 Java agent（未部署，注意不要与本 MOD 叠加）

## 说明

- 本 MOD 为 MyZombie 服务器自用，不发布到 Steam Workshop。
- VHS 部分基于 VHS Queue 0.9.2 改造；What It Does 汉化通过包装其返回文本实现，不修改工坊 MOD 文件。
- 所有汉化只改显示文本；物品 ID、配方 ID、容器类型和存档数据保持不变。
