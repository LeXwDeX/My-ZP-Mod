# 服务端制品层（server/）

服务端不是“一个 MOD”，而是四类资产，必须一起版本化：

| 类别 | 位置 | 说明 |
|---|---|---|
| MOD Lua | `mods/MyZombieTweaks/` | 走 `mzt-tools/verify.sh` + `package.sh`，发布到 NAS |
| JVM agents | `patches/*/` 源码 + `server/manifest.json` | 本目录，`build.sh` 校验并产 bundle |
| 启动配置 | `server/scripts/prepare.py` 生成 `server/ProjectZomboid64.json` | 由 manifest 驱动，禁止手改 vmArgs |
| 运维脚本 | `server/scripts/` | 单一来源，prod / test 共用，靠 `PZ_ROOT` 区分 |

## manifest.json

唯一事实源。每个 agent 记录 `name / version / jar / location / inject / arg / args / order / origin / sha256`：

- `inject: vmargs` → 写进 `ProjectZomboid64.json` 的 `vmArgs`
- `inject: java_tool_options` → 写进 `deploy/java-tool-options.env`，由 `start.sh` source（`GeneratorWearAgent` 走这条）
- `origin: patches/...` → 自研，`build.sh` 重编比对；`third-party` / `workshop:<id>` → 只登记哈希，不入库
- `sha256` 不符时 `prepare.py` 直接拒绝运行，杜绝“jar 改名了、配置没改”

## 脚本环境变量

所有脚本从自身位置推导 `PZ_ROOT`，不再写死 `/DATA/AppData/ProjectZomboid*`；服务器名没显式给就从 `compose.yaml` 的 `command: ["-servername", "..."]` 解析。

| 变量 | 默认 | 用途 |
|---|---|---|
| `PZ_ROOT` | 脚本上级目录 | 正式服 / 测试服根 |
| `PZ_SERVER_NAME` | 解析 compose | ini 文件名、存档目录名 |
| `PZ_MANIFEST` | `<root>/deploy/server-manifest.json` | 清单路径 |
| `PZ_XMS` / `PZ_XMX` | manifest `jvm` | 堆大小（测试服可覆盖） |
| `PZ_SKIP_PAUSE=1` | 关 | 验收时跳过 2.5 分钟的暂停测试 |

## 日常

```bash
bash server/build.sh                 # 重编比对 + 生成 dist/server-bundle/（含 SHA256SUMS）
python3 server/scripts/prepare.py    # 按 manifest 重写 vmArgs + java-tool-options.env
```

部署时把 `dist/server-bundle/deploy/*` 与 `server/scripts/*` 同步到服务端 `/deploy/`，再跑一次 `prepare.py`（`PZ_ROOT` 指向目标服）。

## 已知边界

- `install.sh`、`fix-workshop-case.sh` 在容器内执行，路径是容器路径，不存在 prod/test 差异。
- `restore-after-test.sh`、`verify-restored.sh` 是正式服灾难恢复脚本，仍含正式服路径，改动前先看内容。
- `PZOServerEngine.jar`（PZO 4.7.3，2026-12-15 起；放在服务器 `server/` 下）与 `ZombieBuddy.jar`（工坊 3619862853）是第三方二进制，只登记版本与哈希，不随 bundle 分发。
