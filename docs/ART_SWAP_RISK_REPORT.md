# 美术替换风险报告（独立压力测试）

**审查立场：** 不默认此前「表现层解耦」重构已正确；以当前仓库实码与场景为准。  
**审查日期：** 2026-12-11  
**假设变更：** 全角色 Sprite / 动画实现替换 / 全怪物素材 / 全 Tileset / 全战斗特效 / 全 UI 图与皮肤 / 像素→高清手绘。

**验证手段：** 全库 `res://assets/` 引用扫描、脚本依赖检索、`player.tscn` 结构检查、战斗结算路径阅读。未做编辑器内实机换包试跑。

---

## 0. 总评

| 维度 | 结论 |
|------|------|
| 核心玩法公式与剧情 runtime 对贴图的依赖 | **低** — `CombatLogic`、`scripts/story/*`、导出 JSON 无美术路径 |
| 同名替换 `assets/**`（格宽仍 32px） | **大体可行** — 多数系统能亮起来；脚点/缩放/滤波需 Presentation 微调 |
| 改文件名、改帧结构、改动画技术、改格像素尺寸 | **会碰到脚本** — 且不止 `ArtCatalog`；地图与标题仍绕开 Catalog |
| 「ArtCatalog = 唯一资源入口」是否属实 | **不属实** — Catalog 只覆盖角色行走/半身像/战斗立绘/怪物立绘/图标/地砖逻辑映射/FX 键；地图 `tex`、城墙、标题 UI、任务书仍硬编码 |

**一句话：** 项目具备「同名资源包可替换」的实用能力，尚未达到「任意新美术管线零改 Gameplay 文件」的理想分层。重构降低了角色/战斗路径的分散度，但未消除地图数据与部分 UI 的路径耦合，也未抽象动画接口。

---

## 1. 逐项变更模拟

### 1.1 所有角色 Sprite 全部更换

| 类别 | 文件 / 说明 |
|------|-------------|
| 可完全不动 | `combat_logic.gd`、`game.gd` 数值/存档 API、`story/*`、`data/export/*`、地图 solid/doors/talks |
| 只换资源 | `assets/characters/heroes/{zoro,ray,shadow}-*.png`、`*-bust.png`、`*-battle.png`（同名） |
| Presentation 可能要调 | `art_catalog.gd`（若改名）、`actor_visual.gd`（脚点 `get_height()*0.5+8`、bust 顶中裁 `0.78`）、各 UI `TEXTURE_FILTER_NEAREST`（手绘宜改线性） |
| Gameplay 是否被迫改 | **否**（同名 + 仍为四向离散帧时）。碰撞/交互不读 Sprite 尺寸 |

**隐藏依赖：** `ArtCatalog.walk_prefix` 仅识别 `zoro/ray/shadow`；新成员 id 若不扩展 match，会错用 zoro 行走图。  
**视觉驱动逻辑：** 无。移动用格子 `is_solid`。

### 1.2 角色动画系统换成另一种实现

现状：工程中 **不存在** `AnimationPlayer` / `AnimatedSprite2D`。行走是「`Game.WALK_FRAME_SEC` + 帧下标 `% 4` + 换 `Sprite2D.texture`」。战斗姿态是 `BattleFx` 直接 tween `Sprite2D.position/rotation`。

| 类别 | 说明 |
|------|------|
| 可完全不动 | `CombatLogic`、伤害数值、剧情、存档字段 |
| 必须改 Presentation | `actor_visual.gd`、`player.gd` 帧驱动段、`follower.gd`、`battle_fx.gd`、可能 `battle_overlay._setup_art` |
| 会碰到的「半 Gameplay」文件 | `player.gd`（移动与换帧同文件）、`game.gd` 的 `WALK_FRAME_SEC`、`field_world.gd` 跟随帧同步 `% 4` |
| 核心公式 | 不依赖动画帧内容；但 `battle_overlay` **await FX 结束后才** `CombatLogic.strike` — 换动画实现必须保留「表现完成 → 再结算」契约，否则节奏或卡死 |

**风险等级：高（对「换动画技术」场景）** — 不是公式耦合，而是缺少 `IActorAnimator` / 战斗表现接口，换实现必然改编排脚本，且易误伤同文件内的移动逻辑。

### 1.3 所有怪物素材更换

