# MyZombieTweaks Java Agent（MyZombieTweaks.jar）

`MyZombieTweaks.jar` 1.2.12 面向 Project Zomboid Build 42.23.0（revision bda9fe80f6；第 6 项的方法签名与字节码形状已对 42.23.0 的 `projectzomboid.jar` 重新核对），由原 `CarryWeightAgent.jar`（1.1.0）更名升级而来，整合以下运行时优化与调整：

1. **人物负重倍率 ×12（原 CarryWeightAgent）**
   - `BodyDamage.UpdateStrength`：按原版结算力量、状态与特质后，将玩家超重阈值乘 12（如 12→144、18→216、20→240）。
   - `ItemContainer.getCapacity`：放宽玩家主物品栏拾取容量至新阈值，不影响背包、箱子与车厢容量。
   - 注意：管理员上帝模式下原版 `BodyDamage.Update()` 跳过 `UpdateStrength()`，负重显示会回到原版值，属正常现象。
2. **容器树状重量缓存（ItemContainer / InventoryItem）**
   - 缓存 `ItemContainer.getContentsWeight()` 与 `ItemContainer.getCapacityWeight()`（`IsoPlayer` 的 `ghostMode`/`unlimitedCarry` 保持实时判断）。
   - 在 `ItemContainer` 的 18 个写方法与 `InventoryItem` 的 3 个改重/装备方法注入失效钩子，沿 `containingItem → getContainer()` 向上冒泡失效父容器链，同级未动过的嵌套子包直接复用缓存。
   - 叠加 `items.size()` 校验（捕获绕过写接口的直接列表修改）与 `300 ms` TTL 兜底（捕获食物腐烂、衣物淋湿、液体变化等被动改重）。
3. **配方收藏星标缓存（InventoryItem）**
   - 缓存 `InventoryItem.isFavouriteRecipeInput(IsoPlayer)` 结果（按 `(scriptItem, player)` 缓存 `500 ms`），避免绘制物品栏行时反复查 `ScriptManager`。
4. **背包容器包定位兜底（ContainerID.findObject，1.2.1 新增，仅客户端生效）**
   - `InventoryContainer` 类型包在玩家物品栏中找不到目标背包时：
     - 若包属于**其他玩家**（远端玩家背包内容本地本就不持有），静默丢弃，不再刷 `sendItemsToContainer: can't find inventory container with id=...` 错误；
     - 若包属于**本机玩家**（背包刚放到地上、客户端与服务端视图短暂不一致），回退搜索玩家脚下及周围 ±2 格地面物品中的同 ID 背包（含嵌套背包），找到即应用增删包，避免幽灵物品残留。
   - `WorldObject` 类型包在地面找不到目标背包时：回退检查本机玩家物品栏（背包刚被捡起）与包坐标周围 ±1 格地面。
   - 服务端（`GameClient.client == false`）完全保持原版行为与原版日志。
   - 不修改 `pzopt` 覆盖的 `Item` / `UIElement` / `UIManager` / `IsoGameCharacter`，`pzopt` 也未覆盖 `ContainerID`；不增删任何游戏类字段。
   - 例外：第 5 项的 `IsoPlayer` 也被 `pzopt` 整类覆盖。本补丁的 transformer 带 retransform 能力，会拿到 `pzopt` 覆盖后的字节码再加异常处理，所以对覆盖版同样生效；前提是覆盖版保留 `checkCanSeeClient(IsoPlayer)Z` 这个签名，若 `pzopt` 更新后改名或内联，启动日志会出现 `Expected 1 match in IsoPlayer.checkCanSeeClient` 且补丁不生效。部署后应在客户端日志确认 `Patched IsoPlayer.checkCanSeeClient` 一行。

5. **玩家可见性判断空贴图防护（IsoPlayer.checkCanSeeClient(IsoPlayer)，1.2.2 新增）**
   - 现象：玩家在渲染另一名玩家时，原版 `checkCanSeeClient` 会逐格检查两人之间格子上的物体，读取 `IsoObject.getSprite().getProperties()`；只要有一个物体的贴图为空，就抛 `NullPointerException`，异常在 `FBORenderCell` 渲染玩家那一步抛出，整帧后面的内容（UI、丧尸）都没画，表现为画面上 UI 和丧尸偶发消失，持续到那个物体消失或视线移开。
   - 改动：给这个方法整体加一个 `NullPointerException` 异常处理，捕获后按「看得见」返回 `true`；不改方法其余逻辑，不增删类的方法或字段（因此对已加载类的 retransform 也安全）。
   - 首次触发会输出一行 `IsoPlayer.checkCanSeeClient hit a NullPointerException ...`，退出统计里有 `canSeeSuppressed=N`。
   - 只是止住症状：产生空贴图物体的来源未查明。

