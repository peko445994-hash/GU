# Project GU（《烬刃狩约 / Ashblade Covenant》）v0.4 阶段性研发总结

**日期**：2026-12-17  
**版本代号**：v0.4（真 3D 暗黑写实重塑里程碑）  
**基线引擎**：Godot 4.8 Stable（Metal Forward+ / macOS）

---

## 一、阶段核心目标与突破

本阶段彻底推翻早期 2D 纸片人方案与第一版 Q 版拼接原型，在保证战斗派生与核心系统骨架完整的前提下，一次性完成了**暗黑写实 PBR 3D 资产底座、真实 CC0 战斗音效采样、笔触刀光着色器与专注太刀系统收拢**四大升级，建立了可供后续专精动作打磨的真 3D 垂直切片基线。

---

## 二、v0.4 已完成交付（按研发职能）

### 1. 美术、3D 资产与技术美术（Art Director & TA）
- **成人写实猎人 + 大太刀**：引入 Quaternius CC0 PBR 模型 `Male_Ranger.gltf`（65 根骨骼，含完整 `BaseColor / Normal / ORM` 贴图）与大太刀 `odache.glb`（腰后刀鞘与手部握刀独立骨点切换），告别 Q 版小人。
- **99 骨暗红黑曜飞龙 Boss**：引入 `dragon_model.glb`（99 根骨骼，`MODEL_SCALE = 1.46`）并在 `tail_6` 骨点挂载炽铁熔岩尾镰；保留断尾实体掉落剥取与内置双角骨骼部位破坏缩尺反馈。
- **油画感 PBR 与火焰笔触 3D VFX Shader**：
  - [painterly_3d.gdshader](../godot_project/assets/shaders/painterly_3d.gdshader)：支持 ORM 贴图、暗部鳞片 `albedo_lift`、冷松阴影 / 焦糖高光着色曲线，并用轮廓 Fresnel 闪光替代全模型过曝泛白。
  - [slash_vfx_3d.gdshader](../godot_project/assets/shaders/slash_vfx_3d.gdshader) 与 [vfx_manager_3d.gd](../godot_project/src/combat/vfx_manager_3d.gd)：为 3D 大太刀丝带与新月斩击补全噪声笔触腐蚀边缘与炽白刃心。
- **暗黑苍林遗址氛围**：[arena_environment_3d.gd](../godot_project/src/world/arena_environment_3d.gd) 配置 ACES Filmic、指数林雾与 SSAO 接地遮蔽，[arena_glade.gd](../godot_project/src/world/arena_glade.gd) 下压俯角至 `(0, 10.6, 13.6)` 并接入登龙 / 居合绝反 `FOV` 推拉。

### 2. 动作绑定与音频表现（Gameplay & Audio）
- **39 组外部原生 `.glb` 骨骼动画解包合并**：通过标准 `meshoptimizer` 解压管线将 28 组人类剑术身法动画与 11 组飞龙动作转为 Godot 4 原生 `AnimationLibrary`，并剔除 `_rm` 位移片段水平漂移。
- **23 条真实录制 CC0 战斗与怪兽音效**：落地 `godot_project/assets/sfx/`（`.wav / .ogg` 实录采样覆盖轻重挥刃、拔/归鞘、金属弹反、弱点痛击、巨兽怒吼与部位破坏），通过 [audio_manager.gd](../godot_project/src/autoload/audio_manager.gd) 预加载。

### 3. 战斗设计与核心循环（Combat Designer & HUD）
- **专注“苍铁本家太刀”默认流派**：[game_state.gd](../godot_project/src/autoload/game_state.gd) 与 [hunter.gd](../godot_project/src/entities/hunter.gd) 将默认流派设为 `CLASSIC`（苍铁本家 · 专注太刀），默认关闭破势槽干扰；拔刀持剑立定与连段中均按 `Q` 进入特殊纳刀，衔接 `E` 看破、`Q` 双居合与 `Z` 气刃突刺→登龙。
- **数据驱动出招图与实时提示**：[longblade_db.gd](../godot_project/src/data/longblade_db.gd)（37 招太刀帧表）与 [combat_hud.gd](../godot_project/src/ui/combat_hud.gd) 右上角 `ComboRoutePanel` 逐帧驱动派生提示。

