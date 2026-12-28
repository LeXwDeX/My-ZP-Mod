# My-ZP-Mod MOD 开发规范（AGENTS.md）

本文件适用于 `My-ZP-Mod` 仓库内所有 MOD、补丁、汉化、客户端包和版本交付工作。

## 工作入口与权限

新会话先判断 Agent 所在机器：Windows 主机读取 `[Environment]::MachineName`（失败用 `$env:COMPUTERNAME`），只有完整匹配 `LEX-GAMING🐱` 才是维护主机；无法识别按客户端。Pi Hermes（Linux，本机或 SSH 进入）是**发布执行**角色，不得按 Windows 客户端处理。SSH 目标主机名用于识别服务器。

- 开发在游戏服务端的**唯一开发仓** `/DATA/Coding/My-ZP-Mod`（SSH 目标 `lex@<服务端地址>`：家庭取值 `lex@192.168.50.200`，公司（Pi 经 NAT）取值 `lex@10.0.1.200`；开发机 Dev-110 已停用，不再使用）：`git pull` → 改代码 → 版本/`CHANGELOG` → `bash tools/verify.sh` 初检 → **`code-review` skill 强制门禁**（Standards / Spec 两轴；固定点=改动前 commit，spec=本次需求；修复 hard findings 并复验）→ 再跑 `verify.sh` 至 `VERIFY_OK` → commit/push → `bash tools/package.sh` 出 ZIP。版本/CHANGELOG 必须在 review 前补齐；未过 review 不得出包、不得发布。
- **发布执行（Pi Hermes、维护主机）**：经 SSH 在服务端开发仓执行上述构建/审查/commit/push；运行测试服、正式服部署/验收/回滚。正式服 0 人时按 §7.7 自动发布；>0 人时只准备 `发布候选/`，不碰 live 三处。源码改动只在服务端开发仓，开发与部署同在一台机器，不再来回传输。
- 只维护一个自定义 MOD，ID 为 MyZombieTweaks。功能补丁和汉化归在这里；工坊原模组仍由 Steam 提供。
- 根共享目录是 Windows 的 `\\nas2\Public\僵尸毁灭工程共享`。外部 Agent 或普通客户端进共享目录后只读根 AGENTS.md 和模组发布 AGENTS.md，按「客户机同步内容」清单同步当前唯一最新版 Lua MOD（`MyZombieTweaks_lua`）、Java 补丁（`MyZombieTweaks_jar/MyZombieTweaks.jar`）、`default.txt` 及已安装 `PZ_Optimization` 客户端的 `pzopt\options.ini`（核对 Steam 启动参数参考），无需访问仓库、SSH 或测试服。
- 测试服 `/DATA/AppData/ProjectZomboid_test` **永远从正式服整站重建**：不做增量同步、不保留旧改动。全自动脚本 `server/scripts/rebuild-test.sh` 负责停旧→归档→复制基线→生成测试配置→按 manifest 重写 vmArgs→起服→验收→停服→删除测试根；候选 ZIP 解到临时目录后以 `--mod-dir` 注入。任何经 SSH 到达服务端的 Agent（含维护主机、Pi）可自主重建、部署候选、修改测试服自己的 ini / SandboxVars、启停与调试，无需用户授权、不要求正式服 0 人，只读正式服；用完必须 `docker compose down` 并清成空壳（见共享根 AGENTS.md 第 5 节）。正式服按 §7.7 执行。
- 开始开发、打包或部署前核对仓库上游、本机和服务端版本。用户当轮授权和环境写入权限仍适用；§7.7 的 `AUTO_RELEASE` 是正式服 0 人时的正常出口，发布执行角色（Pi Hermes）与维护主机均可直接执行，无需询问；有玩家时走询问策略（见共享根 AGENTS.md）。

---

## 0. 十条铁律

1. **先分析，后动手。** 不猜 API、不猜字段、不猜翻译 key、不猜加载顺序。
2. **一个物品一个名字。** 同一 ID 的物品名、液体容器名、Moveables 名、配方显示名必须统一；不同 ID 不强行合并。
3. **显示与数据分离。** 翻译只改显示，不改物品 ID、属性、配方和存档数据。
4. **中文必须走 JSON 翻译。** 不把中文直接写进 Lua 字符串；PZ 客户端会按字节渲染成乱码。
5. **自定义翻译 key 必须带类别前缀。** `ContextMenu_`、`IGUI_` 等；无前缀 key 会被 `Translator` 静默忽略。
6. **改完必须 CODE_REVIEW。** 没有真实命令输出和 CODE_REVIEW 段，不得说“完成”或发客户端包。
7. **交付必须版本化。** 版本号、CHANGELOG、zip、SHA-256、部署位置、是否重启，一个都不能少。
8. **不擅自重启。** 测试服可自主启停。正式服部署须经 §7.7 的 `AUTO_RELEASE` 流程（正式服 0 人时，发布执行角色与维护主机均可）或用户当轮明确授权，且无人在线，先保存、备份再重启。有玩家在线时不得重启。
9. **客户端和服务端同版本。** 服务端 Lua 改动后旧客户端会 `Lua/script checksums do not match`；客户端必须整包替换。
10. **没有回读不算完成。** 文件存在、命令返回、日志行、截图、SHA 都是证据；任何文件写入/同步后必须回读目标并核对内容、版本或哈希，不能拿“应该可以”代替验证。

> UI 任务额外受 **4.2.1 UI 尺寸预演** 约束：先算父窗口/字体/行高/页脚/最长文本，再做界面；不能先摆上去再靠截图补。

---

## 1. 分析

### 1.1 先判断“这是不是同一个东西”

看到“一会叫 A，一会叫 B”时，先不要改翻译。按顺序判断：

1. 是不是**同一个物品 ID** 的不同显示字段？
   - 物品名：`ItemName.json` → `Base.<ItemID>`
   - 液体容器类型名：`Fluids.json` → `Fluid_Container_<ContainerName>`
   - 世界对象名：`Moveables.json` → moveable key
   - 配方显示名：`Recipes.json` → recipe key
2. 是不是**两个不同物品 ID** 恰好中文名相似？
   - 例：`Base.BlacksmithAnvil`（铁砧，40kg，锻造站用）和 `Base.BenchAnvil`（台砧，20kg，台式小砧）是两件东西，不能合并。
   - 例：`Base.BucketWood`（小木桶，容量 10）和 `Base.BucketLargeWood`（大木桶，容量 20）是两个 ID。
3. 是不是**共享容器类型**被多个物品使用？
   - 例：`ContainerName = Bucket` 被 6 个物品共用（木桶、金属桶、雕刻木桶等），不能为了一个物品把它全局改成“木桶（小）”。

**禁止用中文名判断身份。** 中文名可能重复、可能来自不同 mod；一律用 `Base.*` ID、`ContainerName`、moveable key 说话。

### 1.2 查全链路，不要只看截图那一个文件

对每个显示名，追完这四层：

```text
物品/配方定义（scripts）
  → 翻译文件（ItemName / Fluids / Moveables / Recipes / ContextMenu / IG_UI）
  → UI 代码（Lua 的 getText / item:getName / getContainerName）
  → 实际客户端显示
```

至少记录：

- 物品 ID / 容器类型 / moveable key
- 翻译 key 和所在 JSON 文件、行号
- UI 在哪个界面调用它
- 当前语言（CN/CH/EN）和实际生效值

### 1.3 查加载顺序和覆盖关系

PZ 翻译按 Mods 顺序加载，**后加载覆盖先加载**。分析时必须：

1. 读当前 `MyZombie.ini` 的 `Mods` 和 `WorkshopItems`，确认哪些汉化包真的启用。
2. 不要假设某个汉化包生效；`MinidoracatLangFor42` 这类已下载但未启用的包不参与最终显示。
3. 对同一个 key，列出所有提供它的 mod，按加载顺序算出最终值。
4. 注意 base 游戏 CN 文件也是一层来源，不能被忽略。
5. 自定义 JSON 文件名可能根本不会被加载；`Translator` 只认固定分类文件（`ItemName.json`、`Fluids.json`、`Moveables.json`、`ContextMenu.json`、`IG_UI.json`、`Recipes.json` 等）。

### 1.4 全量排查同类，禁止只修一个点

用户指出一个名字问题时，必须做一次同类扫描：

- 所有带 `FluidContainer` 的物品，列出 `item → ContainerName`。
- 所有 `ContainerName` 的使用次数；共享类型单独标记。
- 所有翻译成同一中文名的不同 ID；列出碰撞组。
- 所有 `Moveables` 名和对应物品名的差异。
- 所有自定义 UI key 的前缀和所在文件。
- 所有语言（CN/CH/EN）是否都有 key。

只修截图里那一个，等于没修；同类问题会在下一个物品上再次出现。

### 1.5 复现、证据和影响面

- 能复现的先复现：截图、客户端 `console.txt`、服务端日志、RCON 输出、命令输出。
- 记录文件路径和行号；不要用“我印象里”当证据。
- 不能复现时，明确写出假设、验证方法和需要用户配合的步骤。
- 影响面至少覆盖：客户端/服务端、单机/联机、旧存档、其他 MOD、CN/CH/EN、共享类型、旧客户端兼容。
- 分析完成前不写代码；分析结论要能回答“为什么会出现两个名字”。

