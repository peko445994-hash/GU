class_name ArenaGlade
extends Node2D

## 2.5D Pine Glade Hunting Arena & Master Combat Coordinator
## Implements the No Rest for the Wicked lighting stack (CanvasModulate deep shadow +
## Normal-Mapped Oil Glade Floor + DirectionalLight2D caramel sunlight + flickering braziers +
## Volumetric God-Rays + Foreground Diorama Frame + Full-Screen Painterly Oil Post-Process),
## dynamic Hunter(66%)/Boss(34%) camera with directional hit kick & shake,
## and full MHXX orthogonal combat damage/hitzone/crit/bounce/skill resolution!

const ARENA_RADIUS: float = 520.0

@onready var floor_sprite: Sprite2D = $GladeFloor
@onready var sun_light: DirectionalLight2D = $SunDirectionalLight
@onready var center_sun_pool: PointLight2D = $CenterSunPool
@onready var actors_ysort: Node2D = $ActorsYSort
@onready var hunter: Hunter = $ActorsYSort/Hunter
@onready var boss: IgnisScytheBoss = $ActorsYSort/IgnisScytheBoss
@onready var vfx: VFXManager = $VFXLayer
@onready var camera: Camera2D = $ArenaCamera
@onready var oil_post_rect: ColorRect = $OilPostLayer/PainterlyOilPost
@onready var braziers_root: Node2D = $PerimeterBraziers

var input_buf: InputBuffer = InputBuffer.new()
var _shake_mag: float = 0.0
var _kick_offset: Vector2 = Vector2.ZERO
var _cam_target: Vector2 = Vector2.ZERO
var _brazier_lights: Array[PointLight2D] = []
var _time: float = 0.0
var _mote_timer: float = 0.0
var _respawn_timer: float = 0.0
var _oil_mat: ShaderMaterial = null


func _ready() -> void:
	# Wire VFX references
	hunter.vfx = vfx
	boss.vfx = vfx

	# Build CanvasTexture with normal map for true 2.5D oil relief lighting!
	var ct := CanvasTexture.new()
	ct.diffuse_texture = load("res://assets/art/glade_ground_albedo.png")
	ct.normal_texture = load("res://assets/art/glade_ground_normal.png")
	floor_sprite.texture = ct
	# Scale floor cleanly to match ISO_Y = 0.62 perspective!
	floor_sprite.scale = Vector2(1.42, 1.42 * CombatMath.ISO_Y)

	if oil_post_rect and oil_post_rect.material is ShaderMaterial:
		_oil_mat = oil_post_rect.material as ShaderMaterial

	_setup_perimeter_braziers()

	# Connect Combat Signals
	hunter.attack_hit_requested.connect(_on_hunter_attack_hit)
	hunter.camera_kick_requested.connect(_on_camera_kick)
	hunter.hunter_carted.connect(_on_hunter_carted)
	hunter.tail_carved.connect(_on_tail_carved)

	boss.attack_hit_player.connect(_on_boss_attack_hit_player)
	boss.boss_slain.connect(_on_boss_slain)
	boss.camera_shake_requested.connect(_on_boss_camera_shake)

	start_new_hunt(false)


func _setup_perimeter_braziers() -> void:
	if braziers_root == null:
		return
	var light_tex: Texture2D = load("res://assets/art/light_radial_soft.png")
	var spots: Array[Vector2] = [
		Vector2(-380.0, -250.0),
		Vector2(385.0, -240.0),
		Vector2(-395.0, 235.0),
		Vector2(390.0, 240.0),
	]
	for p in spots:
		var iso := CombatMath.to_iso(p, 16.0)
		var l := PointLight2D.new()
		l.texture = light_tex
		l.position = iso
		l.color = Color(1.0, 0.56, 0.22)
		l.energy = 0.72
		l.texture_scale = 1.05
		braziers_root.add_child(l)
		_brazier_lights.append(l)