6. **角色存档空数据保护（ServerPlayerDB.serverUpdateNetworkCharacterInt，1.2.3 新增，仅服务端生效）**
   - 现象：角色数据序列化失败（例如背包里的推车塞了约 1.08 MB，超出引擎的 1 MiB 缓冲上限）时，`NetworkCharacterData.buffer` 为 `null`，原版照样把 `data` 列写成 `NULL`，登出后整个角色存档被抹掉。
   - 改动：在 `serverUpdateNetworkCharacterInt(NetworkCharacterData)` 开头判断 `data.buffer == null`：是则向服务端日志打一行（带用户名和玩家名）并直接 `return`，不做任何 SQL（`UPDATE` 与 `INSERT` 分支同时跳过，数据库里原来的那一行保持不变）；`buffer` 非空时行为与原版完全相同。
   - 日志：`[MyZombieTweaks] character save skipped, serialized data missing (buffer == null); previous DB row kept for username=... player=... (skipped so far: N)`；退出统计里有 `characterSaveSkipped=N`。
   - 防护：只在方法名、描述符都精确匹配且方法体至少读一次 `NetworkCharacterData.buffer` 时才改，否则只打一行 `Expected 1 match in ServerPlayerDB...` / `no longer reads NetworkCharacterData.buffer; not patched` 并保持原类；转换过程出任何运行时异常也只打日志，不抛到游戏里。
   - 只是止住“存档被抹掉”这个后果：不放大引擎缓冲区，也不管序列化为什么失败（推车过大由 MOD 的 `MZTCartLoadGuard` 在拿起前拒绝）。
   - 行为测试（不需要游戏 jar）：`p1test/`，见下“构建与校验”，`tools/verify.sh` 已包含。

7. **物品名在写入时汉化（InventoryItem.setName / load、LuaManager.init，1.2.4 新增，仅联机客户端生效）**
   - 服务端为英文，`ItemStatsPacket`（食物每次状态更新）、`InventoryItem.save/load`（物品转移、重新同步）和 `SyncItemFieldsPacket` 会把英文名写回客户端已汉化的物品。
   - `setName` 入口与 `load` 返回前调用 `MyZombieTweaksRuntime.localizeItemName`：英文默认名 → 客户端默认名；已解过的（类型, 英文名）→ 记住的中文；未知 → 保留并排队。不在此调用 Lua（`load` 可能在加载线程）。
   - `LuaManager.init` 返回前在 Lua 环境放入 `MZTNative`：`prepare()` 读英文默认名表，`poll()` 取一个（物品, 英文名），`remember(物品, 英文名, 译文|nil)` 记住结果。`text(英文, 是否只查物品名)` 按英文反查客户端译文，`englishName(物品)` 返回该类型的英文默认名。每次 Lua 重置清空。翻译逻辑全部在 `MZTL10n` 的 Provider 里。
   - 名字钩子与第 2、3 项分两次独立变换，任一失配只影响自己；名字钩子未装上时不放 `MZTNative`，Lua 自动退回周期扫描。