### 1.6 方案

动手前给出至少两个方案（推荐 + 备选），每个写清：

- 具体改哪些文件/key
- 对玩家显示的影响
- 是否需要改物品脚本/重启/换客户端
- 风险、回滚方式
- 不能验证的部分

用户确认后执行；用户已经明确说“改”时，按最小范围直接执行，但仍要先完成上述分析。

---

## 2. 原则

### 2.1 单一事实来源（SSOT）

同一个物品 ID 只能有一个正式中文名。以下字段必须对齐：

- `ItemName.json` 的物品名
- `Fluids.json` 的 `Fluid_Container_*`（如果该物品是液体容器）
- `Moveables.json` 的世界对象名（如果该物品可放置/可拾取）
- `Recipes.json` 的产出/材料显示名（如果配方引用它）

如果字段语义确实不同（例如“瓶装啤酒”是物品，“啤酒瓶”是容器类型），可以不同；但必须在分析里说明**为什么不同**，不能靠感觉。

### 2.2 用 ID 做逻辑，用翻译做显示

- 代码判断用 `Base.*`、tag、`ContainerName`、moveable key。
- 不要用中文名做 `if` 判断、去重键或匹配条件。
- 翻译只影响显示；改翻译不能改变物品行为。

### 2.3 合并而不是覆盖

- 修改现有翻译文件时，先读原文件，保留已有 key；只增改目标 key。
- 不要用整个新文件覆盖掉其他功能的翻译（例如 SimpleSuppressors 的 9 个键）。
- 合并后对比 key 数量，确认没有丢失。

### 2.4 共享类型不私有化

`ContainerName` 是**类型**，不是单个物品的私有字段。

- 一个类型被多个物品使用时，不能把它改成某个具体物品名。
- 如果某个物品必须有自己的容器名，做法是：改该物品脚本的 `ContainerName` 为新的唯一 token，再新增 `Fluid_Container_<token>` 翻译。这会改物品脚本，必须评估存档/重启/客户端影响。

### 2.5 最小改动，可回滚

- 一次只做一个可验证的变更；不顺手重构、不批量改无关文件。
- 凡改变交付给客户端的文件，包括纯翻译修订，均提升 mod.info 的 modversion。正式 ZIP 与该版本一致，变更记录写入 CHANGELOG。`先修 bug`、`版本先放下` 不豁免版本门禁；除非用户当轮明确说“不发布”，否则必须完成版本与 CHANGELOG 才算交付。
- 非发布的演练/测试构建不得产出与正式版本同名的 ZIP：包名必须带 `-sim` 或 `-draft` 后缀（`tools/package.sh --label sim`），且不得写入 NAS、`模组发布/发布包/` 或任何服务端目录。
- `STAGING_ONLY` 的候选是真实待发布版本，可写入 `模组发布/发布候选/`，但**不得**替换 live `MyZombieTweaks_lua`、`MyZombieTweaks_jar` 或 `发布包/`；只有正式服验收通过后才允许晋升 live。
- 共享区始终只维护**最新 1 个正式版本**（`模组发布/MyZombieTweaks_lua`、`模组发布/MyZombieTweaks_jar/MyZombieTweaks.jar` 与唯一同版 `模组发布/发布包/MyZombieTweaks-<版本>.zip`，发布新版本时当场清理旧版 ZIP）；Git 保存完整历史用于整版回滚。

### 2.6 兼容优先

- 不破坏旧存档：不改物品 ID、不改配方 ID、不删 key。
- 不破坏旧客户端：服务端 Lua 改动后必须整包替换客户端；翻译改动也要给新包。
- 不破坏其他 MOD：不覆盖别人的 key；不与已启用汉化包抢同一 key，除非分析确认最终值和影响。

### 2.7 证据驱动

- 每个结论都有文件/行号/命令输出/截图。
- 每个“已修复”都有可复现的验证步骤。
- 不能验证的，明确列为残余风险，不假装通过。

### 2.8 重启是高风险操作

- 涉及正式服的停服、保存或配置变更，先按共享根 AGENTS.md 核对权限、现场配置和在线人数。
- **0 人 `AUTO_RELEASE`（§7.7）** 是正常出口：确认 0 人 → `save` → 备份 → 重启 → 验证，发布执行角色（Pi Hermes）与维护主机均可直接执行。0 人时只改 MOD 清单、仅因工坊更新而重启，同样无需询问（共享根 AGENTS.md 第 5 节）；有玩家时一律走询问策略，不得自行重启。
- 用户明确说“不要重启”时，只同步文件，不重启，并明确报告“未重启”；该指令优先于自动发布。
- 其他情况只有用户说“重启and更新”才进入重启流程：确认 0 人 → `save` → 备份 → 重启 → 验证日志/RCON。

---

## 3. 汉化：怎么办、怎么理解

**用词先查 [TRANSLATION_GLOSSARY.md](./TRANSLATION_GLOSSARY.md)（翻译词典，统一叫法的唯一来源）**：写任何中文前先查；没有的词按游戏自带中文定，再补进词典。“不要用”的写法由 `tools/verify_checks.py` 的 `glossary` 检查拦截。

### 3.1 PZ 翻译文件的结构

翻译文件在：

```text
common/media/lua/shared/Translate/<CN|CH|EN>/<Category>.json
```

`<Category>` 是固定分类文件名，常见的有：

| 文件 | 用途 | key 形态 |
|---|---|---|
| `ItemName.json` | 物品名 | `Base.<ItemID>` |
| `Fluids.json` | 液体名/容器类型名 | `Fluid_Name_*`、`Fluid_Container_*` |
| `Moveables.json` | 世界对象/家具名 | moveable key，如 `Distillery_Barrel` |
| `Recipes.json` | 配方名 | recipe key |
| `ContextMenu.json` | 右键菜单/弹窗 | 必须以 `ContextMenu_` 开头 |
| `IG_UI.json` | 通用 UI | 必须以 `IGUI_` 开头 |

**关键点：**

- `ItemName.json` 的 key 是 `Base.<ItemID>`，不要写成 `ItemName_Base.X`。
- `Fluid_Container_*` 的 key 由 `ContainerName` 去掉空格得到：`Large Bucket` → `Fluid_Container_LargeBucket`。
- `ContextMenu.json` / `IG_UI.json` 里的自定义 key 必须带对应前缀；`Translator.getTextInternal` 按前缀分派，无前缀 key 会被静默忽略，界面上就显示英文或原 key。
- 自定义文件名（例如 `VHSQueue.json`）不会被加载；必须放进上述固定分类文件。

### 3.2 为什么中文不能直接写进 Lua

PZ 客户端把 Lua 字符串按字节渲染，字体/渲染路径不保证 UTF-8 中文；直接写 `"开始播放"` 会显示成 `VHS y>;n` 这类乱码。

正确做法：

```lua
local text = getText("ContextMenu_VHSQueue_Start")
```

翻译值放在 UTF-8 JSON 里，由 `getText` 读取。不要在 Lua 里硬编码中文，也不要用 `string.char` 拼字节绕过。

原因是游戏的 Lua 编译器只保留每个字符的低字节（“狩猎灰熊”变成“p”）。白名单（`tools/cjk-literal-allowlist.txt`）里的对照表必须写成 `\ddd` 转义的 UTF-8 字节，`verify.sh` 会检查，并用游戏引擎跑 `MeatExpansionHuntingCN.lua`、`WhatItDoesCN.lua` 的测试（`tests/kahlua/CnTextsKahlua.java`；新增对照表时把它的测试加进 `verify.sh` 那一行）。

### 3.3 同一个物品出现多个名字时怎么理解

按字段拆开看：

- **物品名**：背包、地上、配方结果、右键菜单里的物品名。
- **液体容器名**：装水/倒水界面里的容器类型标签（`Fluid_Container_*`），不是“里面有没有水”。
- **世界对象名**：放置后的家具/物件名（`Moveables.json`）。
- **配方名**：制作菜单里的配方显示名（`Recipes.json`）。

“木桶（大）”和“大木桶”如果分别来自 `ItemName` 和 `Fluid_Container`，它们指同一个桶；正确做法是统一成一个名字，而不是解释成两个东西。

“铁砧”和“台砧”如果来自 `Base.BlacksmithAnvil` 和 `Base.BenchAnvil`，它们是两个不同 ID；正确做法是保留差异，并在名字上明确区分，不能合并。

### 3.4 命名碰撞怎么处理

多个 ID 被翻译成同一个中文名时：

1. 列出碰撞组：ID、英文名、当前中文名、用途。
2. 选一个能区分的命名方案，例如：
   - `Base.BucketWood` → 木桶（小）
   - `Base.BucketLargeWood` → 木桶（大）
   - `Base.BlacksmithAnvil` → 铁砧
   - `Base.BenchAnvil` → 台砧
3. **只改显示名，不改 ID。**
4. 同步检查该 ID 的 `Fluid_Container`、`Moveables`、`Recipes` 显示名。
5. 检查 CN/CH/EN 是否都需要更新；至少保证当前客户端语言完整。

