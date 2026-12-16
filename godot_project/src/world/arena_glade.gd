class_name ArenaGlade
extends Node3D

## True-3D Painterly Oil-Paint Pine Glade Hunting Arena & Master Combat Coordinator
## Coordinates 3D Environment, 3D Skeletal Hunter & Wyvern Boss Rigs, 3D Mouse Raycast,
## Target Lock-On, Dynamic 3D Isometric Camera with FOV Impact Punch,
## Delayed Multi-Slash Laceration Burst Scheduler, and Full MH Orthogonal Combat Resolution!

const ARENA_RADIUS: float = 520.0
const CAM_OFFSET: Vector3 = Vector3(0.0, 10.6, 13.6)
const CAM_BASE_FOV: float = 33.5

@onready var env_3d: ArenaEnvironment3D = $ArenaEnvironment3D
@onready var hunter: Hunter = $Hunter
@onready var boss: IgnisScytheBoss = $IgnisScytheBoss
@onready var vfx: VFXManager3D = $VFXLayer
@onready var camera: Camera3D = $ArenaCamera
@onready var oil_post_rect: ColorRect = $OilPostLayer/PainterlyOilPost

var input_buf: InputBuffer = InputBuffer.new()
var locked_on: bool = false

var _shake_mag: float = 0.0
var _kick_offset: Vector2 = Vector2.ZERO
var _cam_focus: Vector3 = Vector3.ZERO
var _cam_fov: float = CAM_BASE_FOV
var _oil_mat: ShaderMaterial = null
var _pending_bursts: Array[Dictionary] = []
var _mote_timer: float = 0.0
var _respawn_timer: float = 0.0


func _ready() -> void:
	vfx.camera = camera
	hunter.vfx = vfx
	boss.vfx = vfx

	if oil_post_rect and oil_post_rect.material is ShaderMaterial:
		_oil_mat = oil_post_rect.material as ShaderMaterial

	hunter.attack_hit_requested.connect(_on_hunter_attack_hit)
	hunter.camera_kick_requested.connect(_on_camera_kick)
	hunter.valor_gp_triggered.connect(_on_parry_fov_punch)
	hunter.adept_evade_triggered.connect(_on_parry_fov_punch)
	hunter.juncture_counter_triggered.connect(_on_parry_fov_punch)
	hunter.delayed_burst_requested.connect(_on_delayed_burst_requested)
	hunter.hunter_carted.connect(_on_hunter_carted)
	hunter.tail_carved.connect(_on_tail_carved)

	boss.attack_hit_player.connect(_on_boss_attack_hit_player)
	boss.boss_slain.connect(_on_boss_slain)
	boss.camera_shake_requested.connect(_on_boss_camera_shake)

	start_new_hunt(false)


func start_new_hunt(enter_play_mode: bool = true) -> void:
	HitstopManager.reset()
	GameState.reset_stats()
	GameState.recompute_skills()
	vfx.clear_all()
	input_buf.clear()
	_pending_bursts.clear()
	locked_on = false
	hunter.locked_on = false
	hunter.reset_for_hunt(Vector2(-220.0, 35.0))
	boss.reset_for_hunt(Vector2(185.0, -18.0))
	_shake_mag = 0.0
	_kick_offset = Vector2.ZERO
	_respawn_timer = 0.0
	_cam_fov = CAM_BASE_FOV
	_cam_focus = CombatMath.to_3d(hunter.world_pos.lerp(boss.world_pos, 0.34), 34.0)
	if camera:
		camera.fov = _cam_fov
		camera.position = _cam_focus + CAM_OFFSET
		camera.look_at(_cam_focus, Vector3.UP)
	if env_3d:
		env_3d.update_lock_on_indicator(false, boss.world_pos, 0.0)
		env_3d.update_mouse_reticle(false, Vector2.ZERO, 0.0)
	if enter_play_mode:
		GameState.set_mode(&"playing")


func _unhandled_input(event: InputEvent) -> void:
	input_buf.handle_input_event(event)


