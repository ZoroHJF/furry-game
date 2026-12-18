# 美术资产分类与接入计划

状态：已确认（策划）。实现代码另开任务，本文只定规范与路线。  
配套：`docs/STYLE_GUIDE.md`、`docs/PRESENTATION_LAYER.md`、`docs/TECH_SPEC.md`。

## 1. 已确认决策

| 项 | 决定 |
|----|------|
| 画风 | **混搭**：地图/行走 = 高精度像素；头像/立绘/战斗 = 高清插画 |
| 分辨率 / 逻辑格 | 1280×720 / **32×32**（不改 `Game.TILE`） |
| 地图角色画布 | **统一 64×64**，脚底居中、底边之上 4px（与 Royal Keep 相同）。**取消**英雄与 NPC 双轨尺寸 |
| 第一块试点 | 用包内 **town** 思路**改造现有主城**（不是另起空测试图为主） |
| 地砖接入 | **积极**：试点 Godot **TileSet 地形**（自动拼接、水面动画等），接受局部场景/脚本改动 |
| 原包位置 | `map/royal_keep/` 作供应商原包；运行时经整理后的 `assets/`（或 `assets/packs/…`）引用 |
| 本阶段不做 | UI 重美、装备外显、英雄攻击/技能动作、完整 2D 光照、真爬高玩法（可先视觉墙高） |

## 2. Royal Keep 包摘要

路径：`map/royal_keep/`

- `royal_keep_tileset_v1.1`：主包（地砖、道具、动画、27 角色、Tiled、Godot `.tres`、示例图）
- `royal_keep_seasons_v1.1`：秋/冬同名替换（草/树/土/水等；石木屋顶与角色不变）

规模约：514 tiles、265 props、18 animated props、27 characters、4 示例地图（yard / **town** / moat / wilds）。  
许可：可进商业游戏；不可把素材再当素材包分发；不可用于训练 AI。公开仓库时注意条款。

## 3. 目标目录分类（轻量加子目录）

### 3.1 供应商原包（保持完整，供对照）

```text
map/royal_keep/
  royal_keep_tileset_v1.1/
  royal_keep_seasons_v1.1/
```

### 3.2 游戏运行时（目标树）

```text
assets/
  tiles/
    basic/                 # 旧草/土等，过渡期
    royal_keep/            # 运行时 TileSet 所用 atlas / 必要散图
      seasons/autumn|winter/

  props/
    nature/                # trees, plants, rocks
    furniture/             # containers, yard 小件
    market/ | camp/ | garden/ | pickups/ | fences/

  buildings/
    town/ | castle/ | houses/

  walls/                   # 墙段、旧 townwall、立面相关
  decals/                  # 地面贴花
  bridges/                 # 桥段（可并入 props，优先独立便于检索）

  env_fx/                  # 场景动画：火把、旗、喷泉、烟…（≠ 战斗 fx）
  fx/                      # 战斗技能特效
  ui/

  characters/
    heroes/                # 佐罗、磊、影子：行走帧、bust、battle
    npc/                   # 站立 NPC（村民、店员等）
    monsters/              # 怪物立绘（minotaur 等）

  portraits/
    avatar/                # 左上角角色栏：46×46，来自对话表情 {id}_7.png
      card/                # 小队、存档、装备底栏：106×106，来自 {id}_1.png
    dialog/                # 对话表情：276×276。优先 {id}_{表情号}.png（0 为 {id}_0.png），没有再用 {id}-{表情号}.png，然后 {id}.png
    bust/                  # 高清立绘
  battle/
    party/                 # 高清侧后方
    enemies/

  _source/                 # 可选：设定图 / AI 原图（可不进发布）
```

### 3.3 分类原则

1. **tiles**：贴地、自动地形、水面帧；逻辑 32。  
2. **decals / bridges**：贴花与桥，不与树/房混放。  
3. **buildings**：大体量、有 footprint、可遮挡；**props**：中小装饰。  
4. **walls**：墙段/立面；与 `props/walls`、旧 `townwall` 汇合。  
5. **env_fx** ≠ **fx**（场景循环 vs 战斗技能）。  
6. **季节**：同 visual id，换 `seasons/<name>/` 路径。  
7. **角色**：地图层统一 64×64；高清三件套进 portraits/battle。  
8. **ArtCatalog** 只认 runtime `assets/`；迁目录时改 Catalog，不改战斗公式/存档语义。

### 3.4 角色行走素材交付与缩放（900×1200 GIF）