func start_new_hunt(enter_play_mode: bool = true) -> void:
	HitstopManager.reset()
	GameState.reset_stats()
	GameState.recompute_skills()
	vfx.clear_all()
	input_buf.clear()
	hunter.reset_for_hunt(Vector2(-250.0, 35.0))
	boss.reset_for_hunt(Vector2(210.0, -25.0))
	_shake_mag = 0.0
	_kick_offset = Vector2.ZERO
	_respawn_timer = 0.0
	_cam_target = CombatMath.to_iso(hunter.world_pos.lerp(boss.world_pos, 0.34), 24.0)
	camera.position = _cam_target
	if enter_play_mode:
		GameState.set_mode(&"playing")


func _unhandled_input(event: InputEvent) -> void:
	input_buf.handle_input_event(event)


func _process(raw_dt: float) -> void:
	var dt := minf(raw_dt, 0.05)
	_time += dt

	# Animate flickering perimeter camp braziers & sunlit forest dust motes
	for i in range(_brazier_lights.size()):
		var l := _brazier_lights[i]
		l.energy = 0.68 + sin(_time * 6.4 + float(i) * 1.9) * 0.14 + sin(_time * 13.7 + float(i)) * 0.06
	if center_sun_pool:
		center_sun_pool.energy = 1.28 + sin(_time * 1.3) * 0.08

	# Sync Post-Process Flash Uniform
	if _oil_mat:
		_oil_mat.set_shader_parameter("flash_intensity", HitstopManager.screen_flash)
		_oil_mat.set_shader_parameter("flash_color", HitstopManager.screen_flash_color)

	# Only step combat simulation while playing
	if GameState.mode != &"playing":
		_step_camera(dt)
		return

	# Always gather inputs before hitstop freeze so 9-frame buffer never eats inputs during hitstop!
	var mouse_iso := get_global_mouse_position()
	input_buf.update(dt, mouse_iso)

	# Hitstop & Slow-Motion Time Dilation
	var sim_dt := HitstopManager.step(dt)
	_step_camera(dt)

	if sim_dt <= 0.0:
		# Still update subtle VFX jitter or wait cleanly during crisp hitstop!
		return

	GameState.stats["elapsed_sec"] = float(GameState.stats.get("elapsed_sec", 0.0)) + sim_dt

	# Ambient floating golden forest pollen motes
	_mote_timer += sim_dt
	if _mote_timer >= 0.32:
		_mote_timer = 0.0
		var ang := randf_range(0.0, TAU)
		var rad := randf_range(40.0, 380.0)
		vfx.spawn_embers(Vector2(cos(ang) * rad, sin(ang) * rad), 1, Color(1.0, 0.86, 0.48, 0.65), randf_range(24.0, 96.0))

	# Handle Camp Respawn brief pause after carting
	if _respawn_timer > 0.0:
		_respawn_timer -= sim_dt
		if _respawn_timer <= 0.0:
			hunter.respawn_at_camp(Vector2(-340.0, 120.0))
			vfx.spawn_ring(hunter.world_pos, 72.0, Color(0.55, 0.94, 0.62), 0.40, 22.0)
			vfx.add_floating_text(hunter.world_pos, "营地重整出发!", Color(0.75, 0.96, 0.72), 1.15, true)
		vfx.step(sim_dt)
		return

	var can_carve := boss.can_hunter_carve_tail(hunter.world_pos)
	hunter.step(sim_dt, input_buf, boss.world_pos, ARENA_RADIUS, can_carve)
	boss.step(sim_dt, hunter.world_pos, ARENA_RADIUS)
	_resolve_actor_separation()
	vfx.step(sim_dt)


func _resolve_actor_separation() -> void:
	if boss.state == &"dead":
		return
	var diff := hunter.world_pos - boss.world_pos
	var min_d := Hunter.HURT_RADIUS + IgnisScytheBoss.BODY_RADIUS
	var d := diff.length()
	if d > 0.01 and d < min_d:
		var push := diff.normalized() * (min_d - d)
		hunter.world_pos += push * 0.78
		boss.world_pos -= push * 0.22


