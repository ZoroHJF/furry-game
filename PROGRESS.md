# Godot 工程进度

规范文档：`docs/TECH_SPEC.md`（总约定）、`docs/DATA_EXPORT.md`（Excel→JSON）。

## 当前阶段

可玩骨架已通：字段（主城 / 东方 / 室内）、战斗多卡与道具、表驱动刷怪与商店、菜单、封面标题；**任务 / 事件 / 剧情骨架 A～F 已落地**（示范主线 `q_demo_welcome` 可玩通）。数值以 Excel 为原稿，经导出 JSON 进游戏。美术 polish、锻造、正式主线内容量仍待扩展。旧 Canvas 版仍在 `D:\WorkStation\`。

## 已完成

- 2026-12-19 新游戏小队只有佐罗。磊和影子不再默认在队伍里，也不出战。事件动作 `join_party:角色id` 可以把他们加入小队菜单，加入后仍要玩家自己点出战。旧存档里已经在队的人保持不变。还没有哪条任务接上这个动作。
- 2026-12-19 主线接到「踏上旅途1/4」。城堡里和国王对话会交掉「出发前的准备」（金币 100），领奖后继续谈话并接取新任务（金币 50）。新任务进行中，第一次离开城堡先听国王说「。。。」再回主城。踩上南门通往东方的出口先自言自语并交任务，领奖后说快乐屋；从可以领奖开始，再踩南门会被退回一格。句子在两本表里，探针 `probe_quest_data` / `probe_quest_flow`。
- 2026-12-19 小队中间全身像和装备界面左侧立绘换成 `D:\WorkStation\imagine\角色原图` 的 `ray .png`、`zoro.png`、`shadow.png`。三张都是 756×1344、色型 6 的透明 PNG，原样写入 `assets/characters/heroes/{id}-figure.png`。界面按比例缩小，用线性过滤。旧 `*-bust.png` 仍给战斗卡和商店复活预览裁脸。行走帧、对话表情、小头像和战斗立绘未换。
- 2026-12-18 装备界面左侧下方的角色小图标改用同一张 `assets/portraits/avatar/card/{id}.png`（表情 `_1`，106×106）。格子里显示约 58×58，由界面缩小，没有另做一套图。
- 2026-12-18 界面小头像和表情的对应：主界面左上角角色栏用 `assets/portraits/avatar/{id}.png`（46×46，表情 `_7`）。小队左边角色卡、小队技能页头像、存档栏小图标、装备底栏共用 `assets/portraits/avatar/card/{id}.png`（106×106，表情 `_1`）。现有 `zoro`、`ray`、`shadow`。战斗卡、商店图标和对话原图未改。细则在 `docs/STYLE_GUIDE.md`「界面小头像和表情号」。
- 2026-12-17 图片切分改走本地命令 `tools/imgcut/imgcut.ps1`（System.Drawing）。`split` / `crop` / `scale` / `convert` / `sheet` 只打印数量、尺寸和目录。相同输入和参数会跳过，记在输出目录的 `.imgcut-cache.txt`。
- 2026-12-17 从 `imagine\角色原图\1.png` 切出 6 个角色。地图图是 64×64，脚在画布底边，按从左到右、从上到下编号，放在 `assets/characters/npc/1.png`–`6.png`。对话框半身是正方形，放在 `assets/portraits/dialog/1.png`–`6.png`。还没改名，也没挂到地图上。对话代码要的文件名是 `{id}-0.png`。
- 2026-12-17 `assets/characters/` 拆成三层，文件名不变。行走帧、bust、battle 进 `heroes/`；站立 NPC 进 `npc/`；怪物立绘进 `monsters/`。`ArtCatalog` 按这三层取图。旧进度里的平铺路径是当时的位置。
- 2026-12-16 小队可「设为队长」。按钮在出战/卸下下面，同样 180×52。角色卡右上角画有柄小红旗，比出战金星略大。未手动指定时，队长是角色卡从上到下第一个已出战的人。指定未出战的人会先让他出战；出战已满 4 人则弹窗「出战队员已达上限。」并不改队长。队长放到出战名单第一位，地图带队和对话左侧头像跟着走。卸下或战斗倒下会取消手动指定；全员倒下并在城门复活时，队长和出战名单恢复成开战前。剧情条件新增 `leader:角色id`。
- 2026-12-16 影子场地行走换成 `角色MP4\影子\完成图` 的四向 GIF（360×400、各 6 帧、0.78 秒，透明底）。按 §3.4 与磊、佐罗同一套落到 **64×64**：24 帧联合轮廓高 372px，比例约 0.156，角色高 58px；每方向只平移一次，中位脚线到 y=59、脚点到 x=32。输出 `assets/characters/shadow-{dir}-00..05.png`。站立四向都用第 00 帧。旧 112×112 的 `shadow-{dir}.png` 与 `-1/-3` 保留。头像和战斗图未换。
- 2026-12-16 对话框加上左右头像。说话者是 `party` 时头像在左，用出战名单第一人（没人出战用佐罗），名字用角色表。其他说话者头像在右，名字条先空着。数值表「对话」新增列「表情」，导出 `expr`；空或 0 是默认脸，编号含义不写死。图放 `assets/portraits/dialog/{id}-{号}.png`，缺图时队员暂用半身头像。地图上一句闲聊不进这张表，表情按 0，有 npc id 时仍走右侧。
- 2026-12-16 地图跟随间隔从 3 格改为 2 格（`FieldWorld.FOLLOW_GAP`）。旧间隔按约 3 格高的 112 行走图留空；64×64 新图大约 2 格高，3 格会空得太开。第 i 个跟随者仍落在走过的第 `i * FOLLOW_GAP - 1` 格。影子仍是旧大图，缩短后间距会偏紧，等换 64×64 再对齐。
- 2026-12-16 佐罗场地行走换成 `角色MP4\佐罗\佐罗完成图` 的四向 GIF（180×240、各 6 帧、0.78 秒）。按 §3.4 整段统一缩放到 **64×64**：24 帧联合轮廓高 217px，比例约 0.267，角色高约 58px；每方向只平移一次，中位脚线到 y=59、脚点到 x=32。输出 `assets/characters/zoro-{dir}-00..05.png`。站立四向都用第 00 帧，`WalkAnimator.REST_FRAME` 改为按角色分开（磊的帧号不变）。旧 112×112 的 `zoro-{dir}.png` 与 `-1/-3` 保留。头像和战斗图未换。探针 `probe_walk_animator` / `probe_idle` / `probe_art_catalog` / `probe_follow` / `probe_map_visuals` PASS。
- 2026-12-14 待机改用行走中立帧 + 修行走闪动：待机不再读 `{id}-{dir}-idle.png`，直接复用该方向中立行走帧（磊 down=04 / up=04 / right=00 / left=04，表在 `WalkAnimator.REST_FRAME`），尺寸与脚线天然对齐。闪动根因是每走完一格 `moving=false` 的那一帧先执行待机贴图，下一帧才进入下一步；现在只在“这一帧确实不起步”时才进待机，起步当帧由 `resume_walk` 立即切回行走帧，跟随者用 `Player.wants_walk()` 把格子空档算作行走，不再闪回站姿。`ArtCatalog.idle_path` / `ActorVisual.load_idle_frames` / `apply_idle_frame` 随专用待机图方案一并移除；此前生成的 4 张 `ray-*-idle.png` 及其 `.import` 已删除。新增 `probe_walk_idle_switch`（逐帧断言行走时 idle 不激活、起步即行走帧、松键后落中立帧、撞墙站定），与改写后的 `probe_idle` / `probe_walk_animator` / `probe_art_catalog` / `probe_follow` / `probe_map_visuals` / `probe_tiled_town` 均 PASS；实机截图确认格子边界无姿态跳变，临时截图与脚本已删除。
- 2026-12-14 磊待机图落地（已由“待机改用行走中立帧”取代）：源为 `角色MP4\磊\磊完成图\待机\{down,up,left,right}.png`（600×600 正方形），统一比例约 0.1163 生成 **64×64** `assets/characters/ray-{dir}-idle.png`（直接 64/600 再 ×1.09 匹配行走帧角色高度），脚线锚定 y=59，最低不透明行 y=58，与行走帧一致；裁掉四周透明留白，不做非等比拉伸。停止即显示待机姿势，行走恢复。实机四向截图对比尺寸/脚线正常。探针 `probe_idle` / `probe_walk_animator` / `probe_art_catalog` / `probe_follow` / `probe_map_visuals` PASS；临时脚本与截图已删除。
- 2026-12-14 磊待机姿势（已由“待机改用行走中立帧”取代）：行走停止即切待机帧（玩家与跟随者），待机图按 `{id}-{dir}-idle.png` 读取，四向缺图时回退行走第 0 帧；站立即有 1px 上下浮动（约 1.4s 一循环），起步自动复位。`WalkAnimator` 增加 `tick_idle`/`stop_idle`，脚底偏移抽成 `ActorVisual._fit_sprite` 供行走/待机共用。新增 `probe_idle` 覆盖路径、回退、偏移与浮动；与 `probe_walk_animator` / `probe_art_catalog` / `probe_follow` / `probe_map_visuals` 均 PASS。实机截图用临时四向待机图验证：站立即待机图、行走无待机图、浮动 1px；临时图与截图已删除。四向待机图交件规格写入 `ART_ASSETS_PLAN` §3.4 与 `STYLE_GUIDE`。
- 2026-12-14 磊场地行走接入：`角色MP4\磊\磊完成图` 四方向 6 帧 GIF 转 **64×64** 透明 PNG（`assets/characters/ray-{dir}-00..05.png`，脚底居中、底边留 4px）。画布宽度由 48 调到 64（高度仍 64），让侧向尾巴在脚居中的前提下完整放下；`STYLE_GUIDE` 与相关文档同步。转换用整方向统一缩放与统一偏移（源 GIF 各帧本身对齐），不做逐帧包围盒缩放/对脚，避免帧间抖动；`ArtCatalog` 自动优先 6 帧命名；`player` 6 帧步态跨两格、方向切换重置；`follower` 改用 0..1 phase 同步，避免不同帧数被截断。旧 112×112 磊素材保留可回滚；肖像/战斗立绘未换。探针 `probe_walk_animator` / `probe_art_catalog` / `probe_follow` / `probe_map_visuals` PASS。900×1200 交件与“整段统一缩放、禁止逐帧重组”的落地规则已写入 `STYLE_GUIDE` 与 `ART_ASSETS_PLAN` §3.4。
- 2026-12-13 美术阶段 C 预览：按磊设定图出单张向下待机；`assets/preview/ray-idle-down-preview-hi.png`、`ray-idle-down-48.png`（48×64）、`ray-idle-down-56x80.png`（56×80，脚底上 5px）、`ray-idle-down-64x96.png`（64×96）。未接 Catalog；完整帧后补。画布规格待策划在 48/56/64 间选定。
- 2026-12-13 Tiled 对象层道具按对象宽高缩放（`prop_tex`/`prop_anim`/角色/tile）；未改尺寸则保持原图。碰撞 footprint 仍按 props.json，不随拉伸变大。
- 2026-12-13 东图高草遇怪改跟 Tiled：去掉旧矩形 (24,32)–(39,39)；things 中 `tall_grass*` 脚格自动进 `高草` 区且不挡路。探针 `probe_map_zones` / `probe_tiled_east` PASS。
- 2026-12-13 东图出城落点 Y+2→(49,57)；东图 4 座 `brazier` 火盆加 `type=light`（黄昏/夜晚点光）。探针 `probe_tiled_east` / `probe_tiled_town` PASS。
- 2026-12-12 东图 Tiled 替换：`map/furry_tiled/east.tmx`（240×240）经 `tiled_east_loader.gd` 接入；回城 warp→town(34,44)；固定遇敌仍读表；高草区沿用旧矩形 (24,32)–(39,39)，用 RK `tall_grass_1/2/3` 铺视觉（可行走、进 `高草` 遇怪区）。旧稀疏 `east_data` 作回退。探针 `probe_tiled_east` PASS。
- 2026-12-12 字段光照第 2 期（主城点光）：things 中 `type=light` 生成 `PointLight2D`；已批量为路灯 `lantern_post`/`lantern_post_double` 与 (16,12) 烛台 `candelabra` 写入属性（含翻转路灯共 11 盏）；黄昏/夜晚按本地时亮、白天关；后续新灯在 Tiled 手加 `type=light`（可选 `light_kind`）。回滚点：`rollback/pre-point-lights` / 标签 `pre-point-lights`。探针 `probe_tiled_lights` PASS。
- 2026-12-12 字段氛围光照第 1 期：`CanvasModulate` 挂在 `World`（UI 不受影响）；室外按 **系统本地时** 四档（清晨 5–10 / 白天 11–16 / 黄昏 17–19 / 夜晚 20–4）；室内固定暖光；**不进存档**（每次重读本地钟）；约 30s 刷新。回滚点：分支 `rollback/pre-day-night-lighting`、标签 `pre-day-night-lighting`。探针 `probe_day_night` PASS。
- 2026-12-12 主城遮挡/烟囱修正：`wall`/`faces`/`facedetail`/`ledge` 挂入 `Entities` 并 Y-sort（南门城墙与角色互挡）；角色/道具 `z_index=0` 脚底锚点；doors 层无 type 的 `gid` 装饰（烟）只视觉、`draw_top` z=2000（修复曾超 4096 失效）、不 solid、不进门表。地图微调（教堂门口/城堡/喷泉/未拉伸资源）由 TMX 运行时加载。探针 `probe_tiled_town` / `probe_town_door_access` PASS。
- 2026-12-12 主城动画与进门手感：修 props 动画正则跨 `</tile>` 误匹配（全屏异常动画）；仅动画根 tile 播放；`SpriteFrames` speed=1、duration=ms/1000（修循环过快）；门传送格相对 Tiled 矩形 **Y+1**。探针 PASS。
- 2026-12-12 主城碰撞/动画/传送修正：有 footprint 的建筑按脚底盒挡路，树/小道具仍仅脚底 1 格；门四邻清理；east 传送按矩形覆盖多格（64×32→两格）；喷泉/旗帜/角色 idle 等读 tsx 动画播放。探针 PASS。
- 2026-12-12 主城 Tiled 替换：`main_town.tmx`（70×50）经 `tiled_town_loader.gd` 接入；门（含 church）、east 传送、demo_cat、出生点 (34,44)；图层+things 绘制；东图回城改 (34,44)。旧脚本主城作回退。探针 `probe_tiled_town` PASS。
- 2026-12-12 室内 Tiled 替换：`map/furry_tiled/rooms/` 七张 RK 室内图（shop/equip/church/castle/house1-3）；`tiled_room_loader.gd` + `RoomData` 优先读 TMX；室内地面用 RK atlas。旧 `_make` 作回退。探针 `probe_tiled_rooms` PASS。
- 2026-12-12 美术 B3 回退（方案 A）：取消主城建筑/道具 RK remap、南墙 Castle wall 地形与门饰；恢复旧建筑图与 townwall。保留 `assets/props/royal_keep/` + `royal_keep_props.gd`。B1–B2 地面试点保留。探针 `probe_town_doors` / `probe_royal_keep_pilot` PASS。
- 2026-12-12 美术 B3（已回退接线）：曾接入 RK 建筑 remap 与南墙地形；因门格错位/遮挡/拉伸问题按方案 A 撤回字段使用。
- 2026-12-12 美术 B2：主城南门内侧+广场条（x28–43,y36–44）用 Royal Keep Terrain 覆盖；`GroundRoyal` + `royal_keep_pilot.gd`；碰撞/传送/门不变。探针 `probe_royal_keep_pilot` PASS（144 格/60 石板）。
- 2026-12-12 美术 B1：Royal Keep TileSet 工程内副本 `assets/tiles/royal_keep/`（透明边 + baked）；`ArtCatalog.royal_keep_tileset_path` / `load_royal_keep_tileset`；探针 `probe_royal_keep_tileset` PASS（32×32、8 地形、Nearest）。
- 2026-12-12 美术规范锁定（仅文档）：混搭画风；地图角色统一 **48×64**（2026-12-14 改为 64×64，见上；取消英雄/NPC 双轨）；主城按 Royal Keep **town** 改造；地砖 **积极**接 Godot TileSet。`docs/STYLE_GUIDE.md` 重写；新增 `docs/ART_ASSETS_PLAN.md`；`TECH_SPEC` / `PRESENTATION_LAYER` 交叉引用。
- 2026-12-12 战斗状态 C0 验收：核对 `statpct`/`skip`/`heal` 全链路已接线；修逃跑失败未 `tick`（状态会多撑一回合）。探针 `probe_battle_status` + 回归 `probe_monster_ai` / `probe_battle_ext` / `probe_formation` / `probe_battle_fx` PASS。状态图标 UI、新效果类型仍后补。
- 2026-12-11 Boss AI（中量）：`ai=boss` 按 HP>50% / ≤50% 切换偏好（阶段1偏纯控制，阶段2偏高伤）；强技能轮换；少用普攻；极残血才自奶。Excel 牛头人已设 `boss`+6 技能并重导出。探针 `probe_monster_ai` PASS。完整 FSM/蓄力仍暂缓。
- 2026-12-11 战斗状态阶段 C0：`battle_status.gd` 结算 `skill_effects` 的 `statpct`/`skip`/`heal`；打击读修正攻击防御；禁行动跳过；开战/结束清空；纯变化技可只命中上状态；AI 已有同减益 −40。探针 `probe_battle_status` / `probe_monster_ai` PASS。
- 2026-12-11 怪物 AI 阶段 B：`battle_ai_context.gd` 集火 + 治疗预订；四性格权重拉开；support 可奶残血友方怪且不重复预订。示范 AI：support/tactical/defensive/aggressive。探针 `probe_monster_ai` PASS。
- 2026-12-11 怪物 AI 阶段 A：`monster_ai.gd` 效用评分选技能/目标；战术目标按玩家**出战技能**（回复/增益/减益）判定，不用特性；怪物表 `AI类型`；overlay 只执行计划。探针 `probe_monster_ai` PASS。
- 2026-12-11 怪物技能字段：怪物表新增「行动次数 / 技能 / 冷却除数」；现有怪行动次数=1；导出 `acts`/`skills`/`cd_divisor`；敌方回合按行动次数多次出手，就绪技能可放（不扣 MP），冷却=`ceil(MP/除数)` 且按怪回合倒数。无头 `probe_monster_skills` PASS。填法见 `docs/DATA_EXPORT.md`。
- 2026-12-11 商店购买：消耗品先数量弹窗（◀数量▶，默认 1，上限=金币可买件数）再二次确认；装备/技能书跳过数量、直接确认买 1。`Game.buy_item(id, count)`。教堂新增「休息」：100 金币回复出战存活成员全部 HP/MP。无头 `probe_shop` / `probe_shop_buy_ui` / `probe_close_x` / `probe_menus` PASS。预览稿 `docs/mockups/shop-qty-popup-preview.html`。
- 2026-12-11 战斗站位落地：`battle_formation.gd`（特性→槽位 + 溢出递补）；舞台左转 30° 阵列（小队左下 / 怪右上）；角色卡 4→2→3→1 左递补；怪血条 1→2→3→4 上递补与同名 a/b/c/d；野外 1～4 只（地图遇怪池，可混种，抽选细则待验收）；多怪瞄准与逐只敌方回合。探针 `probe_formation` PASS。预览稿保留于 `docs/mockups/`。
- 2026-12-11 地图区域 `zones`：`east_data` 用 `高草` 矩形 + 空占位 `水面`/`山洞`；`MapZones` 展开；`field_world` 按标签遇怪，高草表现仍用「高草」格。兼容旧 `tall{}`。探针 `probe_map_zones` / `probe_battle_ext` / `probe_spawns`。
- 2026-12-11 M-A + H-B：标题/任务书 UI 进 `ArtCatalog.ui_*`；`WalkAnimator` 接管行走帧时序（player/follower）；战斗 overlay 改用 `play_skill_fx`/`hit_react` 契约。探针 `probe_walk_animator` / `art_catalog` / `follow` / `battle_fx` / `battle_ext` / `menus` / `quest_hud_fix` PASS。
- 2026-12-11 H-A 落地：地图 `town/east/room_data` 改为 `visual` / `monster_id`，去掉完整 `res://assets` 路径；`ArtCatalog` 增 building/prop/npc/wall/`map_entry_*`；`field_world` 生成与城墙经 Catalog。无头 `probe_map_visuals` / `probe_art_catalog` / `spawns` / `follow` PASS。
- 2026-12-11 独立审查《美术替换风险报告》：`docs/ART_SWAP_RISK_REPORT.md`。结论：同名换包+保持 32 格下核心公式/剧情可不动；Catalog 并非唯一入口（地图 tex/标题/城墙仍硬编码）；无 AnimationPlayer、碰撞不依赖贴图尺寸；换动画技术与改格宽为高风险。建议先约定不改 TILE，再逐步 visual id / UI 路径收口。
- 2026-12-11 表现层最小必要解耦：新增 `ArtCatalog` / `ActorVisual`；行走图、半身像、战斗立绘、怪物图、图标、地砖、FX 路径集中管理；`GameData`/`SaveSystem` 路径 API 薄转发；FX 缺图安全降级；prop 支持 `scale_h`。地图 `tex` 内嵌与 `menu_screens` 拆分仍暂缓。文档 `docs/PRESENTATION_LAYER.md`。无头 `probe_art_catalog` / `follow` / `spawns` / `battle_fx` / `battle_ext` / `menus` / `quest_flow` PASS。未做编辑器内实机点操。
- 2026-12-10 接取流程调整：先与 NPC 走完任务介绍对话，对话结束后才弹「是否接取任务【名】」；确认后接取并记开场目标完成。示范：对话→确认→凑药水→回 NPC 交任务领奖。
- 2026-12-10 任务系统修正：接取二次确认；书本 icon 抠透明底；任务界面透明度对齐背包；放弃后可再接；奖励数量字加大；示范须回 NPC 交任务。动作 `offer_quest:id`。无头 `probe_quest_flow` PASS。
- 2026-12-10 任务 UI 修正 + 界面 v3 落地：`quest_hud` 用 `Button.icon` 直载书本图（修右侧格子布遮挡）；接取自动钉选；引导栏目标带 `(当前/需要)` 如 `(3/4)`。任务界面按确认预览重做：左列表+★追踪（≤2）/ 右详情目标进度+奖励（金币/经验/道具图标可点说明）；仅右上 × 关闭；放弃在右下并二次确认。Excel 任务表增 `奖励金币/经验/道具`，完成时发奖。无头 `probe_quest_hud_fix` / `probe_quest_ui` PASS。预览：`docs/quest-screen-preview.html`。
- 2026-12-10 任务/事件/剧情 **步骤 F（串联与回归）**：无头 `probe_quest_flow` 跑通「猫交互→对话分支→钉选→买/凑药水→完成→once 读档不重触发→闲聊/购买兼容」；回归 PASS：`probe_quest_data` / `quest_save` / `event_once` / `dialog_branch` / `quest_ui` / `growth` / `shop` / `shop_ui` / `menus` / `close_x` / `follow` / `spawns` / `battle_ext` / `gear_popup`。骨架批次收尾；未决见下方「未解决」。
- 2026-12-10 任务/事件/剧情 **步骤 E（任务 UI）**：书本 icon `assets/ui/quest-book.png`；`quest_hud.gd`（右侧 icon + 半透明引导栏，宽 1/6、底不过下 1/3，空文案固定提示，点击无反馈；点 icon 开界面）；`quest_screen.gd`（已接取/已完成、详情目标勾选、右侧钉选≤2、放弃/关闭/×）；挂 `main.tscn` layer 6/32；**未写入** `menu_screens.gd`。调试坐标标签左移避让。无头 `probe_quest_ui` PASS。
- 2026-12-10 任务/事件/剧情 **步骤 D（对话运行时）**：`dialog_runtime.gd` 节点/分支/`next`；对话框显示选项（方向键选、Z 确认）；`dialog_advance` 统一推进；主城猫村民 (27,18) 挂 `npc_id=demo_cat` + `dialog_id=dlg_demo_cat_01`（先 `notify_interact` 再回退开对话）；其它村民仍一句闲聊。无头 `probe_dialog_branch` PASS；`probe_event_once` 回归 PASS。
- 2026-12-10 任务/事件/剧情 **步骤 C（事件运行时）**：`event_runtime.gd` 按触发匹配条件与动作，`once` 写入 `fired_events`；挂钩 `add_item`（item_gained）、`close_dialog`/`begin_story_dialog`（dialog_end）、战斗胜/败、任务状态变化、`notify_interact`；读档 `suppress_story_triggers`；深度上限防环。示范链路：交互接任务→对话收尾目标1→药水凑齐目标2→任务完成记账。无头 `probe_event_once` PASS。对话树分支与地图 NPC 挂接仍属步骤 D。
- 2026-12-10 任务/事件/剧情 **步骤 B（状态与存档）**：`Game` 增加 `story_flags` / `fired_events` / `quest_log` / `tracked_quests`；`story_state.gd`（标记、条件解析、once 账本）与 `quest_runtime.gd`（接取/目标/钉选≤2/放弃/完成自动摘钉）；`SaveSystem.capture/apply_snap` 读写上述字段，旧档缺字段按空/默认；`reset_new_game` 清空；预留 `quest_ui_open`。无头 `probe_quest_save` PASS。事件自动触发与对话 UI 仍未接线（步骤 C/D）。
- 2026-12-10 任务/事件/剧情 **步骤 A（表结构与导出）**：数值表新增「剧情标记 / 任务 / 任务目标 / 对话 / 对话选项 / 事件」；文档表新增「任务文案 / 对话文案」；导出 `story_flags`/`quests`/`quest_objectives`/`dialogs`/`dialog_choices`/`events` 与 texts 桶；`GameData` 增加查询 API；示范 `q_demo_welcome`（对话 + 持有≥4药水）。无头 `probe_quest_data` PASS。运行时/存档/UI 尚未接线（步骤 B 起）。
- 2026-12-10 菜单关闭统一：去掉各子界面散落的「关闭/返回」按钮；背包/小队/装备/技能/商店与介绍弹窗、存读档页改为面板右上角方形「×」（`UiStyle.add_close_x`），点击等同原返回逻辑与键盘 X。主菜单列表「关闭」保留。无头 `probe_close_x` / `probe_gear_popup` / `probe_menus` PASS。
- 2026-12-10 装备 UX：点背包装备或已穿栏位 → 窄框介绍弹窗（售价、有加成属性、简介；表有 `specials`/`set_bonus` 则显示）→ **同一按钮**在「穿戴 / 卸下」间切换；弹窗用 × 关闭。背包选中装备用**同一套文案**（`_format_gear_info_text`），仅查看、不能穿脱。无头 `probe_gear_popup` / `probe_gear_info_text` / `probe_menus` PASS。约定写入 `docs/TECH_SPEC.md`。
- 2026-12-10 怪物刷怪接表：位置用地图 id；`地图 坐标` 定点（遇怪率字段无效）、`地图` 全图随机、`地图 高草` 区域遇怪；实际概率 = 地图遇怪率 × 怪物遇怪率。开战传 `monster_id`，战斗 / 掉落 / 立绘按怪；定点清除 `cleared_fixed`。史莱姆 `east 高草` 已进表。无头 `probe_spawns` PASS。
- 2026-12-10 数据入口：Excel 为原稿，`tools/export_tables.ps1` → `data/export/*.json`；`GameData` 改读 JSON。数值表新增「地图」登记册；商店含「商店位置」「开启条件」（条件本批只存不锁）。牛头人按表 atk=20、属性土。文档表正文进 `texts.json`。Excel「怪物」级别校验范围修为仅 C 列。无头 `probe_growth` / `probe_shop` / `probe_shop_ui` / `probe_menus` / `probe_follow` / `probe_battle_ext` PASS。文档：`docs/TECH_SPEC.md`、`docs/DATA_EXPORT.md`。
- 2026-12-09 战斗卡去掉星星、加方形头像；进出战斗用闪白+左右交替帘幕过渡（`battle_transition.gd`）。
- 2026-12-09 字段左上角出战信息栏：按出战人数上下叠排，单条约 160×90（屏宽/高 1/8），左正方形头像、右 HP/MP/经验条；仅字段显示，菜单/对话/战斗时隐藏。
- 2026-12-09 战斗多卡：出战成员分卡行动、已行动提示、全员行动后怪物回合；战场多角色立绘；倒下退出出战。战斗道具：消耗品列表→指定存活伙伴。高草（东方图 24,32–39,39）踩完一步 5% 遇怪。技能书图标按 `grade` 用 skillbook1–4。无头 `probe_battle_ext` PASS。
- 2026-12-09 修复小队：领队行走图跟随 `deployed_ids()[0]`（卸下佐罗后磊站上玩家格）；小队界面选中队员后光标停在该卡，出战/技能操作后也保持原光标。无头 `probe_follow` PASS。
- 2026-12-09 商店界面改成背包式左右分栏：左侧 `ScrollContainer` 列表（道具过多可上下翻动，光标跟随滚入可视区），右侧图标+详情预览；买/卖/复活预览同步。`ui_nav` 增加 `on_change` / `data` / `ensure_control_visible`。无头 `probe_shop_ui` PASS。
- 2026-12-09 全局 UI 方向键：`ui_nav.gd`（move_*/interact + ui_*）；字段菜单、背包/小队/装备/技能、商店、战斗命令 2×2 与技能列表共用。药店/装备店/教堂室内 NPC 对话打开对应界面；买/卖/复活走 `Game.buy_item` / `sell_item` / `revive_member`。无头 `probe_shop` / `probe_menus` PASS。
- 2026-12-09 出战成员地图跟随（轨迹跟随，间距 3 格）；字段菜单可用方向键选择、Z 确认。
- 2026-12-09 存档卡：右侧头像略放大（92/78）、文字整体上移；限宽与 bust 头像保留。
- 2026-12-09 迁移背包 / 小队（含出战与技能星）/ 装备穿脱 / 技能书面板；锻造仍占位。存档写入 inventory、gear、learned、deployed。战斗面板攻击改走 `combat_sheet`（含装备与特性倍率）。
- 2026-12-09 菜单按旧版：背包/小队/装备/锻造/技能/保存存档/读取存档 + 关闭。存档二级页：自动存档 + 档案1/2/3，确认框后写入；保存时自动档只读；战斗结束写自动档。
- 2026-12-09 战斗 UI 按旧版重做；回合战、换图、进屋、对话、主城可走。