8. **飞在高处的载具（BaseVehicle，1.2.5 新增，客户端与服务端都生效）**
   - 原因：`BaseVehicle.update()` 先把载具的 `z` 归 0，只有所在层或下一层有地板时才改成实际层；`breakingObjects`、`damageObjects`、撞人判断都按这个 `z` 查格子，所以直升机飞在 100 米高也会撞坏地面的东西。`isOnScreen()` 又固定按第 0 层投影，镜头升高后判定“不在画面内”，机身不画。
   - 改动：物理高度比 `z` 高出 1 层（2.45 米）以上算“在空中”。`shouldCollideWithCharacters()` 返回 `false`；`breakingObjects()` 清空已登记的物体与减速后返回；`damageObjects(float)` 直接返回；`isOnScreen()` 返回 `true`。自己乘坐的载具停在第 1 层以上时，`isOnScreen()` 也返回 `true`。其余情况走原方法。
   - 物体由服务端破坏，服务端必须装；画面修复只在客户端起作用。对 `pzopt` 覆盖版的 `BaseVehicle` 同样生效。方法或字段对不上时整类不改，日志打 `Unexpected BaseVehicle shape`。
   - 服务端的 `PZOServerEngine` 会先加载 `BaseVehicle`，所以启动时要对已加载的类重新转换；`server/scripts/acceptance.sh` 检查日志里有 `Patched BaseVehicle`，没有就验收失败。
   - 已知边界：引擎把服务端收到的高度截到 31 个物理单位（约 12.65 层），飞越第 11、12 层有地板的高楼时仍可能撞到该层物体。
   - 开关：`-Dmzt.airborneVehicles=0`（服务端关闭后上面的验收检查会失败，属预期）。行为测试：`airbornetest/`，`tools/verify.sh` 已包含（在服务端还会对真实 `BaseVehicle` 转换并校验）。

9. **近战打倒地目标时缺骨骼防护（CombatManager.DoSwingCollisionBoneCheck，1.2.6 新增）**
   - 现象：瞄准地面近战时，原版按 `Bip01_Head`、`Bip01_Spine` 等名字找骨骼；骨架没有该骨骼（如生化危机 MOD 的 `ZombieDog`，47 根骨骼）就得到 `-1` 并直接当数组下标，抛 `ArrayIndexOutOfBoundsException`，玩家被踢回主菜单。
   - 改动：下标为负时改用根骨骼 0；没有任何骨骼数据时按“没打中”返回 `-1`。找得到骨骼时与原版相同。
   - 已知边界：缺头部骨骼的目标，打中根骨骼会按击中头部计算。
   - `pzopt` 整类覆盖 `CombatManager`，方法签名相同，补丁同样生效。只有本机玩家近战时才会走到这里；服务端启动时不加载 `CombatManager`，启动日志里没有这一行是正常的。行为测试：`bonetest/`，`tools/verify.sh` 已包含。
10. **生化危机 BOSS 强化（ResidentEvilBOWs 的 `REZed`，1.2.7 新增）**
   - 光剑等近战武器一击的基础伤害封顶：暴君为最大生命的 10%，丽莎 8%，黑虎巨蛛 15%，X 先生、G 各形态和追踪者 20%。枪械和爆炸不封顶。该模组在封顶之后还会算弱点武器 ×1.5、近战打头 ×1.25 和韧性，实际最多约为上述数值的 1.9 倍。
   - 硬直或倒地之后 8 秒内不会再次硬直（爆炸除外），倒地之后 20 秒内不会再次倒地，不能一直压着打。
   - 只改这几种 BOSS；没有安装该模组时不生效。测试见 `bosstest/`。
11. **市电覆盖全地图（IsoGridSquare，1.2.11；取代 1.2.8 只管安瑞斯军营院子的版本）**
   - 现象：电网没停，原版也只给地图登记过的房间供市电。空地、玩家自己围起来的房间、名字带 `derelict` 的废弃房间、`NoPower` 区域都没电，同一个基地里有的房间有电有的没有。
   - 改动：电网没停时，`haveElectricity()` 对每个格子返回有电，`isNoPower()` 返回否；灯、冰箱、收音机、充电器、加油机和模组都问这两个方法。全镇停电后恢复原版规则，要靠发电机。结果缓存 1 秒。
   - 不变：路灯白天不亮；没灯泡、被关掉的灯不会自己亮；改用电池的灯照样耗电池。
   - 空地上的电器仍会算进附近发电机的负载；现网 `GeneratorFuelConsumption = 0`，没有影响。
   - 服务端和客户端都要装，`pzopt` 的覆盖类同样适用。开关：`-Dmzt.mainsEverywhere=0`。测试见 `powertest/`。
12. **保留光剑模组在本机生成的敌人（`MZTNative.keepZombie`，1.2.8 新增）**
   - 现象：联机时客户端自己生成的僵尸没有服务端编号，几秒后被游戏当成失效僵尸删掉；光剑模组的决斗对手、枪手和 BOSS 因此一出现就消失。
   - 改动：只提供一个 Lua 函数，由我们自己维护的光剑模组对它生成的敌人逐个调用，把该僵尸登记为本机所有。已有服务端编号的僵尸、单机游戏不受影响。
   - 与物品名本地化互不依赖：关掉 `mzt.localizeNames` 时仍然可用。测试见 `keeptest/`。