func _step_camera(dt: float) -> void:
	# Dynamic 66% Hunter / 34% Boss framing (keeps both silhouettes in golden clearing!)
	var focus_world := hunter.world_pos.lerp(boss.world_pos, 0.34)
	_cam_target = CombatMath.to_iso(focus_world, 28.0)
	camera.position = camera.position.lerp(_cam_target, minf(1.0, dt * 6.8))

	_kick_offset = _kick_offset.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
	_shake_mag = maxf(0.0, _shake_mag - dt * 36.0)
	var shake_v := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_mag
	camera.offset = _kick_offset + shake_v


func _on_camera_kick(dir: Vector2, strength: float) -> void:
	_kick_offset += Vector2(dir.x, dir.y * CombatMath.ISO_Y) * strength
	_shake_mag = maxf(_shake_mag, strength * 0.45)


func _on_boss_camera_shake(intensity: float, dir: Vector2) -> void:
	_shake_mag = maxf(_shake_mag, intensity)
	_kick_offset += dir * (intensity * 0.35)


func _on_hunter_attack_hit(atk: AttackFrameData, hit_idx: int) -> void:
	if boss.state == &"dead" or atk.reach <= 1.0:
		return

	# Find highest-hitzone overlapping organic body part in orthogonal world plane!
	var best_part: Dictionary = {}
	var best_hz: float = -1.0
	for part in boss.get_hitzone_parts():
		var p_pos: Vector2 = part["pos"]
		var p_rad: float = float(part["radius"])
		if CombatMath.circle_intersects_arc(
			p_pos, p_rad, hunter.world_pos, atk.reach, hunter.facing, atk.arc_start, atk.arc_end
		):
			var hz := float(part["hitzone"])
			if hz > best_hz:
				best_hz = hz
				best_part = part

	if best_part.is_empty():
		return

	var hit_pos: Vector2 = best_part["pos"]
	var part_id: StringName = best_part["id"]
	var hz_val: float = float(best_part["hitzone"])
	var is_weak: bool = hz_val >= 52.0
	var sharp := LongbladeDB.get_sharpness_info(hunter.sharpness)
	var sharp_mult := float(sharp["mult"])

	# Classic MH Bounce Check: sharp_mult * hitzone < 38 on non-Mind's-Eye attacks!
	if not atk.minds_eye and (sharp_mult * hz_val) < 38.0:
		hunter.trigger_bounce(hit_pos)
		return

	# Compute Full MHXX + Armor Skill Damage Formula!
	var eff_raw := Hunter.BASE_RAW + GameState.get_attack_flat_bonus()
	var spirit_mult := float(LongbladeDB.SPIRIT_LEVELS[clampi(hunter.spirit_level, 0, 3)]["mult"])
	var valor_mult := LongbladeDB.VALOR_BLUE_MULT if hunter.valor_active else 1.0
	var dmg_scale := float(GameState.tuning.get("hunter_damage_scale", 1.0))

	# Critical Hit Check (Weakness Exploit + Crit Boost skills!)
	var base_aff := 15.0 + (GameState.get_weakness_exploit_affinity() if is_weak else 0.0)
	var is_crit := randf() * 100.0 < base_aff
	var crit_mult := GameState.get_effective_crit_mult() if is_crit else 1.0

	var dmg := eff_raw * (atk.motion_value / 100.0) * sharp_mult * spirit_mult * valor_mult * (hz_val / 100.0) * crit_mult * dmg_scale
	dmg = maxf(1.0, roundf(dmg))

	# Record stats
	GameState.stats["total_damage"] = int(GameState.stats.get("total_damage", 0)) + int(dmg)
	GameState.stats["max_hit"] = maxi(int(GameState.stats.get("max_hit", 0)), int(dmg))

	# Gain gauges & check Spirit Level-Up on final/main hit
	var should_level := atk.levels_spirit and (atk.hit_frames.is_empty() or hit_idx == atk.hit_frames.size() - 1)
	hunter.gain_resources_on_hit(atk, should_level)

	# Heavy Tactile Hit Feedback ("卡肉顿帧" + Audio Punch + Gamepad Rumble + Directional Sparks + Camera Kick!)
	var hitstop_f := atk.hitstop_frames * (1.28 if is_weak else 0.92)
	HitstopManager.trigger_hitstop(hitstop_f)
	var slash_dir := (hit_pos - hunter.world_pos).normalized()
	_on_camera_kick(slash_dir, 9.5 if is_weak else 4.8)

	if is_weak:
		AudioManager.play(&"hit_weak", 0.06, 1.05)
		HitstopManager.rumble(0.45, 0.85, 0.14)
	else:
		AudioManager.play(&"hit_normal", 0.08, 0.92)
		HitstopManager.rumble(0.25, 0.45, 0.09)
	if is_crit:
		AudioManager.play(&"hit_crit", 0.04, 0.85)

	var spark_col := Color(1.0, 0.84, 0.36) if is_weak else Color(0.95, 0.72, 0.56)
	var num_col := Color(1.0, 0.84, 0.32) if is_weak else Color(0.94, 0.92, 0.86)
	if is_crit:
		num_col = Color(1.0, 0.42, 0.24) if is_weak else Color(1.0, 0.62, 0.38)
	vfx.spawn_hit_sparks(hit_pos, spark_col, 20 if is_weak else 11, 340.0 if is_weak else 240.0, 38.0, slash_dir)
	var txt := "%d!" % int(dmg) if is_crit else "%d" % int(dmg)
	vfx.add_floating_text(hit_pos, txt, num_col, 1.24 if is_weak else 0.94, false, 64.0)

	# Apply to Boss (triggers localized recoil, part break, leg trip, tail sever, flinch, rage!)
	boss.receive_hunter_damage(part_id, dmg, hit_pos, is_weak)