### 3.5 共享容器类型怎么处理

先统计 `ContainerName` 被多少物品使用：

- 只被 1 个物品使用：可以安全地把 `Fluid_Container_<name>` 改成该物品的名字。
- 被多个物品使用：不能改全局类型名；要么接受通用名（如“水桶”），要么给目标物品新建唯一 `ContainerName`（需要改物品脚本，评估重启/存档/客户端）。

例：

- `Large Bucket` 只被 `BucketLargeWood` 使用 → 可以把 `Fluid_Container_LargeBucket` 统一成“木桶（大）”。
- `Bucket` 被 6 个物品共用 → 不能改成“木桶（小）”，否则金属桶也会被叫成木桶。

### 3.6 翻译加载顺序和覆盖

- 按 `MyZombie.ini` 的 `Mods` 顺序加载；后加载覆盖先加载。
- base CN 是最底层；之后按 `Mods` 顺序，MyZombieTweaks 和汉化包谁在后谁覆盖。不要假设 MyZombieTweaks 一定最后。
- 不要假设“我改了 MyZombieTweaks 就一定生效”；如果后面的汉化包也定义了同一个 key，最终值可能不是 MyZombieTweaks 的。
- 用脚本按 Mods 顺序合并所有 `Translate/CN/*.json`，打印目标 key 的最终值和来源文件；不要靠肉眼猜。
- 修改后至少验证：JSON 合法、key 存在、最终值正确、客户端实际显示正确（截图）。

### 3.7 汉化验收清单

- [ ] 用词符合翻译词典；新定的叫法已补进词典。
- [ ] 目标 key 在正确的分类文件里（不是自定义文件名）。
- [ ] 自定义 UI key 带 `ContextMenu_` / `IGUI_` 前缀。
- [ ] `ItemName`、`Fluid_Container`、`Moveables`、`Recipes` 中同一 ID 的显示名一致（或已说明合理差异）。
- [ ] 目标语言文件都有 key（至少 CN/CH；MyZombieTweaks 自定义 UI 要 CN/CH/EN 三份）；没有缺失或多余。
- [ ] JSON 合法；原有 key 没丢；key 数量对比有记录。
- [ ] 按 Mods 顺序合并后，最终生效值正确。
- [ ] 客户端截图确认；不是只看服务端文件。
- [ ] 服务端生成的聊天/弹窗消息带 `messageKey`，客户端按当前语言翻译；不能把服务端英文 fallback 直接显示给中文玩家。
- [ ] EN 文件没有中文值；CH 文件是繁体（不要混入简体字）。
- [ ] 没有把中文写进 Lua 字符串。


### 3.8 运行时汉化层（MZTL10n）

`Translate/*.json` 够不到的名字（创建时就写死进 `InventoryItem.name` 的杂志/书、拾取后的家具、成品餐、鱼、报纸等）统一走运行时汉化层，不再各写一份“扫描 + 节流 + 缓存”：

- 核心 `shared/MZTL10n.lua`：缓存（按 Provider 分表、有上限、失败也缓存）、已含中文跳过、`pcall` 隔离、条目预算、统计 `MZTL10n.report()`、预载。
- 写入点（jar 1.2.4+，仅联机客户端）：`InventoryItem.setName/load` 写入英文名时由 Java 立即换成中文；没见过的（类型, 英文名）排队，`MZTL10nHook` 在 `OnTick` 用 Provider 解一次并通过 `MZTNative.remember` 交还。Provider 仍是唯一的翻译逻辑。没有该 jar 时只靠下面的作用点。
- 作用点 `client/MZTL10nHook.lua`：在 `ISInventoryPane:refreshContainer` **之前**改名（首帧即中文）；`OnGameStart` 预载与扫描；`"end"` 事件兜底扫描（有 `MZTNative` 时 30 秒一次，否则 2 秒）并 `setDrawDirty`。
- 新增一个 MOD / 补丁 / 原生内容的汉化 = 写一个 Provider，不碰核心：
  ```lua
  require "MZTL10n"
  MZTL10n.register({
      id = "example", source = "mod:Example",   -- vanilla | mod:<id> | patch:<name>
      priority = 50, cacheLimit = 2000,
      enabled = MZTL10n.active,                  -- 注册时判断一次，可选
      match = function(item, name) ... return key or nil end,   -- 便宜；key 必须决定 translate 的结果
      translate = function(item, name, key) ... return text or nil end,  -- 只在缓存未命中时调用
      preload = function() ... end,              -- 可选，OnGameStart 时执行一次
  })
  ```
- 规则：只改显示名（`setName`），不改 modData/物品数据；中文来自翻译 JSON（`MZTL10n.tr` / `getText`），不写进 Lua 字符串；已含中文的名字核心会直接跳过（例外：provider 设 `allowCJK = true` 才会收到含中文的名字，如成品餐 `Food:getName()` 带的 `(状态)` 后缀；这类 provider 必须自己拒绝主体已是中文的名字，且 `setName` 只写主体、绝不把状态写进名字）；结果取决于什么，key 里就必须有什么（物品类型、标题 key、种类……）；结果不能只由（物品类型, 英文名）决定的 Provider 必须设 `memo = false`。
- 性能约定：同一个 key 见过一次后，每个名字每次刷新只花一次 `match` 加一次表查找，不再调用 `getText` / `Translator`。新增 Provider 必须在 `tests/l10n_layer.lua` 风格的用例里断言这一点。

---

## 4. 编码和修改

### 4.1 先读真实源码

- 调用任何函数/字段前，先在实际 Lua/Java/脚本里确认它存在，参数和返回值正确。
- 不根据记忆或旧版本猜 API；现网游戏文件是唯一依据：当前 Build 42.23.0（revision `bda9fe80f6`，见正式服启动日志 `version=` 行与 `deploy/server-manifest.json` 的 `pz_build`，2026-12-19 核对）。游戏更新后，旧调研结论里的类/字节码形状必须对新 jar 重新核对。
- 涉及 Java 类时，用 `javap`/反编译确认，不靠猜测。

### 4.2 Lua 规则

- 目标环境是 Lua 5.1；每个改动的 `.lua` 都跑 `luac5.1 -p`。
- 事件钩子必须幂等：用 `installed` 标志防止重复注册；禁用功能时能恢复。
- 处理 `nil`、空容器、玩家不存在、MP 客户端没有本地玩家等情况。
- 不在每帧做全量扫描；需要轮询时控制频率（如 500ms）并限制范围。
- UI 面板要处理长文本、窄宽度、分页/滚轮、鼠标事件；`setWantMouseEvents(true)` 不能漏。
- 不在 Lua 里硬编码中文；所有显示文本走翻译 key。

### 4.2.1 UI 尺寸预演（强制）

做任何新增/改宽高/分页/列表/弹窗 UI 前，**先算尺寸，再写代码**；不能先摆上去再靠截图补。至少写出一张布局预算：

1. **父窗口真实尺寸**：读父窗口的 `prerender` / 模块高度，不要只用 `new(..., width, height)` 的初始值。PZ 的 `ISRadioWindow:prerender()` 会按已启用模块重算高度。
2. **可用面板区域**：`panelHeight = parentHeight - titleBarHeight`；`panelWidth` 要包含边框和内边距。
3. **字体与行高**：用实际 `UIFont.Small` 的 `getTextManager():getFontHeight()`，并考虑 `getCore():getOptionFontSizeReal()` 的不同档位；行距按 `fontHeight + 1` 或实际值算。
4. **正文容量**：`rowsTop = topPadding + titleHeight + gap`；`bodyHeight = panelHeight - rowsTop - footerHeight`；`rowsPerPage = floor(bodyHeight / rowHeight)`。
5. **页脚必须按按钮真实高度预留**：不能写死 `FOOTER_HEIGHT = 20` 而按钮高度随字体增长。用 `footerHeight = max(20, fontHeight + buttonPadding + 8)`，并验算 `buttonY + buttonHeight <= panelHeight`。
6. **宽度按最长文本算**：对 CN/CH/EN 各取最长录像带/提示文本，用 `MeasureStringX` 计算；`panelWidth >= maxTextWidth + 2 * padding`，再留 10%–20% 余量。
7. **分页/滚轮边界**：`maxPage`、首行、末行、页码、左右按钮都要在面板内；`y + fontHeight <= footerTop`，按钮底部不能超过面板底部。
8. **预演记录**：把上述数值写进分析/CODE_REVIEW，形如：
   ```text
   panel 589 x 520; font 28; row 29; top 40; footer 36
   body 513; rows/page 17; max text 430 + padding 16 -> width 520 可用
   page button y+height = 589-36+3+28 = 584 <= 589
   ```
9. 客户端 UI 无法在 Hermes 环境实际启动时，必须把“未视觉验证”列为残余风险，并给用户一张安装后的检查点；不能把静态计算说成已看到效果。