13. **安瑞斯军营的房间对回存档里的房子（`IsoMetaGrid$MetaGridLoaderThread.loadCell`，1.2.9 新增）**
   - 现象：地图作者把军营那栋房子往南挪了 3 格，而存档里的房子还在原处。游戏按地图判断哪里是房间，于是北边一排房间和东侧小间都“不是房间”：墙上的开关按不动，灯不亮。
   - 改动：读地图时，把这栋房子的 24 个房间（地面层和地下层各 12 个）往北移回 3 格。只认表里坐标完全相同的房间，作者再改地图时不会移错；那时启动日志没有 `24 rooms match the saved house again`，`server/MZTAnruisiBase.lua` 会打 `WARN`，需要更新 `BASE_ROOMS`。
   - 服务端和客户端都要装；`pzopt` 的覆盖类同样适用。**重置世界后必须删掉本项**（新世界的房子和地图一致）。
   - 1.2.10：在客户端上，这个类加载时游戏日志还不能写，打印“已打补丁”会抛错，补丁跟着作废，灯因此不亮。现在所有日志都走 `say` / `warn`，写不了就留到 Lua 启动时补写（带 `(logged late)`）。**在类转换器里不得直接用 `System.out` / `System.err`。**
   - 开关：`-Dmzt.baseRooms=0`。测试见 `roomtest/`。

14. **楼梯视野（`StairView`，1.2.12 新增，仅客户端）**
   - 现象：游戏只画角色所在的那一层，爬到楼梯顶之前看不到楼上，楼梯口的僵尸会突然出现。
   - 改动：在楼梯上、朝上走、头部高过上一层地板时，绘制世界的这段时间把角色当作站在上一层，于是上层的房间、家具和墙壁提前画出来；角色本身仍画在楼梯上。下楼、乘车时不变。画完立即放回原位，出错也会放回，存档和联机同步用的位置不受影响。
   - 来源：移植自 Staircast 1.2.0（https://github.com/copiumsawsed/pz-Staircast，提交 ac99ae3，工坊 3684713089，作者 copiumsawsed）。`StairView.java` 按 LGPL v3 授权，许可证在 `licenses/`，打包时放进 jar 的 `META-INF/licenses/`。上游更新由 `tools/release/upstream_check.py` 检查（仓库根 `upstream.json`）。
   - 与原模组的不同：不依赖 ZombieBuddy；进出方法时保存并还原角色的实际位置；`pzopt` 在自己的线程里算视野多边形，画角色之前先等它算完。检测到 Staircast 或 Peek a View 启用时自动让给它们。
   - 楼梯顶上方那一格没有房间时，会在本机补上旁边房间的编号（沿用原模组做法），只影响本机显示。
   - 5 个绘制类任何一个对不上就整项停用，日志打 `the next floor is not shown from the stairs`；运行中出错打 `Stair view switched off` 并停用到重启游戏。第一次生效时打 `Stair view: drawing the next floor for the first time`。
   - 装了 `pzopt` 时另接它的 `TorchSource.renderFrame`，让它的手电和游戏的手电一样，只在楼梯最上面一段照到楼上；这一处对不上只打一行日志，其余照常。
   - 服务端不需要，`server/manifest.json` 里用 `tsc.stairView=0` 关掉（`prepare.py` 只接管 `tsc.` 开头的参数，所以沿用这个前缀）。客户端开关：`-Dtsc.stairView=0`。测试见 `stairtest/`；`stairtest/stub` 也是编译 `StairView.java` 用的桩类，不进 jar。`pzopt` 更新后，把客户端的 `pzopt` 目录拷到服务端，用 `PZOPT_OVERRIDES=<pzopt 目录>/overrides bash tools/verify.sh` 再核对一次。

## 构建与校验

使用 JDK 25，在本目录执行：