## 进行中

无（任务/事件/剧情骨架批次已收尾；内容填表与新系统另开任务）。

## 下一步

1. 用 Excel 填正式主线/支线任务与对话（沿用现表结构）
2. 锻造界面
3. 高草晃动与纵深细化
4. 兽人精华 UI；光照第 1～2 期已落地（氛围+主城路灯/烛台）；窗户光/室内点光/东图后补
5. 商店「开启条件」按剧情标记真正上锁；`enter_map` 进图事件按需挂字段
6. （低优先）地图传送表 / 固定遇敌表；渐进拆 `menu_screens.gd`；战斗状态图标 UI；Boss 完整 FSM/蓄力

## 未解决 / 已知限制（任务骨架批次）

- 仅示范任务 `q_demo_welcome`；正式剧情内容未填。
- 对话中途存档仍建议避免（对话打开时存档页可被菜单挡住一部分，未做「对话中禁止存档」硬锁）。
- `enter_map` 事件 API 已有，字段换图未自动派发（防读档误触）。
- 任务目标类型 `goto` / `kill` 表已预留，运行时未做专用进度钩（示范用 `talk` + `collect`）。
- 书本 icon 为 JPG 转 PNG，背景非完美透明，小图标下可接受。
- 未在编辑器内做完整 F5 手玩验收（以无头探针为准）；请策划 F5 走一遍猫村民→药店流程。

