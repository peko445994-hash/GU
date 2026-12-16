# 《烬刃狩约》(Ashblade Covenant) — Godot 4 技术架构、音频规范与 Steam 里程碑排期 (v1.0)

> **负责岗位**：技术总监 / 音频设计 / 制作管理（PM & QA）  
> **目标引擎**：Godot 4.3+（Forward+ / Compatibility 双渲染兼容，纯 GDScript + GodotSteam 插件）

---

## 1. Godot 4 商业工程目录规范（数据驱动，AI 极度友好）

```text
ashblade-covenant/
├── docs/                          # 四大工作室圣经 + 官方概念图 (Single Source of Truth)
├── godot_project/                 # Godot 4 正式商业工程根目录
│   ├── project.godot
│   ├── addons/
│   │   └── godotsteam/            # Steamworks SDK 插件（成就、云存档、手柄输入、Rich Presence）
│   ├── assets/
│   │   ├── art/
│   │   │   ├── hunter/            # 猎人 Skeleton2D 部件贴图 (*_albedo.png + *_normal.png)
│   │   │   ├── monsters/          # 按巨兽拆目录 (ignis_scythe/, iron_boar/, ...)
│   │   │   ├── arenas/            # 4 座 2.5D 油画斗技场分层背景、残壁、火盆、法线贴图
│   │   │   ├── vfx/               # 刀光、火焰、樱瓣、火星 Shader 与贴图
│   │   │   └── ui/                # 锻铁与羊皮纸风格图标、技能标志、血条框
│   │   └── audio/
│   │       ├── sfx/               # 按 weapon/ monster/ ui/ ambience/ 分类 (OGG/WAV)
│   │       └── bgm/               # 营地曲 + 各生态区/古龙专属 Boss 曲（带动态怒态切轨）
│   ├── data/                      # 纯数据驱动配置 (.tres Custom Resources / .json)
│   │   ├── weapons/               # 武器派生表、攻/会心/斩味条/孔位
│   │   ├── movesets/              # 每把武器×流派的 60fps 招式帧数据表
│   │   ├── monsters/              # 巨兽血量、肉质、部位破坏阈值、AI 招式权重
│   │   ├── armor_and_skills/      # 5 件套防具、护石池、技能点数阈值表
│   │   └── quests/                # 任务星级、掉落表、奖励池
│   └── src/
│       ├── autoload/              # 单例：GameState, SaveManager, AudioManager, SteamBridge, HitstopManager
│       ├── combat/                # 通用伤害公式、Hitbox/Hurtbox 2.5D 判定层、输入缓冲器
│       ├── entities/
│       │   ├── hunter/            # HunterController + StateMachine + StyleStrategies (Breaker/Phantom/Classic)
│       │   └── monsters/          # MonsterBase + BossAIStateMachine + PartController (断尾/破角)
│       ├── world/                 # ArenaBase + 2.5D ISO_Y 投影节点 + 动态火把光照控制器
│       ├── camp/                  # 灰烬营地（铁匠铺锻造、技能点结算器、篝火烹煮、任务板）
│       ├── ui/                    # 战斗 HUD、实时帧数据调试面板（Release 自动隐藏）、结算与设置
│       └── tools/                 # 自动化数值校验脚本（检查技能表/掉落表/帧表完整性）
```

---

## 2. 核心技术架构约束（技术总监红线）

1. **逻辑与表现彻底解耦（2.5D 黄金法则）**：
   * 所有移动、碰撞、扇形刀光判定、部位圆判定均在**标准正交逻辑平面 `(x, y)`** 中计算；
   * 只有视觉根节点应用 `ISO_Y = 0.62` 透视缩放与 `z` 高度偏移，彻底杜绝“斜向拉长导致判定错位”的 2.5D 常见 Bug。
2. **自定义 `Resource` 数据驱动**：
   * 招式（`AttackFrameData.gd`）、巨兽部位（`MonsterPartData.gd`）、防具（`ArmorPieceData.gd`）全部定义为 Godot `Resource` 类，兼顾代码类型安全、编辑器可视化微调与 AI 文本直接读写。
