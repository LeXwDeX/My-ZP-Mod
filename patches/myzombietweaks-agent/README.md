# MyZombieTweaks Java Agent（MyZombieTweaks.jar）

`MyZombieTweaks.jar` 1.2.1 面向 Project Zomboid Build 42.22.2，由原 `CarryWeightAgent.jar`（1.1.0）更名升级而来，整合以下运行时优化与调整：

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

## 构建与校验

使用 JDK 25，在本目录执行：

```sh
mkdir -p build
javac --release 24 -d build MyZombieTweaksRuntime.java MyZombieTweaksAgent.java
jar --create --file MyZombieTweaks.jar --manifest MANIFEST.MF -C build .
```

带真实 `projectzomboid.jar` 运行字节码校验与单元测试：

```sh
mkdir -p testbuild
javac --release 24 -cp "/path/to/projectzomboid.jar:/path/to/java/*:MyZombieTweaks.jar" -d testbuild TestMyZombieTweaksAgent.java
java -Xverify:all -Dmzt.weightCacheMs=50 -javaagent:MyZombieTweaks.jar -cp "testbuild:/path/to/projectzomboid.jar:/path/to/java/*" TestMyZombieTweaksAgent
```

## 启用、开关与回滚

Windows 客户端将 `MyZombieTweaks.jar` 放到游戏目录（与 `ProjectZomboid64.exe` 同级），Steam 启动选项放在 ZombieBuddy 参数后、`--` 前：

```text
-agentlib:zbNative -javaagent:MyZombieTweaks.jar --
```

可选 JVM 系统属性（应急开关）：
- `-Dmzt.weightCacheMs=0`：关闭容器重量缓存（默认 `300` ms）
- `-Dmzt.favCacheMs=0`：关闭配方收藏星标缓存（默认 `500` ms）

启动成功日志应包含 5 条补丁记录：
- `[MyZombieTweaks] Patched BodyDamage.UpdateStrength: player carry x12`
- `[MyZombieTweaks] Patched ItemContainer.getCapacity: player pickups use carry threshold`
- `[MyZombieTweaks] Patched ItemContainer: weight cache (ttl=300ms, capHooks=2, mutatorHooks=18)`
- `[MyZombieTweaks] Patched InventoryItem: weight invalidation (3 hooks) + fav-recipe cache (ttl=500ms)`
- `[MyZombieTweaks] Patched ContainerID.findObject: client bag fallback + remote player error suppression`

退出时若产生过缓存查询或背包兜底，将输出一行统计 `[MyZombieTweaks] cache stats: ... containerRecovered=N remoteSuppressed=M`。
