# GeneratorWearAgent

服务端 Java agent：把发电机每小时磨损判定从原版概率改成 1/10,000,000（几乎不磨损）。

- 目标类：`zombie/iso/objects/IsoGenerator`，先校验类文件 SHA-256，不匹配就原样放行并打 `[GeneratorWear] Disabled: unverified IsoGenerator class fingerprint`；生效时启动日志有 `[GeneratorWear] Enabled: hourly wear roll 1/10000000`。
  - Build 42.23.0（revision `bda9fe80f6`）：`38e28010…e9dd`（当前）。
  - Build 42.22：`c5c58877…cbc7`（已不适用）。
- 注入通道：`JAVA_TOOL_OPTIONS`（不是 `vmArgs`），由 `server/manifest.json` 的 `inject: java_tool_options` 决定。
- 构建：`bash server/build.sh`，本 agent 用 `javac --release 25`（其余 agent 仍是 24），产物须与入库 jar 的 class 逐字节一致。入库 jar 是正式服 `deploy/GeneratorWearAgent.jar` 原件（sha256 `5ac57ab7…e9e4`），jar 清单是 `Manifest-Version`、`Premain-Class` 加 `jar` 工具写的 `Created-By`，没有 `Implementation-Version`，也没有 `Can-Retransform-Classes`（agent 只 `addTransformer`，不 retransform，不需要）；本目录 `MANIFEST.MF` 是前两行。`build.sh` 比对 class 时忽略 `META-INF`。
- 游戏更新后：先算新 `java/projectzomboid.jar` 里 `IsoGenerator.class` 的 SHA-256，确认 `update()V` 里仍只有一处 `slot 7` 的加载，再改指纹、重编、更新 jar 与 manifest 哈希，并在测试服看到 `Enabled` 日志后才上正式服。
- 版本：1.0.0。2026-12-12 从归档恢复源码并纳入 git；2026-12-15 游戏升到 42.23.0 时在仓库外按新指纹重编并部署到正式服（备份 `/DATA/Backup/ProjectZomboid/manual-generatorwear-42.23-20261215T122548Z/`），2026-12-20 回收入库。