func _process(raw_dt: float) -> void:
	var dt: float = minf(raw_dt, 0.05)

	if env_3d:
		env_3d.step(dt)
		env_3d.update_lock_on_indicator(locked_on and boss.state != &"dead" and GameState.mode == &"playing", boss.world_pos, dt)

	AudioManager.step_bgm(GameState.mode == &"playing" and boss.state != &"dead", boss.enraged, dt)

	if _oil_mat:
		_oil_mat.set_shader_parameter("flash_intensity", clampf(HitstopManager.screen_flash * 0.65, 0.0, 0.9))
		_oil_mat.set_shader_parameter("flash_color", HitstopManager.screen_flash_color)

	if GameState.mode != &"playing":
		if env_3d:
			env_3d.update_mouse_reticle(false, Vector2.ZERO, dt)
		_step_camera(dt)
		return

	# Raycast mouse onto Y=0 ground plane for exact 3D aiming!
	var mouse_ground: Vector2 = hunter.world_pos + Vector2(cos(hunter.facing), sin(hunter.facing)) * 100.0
	if camera:
		var mpos: Vector2 = get_viewport().get_mouse_position()
		var ray_orig: Vector3 = camera.project_ray_origin(mpos)
		var ray_dir: Vector3 = camera.project_ray_normal(mpos)
		var hit_v: Variant = Plane(Vector3.UP, 0.0).intersects_ray(ray_orig, ray_dir)
		if hit_v != null:
			mouse_ground = CombatMath.from_3d(hit_v as Vector3)

	input_buf.update(dt, mouse_ground)

	if env_3d:
		env_3d.update_mouse_reticle(not locked_on and input_buf.use_mouse_aim, mouse_ground, dt)

	# Target Lock-On Toggle [Tab / Middle Mouse / V / Gamepad R3]
	if input_buf.consume(&"lock_on"):
		locked_on = not locked_on
		hunter.locked_on = locked_on
		AudioManager.play(&"sheathe", 0.03, 0.65)
		vfx.add_floating_text(
			boss.world_pos if locked_on else hunter.world_pos,
			"锁定目标" if locked_on else "解除锁定",
			Color(1.0, 0.84, 0.38),
			1.0,
			true,
			88.0
		)

	var sim_dt: float = HitstopManager.step(dt)
	_step_camera(dt)

	if sim_dt <= 0.0:
		if hunter.visual:
			hunter.visual.step_hitstop_vibration(dt)
		if boss.visual:
			boss.visual.step_hitstop_vibration(boss, dt)
		vfx.step_during_hitstop(dt)
		return

	GameState.stats["elapsed_sec"] = float(GameState.stats.get("elapsed_sec", 0.0)) + sim_dt

	# Ambient floating golden forest dust motes
	_mote_timer += sim_dt
	if _mote_timer >= 0.28:
		_mote_timer = 0.0
		var ang: float = randf_range(0.0, TAU)
		var rad: float = randf_range(40.0, 360.0)
		vfx.spawn_embers(Vector2(cos(ang) * rad, sin(ang) * rad), 1, Color(1.0, 0.86, 0.48, 0.65), randf_range(24.0, 96.0))

	if _respawn_timer > 0.0:
		_respawn_timer -= sim_dt
		if _respawn_timer <= 0.0:
			hunter.respawn_at_camp(Vector2(-320.0, 110.0))
			vfx.spawn_ring(hunter.world_pos, 72.0, Color(0.55, 0.94, 0.62), 0.40, 22.0)
			vfx.add_floating_text(hunter.world_pos, "营地重整出发!", Color(0.75, 0.96, 0.72), 1.15, true)
		vfx.step(sim_dt)
		return

	var can_carve: bool = boss.can_hunter_carve_tail(hunter.world_pos)
	hunter.step(sim_dt, input_buf, boss.world_pos, ARENA_RADIUS, can_carve)
	boss.step(sim_dt, hunter.world_pos, ARENA_RADIUS)
	_resolve_actor_separation()
	_process_delayed_bursts(sim_dt)
	vfx.step(sim_dt)


