# MyZombieTweaks 人物负重倍率

CarryWeightAgent 1.0.0 对应 MyZombieTweaks 0.2.8，已针对 Project Zomboid 42.22.2 编译。
游戏算完力量、状态扣减和特质倍率后，补丁将人物的超重阈值乘 1.5 并四舍五入。
例如 12 变 18，15 变 23，18 变 27，20 变 30。物品重量、背包和车厢容量由现有规则处理。
原版负重行走获得力量经验的门槛仍是人物阈值的一半。

## 构建

使用 JDK 25，在本目录执行：

```sh
mkdir -p build
javac --release 24 -d build CarryWeightAgent.java
jar --create --file CarryWeightAgent.jar --manifest MANIFEST.MF -C build .
```

## 启用和回滚

联机时将同一个 JAR 加载到服务端和每台客户端，两端继续使用同版 MyZombieTweaks。
服务端将 JAR 放在部署目录下，追加 `-javaagent:/deploy/CarryWeightAgent.jar` 到 Java
启动参数，专用服的启动配置生成器也需要保留该参数。

Windows 客户端将 JAR 放到游戏目录，与 `ProjectZomboid64.exe` 同级。在 Steam 游戏属性的
启动选项中，将负重补丁放在现有 ZombieBuddy 参数后、`--` 前，例如：

```text
-agentlib:zbNative -javaagent:CarryWeightAgent.jar --
```

保留本机现有的 `ProjectZomboid64.json` 与其它启动选项。备用启动使用
`ProjectZomboid64.bat`，应在 `_JAVA_OPTIONS` 中保持同样的参数顺序。ZombieBuddy
的原生加载器会先加载 Windows JVM 所需的 DLL，否则 Java 补丁可能在游戏日志建立前退出。

回滚时移除正在使用的启动入口中的负重补丁参数，保留已有的 ZombieBuddy 设置。
倍率在运行时计算，角色存档无需转换。

成功应用时日志打印 `Patched BodyDamage.UpdateStrength: player carry x1.5`。
补丁只匹配原版计算中的玩家特质乘法及其写入，匹配失败时记录日志并沿用原版计算。
游戏更新后应重新核对该日志和实际超重边界。
