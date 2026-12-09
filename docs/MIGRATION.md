# Godot 4 迁移说明

工程路径：`D:\WorkStation\furry`  
引擎：Godot **4.7.2**，渲染器 **Mobile**  
旧 Canvas 工程仍在 `D:\WorkStation\` 根目录，本目录为重做工程。

## 已继承

- `assets/`：tiles、characters、buildings、props、icons、fx、ui
- `data/`：数值表、文档表
- `docs/GAME_DESIGN.md`、`STYLE_GUIDE.md`
- `map/tukuaiji*`：地形图块参考（运行时尚未接入）
- 主城布局数据：从旧 `map.js` 移植到 `scripts/maps/town_data.gd`

## 当前可玩

- 主城 / 大地图 / 进屋 / 对话
- 牛头人战斗（旧版布局的战斗 UI）
- 菜单：状态、存档 1 保存/读取

## 操作

- WASD / 方向键：移动
- Z：交谈、进门、对牛头人开战、关对话
- X：打开/关闭菜单
- 战斗：攻击 / 道具 / 技能 / 逃跑（技能里有撕咬）

## 预览方式

Godot 编辑器 **F5**。美术暂缓。

## 下一步

1. 背包 / 小队 / 装备
2. 商店
3. 高草遇怪
4. 多成员与更多技能
