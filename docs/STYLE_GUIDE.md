\# 美术风格指南



\## 选定风格

【高细节 16-bit 风格像素画】，参考：【D:\\WorkStation\\imagine\\style-gbc-color.jpg】



\## 画面风格



【高细节 16-bit 风格像素画，俯视斜角（3/4 视角）的中世纪奇幻小镇。

深色描边，色块分明，无渐变、无模糊、无抗锯齿。

饱和度中等偏高的自然色：明亮草绿、暖米黄石板路、紫/红/蓝点缀。

柔和统一的光源，角色脚下有简单椭圆阴影。

场景细节丰富：石板路每块形状不同，花草、苔藓、木栅栏、石井、药水铺。

整体氛围温馨明亮，带童话感，不走阴暗写实路线。

参考：《星露谷物语》、《勇者斗恶龙》系列的俯视画面。

所有素材按32×32像素瓦片网格对齐，角色48×48，画风和这张参考图保持一致。



English prompt:

High-detail 16-bit pixel art, top-down 3/4 perspective, cozy medieval

fantasy village. Dark outlines, flat color blocks, no gradients, no

anti-aliasing. Saturated natural palette: bright grass green, warm beige

cobblestone, purple/red/blue accents. Soft uniform lighting with simple

oval ground shadows. Rich small details: irregular cobblestones, flowers,

moss, wooden fences, stone well, potion shop with striped awning.

Warm, bright, fairy-tale mood. Reference: Stardew Valley, Dragon Quest.】





\## 主调色板与高光阴影

全游戏统一使用一套约 32 色的主调色板（允许以后为角色毛色另加 4～8 扩展色）。色表与试点预览在 `assets/preview/palette-pilot/`，对照图是 `assets/preview/palette-compare.png`。工具是 `tools/PaletteRemap.cs`。

色相偏移规则（烘焙进贴图，不是运行时）：

- 高光：亮度偏高时，色相向暖黄（约 48°）靠一点，同时略降饱和度
- 阴影：亮度偏低时，色相向蓝紫（约 268°）靠一点，同时略提饱和度
- 中间调：只做很轻的暖偏

两档处理：

1. **仅色相偏移**（已确认，地面在用）：保留原图层次，只改高光/阴影色相
2. **色相偏移 + 锁色板**：偏移后再吸附到主色板最近色，色块更干净，石板等容易出现色带；地面未采用

已写入游戏的地面：`assets/tiles/grass.png`、`cobble.png`、`dirt.png`、`wild.png`（仅色相偏移）。原图备份在 `assets/preview/palette-pilot/*-original-backup.png`。对照图 `assets/preview/palette-compare.png`。

主色板家族：描边深褐、冷阴影、暖高光、草绿阶、泥土阶、暖石阶。完整 hex 见 `assets/preview/palette-pilot/palette-32.txt`。新图出图仍按此板约束；批量锁色板要另点名。

新出图时提示词要写：高光偏暖黄、阴影偏蓝紫、颜色落在主色板内。不要只加亮或只调暗。



## 规格

\- 游戏分辨率：横屏 1280×720，自适应缩放

\- 瓦片尺寸：【例：32×32】

\- 角色精灵尺寸：【例：48×48】，动画帧数：【例：行走4帧】



\## 战斗贴图



战斗画面要两张指定角度的站立图。地图上的行走四方向不能代替。



\- 角色：面向右前方的 3/4 侧后方。从屏幕上看见后背偏右，脸朝画面右侧的怪物。

\- 怪物：面向左前方的 3/4 侧前方，和角色面对面。从屏幕上看见胸口偏左，脸朝画面左侧的角色。



当前战斗里，佐罗和磊都用面向右前方的 3/4 侧后方。牛头人暂用正面。新怪物出图时要补上侧面朝左的角度。

技能特效贴图和战斗立绘同一套 16-bit 画风，放 `assets/fx/`。按技能表「动画效果」的字面画能认出来的物体：真水柱、大蚌、完整鸡蛋、创可贴。角色旋转是整张战斗贴图旋转，不是角色身上再画一个圈。加新招的流程见 GAME_DESIGN「技能特效」。



\## 大地图建筑



大地图上的所有建筑需要是侧面方向带有立体感的建筑。



要画出侧面和屋顶，能看出体积。不要画成主城城堡那种正面。造型可以按参考图简化，色块、描边和童话感跟上面的 16-bit 风格一致。当前大地图城堡是 `assets/buildings/eastkeep.png`，参考 `imagine/reference/chengbao.png`。

