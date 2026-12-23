# PzoBridgeGuardAgent

服务端 Java agent：不让 PZOServerEngine 4.7.3 从自己的线程执行 Lua。只装服务端，客户端不用更新。

- 问题：`PZOEngineBridge.initialize()` 启动线程 `PZO-Kahlua-Bridge-Hook`，把 `attemptAttach(true)` 交给 `GameThreadQueue`。这个队列只有客户端主循环会取；专用服务器上等 60 秒没人取，就在该线程里直接执行 Lua。Kahlua 不是线程安全的，主线程此时若也在执行 Lua（启动慢于 60 秒时正好在加载模组），其中一方会随机报错。
- 为什么可以去掉：这个线程给服务端加的只有客户端界面（主菜单勾选框 `PZOBetaUI`、提示窗 `PZOLuaModNotice`）。`PZOEngine` 全局变量已由 `onLuaEnvCreated()` 在主线程、加载模组之前绑定，不受影响。
- 做法：把线程体 `lambda$initialize$0()` 换成直接返回，线程启动后立即结束；其他方法不动。4.7.3 没有关闭它的开关。
- 防护：线程体必须是静态方法且调用 `GameThreadQueue.runOnGameThread`，并且 `onLuaEnvCreated()` 必须调用 `attemptAttach`，否则不改类，只打一行 `PZOEngineBridge left unchanged: ...`。
- 注入通道：`java_tool_options`。必须早于 PZO 的 premain（它会加载目标类），`vmArgs` 里 PZO 排第一，所以不能放 `vmArgs`。
- 何时删除：官方在 PZO 5.0.3 修复（PZO-Launcher issue 107）。升级到 5.0.3 或更高时，从 `server/manifest.json` 去掉该项，重跑 `prepare.py` 并重启。
- 构建：`bash server/build.sh`（`javac --release 24`）。测试：`test/TestPzoBridgeGuard.java`（桩类 + 真 transformer；在服务端还会对真实 `PZOServerEngine.jar` 做转换和校验），由 `tools/verify.sh` 自动运行。
- 启动日志：`[PzoBridgeGuard] Patched PZOEngineBridge: PZO-Kahlua-Bridge-Hook no longer runs Lua`。
- 版本：1.0.0（2026-12-24）。