func _resolve_actor_separation() -> void:
	if boss.state == &"dead":
		return
	var diff: Vector2 = hunter.world_pos - boss.world_pos
	var min_d: float = Hunter.HURT_RADIUS + IgnisScytheBoss.BODY_RADIUS
	var d: float = diff.length()
	if d > 0.01 and d < min_d:
		var push: Vector2 = diff.normalized() * (min_d - d)
		hunter.world_pos += push * 0.78
		boss.world_pos -= push * 0.22


func _step_camera(dt: float) -> void:
	if camera == null:
		return
	var weight: float = 0.38 if locked_on else 0.32
	var target_focus: Vector3 = CombatMath.to_3d(hunter.world_pos.lerp(boss.world_pos, weight), 32.0 + hunter.z * 0.32)
	_cam_focus = _cam_focus.lerp(target_focus, minf(1.0, dt * 6.8))

	_kick_offset = _kick_offset.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
	_shake_mag = maxf(0.0, _shake_mag - dt * 36.0)
	var shake_v: Vector2 = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_mag
	var kick_3d: Vector3 = Vector3(_kick_offset.x, 0.0, _kick_offset.y) * CombatMath.SCALE_3D * 0.55
	var shake_3d: Vector3 = Vector3(shake_v.x, shake_v.y * 0.4, shake_v.y) * CombatMath.SCALE_3D * 0.45

	var is_cinematic := hunter.state == &"attack" and hunter.current_attack != null and hunter.current_attack.id in [&"helmBreaker", &"iaiSpiritSlash"]
	var tgt_fov: float = 28.0 if is_cinematic else CAM_BASE_FOV
	_cam_fov = lerpf(_cam_fov, tgt_fov, minf(1.0, dt * 7.5))
	camera.fov = _cam_fov
	camera.position = _cam_focus + CAM_OFFSET + kick_3d + shake_3d
	camera.look_at(_cam_focus + kick_3d * 0.35, Vector3.UP)


func _on_parry_fov_punch(_boss_pos: Vector2) -> void:
	_cam_fov = 28.4
	if vfx:
		vfx.spawn_impact_star(hunter.world_pos, 42.0, Color(0.45, 0.94, 1.0), 1.5, 0.18)


func _on_camera_kick(dir: Vector2, strength: float) -> void:
	_kick_offset += dir * strength
	_shake_mag = maxf(_shake_mag, strength * 0.45)


func _on_boss_camera_shake(intensity: float, dir: Vector2) -> void:
	_shake_mag = maxf(_shake_mag, intensity)
	_kick_offset += dir * (intensity * 0.35)


func _on_delayed_burst_requested(hit_pos: Vector2, part_id: StringName, count: int, mv: float, color: Color) -> void:
	for i in range(count):
		_pending_bursts.append({
			"delay": 0.16 + float(i) * 0.085,
			"pos": hit_pos,
			"part_id": part_id,
			"mv": mv,
			"color": color,
		})


func _process_delayed_bursts(dt: float) -> void:
	if _pending_bursts.is_empty() or boss.state == &"dead":
		return
	for i in range(_pending_bursts.size() - 1, -1, -1):
		var b: Dictionary = _pending_bursts[i]
		b["delay"] = float(b["delay"]) - dt
		if float(b["delay"]) <= 0.0:
			_pending_bursts.remove_at(i)
			_trigger_single_burst(b)