3. **Steamworks 隔离层（`SteamBridge.gd`）**：
   * 封装成就解锁（如“首次刚刃弹反”“断尾专家”“无伤讨伐炽镰”）、Steam Cloud 云存档（JSON 存档 + 自动备份校验）、Steam Input 手柄按键图标自动切换（Xbox / PlayStation / Switch / 键鼠）。
4. **Steam Deck & 性能达标线**：
   * 默认 `1280×800` 及 `1920×1080` 稳定锁 `60 / 120 FPS`，字体 ≥ `14px` 保证掌机清晰可读，零卡顿着色的粒子预热池（Object Pool）。

---

## 3. 音频设计规范（Audio Brief — 指导采购/外包）

* **打击感核心 SFX（必须极高品质）**：
  * 刃风挥舞（轻/重/气刃 3 档）
  * 肉质命中（普通闷响 / 弱点爽脆撕裂 / 会心金属脆音 / 弹刀刺耳铁鸣）
  * **流派招牌音**：刚刃 GP 弹反（清越长鸣钟铁“叮——锵！”）、极限闪步 J回（时空抽吸 + 锐利风鸣）、蓄势纳刀受流（衣袂风声 + 低沉化劲）
  * 巨兽专属：尾刃咬合磨铁尖啸、熔岩爆裂、震慑低频咆哮、部位破碎脆响
* **动态分层 BGM**：
  * 营地据点：温暖篝火木吉他 + 大提琴低吟（舒缓配装节奏）
  * 战斗 BGM：采用 **双轨无缝过渡**（普通狩猎轨 → 巨兽进入暴怒态平滑推入铜管/战鼓高燃轨）。

---

## 4. Steam 上架里程碑排期与门禁验收标准 (Gate Roadmap)

| 里程碑 | 核心目标 | 必须通过的验收标准 (Definition of Done) |
| :--- | :--- | :--- |
| **Gate 0（当前）** | 立项与四大圣经锁版 | 四份文档 + 2 张《恶意不息》风概念图获制作人签字确认 |
| **M1：垂直切片 (Vertical Slice)** | 搭好 Godot 4 工程，跑通 **1 完整商业闭环** | 湿石古斗技场（带法线实时火光）+ 长太刀 3 流派 + 炽镰巨兽 + 简易营地锻造 1 套装备 + 手柄/键鼠满帧运行 |
| **M2：系统闭环 (Alpha)** | 补齐首发 **3 武器 + 4 场景 + 完整铁匠铺/技能点配装/篝火** | 3 把武器手感全部达标，装备混装凑技能点完全生效，存档读档无损 |
| **M3：内容量产 (Beta)** | 完成全部 **8 只原创巨兽 + 完整任务线 + 音频实装** | 8 只怪均有独立肉质/部位破坏，全流程 12+ 小时可通关无阻断 Bug |
| **M4：Steam Playtest & 新品节 Demo** | 接入 GodotSteam、开放免费试玩 Demo 冲刺愿望单 | 上线 Steam 商店页 + 封面图 + 实机预告片；收集 50+ 外部玩家盲测并完成手感与难度终调；Steam Deck 验证通过 |
| **M5：Steam 1.0 正式发售** | 全球发售 + 首周快速补丁 + 1.1 更新预热 | 崩溃率 <0.1%，成就/云存档 100% 正常，多语言（简中/繁中/英/日）校对完毕 |

---

## 5. QA 阶段性风险预警（提前防雷）
* **最大风险点**：2.5D 油画骨骼美术资产产出速度。  
  * **应对策略**：M1 垂直切片阶段**先锁定 1 套主角 + 1 只巨兽的法线厚涂工作流**（精确测算出单只巨兽的美术+绑骨耗时），确认单人+AI+轻外包节奏完全可控后，再进入 M2/M3 批量生产！