### 4. 已通过的自动化验证与实机截帧
- `validate_godot_project.py`：`ALL CHECKS PASSED 100% GREEN!`（17 个 `.gd`、3 个 `.tscn`、4 个 `.gdshader`、19 输入动作、30 音效 ID、37 招太刀动作）。
- Godot 无头启动与 V4 全套回归测试：`Hunter clips=28`、`Boss clips=11`、真实 WAV/OGG 音效加载及专注太刀全派生断言全部通过（退出码 `0`）。
- 实机 Metal Forward+ 1280×720 对峙、连斩与登龙三姿态截帧通过视觉审查。

---

## 三、现阶段坦诚问题复盘（v0.4 → v0.5 待攻克痛点）

尽管真 3D 骨架与基础玩法已经成型，但以**“动作完成度高、手感细腻真实的标杆 Demo”**要求来审视，当前版本仍存在 4 个必须彻底解决的核心问题：

1. **动作依然偏僵硬且节奏过快，缺乏真实感与重量（P0 首要痛点）**：
   - 攻击与闪避动作倍率偏快、加减速过渡生硬（机械线性变速 + 较短前摇/收招缓冲），缺少真实武术中清晰的**蓄力预备动作 → 发力鞭打瞬间 → 落地/斩后稳重惯性卸力**。
   - 片段之间（奔跑急停、出刀收刀、受击恢复、飞龙转身）仅靠基础 `AnimationPlayer.play()` 硬切混合，尚未搭建平滑的 **`AnimationTree` 状态机 / 混合树** 与脚部接地步态同步，视觉上有轻飘、太急切的不真实感。
2. **精准回避正反馈完成度只有一半且流派割裂（P0 核心爽点）**：
   - 玩家最喜欢的「精准回避攻击瞬间正反馈」在默认专注太刀模式下用 `Space` 闪避仅触发普通低配小圆环，子弹时间/清脆音阶/黄金追影反击被锁死在另一流派；
   - 看破斩（`E`）缺少慢动作时间拉扯，且 `add_afterimage` 当前是一块竖立发光长方形面片而非 3D 人物残影；
   - Boss 虽有 `is_parry_flash_active()` 出手黄金窗口逻辑，但 3D 模型上尚未渲染龙眼/尾镰高光提示点。
3. **Boss 骨骼与实战判定未彻底对齐（P0 战斗准确性）**：
   - 飞龙放大至 `1.46` 倍后，`IgnisScytheBoss.get_hitzone_parts()` 仍在使用旧坐标常量（尾根与身体半径偏小），造成走近容易穿模进龙颈/龙翼、砍龙尾视觉部位却打空；
   - `BossRig3D` 中 `tailSweep / biteSpin` 叠加的尾骨旋转轴使用了 `Vector3.RIGHT`（俯仰轴）而非垂直横扫轴，甩尾横向摆动不够舒展。
4. **场景与界面精修细节（P1 商业感）**：
   - 背景 `BoxMesh` 石柱无贴图呈灰白积木感；HUD 左上角与底部按键文字略冗杂。

---

## 四、v0.5 下一阶段专项攻坚路线图

1. **动作质感与节奏重造（核心攻克“僵硬与过快”）**：放慢并拉实关键前摇与收招帧曲线，接入 Godot `AnimationTree` 过渡混合、精准脚步/位移匹配、真实重刃入肉顿帧与特纳/拔刀动作过渡，打造接近商业标杆的扎实动作手感和写实节奏。
2. **「精准回避」全流派招牌爽感升级**：打通全局 `Space` / 看破 / 居合精准回避时的**短瞬子弹时间 + 立体 3D 幻影残留 + 清鸣音效 + 气刃与专属「见切闪斩」派生窗口**，并在 Boss 出招前摇末尾加上清晰可见的红金提示闪光点。
3. **真实骨骼受击框 & 飞龙全动画生态**：用 3D `Skeleton3D` 实时骨点驱动 Boss 头/胸/腿/尾/翼判定，修正甩尾横扫骨骼轴并补齐空中扑击招式，替换无贴图石柱与精简暗黑 HUD。
