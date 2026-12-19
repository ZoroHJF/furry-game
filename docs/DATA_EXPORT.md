# 数据导出约定

配套总规范：`TECH_SPEC.md`。

## 原稿与运行时

- 原稿：`data/数值表.xlsx`、`data/文档表.xlsx`
- 运行时：`data/export/*.json`（游戏只读这些文件，不读 xlsx）
- 导出：`powershell -NoProfile -ExecutionPolicy Bypass -File tools/export_tables.ps1`（需本机 Excel）
- 加载：`scripts/data/game_data.gd`

## 改数流程

1. 在 Excel 改表（只改已接入行；新内容加在表末）
2. 跑导出脚本（改表时建议先关闭 Excel 文件）
3. 用 Godot F5 或 `tools/probe_*.gd` 验证

## 导出文件一览

| 文件 | 来源 |
|------|------|
| `meta.json` | 导出元信息 |
| `rules.json` | 战斗规则（已接入键） |
| `characters.json` / `levels.json` | 角色、等级 |
| `monsters.json` | 怪物（含 `spawn_text`、`encounter_rate`） |
| `skills.json` / `skill_effects.json` / `learn_skills.json` | 技能 |
| `gear_types.json` / `gear.json` / `items.json` | 装备与道具（含技能书） |
| `shops.json` | 店铺列表（kind/map/unlock/stock） |
| `traits.json` / `races.json` / `race_items.json` | 特性、种族 |
| `maps.json` | 地图登记册 |
| `texts.json` | 文档表正文（含 `quests`、`story_dialogs`） |
| `story_flags.json` | 剧情标记登记 |
| `quests.json` / `quest_objectives.json` | 任务与目标 |
| `dialogs.json` / `dialog_choices.json` | 对话节点与选项 |
| `events.json` | 事件（触发 / 条件 / 动作 / once·repeat） |

## 任务 / 事件 / 对话（骨架）