| 类别 | 说明 |
|------|------|
| 可不动 | `CombatLogic`、怪物数值 JSON、遇怪掷骰、`cleared_fixed` |
| 只换资源 | `assets/characters/monsters/{monster_id}.png|jpg…`（Catalog 按 id 探测） |
| Presentation | 战场缩放 `min(1, 250/height)`；字段 NPC `scale_h`（东图固定怪写死 96） |
| Gameplay 旁路 | `east_data.gd` 在 **build 地图时** 调用 `GameData.monster_art_path` 写入 npc.`tex` — 地图几何脚本依赖美术路径解析 |

缺图时 Catalog 回退 `minotaur.png`：换皮后若删掉牛头人图且新怪文件名不符 id，会出现「全怪同一张图」或空白，**战斗仍可结算**。

### 1.4 所有地图 Tileset 更换

| 类别 | 说明 |
|------|------|
| 可不动 | solid / warps / doors / talks / battles 逻辑本身 |
| 只换资源 | `assets/tiles/*.png`（保持 grass/wild/… 文件名则 Catalog 可不动） |
| Presentation | `field_world._setup_tileset` 按 `Game.TILE(32)` 切 atlas；纹理宽高必须能被 32 整除才有合理子块 |
| 仍硬编码 | `town_data` / `east_data` / `room_data` 大量 `tex: res://assets/...`；`field_world` 城墙 `townwall.png` / `townwall-side.png` |
| Gameplay 高压点 | **`Game.TILE := 32`**。若手绘 tileset 改用 64/48 逻辑格像素，必须改 `Game.cell_to_world` 与全图坐标约定 — 这是真正的核心坐标系统，不是纯美术 |

建筑碰撞来自数据里的 `w/h` 格数，**不**来自贴图透明区 — 合格。  
墙体铺法用纹理宽高做 wrap — 换分辨率后 **视觉** 可能错缝，solid 不变。

### 1.5 所有战斗特效更换

| 类别 | 说明 |
|------|------|
| 可不动 | `CombatLogic`、技能表数值；`anim` 键仍可指向新图 |
| 换资源 | `assets/fx/*` + `ArtCatalog._FX_FILES` |
| Presentation | `battle_fx.gd` 内大量硬编码显示尺寸（如 240×240 颚、96×88 心）；新图比例不同需改 blit 尺寸或改算法 |
| 结算契约 | 缺图已降级为 timer；换实现时勿去掉 `await play` 后再 `strike` |

技能表 `skills.json` 的 `anim` 字段是 **逻辑键名**，不是文件路径 — 设计正确。

### 1.6 所有 UI 图片、图标和皮肤更换

| 类别 | 说明 |
|------|------|
| 图标（道具/装备） | 经 `GameData.icon_path` → Catalog；同名替换即可 |
| 标题全套 | **`title_screen.gd` 直接 load** cover/logo/btn/cloud/leaf — 绕开 Catalog |
| 任务书 | **`quest_hud.gd` `BOOK_PATH`** 硬编码 |
| 皮肤色 | `ui_style.gd` 为 `StyleBoxFlat` 色值，无图片皮肤系统；换「皮肤」= 改色码或以后加 Theme，不是换 PNG 能完成 |
| 布局 | 大量绝对坐标（标题按钮位置等）— 高清大图可能裁切/比例失调，属 Presentation |

`menu_screens` 仍 `load(icon_path)`：路径已集中，加载未统一走 `ArtCatalog.load_texture`（空路径时依赖调用方判断）。

### 1.7 像素风 → 高清手绘

复合风险（叠加 1.1–1.6）：

1. **滤波：** 多处强制 `TEXTURE_FILTER_NEAREST` → 手绘发锯齿；需 Presentation 批量改为线性或按资源标记。  
2. **格宽：** 保持逻辑 32px 格、美术只提高纹理分辨率并缩放适配 → Gameplay 可不动。若改格宽 → **高** 风险动 `Game.TILE`。  
3. **脚点/半身像裁切/建筑 overhang/scale_h：** 几乎必调。  
4. **程序化高草**（`Polygon2D` 色块）与像素阴影椭圆：手绘风格下会显得违和，需换表现，无玩法依赖。

---

## 2. 专项结论

### 2.1 哪些文件可以完全不动？（同名换包 + 保持 32 格 + 仍用离散帧）

- `scripts/combat/combat_logic.gd`
- `scripts/story/*.gd`
- `scripts/data/game_data.gd` 的表加载与数值 API（路径函数仅转发）
- `data/export/*.json`（除你想改 `anim` 键名）
- 存档格式与 `SaveSystem` 读写字段语义
- 格子 solid / 传送 / 对话触发算法本身