## 技术债（有意暂缓）

- `menu_screens.gd`：现有背包/小队/装备/技能/商店 **暂不拆**（低优先）。**新 UI 禁止再堆进该文件**；任务日志等走新脚本 + `menu_screen_open`。开工进度分析必须点名此项。见 `TECH_SPEC.md` §6。
- 战斗状态已结算（含逃跑失败 tick 修复）；Boss 中量 HP 阶段已接入；状态图标 UI、完整 Boss FSM、新效果类型仍后补。
- 锻造菜单占位；商店开启条件未锁；Excel 地图几何仍不经 Tiled（东图等仍 `*_data.gd`）。
- **美术翻新**：规范已锁定；**主城 + 室内均已 Tiled 加载**；进门/烟囱/南门遮挡本轮已修。B3 建筑脚点方案仍后补；请 F5 再验商店烟与南门出城。

## 已完成（续）

- 2026-12-09 UI 修复：战斗首轮方向键改 `_process`+`is_action_just_pressed`（避开 GUI 焦点吞键）；技能/道具列表 `ScrollContainer` 可滚；读档确认框锚点与旧版坐标对齐；封面 Logo/贴图按钮对齐旧版（520 宽 Logo，右侧 292×68 `title-btn`）。
- 2026-12-09 养成/数据：接入 1–60 等级表（zoro/ray/shadow），`combat_sheet` 按等级行 + 特性倍率；`give_exp` / `exp_to_next`；胜利用 `give_exp`；小队与字段 HUD 显示距离升级/已满级；道具/装备/技能书 `quality` 与图标色底（1 深褐、2 绿、3 蓝、4 橙、5 红）。锻造与兽人精华暂缓。无头 `probe_growth` / `probe_menus` PASS。
- 2026-12-09 战斗表现：九招技能特效（`battle_fx.gd`，结算在播完后）；挨打抖动与闪烁；暴击金字；高草遇怪闪白三下 + 80 格旋入/旋出，固定怪仍用帘幕。
- 2026-12-09 封面/标题：启动先封面；新的冒险 / 读取存档 / 设置占位 / 关于我们；云与落叶装饰；`cover.png` 转为真 PNG。

