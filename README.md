# My-ZP-Mod

Project Zomboid Build 42 自用 MOD 与服务器补丁主仓库。

这个仓库以后作为唯一主仓库维护；`My-ZP-Chs` 是汉化包仓库，不是本仓库的一部分。

## 开发规范

改 MOD、Lua、翻译 JSON、物品脚本、客户端包或做交付前，先读 [AGENTS.md](AGENTS.md)。它包含分析、原则、汉化、CODE_REVIEW、FIX 和交付流程。

## 目录

```text
mods/
  TimeScaleCompensation/     # 客户端/服务端共用的主 MOD（当前 0.1.41）
patches/
  nutrition-scale/           # 服务端 Java agent 补丁（客户端不需要安装）
CHANGELOG.md
```

## 当前补丁：nutrition-scale

`patches/nutrition-scale` 是独立的服务端 Java agent 补丁，不是通过 PZ `Mods` 列表加载的
Lua MOD。它解决的是：

- `Nutrition.update()` 由专用服执行；
- `TimeScaleCompensation` 里原来的 `adjustNutrition` 挂在 Client-only 的
  `OnPlayerUpdate` 上，服务端远程玩家不会触发；
- 结果是卡路里、碳水、脂肪、蛋白质一直按未缩放原版速度下降。

补丁在服务端类加载时把 `Nutrition` 的六个自然消耗常量统一缩放到原版的 **5%**，
也就是在未缩放原版速度上再慢 **20 倍**：

- 卡路里：正常/运动/睡眠三个基数
- 碳水、脂肪、蛋白质各一个基数

只改自然消耗；吃东西增加营养不受影响。客户端不安装、不更新文件。

默认缩放系数是 `0.05`，可通过服务端 JVM 参数覆盖：

```text
-Dtsc.nutritionScale=0.05
```

部署方式、验证方法和回滚点见
[patches/nutrition-scale/README.md](patches/nutrition-scale/README.md)。

## 状态边界

- 本仓库中的 `TimeScaleCompensation` 源码版本仍是 **0.1.41**，包含 VHS Queue 并入、VHS 分类播放/控制台、VHS 全部聊天/诊断文案汉化、物品名统一、库存同步修复、WaterPipes 泵消耗平衡和车辆电瓶充电倍率；客户端需要用同一版本整包替换。
- 补丁尚未写入正式服启动参数；正式服部署/重启必须另行确认。
- 不在正式环境做首次测试；先在测试实例或维护窗口验证。
- 不修改签名 jar。Java agent 在类加载时改内存中的 `Nutrition` 常量。

## 构建与离线验证

```bash
cd patches/nutrition-scale
javac --release 21 -d build NutritionScaleAgent.java TestNutritionScale.java
jar cfm NutritionScaleAgent.jar MANIFEST.MF \
  -C build NutritionScaleAgent.class \
  -C build 'NutritionScaleAgent$Transformer.class'
java -javaagent:NutritionScaleAgent.jar -version
java -cp build TestNutritionScale /path/to/Nutrition.class /tmp/Nutrition.patched.class
```

`TestNutritionScale` 必须输出 `TEST_OK`，并确认六个旧常量各出现 0 次、六个新常量各出现 1 次。