func _on_boss_attack_hit_player(raw_damage: float, origin: Vector2, is_roar: bool, applies_fire: bool) -> void:
	if _respawn_timer > 0.0 or GameState.mode != &"playing":
		return
	hunter.receive_boss_attack(raw_damage, origin, is_roar, applies_fire)


func _on_hunter_carted() -> void:
	var carts := int(GameState.stats.get("carts", 0)) + 1
	GameState.stats["carts"] = carts
	AudioManager.play(&"defeat", 0.02, 0.9)
	if carts >= GameState.max_carts:
		vfx.add_floating_text(hunter.world_pos, "力尽倒下 · 狩猎失败", Color(1.0, 0.32, 0.24), 1.35, true)
		GameState.set_mode(&"defeat")
	else:
		_respawn_timer = 1.65
		vfx.add_floating_text(hunter.world_pos, "力尽! 剩余机会 %d" % (GameState.max_carts - carts), Color(1.0, 0.46, 0.28), 1.28, true)


func _on_boss_slain() -> void:
	SteamBridge.unlock_achievement("ACH_HUNT_CLEAR")
	GameState.set_mode(&"victory")


func _on_tail_carved() -> void:
	boss.mark_tail_carved()


# Quick Training Helpers exposed to Tab Live Tuning Drawer!
func debug_fill_gauges() -> void:
	hunter.spirit_gauge = 100.0
	hunter.spirit_level = 3
	hunter.spirit_level_timer = 90.0
	hunter.valor_gauge = 100.0
	if GameState.selected_style == GameState.HuntingStyle.BREAKER:
		hunter.valor_active = true
	for i in range(hunter.art_charges.size()):
		if i < GameState.selected_arts.size():
			var art_id: StringName = GameState.selected_arts[i]
			hunter.art_charges[i] = float(LongbladeDB.HUNTER_ARTS[art_id]["cost"])
	hunter.hp = Hunter.MAX_HP
	hunter.red_hp = Hunter.MAX_HP
	hunter.sharpness = 100.0
	AudioManager.play(&"valor_activate")
	vfx.add_floating_text(hunter.world_pos, "全槽蓄满!", Color(0.45, 0.92, 1.0), 1.15, true)


func debug_force_boss_rage() -> void:
	boss.force_enrage()


func debug_reset_positions() -> void:
	hunter.world_pos = Vector2(-240.0, 35.0)
	boss.world_pos = Vector2(210.0, -25.0)
	boss.state = &"stalk"
	boss.current_attack = &""
	boss.decision_cooldown = 0.5