func _trigger_single_burst(b: Dictionary) -> void:
	var part_id: StringName = b["part_id"]
	var mv: float = float(b["mv"])
	var col: Color = b["color"]
	var target_pos: Vector2 = boss.world_pos
	var hz_val: float = 48.0
	for part in boss.get_hitzone_parts():
		if part["id"] == part_id:
			target_pos = Vector2(part["pos"])
			hz_val = float(part["hitzone"])
			break

	var sharp: Dictionary = LongbladeDB.get_sharpness_info(hunter.sharpness)
	var sharp_mult: float = float(sharp["mult"])
	var spirit_mult: float = float(LongbladeDB.SPIRIT_LEVELS[clampi(hunter.spirit_level, 0, 3)]["mult"])
	var valor_mult: float = LongbladeDB.VALOR_BLUE_MULT if hunter.valor_active else 1.0
	var eff_raw: float = Hunter.BASE_RAW + GameState.get_attack_flat_bonus()
	var dmg_scale: float = float(GameState.tuning.get("hunter_damage_scale", 1.0))
	var dmg: float = maxf(1.0, roundf(eff_raw * (mv / 100.0) * sharp_mult * spirit_mult * valor_mult * (hz_val / 100.0) * dmg_scale))

	GameState.stats["total_damage"] = int(GameState.stats.get("total_damage", 0)) + int(dmg)
	GameState.stats["max_hit"] = maxi(int(GameState.stats.get("max_hit", 0)), int(dmg))

	AudioManager.play(&"helm_burst", 0.08, 0.88)
	_shake_mag = maxf(_shake_mag, 5.5)
	vfx.spawn_cross_slash_burst(target_pos, 46.0, col)
	vfx.spawn_hit_sparks(target_pos, col, 9, 260.0, 44.0)
	vfx.add_floating_text(target_pos, "%d" % int(dmg), col, 1.12, false, 68.0)
	boss.receive_hunter_damage(part_id, dmg, target_pos, hz_val >= 52.0, Vector2.RIGHT, false)


func _on_hunter_attack_hit(atk: AttackFrameData, hit_idx: int) -> void:
	if boss.state == &"dead" or atk.reach <= 1.0:
		return

	var best_part: Dictionary = {}
	var best_hz: float = -1.0
	for part in boss.get_hitzone_parts():
		var p_pos: Vector2 = part["pos"]
		var p_rad: float = float(part["radius"])
		if CombatMath.circle_intersects_arc(
			p_pos, p_rad, hunter.world_pos, atk.reach, hunter.facing, atk.arc_start, atk.arc_end
		):
			var hz: float = float(part["hitzone"])
			if hz > best_hz:
				best_hz = hz
				best_part = part

	if best_part.is_empty():
		return

	hunter.notify_attack_hit_confirmed(hit_idx)

	var hit_pos: Vector2 = best_part["pos"]
	var part_id: StringName = best_part["id"]
	var hz_val: float = float(best_part["hitzone"])
	var is_weak: bool = hz_val >= 52.0
	var sharp: Dictionary = LongbladeDB.get_sharpness_info(hunter.sharpness)
	var sharp_mult: float = float(sharp["mult"])

	if not atk.minds_eye and (sharp_mult * hz_val) < 38.0:
		hunter.trigger_bounce(hit_pos)
		return

	var eff_raw: float = Hunter.BASE_RAW + GameState.get_attack_flat_bonus()
	var spirit_mult: float = float(LongbladeDB.SPIRIT_LEVELS[clampi(hunter.spirit_level, 0, 3)]["mult"])
	var valor_mult: float = LongbladeDB.VALOR_BLUE_MULT if hunter.valor_active else 1.0
	var dmg_scale: float = float(GameState.tuning.get("hunter_damage_scale", 1.0))

	var base_aff: float = 15.0 + (GameState.get_weakness_exploit_affinity() if is_weak else 0.0)
	var is_crit: bool = randf() * 100.0 < base_aff
	var crit_mult: float = GameState.get_effective_crit_mult() if is_crit else 1.0

	var dmg: float = eff_raw * (atk.motion_value / 100.0) * sharp_mult * spirit_mult * valor_mult * (hz_val / 100.0) * crit_mult * dmg_scale
	dmg = maxf(1.0, roundf(dmg))

	GameState.stats["total_damage"] = int(GameState.stats.get("total_damage", 0)) + int(dmg)
	GameState.stats["max_hit"] = maxi(int(GameState.stats.get("max_hit", 0)), int(dmg))

	var should_level: bool = atk.levels_spirit and (atk.hit_frames.is_empty() or hit_idx == atk.hit_frames.size() - 1)
	if atk.is_foresight and not hunter.foresight_counter_success:
		should_level = false
	hunter.gain_resources_on_hit(atk, should_level)

	var hitstop_f: float = atk.hitstop_frames * (1.28 if is_weak else 0.92)
	HitstopManager.trigger_hitstop(hitstop_f)
	var slash_dir: Vector2 = (hit_pos - hunter.world_pos).normalized()
	_on_camera_kick(slash_dir, 9.5 if is_weak else 4.8)

	if is_weak:
		AudioManager.play(&"hit_weak", 0.06, 1.05)
		HitstopManager.rumble(0.45, 0.85, 0.14)
	else:
		AudioManager.play(&"hit_normal", 0.08, 0.92)
		HitstopManager.rumble(0.25, 0.45, 0.09)
	if is_crit:
		AudioManager.play(&"hit_crit", 0.04, 0.85)

	var spark_col: Color = Color(1.0, 0.84, 0.36) if is_weak else Color(0.95, 0.72, 0.56)
	var num_col: Color = Color(1.0, 0.84, 0.32) if is_weak else Color(0.94, 0.92, 0.86)
	if is_crit:
		num_col = Color(1.0, 0.42, 0.24) if is_weak else Color(1.0, 0.62, 0.38)
	vfx.spawn_impact_star(
		hit_pos,
		40.0,
		Color(1.0, 0.92, 0.52) if is_weak else Color(0.98, 0.86, 0.70),
		1.35 if is_crit else (1.15 if is_weak else 0.85),
		0.15
	)
	vfx.spawn_hit_sparks(hit_pos, spark_col, 20 if is_weak else 11, 340.0 if is_weak else 240.0, 38.0, slash_dir)
	var txt: String = "%d!" % int(dmg) if is_crit else "%d" % int(dmg)
	vfx.add_floating_text(hit_pos, txt, num_col, 1.24 if is_weak else 0.94, false, 64.0)

	boss.receive_hunter_damage(part_id, dmg, hit_pos, is_weak, slash_dir, is_crit)

	if atk.delayed_burst_count > 0 and atk.delayed_burst_mv > 0.0:
		if not (atk.is_iai_counter and hunter.iai_counter_success):
			var b_col: Color = atk.trail_color if atk.has_trail_override else Color(1.0, 0.76, 0.34)
			_on_delayed_burst_requested(hit_pos, part_id, atk.delayed_burst_count, atk.delayed_burst_mv, b_col)


