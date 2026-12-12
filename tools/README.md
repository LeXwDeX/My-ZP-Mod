# MyZombieTweaks 开发环境（33.110 / dev-110）

来源仓库：`git@github-my-zp-mod:LeXwDeX/My-ZP-Mod.git`（SSH 别名走 `/root/.ssh/id_ed25519_my_zp_mod`）
工作副本：`/srv/My-ZP-Mod`（完整历史，非 shallow）
兼容软链（Dev-110）：`/home/suntao/projects/My-ZP-Mod -> /srv/My-ZP-Mod`、`/srv/mzt-tools -> /srv/My-ZP-Mod/tools`（部分历史测试脚本写死了旧绝对路径）

## 工具链（已装、已实测）

| 组件 | 版本 | 位置 | 为什么是这个 |
|---|---|---|---|
| Lua / luac | 5.1.5 | `/usr/bin/lua5.1`、`/usr/bin/luac5.1` | PZ Build 42 运行时是 Lua 5.1（Kahlua）；`luac5.1 -p` 是语法闸门 |
| JDK | 25.0.5.1 | `/opt/jdk25/usr/lib/jvm/java-25-openjdk-amd64` | agent 用 `javac --release 24`，编译产物 class major=68；系统默认 java 仍是 21，未改 update-alternatives |
| Python | 3.x（系统自带） | `/usr/bin/python3` | `python3 -m json.tool` 校验翻译 JSON |
| git | 2.43.0 | 系统包 | 拉取/提交 |

Lua 规则（仓库 AGENTS.md §4.2）：目标环境 Lua 5.1；每个改动的 `.lua` 必须过 `luac5.1 -p`；全仓不得出现 Kahlua 缺失的**裸全局 `next()`**；不硬编码中文，显示文本走翻译 key。

## 脚本

| 脚本 | 作用 |
|---|---|
| `verify.sh` | 交付前闸门：工作区/origin 同步、`luac5.1 -p` 全部 Lua、裸 `next()` 扫描、JSON 校验、`git diff --check`、Java 源码重编后与仓库 jar 逐 class 比对、13 个 Lua 测试用例 |
| `build-jar.sh` | 只重编 jar 并比对；`--write` 才覆盖仓库 jar（改版本请同步改 `MANIFEST.MF`） |
| `package.sh` | 生成 `dist/MyZombieTweaks-<版本>.zip`，结构固定 `mods/MyZombieTweaks/**` + `MyZombieTweaks_jar/MyZombieTweaks.jar`，输出字节数/SHA-256/文件数；`--label sim` 生成 `MyZombieTweaks-<版本>-sim.zip`，仅用于非发布演练，禁止写入 NAS、发布包或正式服 |
| `../server/build.sh` | 服务端 agents：逐个重编比对入库 jar，按 `server/manifest.json` 校验 SHA-256，产出 `dist/server-bundle/` |

`verify.sh` 第 5b 段会调用 `server/build.sh`，所以 `tools/` 与 `server/` 必须一起改、一起提交。

## 日常流程

```bash
cd /srv/My-ZP-Mod
git pull                       # 先让代码最新
bash /srv/mzt-tools/verify.sh  # 必须看到 VERIFY_OK
bash /srv/mzt-tools/package.sh # 产出 dist/MyZombieTweaks-<版本>.zip
```

## 已知坑

- `git clone git@github.com:...` 会 publickey 失败——key 绑定在 `Host github-my-zp-mod`，必须用别名 URL。
- `/opt/jdk25` 是 deb 解包，`conf/security/java.security` 原本是指向 `/etc/java-25-openjdk/...` 的悬空软链，已用实体文件替换；重新解包时要重做这一步。
- `tests/container_overlay_listener.lua`、`tests/inventory_batch_fix.lua`、`tests/reload_timing_xp.lua` 写死了 `/home/suntao/projects/My-ZP-Mod/...`；`tests/world_container_sync.lua` 需要把 lua 根目录作为 `arg[1]` 传入。前者靠软链兼容，后者由 `verify.sh` 自动传参。上游修掉后这两条即可删除。