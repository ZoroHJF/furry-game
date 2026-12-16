# PROJECT_CONTEXT.md

> 用途：换模型或新会话接手时，先读这一份文件，避免重新扫描整个项目。
> 详细历史看 `PROGRESS.md`，硬性规范看 `docs/TECH_SPEC.md`，数值填法看 `docs/DATA_EXPORT.md`。
> 最后核对：2026-12-13。内容基于代码抽查与无头探针，不只看旧文档。

## 1. 游戏基本信息

- 类型：2D 俯视角、像素地图 + HD 立绘的回合制 RPG，兽人题材，中文内容。
- 工程目录：`D:\WorkStation\furry`；窗口标题为“广告招商中”。
- 分辨率 1280×720，`canvas_items` 拉伸，纹理最近邻过滤。
- 渲染器 Mobile，Windows 下使用 D3D12；桌面优先。
- 核心循环：地图探索 → 高草/定点遇敌 → 回合制战斗 → 经验与掉落 → 回城补给、接任务、推进剧情。
- 当前内容量：主城 1 张、东区 1 张、室内 7 间、示范任务 1 条、Boss 数值配置 1 套。

## 2. Godot 版本

- Godot 4.7.2 stable，GDScript。
- `project.godot` 的 `config/features` 为 `"4.7", "Mobile"`。
- 主场景：`res://scenes/main.tscn`。
- 唯一 autoload：`Game` → `res://scripts/autoload/game.gd`。
- 输入动作：`move_up/down/left/right`（WASD 与方向键）、`interact`（Z）、`open_menu`（X）。

## 3. 项目目录结构

```text
furry/
├─ project.godot              # 工程配置、autoload、输入映射
├─ scenes/main.tscn           # 唯一主场景：FieldWorld + 各 CanvasLayer
├─ scripts/
│  ├─ autoload/game.gd        # 全局运行时状态与流程中枢（1140 行）
│  ├─ actors/                 # player.gd、follower.gd（移动与跟随）
│  ├─ combat/                 # 战斗界面、结算、AI、状态、站位、特效
│  ├─ data/game_data.gd       # 读取 data/export/*.json 的统一查询层
│  ├─ maps/                   # 字段世界 + Tiled 加载器 + 旧版地图回退
│  ├─ presentation/           # ArtCatalog、ActorVisual、WalkAnimator、昼夜
│  ├─ story/                  # 剧情状态、任务、事件、对话运行时
│  └─ ui/                     # 菜单、存档、HUD、标题、任务界面、UI 导航
├─ map/
│  ├─ furry_tiled/            # 当前主用：main_town.tmx、east.tmx、rooms/*.tmx
│  └─ royal_keep/             # Royal Keep 素材包与示例 TMX（参考用）
├─ data/
│  ├─ 数值表.xlsx              # 数值原稿
│  ├─ 文档表.xlsx              # 文案/任务文本原稿
│  └─ export/*.json           # 导出产物，运行时只读
├─ assets/                    # characters / buildings / props / tiles / fx / icons / ui / preview
├─ docs/                      # 技术规范、设计、风格、美术计划、迁移说明
├─ tools/                     # 导出脚本 + 40 余个无头探针 probe_*.gd
├─ PROGRESS.md                # 按日期记录的开发进度
└─ README.md                  # 最简启动说明
```

## 4. 核心系统架构

### 4.1 场景分层

`scenes/main.tscn` 常驻，靠固定编号的 CanvasLayer 叠界面。层号是硬约定，新层要避开。

| 层 | 节点 | 职责 |
|---|---|---|
| 5 | PartyHud | 字段左上角队伍状态 |
| 6 | QuestHud | 任务追踪栏、接取弹窗 |
| 20 | Battle | 战斗覆盖界面 |
| 30 | FieldMenu | 字段快捷菜单 |
| 31 | MenuScreens | 背包/队伍/装备/技能/商店/存读档 |
| 32 | QuestScreen | 任务列表与详情 |
| 40 | BattleTransition | 战斗转场特效 |
| 50 | Title | 封面与标题菜单 |

### 4.2 Game autoload

`Game` 保存全部跨场景状态：`party`、`deployed`、`learned`、`inventory`、`gear_bag`、`gear_sets`、`gold`、`horns`、`cleared_fixed`、`battle_enemies`，以及 `story_flags`、`fired_events`、`quest_log`、`tracked_quests`。

关键入口：

- `build_map()`：按 `current_map` 切换地图数据。
- `start_battle()` 与 `_build_battle_enemies()`：野外 1–4 只随机、固定战单只。
- `revive_at_town_gate()`：战败回城。
- `input_blocked()`：统一判断对话、转场、战斗、菜单、标题、任务界面期间是否锁移动。
- `menu_screen_open`：新全屏界面的开关状态。

### 4.3 地图

