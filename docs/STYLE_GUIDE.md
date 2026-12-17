# 美术风格指南

现行接入与目录计划见 `docs/ART_ASSETS_PLAN.md`。表现层换图约定见 `docs/PRESENTATION_LAYER.md`。

## 选定风格（混搭）

| 层 | 风格 | 说明 |
|----|------|------|
| 地图 / 场景 / 行走精灵 | 高精度像素，3/4 俯视 | 以 Royal Keep 包为地图主参考 |
| 头像 / 立绘 / 战斗形象 | 高清插画 | 与地图像素刻意混搭；不要用行走帧放大代替 |
| UI | 本阶段不重做规范 | 现有 UI 图可暂留 |

主题：中世纪奇幻、Furry 角色、温暖可读，不走阴暗写实。

地图像素参考包：`map/royal_keep/`（Royal Keep tileset + seasons，作者 bubbabba）。  
历史像素氛围参考（可选）：`D:\WorkStation\imagine\style-gbc-color.jpg`。

## 画面规格

- 游戏逻辑分辨率：横屏 **1280×720**（`project.godot` 已设）
- 逻辑地砖：**32×32 px**（`Game.TILE`；换画风不改逻辑格宽）
- 纹理过滤：地砖 / 像素行走 / 场景道具用 **Nearest**；高清插画（头像、立绘、战斗）可对单纹理用 **Linear**
- 视角：传统 JRPG **3/4 俯视**；建筑需能看出侧面与屋顶体积

## 地图角色画布（统一，无双轨）

英雄（Furry）、镇民 NPC、包内人形 NPC **同一套地图画布规则**，与 Royal Keep 一致：

| 项 | 标准 |
|----|------|
| 单元格 | **64×64 px** |
| 脚底锚点 | 水平居中；脚底在单元格底边之上 **4 px** |
| 方向 | 四向：down / up / right / left |
| 动画（目标） | 待机、行走；攻击动作本阶段不做（包内有 attack 可作参考，英雄暂不要求） |
| 帧数目标 | 对齐包内建议：idle 约 4 帧、walk 约 6 帧（现工程仍为 4 帧行走时可逐步迁移） |

注意：统一的是画布与锚点，**不**强制所有角色同一身高比例；体型差异画在 64×64 格内。

交件：可按 **900×1200**（3:4）透明底四向 GIF（每向 6 帧）继续提交。落地时整段素材统一缩放与平移，**禁止逐帧裁切、缩放或重新对脚**；细则见 `docs/ART_ASSETS_PLAN.md` §3.4。

待机姿势：直接复用该方向行走帧里的**中立帧**（双脚都着地、无明显步幅），不单独出待机图，尺寸与脚线天然一致。表在 `WalkAnimator.REST_FRAME`，按角色分开：磊 down=04 / up=04 / right=00 / left=04；佐罗和影子四向都是 00。上下浮动由代码运行时完成，不画进图里。若后续单独出待机图，规格为 `{id}-{dir}-idle.png`、画布 **64×64**、脚点 x=32、脚线 y=59，需同步改取图代码。

旧资源（如佐罗约 112×112）视为遗留，翻新时按本表重出或缩放对齐脚点，不以旧尺寸为规范。

## 高清角色素材（与地图精灵分离）

| 类型 | 用途 | 要求 |
|------|------|------|
| 头像 | 对话、部分 UI | 高清插画。对话表情画布 **276×276** 正方形透明 PNG，放 `assets/portraits/dialog/{id}.png`，或 `{id}-{表情号}.png`（`0` 为默认脸）。NPC 与小队成员同一规格；框在画面上左右对称 |
| 立绘 | 剧情 / 角色展示 | 高清插画；全身或膝上；透明底 |
| 战斗形象 | 战斗舞台 | 高清插画；**侧后方**（见下）；独立资源，禁止放大行走帧或直接复用立绘 |

对话框里的表情区域仍是 **276×276**，不画金边，也不铺底板，只显示角色图。底边留在对话框底边上方 60px，名字直接写在这截空白里，不加名字框。外侧边伸出对话框 40px：NPC 靠右，向左长；小队成员靠左，向右长，两边对称。正文和选项只排在图片内侧，排不下就换行。短边小于 276 的聊天图要等比放大到 276，不要拉变形。已经大于 276 的原图保持不动，由图去铺满这块区域。

### 战斗朝向

- 我方：面向右前方的 3/4 侧后方（看见后背偏右，脸朝画面右侧敌人）
- 敌方：面向左前方的 3/4 侧前方，与我方面对面
- 地图四向行走图不能代替战斗形象

技能特效：战斗用，放 `assets/fx/`；场景火把/喷泉等放 `env_fx`（见资产计划），两套不要混目录。

## 大地图建筑

大地图建筑需侧面立体感（侧面 + 屋顶），不要画成纯正面立牌。色块与描边与地图像素层一致。

## 主调色板与高光阴影（地图像素层）

全游戏地图像素层沿用约 32 色主调色板思路（角色毛色可另加 4～8 扩展色）。色表与试点若仍存在：`assets/preview/palette-pilot/`；工具 `tools/PaletteRemap.cs`。

色相偏移（烘焙进贴图，不是运行时）：

- 高光：亮度偏高时，色相向暖黄（约 48°）靠一点，略降饱和度
- 阴影：亮度偏低时，色相向蓝紫（约 268°）靠一点，略提饱和度
- 中间调：很轻的暖偏

两档：① 仅色相偏移（地面曾采用）；② 色相偏移 + 锁色板（更干净，易色带）。  
接入 Royal Keep 后，以包内色彩为准做主城样板；旧草地图的色相规则不强制套到新 atlas。

## 英文提示词摘要（地图像素）

High-detail pixel art, top-down 3/4 medieval fantasy town on a 32px grid. Dark outlines, clear clusters, no blur. Characters fit 64×64 cells, feet centered 4px above the bottom edge. Warm readable palette. Reference pack: Royal Keep style castle town.

## 英文提示词摘要（高清角色）

Clean high-resolution illustration of the same Furry character as the pixel map sprite: consistent fur pattern, markings, and silhouette. Transparent background. Battle pose: 3/4 rear-side facing right-forward for party; enemies face left-forward.
