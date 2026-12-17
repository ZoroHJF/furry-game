# 表现层与美术资源约定

目标：更换画风（像素 → 手绘等）时，优先只动 **Asset Layer** 与 **ArtCatalog / Presentation**，不改战斗公式、格子规则、任务 runtime、存档字段语义。

相关代码入口：

| 模块 | 路径 |
|------|------|
| 资源路径目录 | `scripts/presentation/art_catalog.gd` |
| 角色视觉助手 | `scripts/presentation/actor_visual.gd` |
| 纯战斗公式 | `scripts/combat/combat_logic.gd` |
| 技能 FX 表现 | `scripts/combat/battle_fx.gd` |
| 字段生成（逻辑+贴图） | `scripts/maps/field_world.gd` |
| 地砖逻辑 id | `scripts/maps/tile_ids.gd` |

---

## 1. 三层边界

### Gameplay

- 格移、`is_solid`、传送门、对话触发、遇怪掷骰
- `Game` 状态与交易 / 装备 / 技能学习 API
- `CombatLogic` 命中、伤害、经验
- 剧情 / 任务 / 事件 / 对话 runtime（读 JSON）

### Presentation

- 行走图播放、半身像裁切、战斗立绘摆放
- `BattleFx`、战斗过渡、UI 壳与布局
- `field_world` 中生成 Sprite / TileMap 的部分

### Assets

- `assets/characters|tiles|buildings|props|icons|fx|ui`
- 命名约定集中在 `ArtCatalog`（换包时改这里）

---

## 2. 已解耦（本批）

- 角色脚本不再硬编码 `res://assets/characters/heroes/{id}-down….png`
- 半身像 / 战斗立绘 / 怪物图 / 图标 / 地砖 / FX 路径统一经 `ArtCatalog`
- `GameData.*_art_path` / `SaveSystem.bust_path` 仅为兼容转发
- 半身像 Atlas 裁切统一 `ActorVisual.bust_atlas*`
- FX 缺图时降级为定时等待，结算仍走 `CombatLogic`
- Prop 优先读地图数据的 `scale_h`（文件名后缀仅为缺省）

## 3. 仍保留的耦合（有意暂缓）

- 地图几何与表现仍同文件（`*_data.gd`），但路径已改为 `visual` / `monster_id`，由 `ArtCatalog` 解析（**H-A 已缓解**）
- `field_world` 同时负责碰撞逻辑与贴图生成
- 标题 / 任务书 / 城墙路径已进 Catalog（**M-A 已缓解**）；`ui_style` 扁平色主题仍非换图皮肤
- 行走 / 待机表现在 `WalkAnimator`（待机复用各方向中立行走帧 `REST_FRAME`，站立时 1px 上下浮动）；格子间那一帧保持行走帧，`player.gd` 只在“这一帧不起步”时才进待机，跟随者用 `Player.wants_walk()` 判断。战斗表现契约为 `BattleFx.play_skill_fx` / `hit_react`（**H-B 已缓解**）。尚未接入 AnimationPlayer
- `menu_screens.gd` 暂不拆分（见 `TECH_SPEC` §6）

换 tileset / 建筑图时：替换 PNG 或改 Catalog stem；脚点不对时调 `overhang` / `scale_h` / 墙铺法，**不必**改遇怪与任务脚本。

### 地图 visual 约定

| 条目 | 字段 | 解析 |
|------|------|------|
| 建筑 | `visual`（如 `castle`、`house-b`、`well`） | `ArtCatalog.building_path` |
| 道具 | `visual`（如 `tree`、`lamp`） | `ArtCatalog.prop_path` |
| 字段 NPC | `visual`（如 `demo_cat`、`town_tiger`） | `ArtCatalog.npc_sprite_path` |
| 固定怪外观 | `monster_id`（不写 tex） | `ArtCatalog.monster_art_path` |
| 城墙 | （无地图字段） | `wall_h_path` / `wall_v_path` |

兼容：若仍带完整 `tex: res://...`，生成层会照旧加载。验证：`probe_map_visuals`。

---

## 4. 换画风时可直接替换

规范见 `docs/STYLE_GUIDE.md`、目录与接入见 `docs/ART_ASSETS_PLAN.md`。

在保持文件名（或同步改 `ArtCatalog`）的前提下：

- `assets/characters/heroes/*` 行走帧（目标 **64×64** 单元格、脚底底边之上 4px）、bust、battle
- `assets/characters/npc/*` 站立 NPC
- `assets/characters/monsters/*` 怪物立绘
- `assets/tiles/*`（含计划中的 `royal_keep` TileSet atlas）
- `assets/icons/*`、`assets/fx/*`（战斗）、计划中的 `env_fx/`（场景动画）
- `assets/buildings/*`、`assets/props/*`、`assets/ui/*`
- 高清头像/立绘/战斗分目录：`portraits/`、`battle/`（见资产计划）

地图角色画布：**英雄与 NPC 统一 64×64**（与 Royal Keep 相同），不再使用双轨尺寸。

## 5. 可能需要重调的配置

- 建筑 `overhang`、NPC/prop `scale_h`
- 城墙纹理尺寸与 32px 铺满约定
- 半身像构图若不再是「顶中裁方」，改 `ActorVisual.bust_atlas`
- 行走帧若改为精灵表，改 `ArtCatalog.walk_frame_paths` + `ActorVisual.load_walk_frames`
- 中立待机帧选择变化，改 `WalkAnimator.REST_FRAME`；跟随切行走/待机的判定改 `Player.wants_walk`

---

## 6. 新增内容规范

### 新角色（party）

1. Excel / JSON 增加角色数值行（Gameplay）
2. 放入行走帧、`{id}-bust.png`、`{id}-battle.png`（或扩展 `ArtCatalog`）
3. 不要在 `player.gd` / `CombatLogic` 里写死贴图路径

### 新怪物

1. 表填 id、数值、刷怪位置
2. `assets/characters/monsters/{id}.png|jpg|…`；缺图时回退牛头人图
3. 开战只传 `monster_id`，立绘由 Catalog 解析

### 新技能

1. 表填数值与 `anim` 键（如 `teeth`）
2. 若新特效：PNG 进 `assets/fx/`，在 `ArtCatalog._FX_FILES` 与 `BattleFx.play` 增加键
3. 伤害公式只进 `CombatLogic` / 表，不进 FX 脚本

### 新地图

1. `*_data.gd`（或未来 Tiled）：**先** solid / warps / doors / talks / battles
2. `tex` 仅作表现；碰撞不要依赖贴图透明区
3. Prop 需要非默认高度时写 `scale_h`

---

## 7. 验证

```text
D:\Program Files\Godot_v4.7.2-stable_win64_console.exe --headless --path D:\WorkStation\furry --script res://tools/probe_art_catalog.gd
```

建议连带：`probe_follow`、`probe_spawns`、`probe_battle_fx`、`probe_battle_ext`、`probe_menus`、`probe_quest_flow`。
