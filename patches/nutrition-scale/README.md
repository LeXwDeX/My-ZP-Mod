# nutrition-scale

服务端 Java agent：把 `zombie.characters.BodyDamage.Nutrition` 的自然营养消耗缩放到
原版的 **5%**（未缩放速度上慢 **20 倍**）。

这是服务器补丁，不是 PZ `Mods` 列表里的 Lua MOD。不要在 `MyZombie.ini` 的
`Mods=` / `WorkshopItems=` 中加入它；客户端不需要任何文件。

## 根因

- `Nutrition.update()` 只在专用服执行（`GameClient.client == false`）。
- 旧版 `TimeScaleCompensation`（现 `MyZombieTweaks`）的 `adjustNutrition` 注册在 `Events.OnPlayerUpdate`。
- B42 多人中 `OnPlayerUpdate` 只对本地玩家触发；专用服上的远程玩家不会触发它。
- 所以四项营养实际一直按未缩放原版速度下降；调试日志里的 `factor=0.035` 没有参与。

## 修改内容

在 `Nutrition` 类加载时替换六个常量；如果另一个 Java agent 在本 agent 之前已经加载了
`Nutrition`，本 agent 会在 `premain` 中扫描已加载类并执行一次 retransform，避免因为 agent
参数顺序而漏补丁（`Can-Retransform-Classes: true`）。

| 字段 | 原值 | 缩放后 |
| --- | ---: | ---: |
| 碳水/游戏秒 | 0.0035 | 0.000175 |
| 脂肪/游戏秒 | 0.00113 | 0.0000565 |
| 蛋白质/游戏秒 | 0.00086 | 0.000043 |
| 卡路里（正常） | 0.016 | 0.0008 |
| 卡路里（运动基数） | 0.13 | 0.0065 |
| 卡路里（睡眠） | 0.003 | 0.00015 |

这些常量只控制自然消耗；食物、饮料和管理员修改走其他代码路径，不会被缩小。

## 部署

1. 构建 `NutritionScaleAgent.jar`（见仓库根 README）。
2. 复制到服务器 `/DATA/AppData/ProjectZomboid/deploy/NutritionScaleAgent.jar`，
   属主设为 `999:982`。
3. 在 `server/ProjectZomboid64.json` 的 `vmArgs` 末尾追加：
   ```text
   -javaagent:/deploy/NutritionScaleAgent.jar
   ```
4. 同步修改 `deploy/prepare.py`：
   - 过滤 `-javaagent:/deploy/NutritionScaleAgent.jar`
   - 在重新追加 `FoodRotAgent` 后追加该 agent
   否则 Steam 校验重写 JSON 后会丢失。
5. 0 人在线时保存、停服、启动；客户端不需要更新。

## 验证

启动日志必须出现：

```text
[NutritionScaleAgent] premain: installing transformer scale=0.050000 (20x slower than unscaled)
[NutritionScaleAgent] zombie/characters/BodyDamage/Nutrition: patched 6 nutrition constants
```

若出现以下任一情况，agent 会保持原版行为并在日志中说明，不要强行上线：

- 某个常量找不到
- 某个常量不唯一
- `tsc.nutritionScale` 不在 `0.001..1.0`

运行后对比 `[MyZombieTweaks] needs ...` 日志：

- 卡路里静息应从约 45–50/分钟降到约 **2.2–2.5/分钟**
- 碳水从约 10/分钟降到约 **0.5/分钟**
- 脂肪从约 3.25/分钟降到约 **0.16/分钟**
- 蛋白质从约 2.48/分钟降到约 **0.12/分钟**

实际值会随移动、跑步、睡眠变化；缩放比例应保持约 5%。

## 回滚

1. 从 `ProjectZomboid64.json` 删除该 `-javaagent` 行。
2. 从 `prepare.py` 删除过滤/追加逻辑。
3. 停服后重启，`Nutrition` 恢复原版速度。
4. 不需要回滚客户端，也不需要改 MOD 文件夹。

## 注意

- 现有 `MyZombieTweaks`（原 `TimeScaleCompensation`）里的 `adjustNutrition` 在专用服上是死代码；保留它是为了
  不改变 MOD 文件校验和。不要同时启用客户端营养缩放，否则会出现双重缩放。
- 本补丁按当前 30 分钟一天、未缩放原版速度为基准的 5% 设计；如果以后改 `DayLength`，
  它仍然保持“当前原版速度的 5%”，但相对 3 小时基准的倍率会随天数变化。
- 不修改签名 `projectzomboid.jar`；agent 在类加载后改内存字节码。