### 2.2 哪些只需替换资源？

- `assets/characters|tiles|icons|fx|buildings|props|ui`（**文件名保持不变时**）

### 2.3 哪些 Presentation 脚本需要调整？

| 场景 | 脚本 |
|------|------|
| 改路径约定 / 新角色 id | `art_catalog.gd` |
| 改帧格式 / 脚点 / 半身像构图 | `actor_visual.gd` |
| 换动画技术 | `player.gd`（表现段）、`follower.gd`、`battle_fx.gd`、`battle_overlay.gd` |
| 换 tileset 分辨率或墙图 | `field_world.gd`；地图数据里的 `overhang`/`scale_h` |
| 换标题/任务书 UI | `title_screen.gd`、`quest_hud.gd` |
| 手绘滤波 / 主题色 | 各 UI + `ui_style.gd` |

### 2.4 哪些 Gameplay 脚本仍可能被波及？

| 文件 | 原因 | 是否算「核心逻辑被美术绑架」 |
|------|------|------------------------------|
| `game.gd` | `TILE` / `WALK_FRAME_SEC` | 仅当改格像素或帧时序时 |
| `player.gd` | 移动与换帧同文件 | 换动画实现时易误改移动 |
| `field_world.gd` | 逻辑+贴图生成一体；城墙路径硬编码；跟随帧 `% 4` | 换地图美术时常打开此文件 |
| `town_data` / `east_data` / `room_data` | 几何与 `tex` 路径混写；东图 build 调 `monster_art_path` | **是** — 换建筑/NPC 图名会改「地图逻辑脚本」 |

### 2.5 隐藏的资源路径依赖（绕开 ArtCatalog）

| 位置 | 路径类型 |
|------|----------|
| `town_data.gd` BUILDINGS/props/npcs | 完整 `res://assets/...` |
| `east_data.gd` 建筑/树丛 + `monster_art_path` 写入 tex | 完整路径 / 运行时解析 |
| `room_data.gd` NPC/货架 | 完整路径 |
| `field_world.gd` `_spawn_wall_visuals` | `townwall.png` / `townwall-side.png` |
| `title_screen.gd` | cover/logo/btn/cloud/leaf |
| `quest_hud.gd` | `quest-book.png` |
| `field_world._prop_default_scale_h` | **文件名后缀** 决定默认高度 |
| `tools/probe_*` | 测试硬编码（不影响发行，但会在换包后假失败） |

### 2.6 视觉节点是否直接控制游戏逻辑？

| 检查项 | 结果 |
|--------|------|
| AnimationPlayer 驱动伤害/技能 | **无**（工程无 AnimationPlayer） |
| Sprite 尺寸决定 HP/ATK | **无** |
| Sprite 透明区作碰撞 | **无**；`player.tscn` 无 CollisionShape，通行靠格子 |
| 交互是否靠 Sprite AABB | **无**；`try_interact` 用面向邻格 |
| FX / 立绘是否挡住结算 | **节奏耦合**：`await BattleFx.play` 后才 `strike`；数值不由 FX 计算。缺图有 timer 降级 |

### 2.7 是否存在依赖美术尺寸的碰撞与交互？

**碰撞 / 交互判定：不依赖。**  
**显示适配：依赖** — 建筑/NPC/prop/战场立绘用 `get_width/height` 算 scale 与 offset；墙用纹理尺寸铺条。换高清后只影响观感与遮挡，不改 `is_solid`。

---

## 3. 风险分级清单

### 高

| ID | 问题 | 为何算高 | 建议修复（最小） |
|----|------|----------|------------------|
| H-A | ~~地图 `*_data.gd` 与几何混写完整 `tex` 路径~~ **已缓解（2026-12-11）** | 地图现用 `visual` / `monster_id`；`field_world` 经 `ArtCatalog.map_entry_*` 解析；城墙走 `wall_h/v_path`。换图文件名时改 Catalog 或 assets，不必再为路径改 solid/门逻辑。仍保留 legacy 完整 `tex` 兼容。 | 已落地；探针 `probe_map_visuals` |
| H-B | ~~无角色/战斗动画抽象；帧驱动写在 `player.gd`~~ **已缓解（2026-12-11）** | 行走周期在 `WalkAnimator`；`player` 只调 tick/idle；跟随用 `walk_frame()`。战斗 overlay 经 `play_skill_fx` / `hit_react` 契约 await，结算仍在 overlay。换 AnimationPlayer 时优先替换 WalkAnimator / BattleFx 内部。 | 已落地；探针 `probe_walk_animator` |
| H-C | `Game.TILE = 32` 与 tileset 切分强绑定 | 若手绘改为非 32 逻辑格，坐标与全图数据失效 | **产品约定：换画风不改逻辑格宽**；高清只提高纹理分辨率。若未来要改格宽，单开迁移任务，禁止与换皮同一批次 |

