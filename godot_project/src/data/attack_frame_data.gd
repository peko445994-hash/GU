class_name AttackFrameData
extends Resource

## 60fps Data-Driven Attack Frame & Derivation Graph Resource (Godot 4)
## Drives startup, active hit windows, combo/dodge cancels, GP/Counter/Foresight frames,
## hitstop weight, slash ribbon geometry, aerial Helm Breaker trajectory, delayed bursts,
## and declarative derivation branches (Single Source of Truth for Combat + Derivation HUD).

@export var id: StringName = &""
@export var display_name: String = ""
@export var total_frames: int = 30
@export var active_start: int = 8
@export var active_end: int = 15
@export var combo_cancel_frame: int = 18
@export var dodge_cancel_frame: int = 21

@export var motion_value: float = 24.0
@export var spirit_delta: float = 15.0
@export var valor_gain: float = 8.0
@export var art_gain: float = 8.0

@export var reach: float = 104.0
@export var arc_start: float = -0.8
@export var arc_end: float = 0.8
@export var forward_lunge: float = 180.0
@export var hitstop_frames: float = 4.0

@export var gp_start: int = -1
@export var gp_end: int = -1
@export var counter_start: int = -1
@export var counter_end: int = -1
@export var iframe_start: int = -1
@export var iframe_end: int = -1

@export var hit_frames: PackedInt32Array = PackedInt32Array()
@export var levels_spirit: bool = false
@export var auto_sheathe: bool = false
@export var minds_eye: bool = false
@export var sharpness_cost: float = 1.0
@export var has_trail_override: bool = false
@export var trail_color: Color = Color(0.95, 0.90, 0.78, 1.0)

# Fusion Derivation Graph Extensions
@export var is_foresight: bool = false
@export var is_iai_counter: bool = false
@export var aerial_peak_z: float = 0.0
@export var spirit_level_cost: int = 0
@export var buffs_spirit_regen_sec: float = 0.0
@export var auto_chain_on_hit: StringName = &""
@export var delayed_burst_count: int = 0
@export var delayed_burst_mv: float = 0.0
@export var branches: Array[Dictionary] = []


static func create(cfg: Dictionary) -> AttackFrameData:
	var a := AttackFrameData.new()
	a.id = cfg.get("id", &"")
	a.display_name = cfg.get("name", "")
	a.total_frames = int(cfg.get("total_frames", 30))
	a.active_start = int(cfg.get("active_start", 8))
	a.active_end = int(cfg.get("active_end", 15))
	a.combo_cancel_frame = int(cfg.get("combo_cancel_frame", 18))
	a.dodge_cancel_frame = int(cfg.get("dodge_cancel_frame", 21))
	a.motion_value = float(cfg.get("motion_value", 24.0))
	a.spirit_delta = float(cfg.get("spirit_delta", 15.0))
	a.valor_gain = float(cfg.get("valor_gain", 8.0))
	a.art_gain = float(cfg.get("art_gain", 8.0))
	a.reach = float(cfg.get("reach", 104.0))
	a.arc_start = float(cfg.get("arc_start", -0.8))
	a.arc_end = float(cfg.get("arc_end", 0.8))
	a.forward_lunge = float(cfg.get("forward_lunge", 180.0))
	a.hitstop_frames = float(cfg.get("hitstop_frames", 4.0))
	a.gp_start = int(cfg.get("gp_start", -1))
	a.gp_end = int(cfg.get("gp_end", -1))
	a.counter_start = int(cfg.get("counter_start", -1))
	a.counter_end = int(cfg.get("counter_end", -1))
	a.iframe_start = int(cfg.get("iframe_start", -1))
	a.iframe_end = int(cfg.get("iframe_end", -1))
	if cfg.has("hit_frames"):
		a.hit_frames = PackedInt32Array(cfg["hit_frames"])
	a.levels_spirit = bool(cfg.get("levels_spirit", false))
	a.auto_sheathe = bool(cfg.get("auto_sheathe", false))
	a.minds_eye = bool(cfg.get("minds_eye", false))
	a.sharpness_cost = float(cfg.get("sharpness_cost", 1.0))
	if cfg.has("trail_color"):
		a.has_trail_override = true
		a.trail_color = cfg["trail_color"]
	a.is_foresight = bool(cfg.get("is_foresight", false))
	a.is_iai_counter = bool(cfg.get("is_iai_counter", false))
	a.aerial_peak_z = float(cfg.get("aerial_peak_z", 0.0))
	a.spirit_level_cost = int(cfg.get("spirit_level_cost", 0))
	a.buffs_spirit_regen_sec = float(cfg.get("buffs_spirit_regen_sec", 0.0))
	a.auto_chain_on_hit = cfg.get("auto_chain_on_hit", &"")
	a.delayed_burst_count = int(cfg.get("delayed_burst_count", 0))
	a.delayed_burst_mv = float(cfg.get("delayed_burst_mv", 0.0))
	if cfg.has("branches"):
		var raw_branches: Array = cfg["branches"]
		for b in raw_branches:
			a.branches.append(b)
	return a