- 数值表 sheet：`NPC`、`剧情标记`、`任务`、`任务目标`、`对话`、`对话选项`、`事件`（均需「接入=已接入」才导出）。
- `NPC` 表一个人一行：`id`、`名字`。`id` 与地图形象、对话说话者相同（猫村民是 `demo_cat`）。站位仍在 Tiled，不写进这张表。导出为 `npcs.json`，对话框用 `GameData.npc_name`。
- 文档表 sheet：`任务文案`、`对话文案` → `texts.json` 的 `quests` / `story_dialogs`。
- 任务类型：`main` / `side` / `errand`；目标类型首批：`talk` / `goto` / `kill` / `collect` / `flag`。
- 任务奖励列（数值表「任务」）：`奖励金币` / `奖励经验` / `奖励道具`（格式 `potion:1;qiaokeli:2`）→ `reward_gold` / `reward_exp` / `reward_items`。目标全部完成时不立刻发放。任务状态先变成 `claimable`，弹出「任务完成」窗，上面写任务名和具体奖励，只有「领取奖励」一个按钮。点击后才发放奖励、状态改为 `completed`，并触发 `quest_status`。所有任务都走这个弹窗。
- 事件触发首批：`dialog_end` / `battle_won` / `battle_lost` / `item_gained` / `quest_status` / `interact` / `enter_map`。
- 事件模式：`once`（写入存档 `fired_events`）/ `repeat`。
- 当前主线：`q_sudden_mission`（突然的使命）。击败主城土岩巨蟒后国王出场，城堡里对话结束才弹出接取。目标要在教堂菜单里选「对话」才结算，然后领取奖励。领取后接 `q_border_survey`（边境的调查）。这条要持有 `canpodejiyi`（残破的记忆），再在教堂选「对话」交任务，奖励是小治疗药水×2、巧克力×1。领奖后接着播预言，结束时接 `q_depart_prep`（出发前的准备，与国王对话，金币 100）。城堡里和国王说完前两句就弹出领奖，领完继续后文，结束时接 `q_journey_1`（踏上旅途1/4，金币 50）。目标是走到南门通往东方的出口：踩上去先自言自语，领奖后再说快乐屋。从这条任务可以领奖开始，南门出口把人退回一格，并说「先放松一下吧」。这条任务进行中，第一次踩城堡出口会先播国王的「。。。」再回主城。主线都不可放弃。接取边境调查时仍给 `shenmidesuigu`（神秘的碎骨）。猫村民 `demo_cat` 仍在镇上，只留闲聊。领完踏上旅途后第一次进入 house1，会播快乐屋过场（`ev_house_shadow`，对话从 `house_meet_01` 起）。播完留下红脚印，教堂休息成功后消失；回到主城再走超过 20 格会说 `house_limp_01`。影子这次不加入小队。
- 查询：`GameData.quest_by_id` / `objectives_of_quest` / `dialog_by_id` / `choices_of_dialog` / `events_for_trigger` / `story_flag_def` / `quest_text` / `story_dialog_text`。
- 数值表「对话」列「表情」→ `dialogs.json` 的 `expr`（整数）。空或 `0` 是默认脸。编号含义不写进代码，由表自己定。例子：`1` 开心、`2` 悲伤、`3` 愤怒、`4` 疑惑。说话者填 `party` 时头像用出战名单第一人。一段对话里如果既有主角（`party` 或队员 id：`zoro` / `ray` / `shadow`）又有 NPC，主角的表情图固定在左，NPC 固定在右。只有主角，或只有 NPC 时，换一个说话者就换边；整段只有一个角色时都在左。剧情链开场会先看完这条链（含选项跳转）再定左右。过场逐句播放、节点没有「下一节点」时，要在第一句之前把这几句的说话者交给 `Game.prepare_dialog_cast`。
- 剧情落地归档（每次开发剧情后都要做完，不能只把句子留在脚本里）：
  1. 玩家能读到的对白、旁白、任务说明，写进文档表。一句一行。「对话文案」列是 `id`（文本键）、`正文`、`接入`。「任务文案」给任务说明。`接入` 必须填 `已接入`，空着的行不会导出。
  2. 播放用的键值写进数值表，不另建表。「对话」一行一个节点：`id`、`文本键`（指向上面的文档表 id）、`说话者`、`下一节点`、`结束事件`、`备注`、`接入`、`表情`。过场如果自己控制走路和节拍，`下一节点` 留空，脚本按文本键逐句去读，避免节点串成一条自动连播。有选项时再填「对话选项」。
  3. 新的说话者名字进「NPC」表（`id`、`名字`、`接入`）。新的剧情开关进「剧情标记」。会触发的结果进「事件」。地图站位仍在 Tiled，不写进这两本表。
  4. 关掉 Excel 后跑 `tools/export_tables.ps1`。脚本只留文本键，用 `GameData.story_dialog_text`（或任务用 `quest_text`）取句子。不要手改 `data/export/*.json` 来代替表，也不要在 gd 里再留一份正文。
  5. 汇报时列出新加的文本键、对话 id 和说话者。表没导出成功，这次剧情就不算做完。
- 对话头像文件：优先 `assets/portraits/dialog/{id}_{expr}.png`（`0` 号是 `{id}_0.png`），画布 **276×276**。没有下划线文件时再用旧的 `{id}-{expr}.png`。`0` 号再没有时用 `{id}.png`，然后 `{id}_1.png`。指定了表情号、两套编号都没有时，按同样的默认顺序回退。队员和 NPC 同一套文件名。队员再没有图时，暂时用现有半身头像。NPC 再没有聊天图时，用地图立绘 `assets/characters/npc/{id}.png`。框的摆法见 `docs/STYLE_GUIDE.md`。

## 商店

- `商店位置`：地图 id（主城 `town`）
- `开启条件`：空=常开；非空先写入 JSON，本批行为仍全开

## 地图表

登记 `map_id`、类型、父地图、出生点、遇怪率、数据源等。几何仍由 `scripts/maps/*_data.gd` 生成。

## 怪物行动与技能

怪物表另含：

| 列 | JSON 键 | 说明 |
|----|---------|------|
| 行动次数 | `acts` | 每回合行动几次；普通怪填 `1`，Boss 可 `>1` |
| 技能 | `skills` | 技能 id 列表（与玩家同一套技能表）；`;` / `；` 分隔；空=仅普攻；不受角色 4 技能上限 |
| 冷却除数 | `cd_divisor` | 冷却回合 = `ceil(技能MP ÷ 冷却除数)`；各技能独立；`≤0` 或空=无冷却。本批**不扣**怪物 MP |
| AI类型 | `ai` | `aggressive` / `tactical` / `support` / `defensive` / `boss`；空=`aggressive`。决策见 `monster_ai.gd` |