- 主城 `main_town.tmx` 70×50，东区 `east.tmx` 240×240，室内 7 张（15×11 或 17×12）。
- 当前主路径是 Tiled：`tiled_town_loader.gd`、`tiled_east_loader.gd`、`tiled_room_loader.gd` 解析图块、物件、NPC、门、传送、光源和定点敌人。
- `use_tiled_town` 标志决定走 Tiled 还是旧 `*_data.gd` 脚本地图；旧地图仅作回退。
- `field_world.gd`（1032 行）负责地面绘制、道具/NPC 生成、碰撞、门与区域、跟随队形（间距 3 格、上限 16 格）、高草遇敌、昼夜、Y 排序与 `draw_top` 遮挡。
- 逻辑瓦片 32 px；地图角色脚底锚点在底边上方 4 px。

### 4.4 数据管线

`data/数值表.xlsx` + `data/文档表.xlsx` → `tools/export_tables.ps1` → `data/export/*.json` → `game_data.gd` 查询。

覆盖表：角色、怪物、怪物行动、技能、技能效果、道具、装备、技能书、商店、地图、等级、特质、种族、任务、任务目标、对话、对话选项、事件、剧情旗标、文本。

运行时只读 JSON，不读 xlsx；JSON 是生成物，不手改。

### 4.5 战斗

- 回合制；我方多成员分卡行动，敌方 1–4 只野外怪或单个固定/Boss 怪。
- `combat_logic.gd` 负责伤害、命中、暴击等数值；`battle_overlay.gd`（1583 行）负责流程与界面。
- `battle_status.gd` 统一承载 `statpct`、`skip`、`heal` 等状态，开场建立、结束清空。
- `monster_ai.gd` 用效用评分选技能与目标；`battle_ai_context.gd` 处理集火与治疗预订。
- Boss 按血量阶段切换偏好（>50% 与 ≤50% 两档），完整 FSM/蓄力未做。
- `battle_formation.gd` 按特性排槽位，卡牌与怪物血条支持溢出递补。
- 胜利给经验/掉落/任务进度；失败扣 50% 金币并送回城门口。

### 4.6 剧情、任务、对话、事件

- `story_state.gd`：旗标、条件解析、`once` 事件账本。
- `quest_runtime.gd`：接取、目标推进、完成、失败、追踪（上限 2）、放弃、状态清洗。
- `event_runtime.gd`：按触发条件执行动作，支持 `add_item`、`dialog_end`、战斗胜败、任务状态变化、`notify_interact`，深度上限 8 防环。
- `dialog_runtime.gd`：对话节点、分支选项、`next` 推进。
- 全部表驱动；当前只有示范任务 `q_demo_welcome`：找猫接取 → 收集 4 瓶药水 → 回猫处交付。接取时事件自动完成“对话”目标。

### 4.7 存档

- 路径 `user://workstation-save-v1.json`，1 个自动档 + 3 个手动档。
- `save_system.gd` 的 `capture/apply_snap` 覆盖队伍、上阵、技能、背包、装备、金币、剧情、任务、已清理固定战。
- 自动档只在战斗结束（胜或败）后写入；切换地图不自动存档。
- 新增状态字段时，快照的写入与恢复两侧必须同步改。

### 4.8 表现层

- `ArtCatalog` 集中管理角色、行走帧、半身像、战斗立绘、怪物图、图标、地砖、建筑、道具、UI、FX 的路径；新资源优先走它。
- `WalkAnimator` 管行走帧时序，`ActorVisual` 管角色外观切换。
- `day_night.gd` 用 `CanvasModulate` + `PointLight2D`，按本机时间分清晨/白天/黄昏/夜晚；室内固定暖光；不写入存档。
- 角色与道具用脚底锚点 + Y 排序；`draw_top` 固定 z=2000，用于烟囱、屋檐等前景。

## 5. 已完成的功能

- 主场景无头启动干净，无脚本错误或警告。
- Tiled 主城：出生点、7 扇门、2 个传送点、20 个光源、NPC 对话、回城传送。
- Tiled 东区：240×240、固定敌人、4 个火盆光源、出城落点 (49,57)、回城 (34,44)。
- Tiled 室内 7 间：商店、装备店、教堂、城堡、3 间民居，Royal Keep 地面与室内暖光。
- 四方向行走、碰撞、门与区域触发、出战成员轨迹跟随。
- 昼夜循环与城镇路灯/烛台点光。
- 战斗：多队员、多敌人、技能与冷却、状态效果、怪物 AI、Boss 血量阶段、技能特效、暴击、逃跑。
- 战斗站位、卡牌式行动、多怪瞄准、敌方逐只行动。
- 菜单：背包、队伍（出战/技能）、装备穿脱、技能书、商店购买数量、教堂休息、复活、存读档。
- 标题画面：新游戏、读档、设置占位、关于。
- 任务/事件/对话骨架与 1 条完整示范任务；任务 HUD、任务列表、追踪、放弃、奖励发放。
- Excel→JSON 导出链路与 `GameData` 查询层。
- 存档系统与旧档缺字段兼容。

## 6. 正在开发的功能

- 当前没有进行中的代码批次；任务/事件/剧情骨架已收尾。
- 最近一批工作是美术：地图角色画布定为 64×64；磊、佐罗、影子的四方向 6 帧场地行走已接入。
- 同期做了 Tiled 对象层道具按对象宽高缩放，以及东区高草遇敌从旧矩形改为 Tiled 物件驱动。
- 下一批建议从第 7 节按优先级选取，开工前先与用户确认范围。

