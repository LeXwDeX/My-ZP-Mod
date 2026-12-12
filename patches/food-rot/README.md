# FoodRotAgent

服务端 Java agent：把食物腐烂速度常量 `0.4f` 改成 `0.06666667f`（约 1/6），等价于沙盒 `FoodRotSpeed=5` 的最慢档再放慢。

- 目标类：`zombie/inventory/types/Food`，按字节模式替换；模式不存在时放弃修改并打日志（游戏更新后不会误伤）。
- 注入通道：`vmArgs`（`/deploy/FoodRotAgent.jar`）。
- 构建：`bash server/build.sh`（`javac --release 24`）。
- 版本：1.0.0（2026-12-12 从归档恢复源码并纳入 git；线上旧 jar 为 Java 17 目标，行为经 `javap` 比对一致）。