**VHS `PLAYBACK LIST` 教训**：截图面板约 589 px 高、字体约 28 px、正文约可放 18 行，高度本身够用；但代码把 `FOOTER_HEIGHT` 固定为 20，而翻页按钮高 28 px、顶部再偏移 3 px，按钮底部到 `panelHeight + 11`，被窗口底边裁掉。宽度 260 px 也没有按最长中文录像带名计算，导致大量右侧字符被截断。结论：**先算高度/宽度和页脚，再决定加宽或移除；不要用固定常量赌字体档位。**

### 4.2.2 VHS 控制台 UI 复盘（强制）

- **页码和箭头不能共用右边界**：页码文字、`<`、`>` 要各自预留固定槽位；不能把页码右对齐到面板边缘后再把右箭头画在同一位置。按 `[<] [1/6] [>]` 从右向左布局，页码与箭头之间留 6 px 以上。
- **页脚必须有独立底色和分隔线**：按钮不能直接贴在半透明列表背景上；页脚绘制深色实底，按钮设置可见背景/边框。
- **不要依赖 `ISButton` 的 disabled 配色**：PZ 的 disabled 文本是 0.3 灰、黑色底，在这个半透明面板上看起来像被遮盖；控制台按钮保持可点击，业务动作在处理函数里判断并给出提示，`关闭` 永远可用。
- **滚轮方向必须实测一次**：PZ 的 `onMouseWheel(del)` 方向与直觉不保证一致；改过方向后至少记录预期：`del > 0`/`del < 0` 分别对应上一页还是下一页。
- **按钮/页码边界写进 CODE_REVIEW**：页码与箭头的矩形、页脚按钮底边、最后一行底边都必须验算，不仅看列表行数。
- **截图验收**：客户端 UI 不能只靠静态预算；发布后让用户截图，检查按钮文字、页码、箭头、鼠标悬停和底部边界。

### 4.3 物品脚本/配方

- 改物品 ID、`ContainerName`、配方 ID 属于数据变更，必须评估旧存档和客户端兼容性。
- 能通过翻译层解决的，不改物品脚本。
- 必须改脚本时，先备份、先测试、明确是否需要重启和客户端更新。

### 4.4 版本和变更记录

- 凡改变交付给客户端的文件，包括纯翻译修订，均提升 mod.info 的 modversion。正式 ZIP 与该版本一致，变更记录写入 CHANGELOG。非发布演练按 §2.5 的 `-sim`/`-draft` 规则执行，不产生正式版本号与同名包。
- 版本/CHANGELOG 是 review 的 hard finding，不得由执行 Agent 以“先修 bug”“版本先放下”为由押后；行为修复按 patch 递增（`0.3.x` → `0.3.x+1`），没有用户当轮“不发布”豁免时必须补齐后再 commit。
- 自动发布由流程按 §7.7 完成：预检 0 人 → 版本/CHANGELOG → verify 初检 → review → 修 hard findings → verify 终验 → commit/push → 打包 → 正式服 → NAS。
- 每次变更写 CHANGELOG：日期、版本、问题、根因、改动、验证、残余风险。
- 提交信息用一句话说清“改了什么”，不写“fix bug”这种空话。

---

## 5. CODE_REVIEW

**每次编码任务结束、交付前必须执行。** 审查入口统一为 `code-review` skill（`~/.agents/skills/code-review`，两轴 Standards / Spec）；本章各节是该项目追加的静态检查与验收清单，不替代 skill 的两轴结论。没有两轴报告与本章检查的真实命令输出，不得发 zip 或说“完成”。

**skill 不可用时的做法**（2026-12-19 核对：服务端没有 `~/.agents/skills/code-review`，维护主机的技能列表里也没有）：由**实现者之外**的独立子代理（`general`）按同样的两轴审查，固定点=改动前 commit，spec=本次需求，交付 §5.7 模板；不得由实现者自审代替。hard finding 门禁不变。装上 skill 后以 skill 为准。

**`tools/verify.sh` 自动强制的项**（0.3.32 起；没写在这里的规则仍靠 review 人工把关）：Lua 5.1 语法、裸 `next(`、JSON 合法、`git diff --check`、Java agent 源码重编与仓库 jar 的 class 一致、jar `Implementation-Version`、`server/manifest.json` 与 bundle 哈希、`tools/verify_checks.py` 三条（① `mod.info` modversion = `CHANGELOG.md` 首条 = `MZTCombatTuning.VERSION`；② Lua 中文字符串字面量只能出现在 `tools/cjk-literal-allowlist.txt` 列出的文件，白名单项失效也报错；任何 Lua 字符串里都不得直接写非英文字符，要写成 `\ddd` 字节；③ CN 里 `MZT`/`MyZombieTweaks`/`VHSQueue` 自有键必须在 CH、EN 都有且 EN 值无中文，PTCG 前缀只要求 CN/CH）、`tests/*.lua` 与 `tests/*.py`、`tests/kahlua/` 的游戏引擎测试（取不到游戏 jar 时只警告）、与 `origin/main` 同步。**不强制**：`goto`、CH 必须繁体字、code-review 报告。新增中文字面量文件时先问是否真的无法走 `getText`，确需例外再加白名单并写理由。

### 5.1 范围

- `git status --short`、`git diff --check`、`git diff --stat`。
- 确认只改了预期文件；没有无关格式化、没有误删、没有覆盖别人的 key。
- 生成包时列出 zip 内容，确认新文件在、旧文件不在、根目录结构正确。

### 5.2 静态检查

- 所有改动的 Lua：`luac5.1 -p <file>` 全部通过。
- 所有改动的 JSON：`python3 -m json.tool <file>` 全部通过。
- 所有改动的 Python/Java/脚本：对应语法检查。
- 旧 key/旧函数名 grep 为 0；确认没有残留引用。

### 5.3 契约和字段

- 每个调用的 API/字段都在真实源码里存在。
- 翻译 key 的文件名、前缀、大小写正确。
- `ContainerName` 的 `Fluid_Container_*` key 拼写正确（空格去掉，保留大小写）。
- 物品 ID、配方 ID、moveable key 没有写错。

### 5.4 数据和翻译

- 同一物品 ID 的 `ItemName` / `Fluid_Container` / `Moveables` / `Recipes` 显示名一致（或已说明合理差异）。
- 不同物品 ID 没有被误合并。
- 共享 `ContainerName` 没有被改成某个具体物品名。
- 目标语言（至少 CN/CH；自定义 UI 含 EN）key 覆盖完整；没有缺失、没有多余。
- 服务端消息用 `messageKey` + fallback 发送，客户端 `localizeServerText` 按玩家语言显示；专用服务器不会自动使用客户端 CN/CH 翻译。
- EN 文件没有中文值；CH 文件没有简体字；CN/CH/EN key 数一致（保留其他功能键时单独说明）。
- 合并翻译文件后，原有 key 数量没有减少；保留其他功能的键。
- 按 Mods 顺序合并后，目标 key 的最终值和来源正确。

### 5.5 UI 和运行时

- 面板宽度、长文本、分页、滚轮、按钮点击、窗口缩放都检查。
- **UI 尺寸预演已做**：贴出 `panelWidth/panelHeight`、字体行高、正文行数、页脚高度、最长文本宽度；验算按钮/页码/最后一行都没有超出面板。
- 父窗口是 `ISRadioWindow` 等会 `prerender` 重算高度的窗口时，按**实际重算后的高度**算，不用初始 `new()` 高度。
- 固定字号/固定页脚常量必须检查最大字体档位；不能只在当前一张截图可用。
- MP 和 SP 的差异检查：本地玩家、`currentTape`、容器同步、客户端/服务端回调。
- 钩子幂等；没有重复注册；禁用后能恢复。
- 没有每帧全量扫描；轮询频率合理。

### 5.6 证据和残余风险

- 贴出实际命令和结果，不只写“通过”。
- 不能验证的（例如客户端 UI 没启动）明确写“未验证”，并给出用户验证步骤/诊断文件。
- 评审发现的问题必须先修；确实不修的，列为残余风险并说明原因。
- 违反本章或 §2.5/§4.4 等明文规则的属于 **hard finding**，不得由执行 Agent 自行降级为残余风险。确需豁免时，在打包或部署前停止，写明冲突条款与影响，由用户裁决；未裁决前 gate 为 BLOCKED，不得出包、不得发布。
- `BLOCKED` 是异常出口，不属于正常两结果；`AUTO_RELEASE` 也不得绕过 hard finding、备份失败、RCON 失败或验收失败。只有 Gate=PASS 才能继续。

### 5.7 CODE_REVIEW 输出模板

```text
## CODE_REVIEW
- 固定点：<改动前 commit SHA>
- 范围：<改了哪些文件/功能>
- 检查：<命令 + 结果，如 luac5.1 -p、json.tool、key 覆盖>
- 修复：<评审中发现并修掉的问题>
- 残余风险：<未验证/已知限制>
- Gate：PASS / BLOCKED（BLOCKED 不得打包或发布）
- 交付：<版本、包路径、SHA-256、部署/重启状态>
```

---

## 6. FIX

### 6.1 先复现，再修

- 能复现的先写一个最小检查（脚本、grep、截图对比）。
- 不能复现的，先补日志/探针，不盲改。
- 修完用同一个检查证明问题消失。

