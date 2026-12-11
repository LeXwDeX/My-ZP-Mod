# MyZombieTweaks Java Agent（MyZombieTweaks.jar）

`MyZombieTweaks.jar` 1.2.0 面向 Project Zomboid Build 42.22.2，由原 `CarryWeightAgent.jar`（1.1.0）更名升级而来，整合以下运行时优化与调整：

1. **人物负重倍率 ×12（原 CarryWeightAgent）**
   - `BodyDamage.UpdateStrength`：按原版结算力量、状态与特质后，将玩家超重阈值乘 12（如 12→144、18→216、20→240）。
   - `ItemContainer.getCapacity`：放宽玩家主物品栏拾取容量至新阈值，不影响背包、箱子与车厢容量。
2. **容器树状重量缓存（ItemContainer / InventoryItem）**
   - 缓存 `ItemContainer.getContentsWeight()` 与 `ItemContainer.getCapacityWeight()`（`IsoPlayer` 的 `ghostMode`/`unlimitedCarry` 保持实时判断）。
   - 在 `ItemContainer` 的 18 个写方法与 `InventoryItem` 的 3 个改重/装备方法注入失效钩子，沿 `containingItem → getContainer()` 向上冒泡失效父容器链，同级未动过的嵌套子包直接复用缓存。
   - 叠加 `items.size()` 校验（捕获绕过写接口的直接列表修改）与 `300 ms` TTL 兜底（捕获食物腐烂、衣物淋湿、液体变化等被动改重）。
3. **配方收藏星标缓存（InventoryItem）**
   - 缓存 `InventoryItem.isFavouriteRecipeInput(IsoPlayer)` 结果（按 `(scriptItem, player)` 缓存 `500 ms`），避免绘制物品栏行时反复查 `ScriptManager`。
   - 不修改 `pzopt` 覆盖的 `Item` / `UIElement` / `UIManager` / `IsoGameCharacter`，不增删任何游戏类字段。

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
javac --release 24 -cp /path/to/projectzomboid.jar:MyZombieTweaks.jar -d testbuild TestMyZombieTweaksAgent.java
java -Xverify:all -Dmzt.weightCacheMs=50 -javaagent:MyZombieTweaks.jar -cp /path/to/projectzomboid.jar:testbuild TestMyZombieTweaksAgent
```

## 启用、开关与回滚

Windows 客户端将 `MyZombieTweaks.jar` 放到游戏目录（与 `ProjectZomboid64.exe` 同级），Steam 启动选项放在 ZombieBuddy 参数后、`--` 前：

```text
-agentlib:zbNative -javaagent:MyZombieTweaks.jar --
```

可选 JVM 系统属性（应急开关）：
- `-Dmzt.weightCacheMs=0`：关闭容器重量缓存（默认 `300` ms）
- `-Dmzt.favCacheMs=0`：关闭配方收藏星标缓存（默认 `500` ms）

启动成功日志应包含 4 条补丁记录：
- `[MyZombieTweaks] Patched BodyDamage.UpdateStrength: player carry x12`
- `[MyZombieTweaks] Patched ItemContainer.getCapacity: player pickups use carry threshold`
- `[MyZombieTweaks] Patched ItemContainer: weight cache (ttl=300ms, capHooks=2, mutatorHooks=18)`
- `[MyZombieTweaks] Patched InventoryItem: weight invalidation (3 hooks) + fav-recipe cache (ttl=500ms)`

退出时若产生过缓存查询，将输出一行统计 `[MyZombieTweaks] cache stats: ...`。