- 交件规格：透明底、四方向（上/下/右/左）、每方向 6 帧、**900×1200**（3:4）、约 0.13s/帧。后续素材继续按此规格提交。
- 落地画布 **64×64**：脚点在画布水平中心 x=32，脚线在 y=59（底边留 4px）；角色高约 58px。
- 缩放规则：**整段素材统一处理**。抽出帧后，同一方向的 6 帧共用同一缩放和同一平移；缩放按该方向全部帧的联合轮廓计算，脚点与脚线只取一次。源帧原有的身体摆动、抬脚与尾巴运动原样保留。
- **禁止逐帧重组**：不要对每一帧单独按包围盒缩放、单独重新对脚或单独裁切重排。侧向尾巴摆动会改变包围盒宽度，逐帧缩放会造成帧间大小和位置跳动。
- 900×1200 与 64×64 同为 3:4，整图等比缩放不会裁掉内容；裁切只可能来自“脚点居中”这一锚点变化，需按 64 宽确认轮廓左右余量。
- 示例（磊）：四向联合轮廓 800×1019，统一比例约 0.0569，成品角色高约 58px；右向尾巴距左边缘约 1px。
- 命名 `{id}-{dir}-00..05.png`（两位数补零），避免与旧 4 帧 `{id}-{dir}-1/-3.png` 冲突；成品放 `assets/characters/heroes/`。站立 NPC 放 `assets/characters/npc/`，怪物立绘放 `assets/characters/monsters/`。导入后跑 `probe_walk_animator` 等探针。
- **待机姿势**：复用本方向行走帧里的**中立帧**，不单独出待机图，尺寸与脚线因此天然一致。中立帧标准是双脚都着地、没有明显的前后步幅。表在 `WalkAnimator.REST_FRAME`，按角色分开：磊 down=04 / up=04 / right=00 / left=04；佐罗和影子四向都是 00。新角色按这四条重挑并更新该表。
- 上下浮动由 `WalkAnimator` 运行时完成（1px、约 1.4s 一个来回），不要烘焙进帧图。
- 若将来单独出待机图：`{id}-{dir}-idle.png`、**64×64**、脚点 x=32、脚线 y=59，画中性站姿；源图可用正方形高清图，统一等比缩放并按行走帧身高匹配，**禁止非等比拉伸**。当前代码只读行走帧，接入前需改 `WalkAnimator` 的取图。

## 4. 开发路线（更新后）

### 阶段 A — 规范（本文 + STYLE_GUIDE）✅ 文档批次

- 混搭与 64×64 写入指南  
- 分类与 Royal Keep、town、TileSet 积极路线写入本文  

### 阶段 B — 主城 town 改造 + TileSet 积极接入（进行中；B1–B2 ✅；B3 字段回退）

目标：主城视觉向 Royal Keep **town** 靠拢，并真正用上 Godot TileSet 地形。

建议切片（每次一个明确目标）：

1. **B1** ✅ 引入 TileSet 资源：运行时副本在 `assets/tiles/royal_keep/`（透明边 + baked 两套 `.tres`/`.png`）；`ArtCatalog.load_royal_keep_tileset`；探针 `probe_royal_keep_tileset` PASS（32 格、8 地形、Nearest 工程默认）。未改 `field_world`。  
2. **B2** ✅ 主城地面试点：`GroundRoyal` + `royal_keep_pilot.gd`；矩形 x=28–43、y=36–44（南门内侧走廊 + 横向广场条）；`set_cells_terrain_connect` 映射 cobble/meadow；solid/warps/doors 不动。探针 `probe_royal_keep_pilot` PASS（144 格）。  
3. **B3** ⚠ 曾接入建筑 remap + 南墙地形，导致门洞与逻辑门格错位、角色被楼盖住、小图硬拉旧占地不自然。**已按方案 A 回退字段接线**（恢复旧建筑/墙精灵与摆放）；`assets/props/royal_keep/` 与 `royal_keep_props.gd` **保留未删**，供日后按 footprint 重做门格再用。探针 `probe_town_doors` PASS。  
4. **B4** 场景动画：火把/旗等进 `env_fx`，小范围循环（B3 建筑重做前可先做，或等门对齐后再做）  
5. **B5** 回归：进出室内、商店、任务猫、存档位置；无头相关探针 + F5 走主城  

暂缓（不挡 B）：完整高低爬升玩法、2D 点光、东图全图换皮、季节切换 UI。

风险：`field_world` 当前偏「代码铺 TileMap + 数据几何」。积极路线会动地图表现生成；须**小区域试点**，确认前不大拆玩法数据。

### 阶段 C — 一名英雄四形态样板

- 地图 walk：64×64、四向、对齐脚点  
- 高清：头像、立绘、战斗侧后方各一  
- 对照主城新像素比例验收  

### 阶段 D — 目录轻量迁移 + Catalog 收口  

复制迁移，保留旧路径过渡期；禁止擅自删正式资源。

### 阶段 E — NPC / 普通怪规范扩样  

包内人形可作镇民；Furry NPC 走同画布 custom。

### 阶段 F — 批量与工具  

检查尺寸/透明/命名；季节；再评估高低地与光照。

## 5. 与任务书条目的关系（摘要）

| 任务书 | 本计划 |
|--------|--------|
| 0.x 检查与规范 | A + 既有 Godot 可玩工程（多数技术底座已完成） |
| 1.1–1.2 地砖与装饰 | B，素材以 Royal Keep 为主 |
| 1.3 高低结构 | 美术可先摆墙高；玩法爬高后置 |
| 1.4 遮挡排序 | 沿用脚点/Y 排序；接 props.json origin |
| 1.5 动态与光照 | env_fx 先于 2D 光照 |
| 2.x–3.x 角色 | 画布改为统一 64×64；高清仍混搭 |
| 勿假设战斗等未做 | 玩法已可玩；美术批次不借机大重构系统 |

## 6. 验收标准（阶段 B 完成时）

- 主城至少一片区域使用 Royal Keep 风格 TileSet 地形，像素清晰（1280×720）  
- 进出门、对话、商店、示范任务仍可用  
- 角色（含现有英雄临时缩放或新 64×64）脚点与遮挡可接受  
- 未删除 `map/royal_keep` 原包；未用临时图覆盖无备份的正式资源  

## 7. 下一步（待开工令）

**B1–B2 保留；B3 建筑/墙字段接线已回退。** 下一刀待确认：B4 env_fx，或按 footprint 重做 B3（方案 B）。  
F5 建议：确认商店/民居/教堂/城堡能进门；南门内侧仍可为 RK 地砖试点；建筑应为旧立面。
