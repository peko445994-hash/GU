# Project GU · 苍刃誓约 (Ashblade Covenant)

> **2.5D 油画质感原创硬核动作狩猎游戏（Godot 4.3+ · 面向 Steam 商业发行）**  
> 视觉标杆：纯正厚涂油画质感（绒感深林阴影 × 焦糖金色丁达尔光束 × 雕塑感粗犷角色剪影），100% 纯生物角质/骨骼/锻铁/手染织物边境荒野生态。  
> 战斗内核：致敬经典硬核狩猎的「立回 × 肉质 × 锋利度 × 技能点配装 × 流派切换 × 狩猎奥义」，强化卡肉顿帧、手柄震动、定向火花与怪物局部受击反馈。

---

## 🚀 本地一键运行（Godot 4.3+）

1. 下载并安装 **[Godot Engine 4.3 或更高版本（标准 GDScript 版）](https://godotengine.org/download)**。
2. 克隆本仓库：
   ```bash
   git clone https://github.com/peko445994-hash/GU.git
   cd GU
   ```
3. 打开 Godot 4 项目管理器 → 点击 **导入 (Import)** → 选择 `godot_project/project.godot`。
4. 导入完成后，直接按 **`F5`** 即可启动 **M1 垂直切片 Demo（苍林空地 · 讨伐炽镰龙）**！

---

## ⚔️ M1 垂直切片核心内容

- **美术与光影管线（`src/world/arena_glade.tscn` + `assets/shaders/`）**
  - `CanvasModulate` 深松林阴影基底 + 法线贴图油画地面 (`CanvasTexture` = `glade_ground_albedo.png` + `glade_ground_normal.png`)
  - `DirectionalLight2D` 暖焦糖斜射阳光 + 林间光池 `PointLight2D` + 四角摇曳营地火盆
  - 动态斜向体积光柱 (`sunbeam_godray.gdshader`) + 暗角前景微缩景观框架 (`foreground_frame.png`)
  - 全屏油画后期着色器 (`painterly_oil_post.gdshader`：笔触柔化、卡拉瓦乔明暗色调分离、亚麻画布肌理与受击/GP 闪光)
- **苍铁长太刀 × 3 大狩猎流派 × 3 枚奥义（`src/entities/hunter.gd` + `src/data/longblade_db.gd`）**
  - **破势流 (Breaker)**：长按 `Q/LB` 210° 蓄势纳刀受流（受流滑步可立刻反斩）+ 纳刀连斩速蓄 Y 槽 + 苍焰爆发态 `RMB/K` 刚刃一式 **13F GP 弹反** → 当身绝反！
  - **影步流 (Phantom)**：`Space/B` **14F 完美见切** → 疾影奔袭 → 追影一文字 → 无双断刃直接升刃！
  - **古剑流 (Classic)**：双奥义槽 + 传统气刃三连 → 苍穹大回旋 + 左/右/后方向袈裟斩派生踏步气刃！
  - **经典 `+10 / +15` 技能点配装（`src/data/armor_skill_db.gd`）**：开局可选 3 套边境猎装（弱特超会 / 纳刀集中利刃 / 回性+2 利刃），数值实时生效！
- **旗舰怪物「炽镰龙」与立体受击反馈（`src/entities/ignis_scythe_boss.gd`）**
  - **5 独立部位肉质**：头部（可破坏断角）、炽喉（怒后 76 弱点）、背甲（低斩味弹刀）、后足（累计失衡 **3.6 秒倒地**）、镰尾（炽热软化 + **可断尾并掉落可剥取断尾**）。
  - **丰富生态反应**：局部部位受击颤抖（非廉价全身刷白）、部位破坏硬直、失衡倒地、愤怒咆哮与双连重砸、**疲劳态（流口水 + 吐息哑火冒黑烟）**、20% 血量以下濒死虚弱。
  - **6 大标志性招式**：炽镰重砸（带地裂）、回旋甩尾、**衔尾熔旋斩（真实 360° 旋转刀气波）**、熔焰吐息与火池、突进撕咬、威慑咆哮。
- **零外部依赖程序化战斗音效（`src/autoload/audio_manager.gd`）**
  - 启动时纯 GDScript 预烘焙 25 组战斗音效（轻重斩、弱点击中、会心清鸣、弹刀、GP 金属铮鸣、J回时停、咆哮、磨刀、破位等）+ 原生手柄双马达震动反馈。
- **实时手感调参 & 招式对练室（按 `Tab` 随时打开）**
  - 实时调节 GP 帧数、J 回窗口、卡肉顿帧倍率、怪物攻速/伤害，支持 **锁定怪物单一出招** 专项练习弹反与见切！

---

## 🎮 操作说明（支持键鼠 & 手柄）

| 操作 | 键盘 / 鼠标 | 手柄 (Xbox / DualSense) |
| :--- | :--- | :--- |
| 移动 | `WASD` / 方向键 | 左摇杆 |
| 纵斩 / 主攻击 | `鼠标左键` / `J` | `Y` / `△` |
| 气刃斩 / 刚刃 GP | `鼠标右键` / `K` | `RB` / `R1` |
| 方向袈裟斩（左/右/后） | `左键+右键` / `F` | `X` / `□` |
| 翻滚 / 影步 J 回 | `Space` | `A` / `B` (`×` / `○`) |
| 蓄势纳刀（破势流） | 长按 `Q` / `C` / `中键` | 长按 `LB` / `LT` |
| 冲刺（收刀态） | 长按 `Shift` | 长按 `RT` |
| 收刀 / 剥取断尾 | `E` | — |
| 回复药 / 砥石磨刀 | `R` (或 `H`) / `T` | 十字键 左 / 右 |
| 狩猎奥义 1 / 2 | `1` / `2` | 十字键 上 / 下 |
| 实时调参 & 招式对练室 | `Tab` | — |
| 更换流派与配装 | `Esc` | `Start` / `Menu` |

---

## 📁 仓库目录结构

```text
GU/
├── docs/                                # Gate 0 工作室全套策划/美术/战斗/技术圣经 & 概念原画
│   ├── 01_GDD_Core_Vision.md
│   ├── 02_World_and_Art_Bible.md        # 锁定恶意不息油画风 + 路线二纯生物/骨铁生态
│   ├── 03_Combat_and_Systems_Spec.md
│   ├── 04_Tech_Arch_and_Roadmap.md
│   └── art/                             # 官方视觉标杆原画 (wicked_authentic_hunt_glade.jpg 等)
└── godot_project/                       # Godot 4.3+ M1 垂直切片完整工程
    ├── project.godot
    ├── assets/
    │   ├── art/                         # 程序化厚涂油画贴图 & 2D 法线贴图
    │   └── shaders/                     # 油画后期着色器 & 体积光柱着色器
    ├── src/
    │   ├── autoload/                    # GameState / HitstopManager / AudioManager / SteamBridge
    │   ├── data/                        # AttackFrameData / LongbladeDB / ArmorSkillDB
    │   ├── combat/                      # CombatMath / InputBuffer / VFXManager
    │   ├── entities/                    # Hunter + HunterVisual / IgnisScytheBoss + BossVisual
    │   ├── world/                       # ArenaGlade (2.5D 林间斗技场)
    │   ├── ui/                          # CombatHUD (公会UI + 配装 + Tab调参对练)
    │   └── main.tscn                    # 主启动场景 (F5)
    └── tools/
        ├── generate_painterly_textures.py
        └── validate_godot_project.py    # 静态工程完整性校验脚本
```
