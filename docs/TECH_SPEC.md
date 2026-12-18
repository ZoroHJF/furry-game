# Godot 工程技术规范（现行）

面向策划填表与 AI 改代码时的约定。细节数据流程见 `DATA_EXPORT.md`。

## 1. 数据入口

| 角色 | 路径 |
|------|------|
| 原稿（只改这里） | `data/数值表.xlsx`、`data/文档表.xlsx` |
| 运行时 | `data/export/*.json` |
| 导出 | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/export_tables.ps1`（需本机 Excel，建议先关表） |
| 加载 | `scripts/data/game_data.gd` |

- **不**在运行时读 `.xlsx`。
- 只导出「接入=已接入」的行（种族登记等例外见导出脚本）。
- 改表后必须重新导出，游戏才会变。
- 开发的剧情对白、旁白、任务说明，落地后必须写入文档表和数值表（文本键、正文、说话者、接入）。步骤见 `DATA_EXPORT.md`「剧情落地归档」。脚本只留键，不留第二份正文。
- Excel「怪物」表：级别下拉校验只应绑在 **C 列**（勿扩到 D 列位置）。

## 2. 地图 id

- 以「地图」表的 `id` 为准（如 `town`、`east`、`shop`）。
- 商店「商店位置」、怪物「位置」均填 **地图 id**，不用中文地图名。
- 几何仍由 `scripts/maps/*_data.gd` 生成；`maps.json` 管元数据（遇怪率、出生点、父地图等）。

## 3. 商店

- 列：`商店`（kind）+ `道具id` + `商店位置` + `开启条件` + `接入`。
- 货架按 `(商店位置, 商店)` 归并；室内房间用父地图取货架。
- **开启条件**：空=常开；非空写入 JSON，**当前版本行为仍全开**（等任务系统再锁）。

## 4. 怪物刷怪

位置写法（可多处，中文分号 `；` 分隔）：

| 写法 | 含义 | 遇怪率字段 |
|------|------|------------|
| `east 50, 59` | 定点 | **不生效** |
| `east` | 该图全图随机 | 实际 = 地图遇怪率 × 怪物遇怪率 |
| `east 高草` | 该图「高草」区域格 | 同上 |
| `east 水面` | 该图「水面」区域格（区域几何在地图 `zones`） | 同上 |

- 开战：`Game.start_battle(wild, monster_id, fixed_cell)`。
- 战斗按 `battle_monster_id` 取数值/立绘/掉落；立绘 `assets/characters/monsters/{id}.png|jpg|…`，缺则回退牛头人图。
- 定点清除：`cleared_fixed["map:x,y"]`；东图原牛头人格兼容 `minotaur_alive`。
- **区域几何**：地图 `*_data.gd` 的 `zones`（`id` + `rects`/`cells`），由 `MapZones` 展开；区域名须与怪物表一致。东图已有 `高草`，`水面`/`山洞` 为空占位。地图表 `note` 不做遇怪依据。

## 5. 菜单关闭与装备 UI

- **统一关闭**：背包 / 小队 / 装备 / 技能 / 商店（及子页）/ 介绍弹窗 / 存读档页，面板**右上角方形「×」**关闭；点击逻辑与原先该页「关闭/返回」及键盘 X（`_on_back`）相同。共享控件：`UiStyle.add_close_x`。主菜单列表底部「关闭」仍保留（关掉整张菜单）。
- **装备界面**：点背包格或已穿栏位 → 介绍弹窗（窄框）→ **同一按钮**在「穿戴 / 卸下」间切换；弹窗用右上角 × 关闭。
- 介绍内容：售价、有加成的属性、简介；表字段 `specials`/`set_bonus` 有则显示。
- **背包**：装备详情与上式**同一套文案逻辑**（`_format_gear_info_text`），**仅查看不能穿戴**。
- 实现主要在 `scripts/ui/menu_screens.gd`；存读档在 `field_menu.gd`。

## 6. 菜单 UI 约定与技术债

### 6.1 `menu_screens.gd`（现行约定）

- 文件已集齐背包 / 小队 / 装备 / 技能 / 商店 / 教堂（约 1500 行）。
- **暂不拆分**现有内容：拆文件是卫生债、低优先，不挡任务 / 剧情 / 内容。
- **禁止把新 UI 继续堆进该文件。** 任务日志、剧情手册、锻造正式界面、设置页等：新建独立脚本（或场景），挂主场景 CanvasLayer，经 `Game.menu_screen_open(kind)` 路由打开；可复用共享助手（如 `_format_gear_info_text` 同类展示函数），不要把整页逻辑塞回 `menu_screens.gd`。
- 以后若拆旧界面：保留该文件做开闭 / 路由 / 共享控件，一次搬一层（bag/party/gear/…），不要整页重写。

### 6.2 开工前「项目进度分析」检查项

每次新功能开工分析阶段须识别：

1. 本次是否新增玩家可见界面？若是 → 默认新文件，确认 **不会** 写入 `menu_screens.gd`。
2. 是否只需读旗标 / 开已有 kind（商店 unlock 等）？→ 改 `Game` / `GameData` / 触发器即可，仍勿膨胀菜单文件。
3. 仅当反复误伤旧菜单、或要大改同一旧屏时，才把「渐进拆 `menu_screens`」提进当批范围。

### 6.3 其它有意暂缓

- 锻造菜单仍占位；商店开启条件未锁；Tiled/Excel 地图几何未接通。
- Boss 完整 FSM / 蓄力打断仍暂缓（中量 HP 阶段已接入）；战斗内状态图标 UI 仍可后补。

### 6.5 美术翻新（已确认规范，代码按批接入）

- 风格与画布：`docs/STYLE_GUIDE.md`（混搭；地图角色统一 **64×64**）。
- 分类与路线：`docs/ART_ASSETS_PLAN.md`（主城按 Royal Keep **town** 改造；地砖 **积极**接 Godot TileSet 地形）。
- 供应商原包：`map/royal_keep/`；运行时经 `assets/` + `ArtCatalog`；逻辑格保持 `Game.TILE = 32`。

### 6.4 战斗状态结算（阶段 C0，已接入）

- 存储：`scripts/combat/battle_status.gd`（`statpct` / `skip` / heal 解析）。
- 结算：`battle_overlay` 命中后 `apply_skill_effects`；打击用 `modified_stat`；持有 `skip` 则跳过行动。
- 开战 / `end_battle` 清空状态。详见 `docs/DATA_EXPORT.md`「技能效果结算」。

## 8. 任务 / 事件 / 剧情（骨架约定）

- **配置进 Excel**，运行时只读 `data/export` 的 JSON；剧情正文不写死在地图脚本。
- **id 关联**：任务 / 目标 / 对话 / 选项 / 事件 / 剧情标记各自稳定 id；事件动作与对话结束事件用这些 id 互指。
- **存档字段**（已接入）：`story_flags`、`fired_events`（仅 once）、`quest_log`、`tracked_quests`（最多 2，仅进行中可钉）。读写：`SaveSystem`；逻辑：`scripts/story/story_state.gd`、`quest_runtime.gd`。条件原子：`flag:` / `quest:` / `has_item:`。
- **事件运行时**（已接入）：`scripts/story/event_runtime.gd`。触发：`dialog_end` / `battle_won` / `battle_lost` / `item_gained` / `quest_status` / `interact` / `enter_map`（enter_map 须主动调用，读档期间 `suppress_story_triggers`）。动作：`set_flag` / `clear_flag` / `start_quest` / `complete_obj` / `complete_quest` / `fail_quest` / `track_quest` / `give_item` / `start_dialog` / `open_shop`。
- **UI**（已接入）：`scripts/ui/quest_hud.gd`（字段右侧 icon+引导栏+接取确认）、`scripts/ui/quest_screen.gd`（全屏日志 v3）；主场景 layer 6 / 32；icon 资源 `assets/ui/quest-book.png`（透明底）。**禁止**写入 `menu_screens.gd`。引导栏空态文案：「暂无目标任务，可前往任务界面设置」；有钉选时显示目标文案+`(当前/需要)`。接取：先 `start_dialog` 走完介绍对话，对话结束再 `offer_quest:id` → 确认「是否接取任务【名】」后才 `start_quest`。任务界面透明度对齐背包（遮罩 0.55、面板 0.68）；左列表★追踪≤2；右详情目标进度+奖励；仅×关闭；放弃右下二次确认并清日志可再接。可放弃的任务才显示放弃。当前主线 `q_sudden_mission` 不可放弃：城堡对话结束后确认接取。教堂菜单选「对话」后才进入结算。任何任务在目标完成时都先弹出「任务完成」窗（只有「领取奖励」），点击后才给奖励并把状态写成完成。领取「突然的使命」后会接下一条主线 `q_border_survey`。
- **对话运行时**（已接入）：`scripts/story/dialog_runtime.gd`；字段 Z → `Game.dialog_advance`（有选项则确认当前项，否则走 `next` 或结束并触发 `dialog_end`/`end_event`）。UI：`dialog_box.gd` 画选项。
- **旧对话兼容**：地图 `talks` 字符串仍可用；字典可带 `npc_id` / `dialog_id`（先 `notify_interact`，未开对话再 `begin_story_dialog`）。带 `open` 的室内菜单若同时有 `npc_id`，也会先 `notify_interact`，没有对话或接取弹窗时才打开菜单。主城猫 `demo_cat` 只留地图闲聊。

## 7. 验证

无头探针（Godot console）：

```text
D:\Program Files\Godot_v4.7.2-stable_win64_console.exe --headless --path D:\WorkStation\furry --script res://tools/probe_*.gd
```

常用：`probe_spawns`、`probe_growth`、`probe_menus`、`probe_close_x`、`probe_gear_popup`、`probe_gear_info_text`、`probe_shop`、`probe_battle_ext`、`probe_battle_status`、`probe_monster_ai`、`probe_follow`、`probe_quest_data`、`probe_quest_save`、`probe_event_once`、`probe_dialog_branch`、`probe_quest_ui`、`probe_quest_flow`、`probe_art_catalog`。

## 9. 表现层 / 美术路径

- 资源路径约定集中在 `scripts/presentation/art_catalog.gd`；角色帧与半身像裁切在 `actor_visual.gd`。
- 地图建筑/道具/NPC 用 `visual` id（或固定怪 `monster_id`），**不要**在 `*_data.gd` 写完整 `res://assets/...`；由 `field_world` → `ArtCatalog.map_entry_*` 解析。
- 换画风：优先替换 `assets/` 并按需改 ArtCatalog；不要把贴图路径写回 `CombatLogic` / 剧情 runtime / 角色移动核心。
- 详规：`docs/PRESENTATION_LAYER.md`；风险审查：`docs/ART_SWAP_RISK_REPORT.md`。
- 行走表现：`scripts/presentation/walk_animator.gd`；战斗表现契约：`BattleFx.play_skill_fx` / `hit_react`（数值仍在 overlay + CombatLogic）。
- 探针：`probe_art_catalog`、`probe_map_visuals`、`probe_walk_animator`、`probe_map_zones`。