func _on_boss_attack_hit_player(raw_damage: float, origin: Vector2, is_roar: bool, applies_fire: bool) -> void:
	if _respawn_timer > 0.0 or GameState.mode != &"playing":
		return
	hunter.receive_boss_attack(raw_damage, origin, is_roar, applies_fire)


func _on_hunter_carted() -> void:
	var carts: int = int(GameState.stats.get("carts", 0)) + 1
	GameState.stats["carts"] = carts
	AudioManager.play(&"defeat", 0.02, 0.9)
	if carts >= GameState.max_carts:
		vfx.add_floating_text(hunter.world_pos, "力尽倒下 · 狩猎失败", Color(1.0, 0.32, 0.24), 1.35, true)
		GameState.set_mode(&"defeat")
	else:
		_respawn_timer = 1.65
		vfx.add_floating_text(hunter.world_pos, "力尽! 剩余机会 %d" % (GameState.max_carts - carts), Color(1.0, 0.46, 0.28), 1.28, true)


func _on_boss_slain() -> void:
	locked_on = false
	hunter.locked_on = false
	SteamBridge.unlock_achievement("ACH_HUNT_CLEAR")
	GameState.set_mode(&"victory")


func _on_tail_carved() -> void:
	boss.mark_tail_carved()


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
	hunter.world_pos = Vector2(-220.0, 35.0)
	boss.world_pos = Vector2(185.0, -18.0)
	boss.state = &"stalk"
	boss.current_attack = &""
	boss.decision_cooldown = 0.5
