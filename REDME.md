# Godot 2D 冒险游戏 - 复现与扩展版

基于 [timothyqiu/godot-2d-adventure-tutorial](https://github.com/timothyqiu/godot-2d-adventure-tutorial) 进行复现、优化和功能扩展的 2D 横版冒险游戏。

---

##  操作说明

- **左右移动**：`A`、`D` 或方向键 `←` `→`
- **跳跃**：`W`、`K`、方向键 `↑` 或 `Space` 空格
- **滑铲**：`L`
- **恢复生命**：`H`

---

##  修改/优化与扩展内容

### 主要优化
1. 修改了主页面画面及显示效果
2. 重新设计了整体关卡布局
3. 大幅优化角色操作手感（跳跃、蹭墙跳、多段攻击、滑铲等）
4. 修复多次蹭墙跳且不落地时速度未重置的问题
5. 修复在两面墙之间蹭墙跳时获得异常向上速度的问题
6. 修复角色受击瞬间仍可跳跃的问题
7. 修复点击“新游戏”未存档时死亡会读取旧存档的问题（现未存档死亡将重新开始新游戏，不影响原有存档）
8. 修复滑铲瞬间仍会被攻击的问题
9. 优化游戏难度：击败敌人时恢复一点生命值
10. 新增存档石点亮世界的功能，并将存档石数据纳入存档系统
11. 补全全套游戏音效
12. 使用插件实现雨天特效
13. 其他细节优化

### v1.2 新增内容
1. **新增地图 First Layer**  
   地图分为左右两部分。左半部分可通过 Forest 进入；右半部分前期需通过 Forest 右侧入口进入 Cave 地图，击败 Boss 获得钥匙，再通过技巧爬上 Cave 左上区域打开大门进入。右半部分设有宝箱奖励，左半部分设有最终 Boss，游过河流击败后结束当前游戏流程。
2. 新增**快速连击**系统：连续点击攻击键时，第三段攻击后摇可被下一轮第一段攻击打断，实现快速攻击
3. 新增**空中攻击**：空中可进行最多一轮（三段）攻击，前两段水平前进，第三段从天而降
4. 新增**河流地形**：进入河流后移动速度变为 60%，无法滑铲
5. 新增**宝箱节点**，支持自定义包含物品
6. 新增状态栏显示 **金币** 和 **钥匙** 数量
7. 新增敌人掉落系统（默认击败后 100% 掉落 1 金币）
8. 修改能量逻辑：滑铲不再消耗能量，能量用于恢复生命（每 3 点能量恢复 1 点生命）；攻击命中敌人恢复 1 点能量
9. 新增区域传送功能
10. 新增带锁的洞窟门节点
11. 优化部分地图结构
12. 补充更多音效

---

## 🙏 致谢

### 原作者
- **@timothyqiu** —— [godot-2d-adventure-tutorial](https://github.com/timothyqiu/godot-2d-adventure-tutorial)

### 插件
- **@ffttasd** —— [godot_rain_2d](https://github.com/ffttasd/godot_rain_2d)（2D 雨效插件）

### 素材来源
- **玩家精灵**：https://brullov.itch.io/generic-char-asset
- **环境 & 敌人**：https://anokolisa.itch.io/sidescroller-pixelart-sprites-asset-pack-forest-16x16
- **按键提示**：https://greatdocbrown.itch.io/gamepad-ui
- **字体**：https://atelier-anchor.com/typefaces/smiley-sans
- **音效**：
  - https://www.kenney.nl/assets/impact-sounds
  - https://leohpaz.itch.io/minifantasy-dungeon-sfx-pack
  - https://www.ear0.com/sound/show/soundid-38085
  - https://www.ear0.com/sound/show/soundid-13141
- **音乐**：https://sonatina.itch.io/infinity-crystal-

### 特别感谢
- **Godot 引擎团队** —— 提供强大、免费、开源的游戏引擎
- 所有提供建议、反馈和帮助的玩家与开发者

---

## 开发声明
本项目基于原教程进行二次开发，遵循原项目开源协议。

开发过程中使用了 **ChatGPT** 进行部分图像生成，使用 **Cursor** 及 **Trae** 辅助部分代码生成。

---

欢迎 Star、Fork 与 Issue！