# SnowRampAgent

服务端 Java agent：新下的雪在一个游戏小时内分 5 步铺开，不再整点整片突变。只装服务端，客户端不用更新。

- 目标：`zombie/iso/weather/ClimateManager.updateSnow()`（42.23.0）。原版整点一次性把 `snowFracNow` 设为 `min(1, snowStrength/7.5)`；服务端每 10 个游戏分钟把 `snowFracNow` 发给客户端，客户端每帧按它画地面。
- 做法：在方法最后一个 `return` 前调用 `SnowRampAgent.next`，整点原版写入的值当作目标，增量在 :10、:20、:30、:40、:50 平均加上，:50 到达原版的值；每步至少 2%，变化小时步数更少。
- 不动：`snowStrength`（真实雪量，进存档）、减少（按原版立即生效，由 ImmersiveSnow 分档显示）、强制下雪。服务端启动后的第一次更新总被原版当成整点、直接写入完整雪量，所以在方法开头先记下存档里的 `snowFracNow`，重启后从那里接着铺。
- 防护：不写死原版的 7.5 等常量；补丁用到的每个字段和方法都必须已被原类以相同类型使用，且 `updateSnow` 恰有 3 个 `return`，否则不改类，只打一行 `ClimateManager left unchanged: ...`。
- 注入通道：`vmArgs`（`/deploy/SnowRampAgent.jar`）。停用：从 `server/manifest.json` 去掉该项，重跑 `prepare.py` 并重启。
- 构建：`bash server/build.sh`（`javac --release 24`）。测试：`test/TestSnowRamp.java`（桩类 + 真 transformer，`tools/verify.sh` 第 5a-2 段自动运行；在服务端还会对真实 `ClimateManager` 做转换和字节码校验）。
- 启动日志：`[SnowRampAgent] Patched ClimateManager.updateSnow: new snow builds up over the hour`。
- 版本：1.0.0（2026-12-23）。