## 7. 尚未完成的计划

1. 用 Excel 填正式主线与支线任务、对话，替换单一示范任务。
2. 锻造界面：目前只有菜单占位。
3. 兽人精华经济与相关 UI。
4. 高草晃动、角色遮挡与纵深细节。
5. 光照后续：窗户、室内补充点光、东区点光。
6. 商店“开启条件”按剧情旗标真正上锁。
7. `enter_map` 进图事件自动派发。
8. 任务目标 `goto` / `kill` 的运行时进度钩子。
9. 战斗状态图标 UI；Boss 完整 FSM 与蓄力机制。
10. 更多地图、Boss、招募流程、正式内容量。
11. 64×64 角色美术规范接入实际游戏，替换旧尺寸素材（磊、佐罗、影子的场地行走已完成）。
12. 地图传送表、固定遇敌表等数据化收尾。

## 8. 重要开发约定

- 数值与文案先改 Excel，再跑 `tools/export_tables.ps1`；不要直接编辑 `data/export/*.json`。
- 地图 id 用“地图”表登记值（`town`、`east` 等），商店、怪物位置都填 id。
- 地图几何以 Tiled TMX 为准；物件类型 `light`、`door`、`warp`、`talk` 等要与加载器约定一致。
- 门传送格相对 Tiled 矩形向下偏 1 格（Y+1）。
- 逻辑瓦片固定 32 px；地图角色脚底锚点距底边 4 px；角色目标尺寸 64×64。
- 新 UI 禁止再写进 `menu_screens.gd`。该文件已 1822 行，新界面建独立脚本/场景，经 `Game.menu_screen_open` 挂载。
- 所有会打断移动的界面必须接入 `Game.input_blocked()`。
- 战斗状态统一走 `BattleStatus`，不要另建状态字段。
- 美术路径统一走 `ArtCatalog`，避免散落硬编码。
- 新功能尽量补一个 `tools/probe_*.gd` 无头探针；现有 40 余个。
- 存档新增字段必须同步 `capture` 与 `apply_snap`。
- CanvasLayer 编号固定，新层避开现有编号。
- 修改 Tiled 地图后同时检查碰撞、遮挡、门格与传送落点。

## 9. 当前已知问题

| 问题 | 现状 | 建议 |
|---|---|---|
| 东区高草过少 | Tiled 物件只产生 2 格高草，旧版是 16×8=128 格 | 优先确认是有意收缩还是物件漏画 |
| `maps.json` 元数据过期 | 主城写 74×54（实际 70×50），东区写 241×241、出生点 (49,55)（实际 240×240、(49,57)） | 几何多不读该表，但工具/展示会读到错误值 |
| `TECH_SPEC.md` 地图章节过期 | §2、§6.3 仍称地图几何未接 Tiled | 与实际加载器矛盾，改代码前以代码为准 |
| `GAME_DESIGN.md` 落地规范过期 | 仍描述旧 JS/Canvas 版、241×241 东区、112×112 行走图、切图自动存档 | 不要按该章节实现 |
| 主城 NPC 缩水 | Tiled 主城只有 `demo_cat` (27,32)，旧版兔子/狼村民已不在 | 确认是否后续补回 |
| 失败惩罚不完整 | 只扣 50% 金币，设计中的兽人精华 −20% 未实现 | 与设计对齐时补 |
| 角色美术未统一 | 磊、佐罗、影子已按 64×64 接入场地行走；其他角色仍是旧尺寸 | 按 64×64 规范逐步替换 |
| 探针断言过期 | 审计时 41 个探针中 7 个失败，集中在 6 个文件；均因旧坐标、旧 NPC、旧目标数、旧传送点 | 修功能前先更新这些探针 |
| 对话中可存档 | 对话打开时存档页可能被菜单部分遮挡，没有硬锁 | 低优先，可加“对话中禁止存档” |
| 未做窗口模式验收 | 目前验证以无头启动和探针为主，未逐屏 F5 手玩 | 重要改动后请实际跑一遍 |
| 锻造与精华仍是占位 | 菜单项存在，流程与数值未接 | 属于待开发计划 |
| `menu_screens.gd` 过大 | 1822 行，历史上多次想拆未拆 | 遵守“新 UI 不进去”的约定即可 |

## 10. 接手检查清单

1. 读本文件，再按需读 `PROGRESS.md` 最近 30 条与 `docs/TECH_SPEC.md`。
2. 确认工作区状态：`git status --short`；当前分支 `main`。
3. 启动自检：`& 'D:\Program Files\Godot_v4.7.2-stable_win64_console.exe' --headless --path D:\WorkStation\furry --quit-after 30`（`godot` 不在 PATH，用完整路径）。
4. 需要时跑相关探针：同一可执行文件加 `--headless --path D:\WorkStation\furry --script res://tools/probe_xxx.gd`。
5. 改动前先确认该功能是否已有表结构或运行时骨架，避免重复实现。
6. 大范围重构、删文件、改共享约定前先征得用户同意。