### 6.2 找根因，不修症状

- 菜单英文 → 先查 key 前缀/文件名/加载顺序，不要先改文案。
- 同一物品两个名字 → 先查是哪个字段，不要直接把其中一个翻译删掉。
- 拖拽/容器回归 → 先找共同代码路径，不要按单个物品绕行（0.1.27 的教训）。

### 6.3 最小修复

- 一次只改一个根因；不做顺手重构。
- 翻译问题只改翻译；代码问题只改必要逻辑。
- 需要改共享类型/物品脚本时，先评估影响，再决定是否值得。

### 6.4 修完回归

- 重跑 CODE_REVIEW 全部检查。
- 检查同类物品/同类 UI 是否也被修好。
- 检查旧功能没有被破坏（其他翻译键、其他面板、MP/SP）。
- 旧客户端是否还能进；不能就明确要求整包替换。

### 6.5 修不了就干净回退

- 用户说“弄不了还原”时，整版回退，不留下半成品。
- 回退要：移除新增文件、恢复版本号、更新 CHANGELOG、重新打包、部署、验证。
- 回退后在 `CHANGELOG.md` 与 Git 提交中写清原因，不只写“已还原”。

### 6.6 回滚点

- Git 历史 + 服务端 `/DATA/Backup/ProjectZomboid/` 快照 + 配置备份（共享发布包仅留最新 1 个正式版）。
- 回滚前确认当前在线玩家和存档状态；按运维规则执行。
- 不用硬链接当可编辑备份；用独立副本或一致性快照。

---

## 7. 交付

发布顺序固定为：**预检（含正式服 RCON 人数）→ 版本/CHANGELOG → verify 初检 → review/修 hard findings → verify 终验 → commit/push → 候选 ZIP → 分支（0 人自动发布 / >0 人仅候选）→ 清理与交付**。发布不经过测试服（2026-12-28 用户决定）；测试服只用于新增 MOD 或顺序调整、调试，或用户要求时。正常路径只有两个出口；hard gate 失败是 `BLOCKED` 异常出口。

### 7.1 版本

- 行为变更升 `mod.info` 的 `modversion`；客户端包名带版本和修订号。`先修 bug`、`版本先放下` 不豁免；没有用户当轮“不发布”指令时必须补齐版本与 CHANGELOG 后再 commit。
- 行为修复按 patch 递增（`0.3.x` → `0.3.x+1`）；大版本/次版本只有用户明确要求时才跳。
- 候选版由正式服启动验收把关，不通过就从备份退回；当前对客户端唯一生效的版本由正式发布的 `mod.info` 指定；共享区只维护这 1 个最新正式版本，且必须与**正式服当前运行版本**一致（开发仓在验收前可领先）。
- 交付前读回 `mod.info`，确认版本、包名、CHANGELOG 三者一致。

### 7.2 构建候选包与测试

- 用 `mods/MyZombieTweaks/` 打包主 MOD；`patches/` 下的负重、营养等服务端补丁作为同一个 MyZombieTweaks 交付包的内部组件，不再创建第二个 MOD ID，也不在 `Mods`/`WorkshopItems` 中单列。
- 不要只发改动文件；客户端需要完整目录。
- `tools/package.sh` 出候选 ZIP 后，计算字节数和 SHA-256，写进交付消息。需要用测试服时，候选 ZIP 先解到临时目录，再以 `rebuild-test.sh --mod-dir <临时>/mods/MyZombieTweaks` 进测试服。脚本一律用仓库这份：`sudo -n bash /DATA/Coding/My-ZP-Mod/server/scripts/rebuild-test.sh --yes --mod-dir <临时>/mods/MyZombieTweaks`；只发 MOD 时不传 `--bundle`，改了 Java agent / manifest / `server/scripts` 时再加 `--bundle <仓库>/dist/server-bundle`（bundle 同时覆盖 jar、manifest 和全部 `server/scripts/*`，见 §7.3）；`/DATA/AppData/ProjectZomboid/deploy/rebuild-test.sh` 是 2026-12-12 的旧副本，没有 `--mod-dir`，不要用。
- 有玩家时只把候选 Lua/jar/ZIP 写入 `模组发布/发布候选/`；正式服验收通过前不得写 live `MyZombieTweaks_lua`、`MyZombieTweaks_jar`、`发布包/`。

### 7.3 服务端同步

- 两个位置都要同步：
  - `/DATA/AppData/ProjectZomboid/data/mods/MyZombieTweaks`
  - `/DATA/AppData/ProjectZomboid/steam/Zomboid/mods/MyZombieTweaks`
- 文件属主保持 `pzserver:pzserver`（`999:982`）。
- 同步后读回关键文件，确认内容/版本正确；不能只看 `scp` 返回 0。
- 旧版备份目录放在 `/DATA/Backup/ProjectZomboid/` 下，**不能留在 mods 扫描目录里**。PZ 会扫描到同 ID 的 `MyZombieTweaks.old-*`，可能启动时加载旧版本（0.1.39 部署后曾复现 0.1.37 被加载）。
- 服务端 Lua 改动后，客户端必须整包替换；否则 `Lua/script checksums do not match`。
- Java agent 变更：源码在 `patches/myzombietweaks-agent/`，构建产物为 `deploy/MyZombieTweaks.jar`，同时更新 `deploy/server-manifest.json`；随后在服务器执行 `PZ_ROOT=/DATA/AppData/ProjectZomboid python3 deploy/prepare.py` 重建 `ProjectZomboid64.json` 的 vmArgs。不要手改 json。
- **仓库 `server/manifest.json` 与现网 `deploy/server-manifest.json` 内容一致**（2026-12-20 对齐：`pz_build` 42.23.0、`PZOServerEngine` 4.7.3、`GeneratorWearAgent` 42.23 指纹版，jar 逐个哈希相同；此前 12-15 两处在仓库外升级，仓库 bundle 会把现网降级）。**任何人改了现网 `deploy/` 或 `server/PZOServerEngine.jar`，必须同一轮把 jar/manifest 回收入库**；`tools/verify.sh` 在服务端运行时自动比对仓库与现网 manifest 及现网 jar 实际哈希，不同即 FAIL；仓库领先（新 jar 已提交、尚未部署）时才可设 `MZT_MANIFEST_AHEAD=<理由>` 降为 WARN，部署验收后必须回到一致。现网 `deploy/CarryWeightAgent.jar` 是改名为 `MyZombieTweaks.jar` 之前的旧文件，不在 manifest、不被加载，不要补进 manifest/bundle。

### 7.4 启停与验收

- 测试服由发布执行角色自主启动、验证和停止。**测试服默认是陈旧的**：可能数周或数月未操作，MOD、Java agent、JVM 参数、ini、SandboxVars 和工坊清单都可能落后；禁止把测试服现状当作正式服事实。
- 每次使用测试服前，先只读回读正式服的 `MyZombie.ini`、`MyZombie_SandboxVars.lua`、`ProjectZomboid64.json`、`/deploy` 和两处 `MyZombieTweaks`，以正式服为唯一基线；再按候选 ZIP 重建测试服。
- 测试必须显示候选版本、`ACCEPTANCE PASSED`、0 Lua Error、0 条 checksum 不匹配（`checksum mismatch` / `do not match`；`Checksum: Warning`、`scriptChecksum:`、`luaChecksum:` 是正常输出行，不算）；测试根随后删除。测试结果只证明该候选改动。
- 正式服 0 人时按 §7.7 自动 save/备份/部署/重启；>0 人时只做候选，不部署、不重启。用户明确要求不重启时保持现有进程。
- 核验本轮容器 StartedAt 对应的启动日志、RCON、MOD 顺序、两处 `mod.info` 及所需工坊最新清单。失败立即从备份回滚并报 `BLOCKED`。

### 7.5 交付消息必须包含

- 发布模式：`AUTO_RELEASE` / `STAGING_ONLY` / `BLOCKED`
- 改了什么、为什么改
- CODE_REVIEW 结果
- 客户端包路径 + SHA-256 + 字节数
- 服务端两处是否已同步；NAS live 三处是否已更新
- 是否重启；当前在线人数
- 残余风险和用户验证步骤

### 7.6 版本说明

- `CHANGELOG.md`：版本、改动与验证结果（不另建独立运维日志文件或日志提示词；密钥不写入任何文件）。

### 7.7 0 人自动发布 / 有玩家待命（`AUTO_RELEASE` / `STAGING_ONLY`）

发布开始与每次重启前都必须用 RCON `players` 读取正式服人数；不是 0 人不得进入自动发布。