### 中

| ID | 问题 | 建议 |
|----|------|------|
| M-A | ~~标题/任务书/城墙未收口~~ **已缓解（2026-12-11）** | `ArtCatalog.ui_path` / `ui_texture` / title cloud·leaf；`title_screen`、`quest_hud`、城墙均经 Catalog。 | 已落地 |
| M-B | `east_data` build 时写入 `monster_art_path` | 字段只存 `monster_id`，生成视觉时再解析 |
| M-C | `BattleFx` 硬编码像素尺寸 + 直接操作 Sprite2D | 尺寸改配置表；或按纹理比例自动适配 |
| M-D | 半身像裁切比例写死 `0.78` | 手绘肖像构图不同时集中改 `ActorVisual.bust_atlas` |
| M-E | 全局 `TEXTURE_FILTER_NEAREST` | 手绘包用线性滤波或按纹理导入设置，避免脚本写死 |
| M-F | Prop 默认高度靠文件名后缀 | 地图数据补全 `scale_h`，逐步删除后缀启发式 |
| M-G | `walk_prefix` / bust / battle 仅三角色 match | 新角色必须改 Catalog（可接受）；可改为约定路径无 match |

### 低

| ID | 问题 | 说明 |
|----|------|------|
| L-A | `ui_style` 扁平色主题 | 换「皮肤」需改色，非资源替换 |
| L-B | 程序化高草 Polygon2D | 纯表现占位 |
| L-C | 探针硬编码 assets 路径 | 换包后更新探针即可 |
| L-D | `menu_screens` 体量 | 换皮痛点在布局，不在公式；已有不拆约定 |
| L-E | 脚点用 `get_height()` | 仅显示；可接受 |

---

## 4. 与「重构宣传」的偏差（审查意见）

1. **Catalog 未成为唯一入口** — 地图与标题仍大量硬编码；换皮文档若只写「改 ArtCatalog」会误导。  
2. **player 表现与移动未物理分文件** — ActorVisual 减轻了路径重复，但动画时序仍在角色控制器内。  
3. **战斗表现与结算的 await 边界是正确且必要的** — 不应拆掉；应文档化为契约，而非假装「完全无关」。  
4. **碰撞与交互对美术尺寸的隔离是扎实的** — 这是本项目可替换性最强的一块，应保留，不要为「纯净架构」引入基于 Sprite 的物理。

---

## 5. 推荐行动优先级（不为完美而重写）

1. **约定（零代码）：** 换画风 = 同名替换 + 逻辑格保持 32；手绘提高分辨率，用 scale/`scale_h`/`overhang` 适配。  
2. **小改（中优先）：** 城墙 + 标题 + 任务书路径进 Catalog；东图固定怪只存 id。  
3. **中改（高优先但可排期）：** 地图 `tex` → `visual` id，Catalog 解析。  
4. **仅当真正换动画技术时：** 再抽 Animator 接口；不要提前上复杂框架。  
5. **不要做：** 为解耦重写 `menu_screens`、重写战斗数值、引入巨型 PresentationManager。

---

## 6. 验收口径（务实版）

| 验收项 | 是否达到 |
|--------|----------|
| 同名替换角色/怪物/地砖/FX/图标后，核心公式与任务无需改代码 | **是**（需人工调脚点/滤波的除外） |
| 任意改文件名 / 动画中间件 / 格像素 / UI 皮肤系统零改脚本 | **否** |
| 更换美术永不打开 `town_data` / `field_world` / `player.gd` | **否** |
| 碰撞与交互不依赖贴图尺寸 | **是** |

**最终判断：** 项目已具备 **Demo 级、同名资源包可替换性**；尚不具备 **管线级、动画实现无关的完全表现解耦**。按第 5 节小步收口路径依赖即可继续提高，无需推翻现有稳定系统。