填写示例：技能列 `bite；jnbaoji`，冷却除数 `5` → `jnbaoji`(MP20) 冷却 `ceil(20/5)=4` 回合。

战术目标（怪物选人）：看玩家**出战技能**是否含回复/增益/减益类，**不**用角色特性（攻击/防御/辅助，那只影响成长与站位）。

AI 性格要点（阶段 B）：

| ai | 行为 |
|----|------|
| aggressive | 伤害与残血优先；本敌方阶段会集火首个锁定目标 |
| tactical | 更盯「战术价值」玩家；偏好变化/控制类技能 |
| support | 优先回复（可奶残血友方怪）；避免重复预订同一治疗目标 |
| defensive | 自己残血偏自保/回复；否则打威胁目标 |
| boss | 中量 Boss：HP 阶段切换 + 技能轮换（见下） |

### Boss AI（中量）

`ai=boss` 时（`monster_ai.gd`）：

| 阶段 | 条件 | 偏好 |
|------|------|------|
| 阶段 1 | 自身 HP **>** 50% | 优先纯变化/减益（如色诱）；中等伤害；很少治疗；少用普攻 |
| 阶段 2 | 自身 HP **≤** 50% | 优先高倍率伤害（如暴鸡）；控制降权；仅极残血才考虑自奶 |

- 刚用过的技能有较强降分，避免连放同一招。
- 仍走冷却除数与 Utility 评分；**无**完整 FSM / 蓄力打断。
- 牛头人示范：`ai=boss`，6 技能，高 HP/攻防；`行动次数` 仍可由表调（>1 则一回合多动）。
- 探针：`probe_monster_ai` 含阶段 1/2 与轮换断言。

## 技能效果结算（阶段 C0）

`skill_effects.json` 已接入战斗结算（`scripts/combat/battle_status.gd` + `battle_overlay.gd`）：

| effect | 含义 | 战斗行为 |
|--------|------|----------|
| `damage` | 伤害倍率行 | 有此行才按伤害结算；纯变化技（如色诱 `atk_percent=0`）可只判命中后上状态 |
| `statpct` | 属性百分比 | `param=atk\|def`，`value` 可负；叠乘修正攻击/防御；同 effect+param 刷新回合不叠层 |
| `skip` | 禁止行动 | 持有者跳过该次行动机会后倒数 |
| `heal` | 治疗 | `param=maxHpPercent` 或 `flat`；无 heal 行则治疗量为 0 |

- 键：`ally:<成员id>` / `foe:<uid>`；开战与结束战斗时 `clear_all`。
- 持续回合：每个单位「行动机会」结束倒数一次（怪物多行动只倒数一次；被 skip 也倒数）。
- AI：目标已有同 `statpct`/`skip` 时该技能评分 −40（避免重复挂相同减益）。
- 探针：`tools/probe_battle_status.gd`。

当前示范填法：品如/世贤=`support`，艾莉/郊狼=`tactical`，石像鬼=`defensive`，其余=`aggressive`。

## 怪物位置与遇怪率

位置用地图 id（如 `east`），不要用中文地图名。怪物表含必填「遇怪率」列。

| 写法 | 含义 | 遇怪率 |
|------|------|--------|
| `east 50, 59` | 定点 | 字段不生效 |
| `east` | 该图全图随机 | 实际概率 = 地图遇怪率 × 怪物遇怪率 |
| `east 高草` | 该图「高草」区域（几何在地图 `zones`） | 同上 |
| `east 水面` | 该图「水面」区域（先在 `zones` 填矩形/格子） | 同上 |

区域几何不进 Excel：写在 `scripts/maps/*_data.gd` 的 `zones`（见 `map_zones.gd`）。地图表备注不当规则。

多处用中文分号 `；` 分隔。

技能 `anim` 短键本批由导出脚本对照表写入（咬→teeth 等）；长期可在技能表加 `anim键` 列。

## Excel 注意

- 「怪物」级别数据有效性范围应为 `C3:C200`，不可包含「位置」列（D），否则改位置会误报「只能填 1、2、3、4」。