**`AUTO_RELEASE`（正式服 0 人）**
1. 预检：记录正式服当前 `modversion`、在线人数、备份路径；确认工作副本干净且上游最新。
2. 在服务端开发仓执行 版本/CHANGELOG → verify 初检 → review → 修 hard findings → verify 终验 → commit/push → `tools/package.sh`；review 未过或 verify 非 `VERIFY_OK` 立即 `BLOCKED`。
3. 不经过测试服，直接进入下一步；正式服的启动验收（第 6 步）是唯一一次启动检查，必须 `ACCEPTANCE PASSED`、0 Lua Error、0 条 checksum 不匹配（口径见 §7.4）。
4. RCON 再确认 0 人 → `save` → 完整备份到 `/DATA/Backup/ProjectZomboid/manual-mzt-<版本>-<UTC>/`（`MyZombie.ini`、`MyZombie_SandboxVars.lua`、`MyZombie.db`、`world-MyZombie.tar`、两处旧 MOD）。示例：
   ```bash
   TS=$(date -u +%Y%m%dT%H%M%SZ); D=/DATA/Backup/ProjectZomboid/manual-mzt-<版本>-$TS
   sudo mkdir -p "$D"
   sudo cp -a /DATA/AppData/ProjectZomboid/data/Server/MyZombie.ini \
               /DATA/AppData/ProjectZomboid/data/Server/MyZombie_SandboxVars.lua "$D/"
   sudo sqlite3 /DATA/AppData/ProjectZomboid/data/db/MyZombie.db ".backup '$D/MyZombie.db'"
   sudo tar -C /DATA/AppData/ProjectZomboid/data -cf "$D/world-MyZombie.tar" Saves/Multiplayer/MyZombie
   sudo tar -C /DATA/AppData/ProjectZomboid/data/mods -cf "$D/mods-data.tar" MyZombieTweaks
   sudo tar -C /DATA/AppData/ProjectZomboid/steam/Zomboid/mods -cf "$D/mods-steam.tar" MyZombieTweaks
   ```
   `tar` 退出码 1（读取期间文件有变化，`save` 之后服务仍会写 `Saves` 目录）可接受；退出码 ≥2 或其他命令失败即 `BLOCKED`。备份后回读各文件大小非 0。
5. 从候选 ZIP 同步正式服两处 MOD（属主 `pzserver:pzserver`），回读 `mod.info` 与哈希；再单独执行 `sudo systemctl restart projectzomboid`。
6. 启动后验收（唯一定义在共享根 `AGENTS.md` 第 5 节“启动后验收”，本仓不再另列；只看本轮 StartedAt 之后的日志）：`SERVER STARTED`、工坊清单就绪数、MOD 顺序与 0 缺失依赖、日志出现 `mod "MyZombieTweaks"` 覆盖项、0 条 checksum 不匹配（口径见 §7.4）、`server tuning active (<版本>)`、0 自研报错、RCON 可用、两处 `modversion` 一致；任一失败立即从备份回滚并报 `BLOCKED`。
7. 验收通过后同步 NAS live 三处（目录用 `mv live live.old-<UTC>` → `mv staging live`，不要用 `rename` 覆盖非空目录；旧 ZIP 先移走），手工回读：`发布包/` 只有 1 个 `MyZombieTweaks-<版本>.zip` 且 SHA-256 与 `dist/` 一致、live `mod.info` 与 ZIP 内一致、jar 哈希与正式服 `deploy/MyZombieTweaks.jar` 一致；清空 `发布候选/`（`pz_publish.py` 在服务端、仓库、NAS 均不存在，2026-12-19 核对；若要脚本化，先入库 `tools/`）。报告“只剩用户运行 `安装或更新MyZombieTweaks.cmd`”。发布完成后回读 `配置备份/mod加载顺序.txt`：`PZOptimizationChinese` 在且唯一、`MyZombieTweaks` 唯一且末尾；安装后再回读本机 `default.txt` 验证同一组不变量（客户端另需 Steam 订阅 `PZ_Optimization` 前置）。

**`STAGING_ONLY`（正式服 >0 人）**
- 只把候选 Lua/jar/ZIP 写入 `模组发布/发布候选/`，逐文件 SHA-256 + `mod.info` 回读；live 三处和正式服进程都不动。
- 报告 `WAITING_EMPTY`，列出候选路径、版本、哈希；不声称已完成客户端安装内容。
- 期间人数归零可重新预检并转入 `AUTO_RELEASE`；人数增加则保持 staging。

**`BLOCKED`**
- review hard finding、版本/CHANGELOG 未补、备份/RCON/验收失败、人数读数不可信：停止并报告，不得用自动发布绕过。
- `AUTO_RELEASE` 只覆盖 0 人时的正常发布路径，不授权跳过任何 hard gate；只改清单、工坊更新重启另按共享根 AGENTS.md 第 5 节（0 人直接执行，有玩家走询问策略）。

### 7.8 漏项复盘（强制）

- 任何漏同步、漏检查或“以为已经处理”的项，先回读实际目标确认症状，再同时修 **共享源 → 安装脚本 → 本机/服务端目标**；只改目标或只补文字说明不算修复。
- 能给脚本加断言的，必须加可执行断言或回归测试；例如 `default.txt` 必须含且仅含一个 `PZOptimizationChinese`、只含一个 `MyZombieTweaks` 且位于末尾，内容需与 `配置备份/mod加载顺序.txt` 一致。
- 复盘记录至少包含：症状、根因、修复点、回读命令与输出、未覆盖边界。不能以“已处理”替代证据。

---

## 8. 本项目固定事实（执行前以现场为准）

历史记录中的 TimeScaleCompensation 是 MyZombieTweaks 的旧名，ZombitaArmorCN 是现已合并的独立汉化模块。版本与配置事实以正在运行的正式服 `mod.info`、`MyZombie.ini` 和 `MyZombie_SandboxVars.lua` 为最终基准；仓库和测试服可能领先或落后，发布前先与正式服核对。

### 8.1 路径和主机

| 项目 | 值 |
|---|---|
| 上游仓库 | git@github.com:LeXwDeX/My-ZP-Mod.git |
| 维护主机 | LEX-GAMING🐱 |
| 发布执行 | Pi Hermes（本机 Linux，SSH 到服务端）、维护主机（SSH 到服务端） |
| 开发仓 | 服务端 /DATA/Coding/My-ZP-Mod（唯一开发仓，不再使用 Dev-110） |
| 服务端 SSH | 家庭取值 lex@192.168.50.200；公司（Pi 经 NAT）取值 lex@10.0.1.200 |
| 正式服根 | /DATA/AppData/ProjectZomboid |
| 测试服根 | /DATA/AppData/ProjectZomboid_test |
| 测试服定位 | 临时验证环境，可能长期未操作而陈旧；每次使用以正式服当前环境和配置为基线 |
| 自研 MOD 目录 A | data/mods/MyZombieTweaks，相对于对应服务端根 |
| 自研 MOD 目录 B | steam/Zomboid/mods/MyZombieTweaks，相对于对应服务端根 |
| RCON 脚本 | 对应服务器目录下的 `deploy/rcon.py`；临时 bundle 为 `/tmp/server-bundle/scripts/rcon.py` |
| 发布与客户端操作 | 共享根 AGENTS.md 与模组发布 AGENTS.md |

### 8.2 功能沿革

