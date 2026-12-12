# GeneratorWearAgent

服务端 Java agent：把发电机每小时磨损判定从原版概率改成 1/10,000,000（几乎不磨损）。

- 目标类：`zombie/iso/objects/IsoGenerator`，先校验类文件 SHA-256（`c5c58877…`），不匹配就原样放行并打日志。
- 注入通道：`JAVA_TOOL_OPTIONS`（不是 `vmArgs`），由 `server/manifest.json` 的 `inject: java_tool_options` 决定。
- 构建：`bash server/build.sh`（`javac --release 24`，产物须与入库 jar 的 class 逐字节一致）。
- 版本：1.0.0（2026-12-12 从归档恢复源码并纳入 git）。