```sh
mkdir -p build
javac --release 24 -implicit:none -sourcepath stairtest/stub -d build MyZombieTweaksRuntime.java MyZombieTweaksAgent.java StairView.java
mkdir -p build/META-INF && cp -r licenses build/META-INF/licenses && cp StairView.java build/META-INF/licenses/
jar --create --file MyZombieTweaks.jar --manifest MANIFEST.MF -C build .
```

ServerPlayerDB 补丁的行为测试（桩类 + 真 transformer + `ClassFile.verify` + 加载运行，无需游戏 jar；`tools/verify.sh` 第 5a 段自动运行）：

```sh
mkdir -p t/agent t/stub t/test
javac --release 24 -d t/agent MyZombieTweaksRuntime.java MyZombieTweaksAgent.java
javac --release 24 -d t/stub p1test/zombie/savefile/ServerPlayerDB.java
javac --release 24 -cp t/agent -d t/test p1test/TestServerPlayerDbPatch.java
java -Xverify:all -cp t/agent:t/test TestServerPlayerDbPatch t/stub
```

带真实 `projectzomboid.jar` 运行字节码校验与单元测试：

```sh
mkdir -p testbuild
javac --release 24 -cp "/path/to/projectzomboid.jar:/path/to/java/*:MyZombieTweaks.jar" -d testbuild TestMyZombieTweaksAgent.java
# 工作目录需有游戏的 stdlib.lua 与 media/lua/shared/Translate（物品名用例会真的执行 LuaManager.init）
java -Xverify:all -Dmzt.weightCacheMs=50 -Dmzt.l10nLua=../../mods/MyZombieTweaks/common/media/lua/shared/MZTL10n.lua -javaagent:MyZombieTweaks.jar -cp "testbuild:/path/to/projectzomboid.jar:/path/to/java/*" TestMyZombieTweaksAgent
```

## 启用、开关与回滚

Windows 客户端将 `MyZombieTweaks.jar` 放到游戏目录（与 `ProjectZomboid64.exe` 同级），Steam 启动选项放在 ZombieBuddy 参数后、`--` 前：

```text
-agentlib:zbNative -javaagent:MyZombieTweaks.jar --
```

可选 JVM 系统属性（应急开关）：
- `-Dmzt.weightCacheMs=0`：关闭容器重量缓存（默认 `300` ms）
- `-Dmzt.favCacheMs=0`：关闭配方收藏星标缓存（默认 `500` ms）
- `-Dmzt.localizeNames=0`：关闭物品名写入时汉化，退回 Lua 周期扫描

楼梯视野的 5 个类在进入世界时另打 5 条 `Patched <类名>: stair view (N hooks)`。

启动成功日志应包含 9 条补丁记录（客户端；装有 Resident Evil BOWs 时，BOSS 类加载后再多 1 条）；服务端加载 `ServerPlayerDB` 时再多 1 条：
- `[MyZombieTweaks] Patched BodyDamage.UpdateStrength: player carry x12`
- `[MyZombieTweaks] Patched ItemContainer.getCapacity: player pickups use carry threshold`
- `[MyZombieTweaks] Patched ItemContainer: weight cache (ttl=300ms, capHooks=2, mutatorHooks=18)`
- `[MyZombieTweaks] Patched InventoryItem: weight invalidation (3 hooks) + fav-recipe cache (ttl=500ms)`
- `[MyZombieTweaks] Patched InventoryItem: names localized on setName/load (client only)`
- `[MyZombieTweaks] Patched LuaManager.init: MZTNative bridge (client only)`（连接服务器时再出现 `English item names: N loaded in M ms`）
- `[MyZombieTweaks] Patched ContainerID.findObject: client bag fallback + remote player error suppression`
- `[MyZombieTweaks] Patched IsoPlayer.checkCanSeeClient(IsoPlayer): null-sprite NPE guard`
- `[MyZombieTweaks] Patched BaseVehicle: airborne vehicles skip ground collisions and stay drawn`
- `[MyZombieTweaks] Patched REZed: Resident Evil bosses limit melee hits, flinches and falls`（装有 Resident Evil BOWs 时）
- `[MyZombieTweaks] Patched ServerPlayerDB.serverUpdateNetworkCharacterInt: skip save when buffer is null (keep previous row)`（仅服务端）

退出时若产生过缓存查询或背包兜底，将输出一行统计 `[MyZombieTweaks] cache stats: ... containerRecovered=N remoteSuppressed=M canSeeSuppressed=K`。