- 0.1.40 已于 2026-12-05 由用户实机测试通过：控制台页码/按钮、滚轮方向、服务端消息汉化均正常。
- 0.1.41 新增 `server/TimeScaleVehicleBattery.lua`：在 `Build42ConsoleFixes` 之后包装 `Vehicles.Update.Battery`，引擎运转时额外追加 2 个原版速率单位（原版无附件负载时名义总计 **3 倍**，即 `0.003/游戏分钟`）；车灯/收音机/暖风/GPS/自驾仍按各自逻辑耗电，原有的附件折减不会被关闭。客户端无 UI 改动，但服务端 Lua 版必须整包同版本。
- 0.2.1：补齐 SimpleSuppressors 右键菜单 CN/CH 的 `Menu/Attach/Remove/Replace/Attaching/Removing`；新增 `client/SimpleSuppressorsFix.lua`，修复拆除消音器时枪在嵌套背包/背带/附近容器导致 `containsID()` 静默失败的问题。
- 0.2.2：新增 `client/AnimalTrailerFix.lua`，修复原版 `ISVehicleMenu.onRemoveAnimalFromTrailer` 丢失 `animal` 参数、导致「从拖车中移除动物」点击无反应的问题（牛等所有动物）。
- 0.2.3：新增 `server/CSNConditionFix.lua`，包装 `CSNInventory.describe()`；原版 `InventoryItem` 默认 `conditionMax=10`，CSN 对所有 `conditionMax>0` 的物品显示「耐久 10/10」，微波炉/食物/材料等普通物品也中招。仅保留 HandWeapon、Clothing、车辆部件和 `SHOW_CONDITION` 标签物品的耐久字段。
- 0.2.3：新增 `shared/WaterPipesRefresh.lua`，扩展水槽 sprite 名单，扫描 `getChildSprites()` 子贴图，并提供右键「刷新水槽 (WaterPipes)」；解决台面水槽只被 `square:getObjects()` 扫描而无法登记的问题。
- 0.2.4：库存嵌套容器同步修复。服务端在 YAII 批次中记录实际移动的 `Container` 物品 ID，随 `containerResync` 下发 `containers`；客户端按 ID 找到背包并调用 `InventoryContainer:requestSync()`，再重建玩家/战利品面板。另包装 `ISInventoryTransferAction.perform()` 覆盖原版拖拽路径，只对容器物品触发，下一 tick 和稳定后刷新。用于修复「背包放进车辆后备箱后内容不刷新，丢地上再捡起才恢复」。
- 0.2.5：水槽右键「刷新水槽」与提示文字改用翻译 key；修复中文直接写在 Lua 源码字符串时，部分客户端把它显示成 `74 (WaterPipes)` 的问题。翻译 key：`ContextMenu_MyZombieTweaks_RefreshSink`、`IGUI_MyZombieTweaks_NoSink/SinkRegistered/SinkRefreshed`，CN/CH/EN 三语齐全。
- 0.2.6：合并原独立客户端补丁 `ProjectCookMicrowaveFix`。Project Cook 1.4.15 的 `ISToggleStoveAction:isValid()` 只检查 `getObjectIndex() ~= -1`，世界物品/柜台子微波炉可能返回 `-1`；新包装器在对象仍有 `getSquare()` 时放行，否则回退原检查。**不覆盖**原版 `ISMicrowaveUI:onClick`，保留计时器/温度的服务端提交。仅客户端 Lua，不改物品数据。
- 0.2.7：修复 `shared/WaterPipesRefresh.lua` 的注册时机。WaterPipes 只在 `client/WPObjectHandlers.lua` 里创建 `OnBuildActionPerform` / `OnMoveablesActionComplete` 事件；本 MOD 原先在共享 Lua 阶段就 `Add`，此时 `OnBuildActionPerform` 为 `nil`，自动登记从未安装。客户端改在 `OnGameStart` 延迟注册；服务端在 `OnServerStarted` 补建 `OnMoveablesActionComplete` 并处理 `mode == "place"`，直接调用 `WPServer.Commands.BarrelAdd` + `TransmitWPModData()`。
- 0.2.8：CarryWeightAgent 1.0.0（Java agent，不是 MOD）将原版结算后的玩家负重阈值乘 1.5；该倍率后来被 0.2.9 的 12 倍取代，仅保留历史。
- 0.2.9：CarryWeightAgent 1.1.0（Java agent，不是 MOD）将玩家负重阈值乘 12，并放宽玩家主物品栏的拾取容量；42.22.2 测试服验证了力量/特质结算与 216/217 边界，正式服已部署。该 agent 随 MyZombieTweaks 交付，不单独发布，也不列入 `Mods`/`WorkshopItems`。
- 2026-12-12：`CarryWeightAgent.jar`（1.1.0）更名升级为 `MyZombieTweaks.jar`（1.2.0，位于 `patches/myzombietweaks-agent/`），保留负重 ×12 与拾取容量，新增容器树状重量缓存与配方收藏星标缓存；共享发布目录拆分为 `MyZombieTweaks_lua/` 与 `MyZombieTweaks_jar/`。
- 0.3.11 及之后的功能沿革以 `CHANGELOG.md` 为准，本节不再逐条追加（要用的“固定事实”在对应小节写）。`MyZombieTweaks.jar` 当前 1.2.3（面向 Build 42，现网 42.23.0 运行；版本见 `patches/myzombietweaks-agent/README.md`）。
- **MOD 与 Java agent 区分**：PZ `Mods`/`WorkshopItems` 中的自研项只有 `MyZombieTweaks`；`MyZombieTweaks.jar`（原 `CarryWeightAgent`）、`NutritionScaleAgent`、`FoodRotAgent`、`SnowRampAgent`（积雪逐步变厚）、`PzoBridgeGuardAgent`（不让 PZOServerEngine 4.7.3 从自己的线程执行 Lua，升到 5.0.3 或更高时去掉）、`ZombieBuddy`、`PZOServerEngine` 是 JVM agent/服务端补丁，不是 MOD，不写入 `Mods`/`WorkshopItems`。测试服按正式服实际部署加载。
- 0.2.10：新增 `shared/MZTWorldContainerSync.lua` 和 `worldContainerPrune`；YAII 联机转移后由服务端核对精确源容器，把客户端仍残留的失效物品 ID 发给发起者，客户端仅移除对应条目并重绘拾取面板。Lua 回归用例覆盖混合批次、拒绝转移、容器定位、重试限频和客户端重绘。
- 0.2.11：合并 Zombita Craftable Vehicle Armor 的 342 条简体中文翻译（275 IG_UI、3 ItemName、1 Recipes、63 Sandbox）；原版 Zombita 仍由工坊提供。正式服已部署 0.2.11。
- 0.2.12：新增客户端 `MZTInventoryBatchFix.lua` 与共享 `MZTInventoryBatchSplit.lua`。YAII 单批 `itemIds` 超过 24000 字节或 128 个 ID 时按顺序分片发送，规避 B42 `ByteBufferReader.getUTF` 有符号 short 上限（32767）导致服务端 `NegativeArraySizeException`；不修改 YAII、物品或容器数据。Lua 5.1 用例验证 3840 个 ID / 42239 字节分成 30 片且顺序完整。
- 0.3.0：新增 `shared/MZTCombatTuning.lua`、`client/MZTCombatTuningClient.lua`、`client/MZTAmmoHUD.lua`、`server/MZTCombatTuningServer.lua`。枪械装备时移除 `MagazineType` 门槛，仍走原版换弹动作，但只消耗背包/嵌套容器中的同口径散装子弹；枪内已装弹药保留，旧弹匣物品不自动转换。客户端显示枪内/备弹/总弹药 HUD。近战 `MaxRange`×1.35、`MaxHitCount`+2（上限 8）、`MinAngle`×0.8、`PushBackMod`/`KnockdownMod`×1.5。枪械磨损概率×3、近战×4；SimpleSuppressors 运行期 `SuppressorDurability=4`。测试服候选，正式服仍未部署。
- 0.3.1：新增 `server/MZTContainerOverlayFix.lua`。YAII 的 MP `YAIITransfer/batch` 直接调用 `ISTransferAction:transferItem`，绕过原版 `ISInventoryTransferAction:perform` 中的 `ItemPicker.updateOverlaySprite`，导致原版 `ContainerOverlays` 的货架外观在物品被拿空后仍停留在旧 overlay。补丁监听该命令，从 `args.src`/`args.dest` 解析 `obj:x:y:z:index`，延迟 2 tick 调用 `ItemPicker.updateOverlaySprite`；不改 YAII、不改物品数据。Lua 5.1 用例验证解析、延迟、去重与过滤；测试服用例 `CONTAINER_OVERLAY_TEST_OK updates=1`。0.3.2 已用通用客户端监听替换并删除该服务端文件。
- 0.3.2：新增 `client/MZTContainerOverlayListener.lua`，不再依赖 YAII 模块/命令名。监听 `Events.OnRefreshInventoryWindowContainers` 的 `begin`/`beforeFloor` 开启事务、`end` 一次性提交；事务期间 `OnContainerUpdate` 只登记当前拾取页，事务外事件立即合并刷新；同时检查当前拾取容器和 `backpacks` 列表，只对物品数量变化的容器调用 `ItemPicker.updateOverlaySprite`，首次观察刷新一次以清除旧 overlay，之后去重；不使用 `OnTick` 轮询。Lua 5.1 用例 `CONTAINER_OVERLAY_LISTENER_TEST_OK updates=3`。测试服 0.3.2 待实机验证。
- 0.3.3：转换弹匣枪在 `MZTCombatTuning.applyWeapon` 中设置 `HandWeapon:setInsertAllBulletsReload(true)`，让原版 `ISReloadWeaponAction:loadAmmo()` 在同一个 `loadFinished` 递归填满散弹池，避免逐个回调补弹；原始值保存为 `MZT_CT_OrigInsertAllBulletsReload`，原生无弹匣枪不改。修复 `MZTInventoryBatchFix` 的 `sendClientCommand` 包装器，保留原版三参数 `(module, command, args)` 与四参数 `(player, module, command, args)` 重载；此前总按四参数转发，导致 `TimeScaleStats.requestParams` 每 10 秒报 `No implementation found for function: sendClientCommand`。`COMBAT_TUNING_TEST_OK`、`INVENTORY_BATCH_FIX_TEST_OK` 覆盖；未部署正式服。
- 0.3.4：修复 0.3.3 对旧枪不生效。0.3.2 已写入 `MZT_CT_Applied_server/client` 的武器不会重新进入完整 `applyWeapon`，导致 `insertAllBulletsReload` 没有补上；0.3.4 在标记命中时只迁移原版一键填弹标志，不重复缩放磨损/近战属性。`COMBAT_TUNING_TEST_OK` 新增旧标记迁移、耐久不叠加、第二次幂等断言。
- 0.3.5：换弹恢复原版逐发装填，转换枪设置 `insertAllBulletsReload=false`；每发由原版 `loadFinished` 装入，动画和头顶 loading 条真实播放。时间由原版 `ISReloadWeaponAction` 计算：`ReloadSpeed = 0.8 + Reloading等级×0.10`（另有恐慌/弹药带/驾驶位修正），每发基础时间 ÷ `ReloadSpeed`，总时间按需装弹数累加。旧 0.3.4 的 `insertAll=true` 标记会被恢复为 false；不重复缩放耐久/近战。另修复近邻库存/车辆合成页（`proxInv`/`local`）普通物品拖拽后源行不消失：`TimeScaleInventoryFix` 在 `ISInventoryTransferAction.perform` 后按 12 tick 稳定窗口重建拾取页和背包。
- 0.3.6：换弹改为一次完整原版动画 + 一次填满（`insertAllBulletsReload=true`）；在 `ISReloadWeaponAction.initVars` 后按 `Reloading` 等级设置 `ReloadSpeed`，使总时长 0 级 3.0s、5 级 2.0s、10 级 1.0s（夹在 1–3s），动画 `m_SpeedScale` 同步。每次弹匣换弹补足到 3.5 颗子弹的 Reloading XP：原版 `loadFinished` 给 1 颗，额外补 2.5 颗，低等级每颗 4 XP、高等级按 1/3 概率 1 XP。
- 0.3.10：库存/拾取页刷新改为两阶段：转移后首个 tick 只 `setDrawDirty(true)` 失效，12 tick 稳定窗口结束后才 `refreshBackpacks()` 重建；拾取侧重建再延后一个 tick，避免同一帧枚举附近地块和嵌套背包；新增 `matchesPlayer` 丢弃下线玩家的待刷新项。`INVENTORY_PANE_REFRESH_TEST_OK invalidations=2 rebuilds=inventory,proxInv` 覆盖；2026-12-08 已部署测试服与正式服，均 0 人重启，日志 `server tuning active (0.3.10)`、0 条 checksum 错误。
- VHS Queue 已并入 MyZombieTweaks：`shared/VHSQueueShared.lua`、`server/VHSQueueServer.lua`、`client/VHSQueue/VHSQueue.lua`、`client/VHSQueue/VHSQueueContext.lua`、`client/VHSQueue/VHSQueueControlPanel.lua`。
- 服务端不再加载工坊 `VHSQueue` / `3781912830`。
- 电视 UI 右侧 `PLAYBACK LIST` 已于 0.1.38 移除；0.1.39 起使用独立「VHS 批量播放控制台」，0.1.40 修复页码/按钮遮挡和滚轮方向；服务端消息通过 `messageKey` 由客户端按当前语言显示。
- 服务端和客户端必须同版本；服务端 Lua 改动会导致旧客户端校验失败。