## 已定决定

- 2026-12-10 数值以 Excel 为唯一原稿；运行时只读 `data/export/*.json`；改表后须跑 `tools/export_tables.ps1`。不在运行时读 xlsx。
- 2026-12-10 审计落地选型：A1/B1/C2/D1/E2——牛头人等战斗数值以表为准；含文档表正文；技能 anim 固定对照表；商店加地图位置 + 开启条件列（条件本批只存不锁）。
- 2026-12-10 地图 id 以「地图」表为准；商店位置、怪物位置均填地图 id（如 `town`/`east`），不用中文地图名。几何仍由 `*_data.gd` 生成。
- 2026-12-10 刷怪位置写法：`map x,y` 定点 / `map` 全图随机 / `map 高草` 区域；野遇实际率 = 地图遇怪率 × 怪物遇怪率；定点忽略怪物遇怪率。
- 2026-12-10 装备介绍弹窗：窄框 + 单按钮穿/卸切换；背包与装备界面共用介绍文案，背包只读。
- 2026-12-10 拆分 `menu_screens.gd`：**暂不拆**（低优先）。同时硬性约定：**新界面不得再写入该文件**；新建脚本/场景，经 `Game.menu_screen_open` 挂载。下次功能开工前的进度分析须识别并遵守（任务/剧情 UI 尤其适用）。见 `TECH_SPEC.md` §6。
- 2026-12-09 以 Godot 4 重做，不移植旧 JS 运行时。素材与策划表继承。日常预览用编辑器 F5，不以浏览器为主。
- 2026-12-09 优先功能迁移；美术 polish 不挡玩法。