### 8.3 翻译事实

- `ItemName.json` 的 key 是 `Base.<ItemID>`。
- `Fluid_Container_LargeBucket` 只被 `BucketLargeWood` 使用，可以安全统一。
- `Fluid_Container_Bucket` 被 6 个物品共用，不能改成某个具体物品名。
- `Base.BlacksmithAnvil`（铁砧）和 `Base.BenchAnvil`（台砧）是两个不同物品，不能合并。
- `Base.BucketWood`（木桶（小））和 `Base.BucketLargeWood`（木桶（大））是两个不同物品。
- 当前命名决定：
  - `Base.BucketWood` → 木桶（小）
  - `Base.BucketLargeWood` → 木桶（大）
  - `Fluid_Container_LargeBucket` → 木桶（大）
  - `Base.BlacksmithAnvil` → 铁砧
  - `Base.BenchAnvil` → 台砧
- 小木桶的液体容器仍是共享类型 `Bucket` → “水桶”；要单独叫“木桶（小）”，必须给物品脚本新建唯一 `ContainerName`，并评估重启/存档/客户端。

### 8.4 汉化排序

- 按 `MyZombie.ini` 的 `Mods` 顺序：本体汉化在前，模组汉化在后，专项补丁最后。
- 当前启用顺序以现场为准，不要凭记忆。
- 任何新汉化包都要检查是否覆盖 MyZombieTweaks 的 key；不要假设“放最后就一定对”。

---

## 9. 复盘案例（只记教训，不写流水账）

### 9.1 木桶/大桶

- 现象：同一个大木桶，物品名“木桶（大）”，液体容器名“大木桶”。
- 根因：只改了 `ItemName`，没有同步 `Fluid_Container_LargeBucket`。
- 修复：把 `Fluid_Container_LargeBucket` 统一成“木桶（大）”。
- 教训：**同一 ID 的所有显示字段必须一起改**；先做全量字段分析，再动手。

### 9.2 铁砧/台砧

- 现象：一时“铁砧”，一时“台砧”。
- 根因：不是翻译错，是 `Base.BlacksmithAnvil` 和 `Base.BenchAnvil` 两个不同 ID。
- 处理：保留差异，名字明确区分；不要为了“统一”把两个物品合并。
- 教训：**先用 ID 判断是不是同一个东西**，中文名只能作线索。

### 9.3 VHS 菜单汉化

- 现象 1：Lua 直接写中文，客户端显示 `VHS y>;n` 乱码。
  - 教训：中文必须走 JSON 翻译，不能硬编码。
- 现象 2：翻译写进自定义 `VHSQueue.json`，菜单仍是英文。
  - 根因：`Translator` 只加载固定分类文件；自定义文件名不生效。
- 现象 3：翻译写进 `ContextMenu.json` 但仍英文。
  - 根因：key 没有 `ContextMenu_` 前缀，被 `getTextInternal` 静默忽略。
- 修复：菜单用 `ContextMenu_VHSQueue_*`，播放列表用 `IGUI_VHSQueue_*`；面板加宽、分页、滚轮、`setWantMouseEvents(true)`。
- 教训：**文件名、key 前缀、加载顺序**三件事必须同时查。

### 9.4 0.1.27 库存回归

- 现象：拖拽/容器出现通用回归，不是单个物品问题。
- 处理：整版回滚到 0.1.26，不在单个物品上绕行。
- 教训：**共同代码路径出问题时，整版回滚比逐物品打补丁更安全**；先止损再定位。

### 9.5 重启纪律

- 用户说“你不要重启”时，只同步文件，服务端保持运行；发布执行角色与维护主机按 §7.7 `AUTO_RELEASE` 在 0 人时重启；其他情况须用户当轮明确授权（如说“重启and更新”）后才重启。
- 重启前必须确认 0 人在线并 `save`；重启后验证 `SERVER STARTED`、`loadMods`、0 ERROR、RCON。
- 教训：**“部署完成”不等于“已重启”**，报告中必须分开写。

### 9.6 VHS 播放列表 UI 尺寸

- 现象：电视右侧 `PLAYBACK LIST` 右侧文字被截断，底部翻页只露出一部分；看起来像“高度不够”。
- 实测/计算：面板约 589 px 高，字体约 28 px，正文实际可放约 18 行，**高度本身够用**；真正问题是页脚固定 `20 px`，而翻页按钮按字体高 28 px 再加 3 px 偏移，按钮底部超出面板约 11 px；宽度 260 px 也没有按最长中文标题计算。
- 处理：该面板先按用户要求整体移除；如果以后恢复，页脚改成 `fontHeight + 8` 左右，按钮上移，宽度按最长文本 + 左右内边距计算。
- 教训：**UI 先做尺寸预算和边界预演**；固定常量（尤其页脚/宽度）要按最大字体档位验算，不能靠“当前截图看起来还行”。

---

## 10. 一页检查表

### 动手前

- [ ] 读本文件及共享根 AGENTS.md
- [ ] 用 ID 确认是不是同一个物品
- [ ] 查全链路：定义 → 翻译 → UI → 显示
- [ ] 查加载顺序和同 key 覆盖
- [ ] 全量扫描同类，不只修一个
- [ ] 写清方案、影响、回滚
- [ ] UI 先算尺寸预算：父窗口/字体/行高/正文行数/页脚/最长文本宽度

### 改完

- [ ] `luac5.1 -p` 全部 Lua，且全仓 Lua 无 Kahlua 缺失的裸全局 `next()`
- [ ] `json.tool` 全部 JSON
- [ ] key 前缀/文件名正确
- [ ] CN/CH/EN 覆盖完整
- [ ] 同一 ID 各显示字段一致
- [ ] 共享 `ContainerName` 没有被误改
- [ ] 原有 key 没丢
- [ ] UI 边界已验算：最后一行/页脚按钮/页码都在面板内
- [ ] CODE_REVIEW 输出已写

### 交付前

- [ ] 发布模式已判定：`AUTO_RELEASE`（0 人）/ `STAGING_ONLY`（>0 人）/ `BLOCKED`
- [ ] 版本号/CHANGELOG/git commit/push
- [ ] `code-review` 两轴已过，hard findings 已修，`verify.sh` 为 `VERIFY_OK`
- [ ] 客户端 zip 根目录正确，正式服启动验收通过
- [ ] SHA-256/字节数
- [ ] 0 人：服务端两处已同步并读回；>0 人：只写 `发布候选/`，live 三处未动
- [ ] 是否重启已说明；0 人 `AUTO_RELEASE` 重启且启动后验收（§7.7 第 6 步）通过
- [ ] 0 人：共享 `模组发布/MyZombieTweaks_lua`、`模组发布/MyZombieTweaks_jar` 与唯一最新版 `发布包/MyZombieTweaks-<版本>.zip` 已当场同步并清理旧版 ZIP；>0 人：报告 `WAITING_EMPTY`
- [ ] 残余风险和用户验证步骤已写
