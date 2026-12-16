class_name Hunter
extends Node3D

## Complete Fusion Longblade ("苍铁长太刀") Hunter Entity (True-3D Skeletal).
## Implements Data-Driven Fusion Derivation Graph: Draw attacks, Basic loop, Roll->Rising,
## Fade->SpiritStep, Spirit I->II->III->Roundslash, Foresight Slash (看破斩),
## Special Sheathe -> Iai Slash & Iai Spirit Slash (特殊纳刀双居合),
## Spirit Thrust -> Helm Breaker (气刃突刺→登龙兜割), plus Breaker / Phantom / Classic styles!

signal attack_hit_requested(attack: AttackFrameData, hit_idx: int)
signal valor_gp_triggered(boss_pos: Vector2)
signal adept_evade_triggered(boss_pos: Vector2)
signal valor_sheathe_deflected(boss_pos: Vector2)
signal juncture_counter_triggered(boss_pos: Vector2)
signal delayed_burst_requested(hit_pos: Vector2, part_id: StringName, count: int, mv: float, color: Color)
signal hunter_carted
signal camera_kick_requested(dir: Vector2, strength: float)
signal tail_carved

const BASE_RAW: float = 210.0
const MAX_HP: float = 150.0
const MAX_STAMINA: float = 150.0
const HURT_RADIUS: float = 22.0
const WALK_SPEED: float = 235.0
const DRAWN_SPEED: float = 178.0
const SPRINT_SPEED: float = 355.0
const POTION_WALK_SPEED: float = 118.0
const ADEPT_RUN_SPEED: float = 395.0
const SPECIAL_SHEATHE_MAX_FRAMES: float = 130.0

# Spatial state (orthogonal world plane + vertical z)
var world_pos: Vector2 = Vector2(-240.0, 40.0)
var z: float = 0.0
var vel: Vector2 = Vector2.ZERO
var facing: float = 0.0
var visual_side: float = 1.0

# Vitals & Resources
var hp: float = MAX_HP
var red_hp: float = MAX_HP
var stamina: float = MAX_STAMINA
var sharpness: float = 100.0
var potions: int = 10

# Longblade Gauges
var spirit_gauge: float = 0.0 # 0..100
var spirit_level: int = 0 # 0..3
var spirit_level_timer: float = 0.0
var valor_gauge: float = 0.0 # 0..100
var valor_active: bool = false
var art_charges: Array[float] = [0.0, 0.0]

# Combat State Machine
var state: StringName = &"idle"
var state_frame: float = 0.0
var sheathed: bool = true
var current_attack: AttackFrameData = null
var active_hit_index: int = -1
var hit_triggered_indices: Dictionary = {}
var combo_queued: StringName = &""
var fade_dir: float = 0.0 # -1 left, 0 back, +1 right

# Defense / Status / Feel Timers
var iframe_timer: float = 0.0
var hit_invuln_timer: float = 0.0
var hurt_flash_timer: float = 0.0
var fireblight_timer: float = 0.0
var fireblight_rolls: int = 0
var fireblight_tick: float = 0.0
var bounce_timer: float = 0.0
var adept_run_timer: float = 0.0
var valor_sheathe_draining: bool = false
var spirit_regen_timer: float = 0.0
var last_swing_progress: float = 0.0
var walk_cycle: float = 0.0

var locked_on: bool = false
var attack_hit_confirmed: bool = false
var swing_sfx_played: bool = false
var step_in_dust_emitted: bool = false
var last_hit_origin: Vector2 = Vector2.ZERO
var dodge_evade_notified: bool = false
var potion_healed_total: float = 0.0
var foresight_counter_success: bool = false
var iai_counter_success: bool = false

# External references injected by ArenaGlade
var vfx: VFXManager3D = null
var visual: HunterRig3D = null


func _ready() -> void:
	visual = HunterRig3D.new()
	visual.name = "HunterRig3D"
	add_child(visual)
	reset_for_hunt()


func reset_for_hunt(spawn_pos: Vector2 = Vector2(-250.0, 40.0)) -> void:
	world_pos = spawn_pos
	z = 0.0
	vel = Vector2.ZERO
	facing = 0.0
	visual_side = 1.0
	hp = MAX_HP
	red_hp = MAX_HP
	stamina = MAX_STAMINA
	sharpness = 100.0
	potions = 10
	spirit_gauge = 35.0
	spirit_level = 0
	spirit_level_timer = 0.0
	valor_gauge = 60.0 if GameState.selected_style == GameState.HuntingStyle.BREAKER else 0.0
	valor_active = false
	art_charges = [0.0, 0.0]
	state = &"idle"
	state_frame = 0.0
	sheathed = true
	current_attack = null
	active_hit_index = -1
	hit_triggered_indices.clear()
	attack_hit_confirmed = false
	swing_sfx_played = false
	dodge_evade_notified = false
	potion_healed_total = 0.0
	foresight_counter_success = false
	iai_counter_success = false
	iframe_timer = 0.0
	hit_invuln_timer = 0.0
	hurt_flash_timer = 0.0
	fireblight_timer = 0.0
	fireblight_rolls = 0
	fireblight_tick = 0.0
	bounce_timer = 0.0
	adept_run_timer = 0.0
	spirit_regen_timer = 0.0
	_sync_3d_transform()


func respawn_at_camp(spawn_pos: Vector2) -> void:
	world_pos = spawn_pos
	z = 0.0
	vel = Vector2.ZERO
	hp = MAX_HP
	red_hp = MAX_HP
	stamina = MAX_STAMINA
	fireblight_timer = 0.0
	fireblight_rolls = 0
	state = &"idle"
	state_frame = 0.0
	sheathed = true
	current_attack = null
	hit_triggered_indices.clear()
	hit_invuln_timer = 2.0
	iframe_timer = 1.2
	_sync_3d_transform()


func _sync_3d_transform() -> void:
	position = CombatMath.to_3d(world_pos, z)
	# GLTF local +Z forward aligned with orthogonal ground facing: (sin(theta), 0, cos(theta)) = (cos(facing), 0, sin(facing))
	rotation.y = PI * 0.5 - facing
	var c := cos(facing)
	if c > 0.22:
		visual_side = 1.0
	elif c < -0.22:
		visual_side = -1.0


func notify_attack_hit_confirmed(hit_idx: int) -> void:
	hit_triggered_indices[hit_idx] = true
	attack_hit_confirmed = true
	vel *= 0.28


func get_active_attack_name() -> String:
	if current_attack != null:
		return current_attack.display_name
	match state:
		&"valor_sheathe":
			return "蓄势纳刀 (210° 受流)"
		&"special_sheathe":
			return "特殊纳刀 [双居合待发]"
		&"valor_evade":
			return "破势受流滑步"
		&"adept_run":
			return "影步疾驰"
		&"dodge":
			return "战术翻滚"
		&"potion":
			return "饮用回复药"
		&"whetstone":
			return "砥石磨刀"
		&"carve":
			return "剥取素材"
		&"bounce":
			return "弹刀硬直!"
	return "收刀待机" if sheathed else "拔刀持剑"


func is_in_valor_gp() -> bool:
	if state != &"attack" or current_attack == null:
		return false
	if current_attack.id != &"valorSpirit1":
		return false
	var gp_end: float = float(GameState.tuning.get("valor_gp_frames", 13.0))
	return state_frame >= float(current_attack.gp_start) and state_frame <= gp_end


func is_in_juncture_counter() -> bool:
	if state != &"attack" or current_attack == null or current_attack.is_iai_counter:
		return false
	return current_attack.counter_end > 0 and state_frame >= float(current_attack.counter_start) and state_frame <= float(current_attack.counter_end)


func is_in_foresight_evade() -> bool:
	if state != &"attack" or current_attack == null or not current_attack.is_foresight or foresight_counter_success:
		return false
	return state_frame >= float(current_attack.iframe_start) and state_frame <= float(current_attack.iframe_end)


func is_in_iai_counter() -> bool:
	if state != &"attack" or current_attack == null or not current_attack.is_iai_counter or iai_counter_success:
		return false
	return current_attack.counter_end > 0 and state_frame >= float(current_attack.counter_start) and state_frame <= float(current_attack.counter_end)


func is_in_adept_window() -> bool:
	if GameState.selected_style != GameState.HuntingStyle.PHANTOM:
		return false
	if state != &"dodge":
		return false
	var win_f: float = float(GameState.tuning.get("adept_window_frames", 14.0))
	return state_frame <= win_f


func is_invulnerable() -> bool:
	if iframe_timer > 0.0 or hit_invuln_timer > 0.0:
		return true
	if state == &"attack" and current_attack != null and current_attack.iframe_end > 0:
		if state_frame >= float(current_attack.iframe_start) and state_frame <= float(current_attack.iframe_end):
			return true
	return false


func can_valor_sheathe_deflect(attack_origin: Vector2) -> bool:
	if state != &"valor_sheathe":
		return false
	if stamina < 8.0:
		return false
	var to_attacker := (attack_origin - world_pos).angle()
	var diff := absf(CombatMath.angle_diff(facing, to_attacker))
	# Generous 210° frontal cone (±105° = 1.832 rad)
	return diff <= deg_to_rad(105.0)


func step(
	dt: float,
	input_buf: InputBuffer,
	boss_pos: Vector2,
	arena_radius: float,
	can_carve_tail: bool
) -> void:
	var dt_frames := dt * 60.0

	# Timers & Passive Resource Recovery
	iframe_timer = maxf(0.0, iframe_timer - dt)
	hit_invuln_timer = maxf(0.0, hit_invuln_timer - dt)
	hurt_flash_timer = maxf(0.0, hurt_flash_timer - dt)

	# Recoverable Red HP slowly heals when not hit recently
	if red_hp > hp and state != &"hurt" and fireblight_timer <= 0.0:
		hp = minf(red_hp, hp + 4.8 * dt)
	elif red_hp < hp:
		red_hp = hp

	# Spirit Blade Level Decay (Classic & Phantom; Breaker uses Valor Blue!)
	if spirit_level > 0:
		spirit_level_timer -= dt
		if spirit_level_timer <= 0.0:
			spirit_level -= 1
			spirit_level_timer = 55.0 if spirit_level > 0 else 0.0

	# Valor State Decay (Breaker Style)
	if valor_active:
		valor_gauge = maxf(0.0, valor_gauge - 4.4 * dt)
		if valor_gauge <= 0.0:
			valor_active = false
			if vfx:
				vfx.add_floating_text(world_pos, "破势态结束", Color(0.65, 0.80, 0.95), 0.95, true)

	# Passive Spirit Regen after Valor Sheathe / Fade Slash
	if spirit_regen_timer > 0.0:
		spirit_regen_timer -= dt
		spirit_gauge = minf(100.0, spirit_gauge + 8.5 * dt)

	# Fireblight DOT (3 dodges extinguishes!)
	if fireblight_timer > 0.0:
		fireblight_timer -= dt
		fireblight_tick += dt
		if fireblight_tick >= 0.45:
			fireblight_tick = 0.0
			hp = maxf(1.0, hp - 2.2)
			if vfx:
				vfx.spawn_embers(world_pos, 3, Color(1.0, 0.44, 0.14), 24.0)

	# Check Instant Secret Technique Triggers (can cancel idle/move/late attack!)
	_try_trigger_hunter_arts(input_buf, boss_pos)

	# Main State Machine Dispatch
	match state:
		&"idle", &"move":
			_step_locomotion(dt, input_buf, boss_pos, can_carve_tail)
		&"attack":
			_step_attack(dt, dt_frames, input_buf, boss_pos)
		&"dodge":
			_step_dodge(dt, dt_frames, input_buf, boss_pos)
		&"valor_sheathe":
			_step_valor_sheathe(dt, dt_frames, input_buf, boss_pos)
		&"special_sheathe":
			_step_special_sheathe(dt, dt_frames, input_buf, boss_pos)
		&"valor_evade":
			_step_valor_evade(dt, dt_frames, input_buf, boss_pos)
		&"adept_run":
			_step_adept_run(dt, dt_frames, input_buf, boss_pos)
		&"sheathe_anim":
			var sheathe_spd := GameState.get_sheathe_speed_mult() * (1.45 if input_buf.holding_sprint else 1.0)
			state_frame += dt_frames * sheathe_spd
			if input_buf.move_vec.length_squared() > 0.02:
				vel = vel.move_toward(input_buf.move_vec.normalized() * DRAWN_SPEED, 1600.0 * dt)
				facing = CombatMath.move_angle_toward(facing, input_buf.move_vec.angle(), 12.0 * dt)
			else:
				vel = vel.move_toward(Vector2.ZERO, 1200.0 * dt)
			if state_frame >= 14.0:
				sheathed = true
				state = &"move" if input_buf.move_vec.length_squared() > 0.02 else &"idle"
				state_frame = 0.0
		&"potion":
			var prev_pf := state_frame
			state_frame += dt_frames
			if input_buf.move_vec.length_squared() > 0.02:
				var p_vel := input_buf.move_vec.normalized() * POTION_WALK_SPEED
				vel = vel.move_toward(p_vel, 1400.0 * dt)
				facing = CombatMath.move_angle_toward(facing, input_buf.move_vec.angle(), 9.0 * dt)
			else:
				vel = vel.move_toward(Vector2.ZERO, 1600.0 * dt)
			if state_frame >= 10.0 and prev_pf < 10.0:
				AudioManager.play(&"potion")
				if vfx:
					vfx.spawn_ring(world_pos, 46.0, Color(0.42, 0.95, 0.50, 0.85), 0.35, 16.0)
			if state_frame >= 10.0 and state_frame <= 46.0:
				var heal_step := (75.0 / 36.0) * dt_frames
				hp = minf(MAX_HP, hp + heal_step)
				red_hp = maxf(red_hp, hp)
				potion_healed_total += heal_step
			if state_frame >= 10.0 and stamina >= 18.0 and input_buf.consume(&"dodge"):
				_start_dodge(input_buf)
				return
			if state_frame >= 50.0:
				if vfx:
					vfx.spawn_ring(world_pos, 52.0, Color(0.45, 0.98, 0.55, 0.90), 0.38, 18.0)
					vfx.add_floating_text(world_pos, "+%d HP" % int(roundf(potion_healed_total)), Color(0.45, 0.98, 0.55), 1.0, true)
				state = &"idle"
				state_frame = 0.0
		&"whetstone":
			state_frame += dt_frames
			vel = vel.move_toward(Vector2.ZERO, 900.0 * dt)
			if state_frame >= 10.0 and stamina >= 18.0 and input_buf.consume(&"dodge"):
				_start_dodge(input_buf)
				return
			if int(state_frame) in [22, 46] and int(state_frame - dt_frames) < int(state_frame):
				AudioManager.play(&"whetstone", 0.08, 0.85)
				if vfx:
					vfx.spawn_hit_sparks(world_pos + Vector2(cos(facing), sin(facing)) * 22.0, Color(1.0, 0.92, 0.65), 8, 170.0, 26.0)
			if state_frame >= 68.0:
				sharpness = 100.0
				AudioManager.play(&"spirit_up", 0.04, 0.85)
				if vfx:
					vfx.spawn_ring(world_pos, 52.0, Color(0.95, 0.98, 1.0, 0.9), 0.36, 22.0)
					vfx.add_floating_text(world_pos, "白斩恢复!", Color(0.95, 0.98, 1.0), 1.05, true)
				state = &"idle"
				state_frame = 0.0
		&"carve":
			state_frame += dt_frames
			vel = vel.move_toward(Vector2.ZERO, 900.0 * dt)
			if state_frame >= 48.0:
				AudioManager.play(&"spirit_up", 0.05, 0.9)
				if vfx:
					vfx.add_floating_text(world_pos, "获得 · 炽镰龙断尾!", Color(1.0, 0.85, 0.35), 1.15, true)
				tail_carved.emit()
				state = &"idle"
				state_frame = 0.0
		&"bounce":
			state_frame += dt_frames
			vel = vel.move_toward(Vector2.ZERO, 900.0 * dt)
			if state_frame >= 26.0:
				state = &"idle"
				state_frame = 0.0
		&"hurt":
			var prev_hf := state_frame
			state_frame += dt_frames
			vel = vel.move_toward(Vector2.ZERO, 920.0 * dt)
			if vfx and int(state_frame) == 6 and int(prev_hf) < 6:
				vfx.spawn_dust(world_pos, 5, Color(0.84, 0.74, 0.56, 0.42))
			# Ukemi Quick-Roll Recovery after frame 18!
			if state_frame >= 18.0 and stamina >= 18.0 and input_buf.consume(&"dodge"):
				hit_invuln_timer = maxf(hit_invuln_timer, 0.35)
				_start_dodge(input_buf)
				if vfx:
					vfx.add_floating_text(world_pos, "受身翻滚!", Color(0.75, 0.94, 1.0), 0.92, true)
				return
			if state_frame >= 28.0:
				state = &"idle"
				state_frame = 0.0
				hit_invuln_timer = maxf(hit_invuln_timer, 0.45)

	# Integrate World Position & Clamp to Circular Pine Glade Clearing
	world_pos += vel * dt
	var max_r := arena_radius - 36.0
	if world_pos.length() > max_r:
		world_pos = world_pos.normalized() * max_r

	if vel.length() > 25.0 and state in [&"idle", &"move", &"adept_run", &"potion"]:
		walk_cycle += dt * (11.5 if state == &"adept_run" else (6.5 if state == &"potion" else 8.8))
	else:
		walk_cycle = lerpf(walk_cycle, 0.0, minf(1.0, dt * 8.0))

	_sync_3d_transform()
	if visual:
		visual.sync_from_hunter(self, dt)


func _compute_aim_angle(input_buf: InputBuffer, boss_pos: Vector2, allow_soft_assist: bool = true) -> float:
	var desired := facing
	if locked_on:
		var to_boss := (boss_pos - world_pos).angle()
		desired = to_boss
		if input_buf.move_vec.length_squared() > 0.04:
			var steer_diff := CombatMath.angle_diff(to_boss, input_buf.move_vec.angle())
			desired = CombatMath.normalize_angle(to_boss + clampf(steer_diff, -deg_to_rad(18.0), deg_to_rad(18.0)))
		return desired

	if input_buf.use_mouse_aim:
		var d := input_buf.mouse_world - world_pos
		if d.length_squared() > 16.0:
			desired = d.angle()
	elif input_buf.move_vec.length_squared() > 0.04:
		desired = input_buf.move_vec.angle()
	elif allow_soft_assist and bool(GameState.tuning.get("soft_aim_assist", true)):
		var to_boss := boss_pos - world_pos
		if to_boss.length() < 260.0:
			desired = to_boss.angle()

	# Subtle forgiving isometric aim magnetism toward boss if aiming roughly toward it
	if allow_soft_assist and bool(GameState.tuning.get("soft_aim_assist", true)):
		var to_boss := boss_pos - world_pos
		if to_boss.length() < 240.0:
			var diff := CombatMath.angle_diff(desired, to_boss.angle())
			if absf(diff) < deg_to_rad(28.0):
				desired = CombatMath.normalize_angle(desired + diff * 0.58)
	return desired


func _step_locomotion(dt: float, input_buf: InputBuffer, boss_pos: Vector2, can_carve_tail: bool) -> void:
	# Stamina regeneration
	var sprinting := sheathed and input_buf.holding_sprint and input_buf.move_vec.length() > 0.15 and stamina > 4.0
	if sprinting:
		stamina = maxf(0.0, stamina - 26.0 * dt)
	else:
		stamina = minf(MAX_STAMINA, stamina + 38.0 * dt)

	# Crisp snappy locomotion acceleration/deceleration (no muddy drift)
	var spd := SPRINT_SPEED if sprinting else (WALK_SPEED if sheathed else DRAWN_SPEED)
	if input_buf.move_vec.length_squared() > 0.02:
		var target_vel := input_buf.move_vec.normalized() * spd
		vel = vel.move_toward(target_vel, 2600.0 * dt)
		if locked_on and not sheathed:
			facing = CombatMath.move_angle_toward(facing, (boss_pos - world_pos).angle(), 11.0 * dt)
		else:
			facing = CombatMath.move_angle_toward(facing, input_buf.move_vec.angle(), 16.0 * dt)
		state = &"move"
	else:
		vel = vel.move_toward(Vector2.ZERO, 2400.0 * dt)
		if locked_on and not sheathed:
			facing = CombatMath.move_angle_toward(facing, (boss_pos - world_pos).angle(), 10.0 * dt)
		state = &"idle"

	# Auto-Sheathe Sprint (Shift while drawn — MH World/Rise ergonomic feel!)
	if not sheathed and input_buf.holding_sprint and input_buf.move_vec.length() > 0.20 and stamina > 8.0:
		AudioManager.play(&"sheathe")
		state = &"sheathe_anim"
		state_frame = 0.0
		return

	# Carve severed tail or Sheathe/Unsheathe
	if input_buf.consume(&"sheathe_carve"):
		if can_carve_tail:
			sheathed = true
			state = &"carve"
			state_frame = 0.0
			vel = Vector2.ZERO
			return
		if not sheathed:
			AudioManager.play(&"sheathe")
			state = &"sheathe_anim"
			state_frame = 0.0
			return

	# Potion & Whetstone
	if input_buf.consume(&"use_potion"):
		if potions > 0 and hp < MAX_HP - 1.0:
			potions -= 1
			GameState.stats["potions_used"] = int(GameState.stats.get("potions_used", 0)) + 1
			sheathed = true
			state = &"potion"
			state_frame = 0.0
			potion_healed_total = 0.0
			vel = vel.limit_length(POTION_WALK_SPEED)
			return

	if input_buf.consume(&"use_whetstone"):
		if sharpness < 98.0:
			sheathed = true
			state = &"whetstone"
			state_frame = 0.0
			vel = Vector2.ZERO
			return

	# Valor Sheathe Stance (Breaker Style) OR Direct Special Sheathe (Focused Classic Longblade!)
	if GameState.selected_style == GameState.HuntingStyle.CLASSIC:
		if not sheathed and stamina >= 10.0 and input_buf.consume(&"valor_sheathe"):
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			stamina = maxf(0.0, stamina - 10.0)
			state = &"special_sheathe"
			state_frame = 0.0
			vel = Vector2.ZERO
			AudioManager.play(&"valor_sheathe", 0.04, 0.85)
			if vfx:
				vfx.add_floating_text(world_pos, "特殊纳刀", Color(0.55, 0.90, 1.0), 0.96, true, 76.0)
			return
	elif GameState.selected_style == GameState.HuntingStyle.BREAKER and input_buf.holding_valor_sheathe and stamina > 10.0:
		if not sheathed or input_buf.consume(&"valor_sheathe"):
			sheathed = false
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			state = &"valor_sheathe"
			state_frame = 0.0
			vel = Vector2.ZERO
			AudioManager.play(&"sheathe", 0.04, 0.75)
			return

	# Dodge Roll
	if input_buf.consume(&"dodge") and stamina >= 18.0:
		_start_dodge(input_buf)
		return

	# Fade Slash (LMB+RMB or F)
	if input_buf.consume(&"fade_slash"):
		_start_fade_slash(input_buf, boss_pos)
		return

	# Spirit Thrust -> Helm Breaker [Z / Left Ctrl / RB]
	if input_buf.consume(&"spirit_thrust"):
		var is_val_helm: bool = GameState.selected_style == GameState.HuntingStyle.BREAKER and valor_active and valor_gauge >= 35.0
		if spirit_level >= 1 or is_val_helm:
			sheathed = false
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			_start_attack(&"spiritThrust")
			return
		elif vfx:
			vfx.add_floating_text(world_pos, "需先开刃(≥1阶)!", Color(1.0, 0.72, 0.36), 0.95, true)

	# Spirit Attack (RMB / K)
	if input_buf.consume(&"spirit"):
		var was_sheathed: bool = sheathed
		sheathed = false
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		if GameState.selected_style == GameState.HuntingStyle.BREAKER and valor_active:
			_start_attack(&"valorSpirit1")
		elif spirit_gauge >= 14.0:
			_start_attack(&"drawSpirit1" if was_sheathed else &"spirit1")
		else:
			_start_attack(&"drawOverhead" if was_sheathed else &"overhead")
		return

	# Primary Attack (LMB / J)
	if input_buf.consume(&"attack"):
		var was_sheathed: bool = sheathed
		sheathed = false
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		_start_attack(&"drawOverhead" if was_sheathed else &"overhead")
		return


func _start_attack(attack_id: StringName) -> void:
	var data := LongbladeDB.get_attack(attack_id)
	if data == null:
		return
	current_attack = data
	state = &"attack"
	state_frame = 0.0
	z = 0.0
	active_hit_index = -1
	hit_triggered_indices.clear()
	attack_hit_confirmed = false
	swing_sfx_played = false
	dodge_evade_notified = false
	potion_healed_total = 0.0
	step_in_dust_emitted = false
	foresight_counter_success = false
	iai_counter_success = false
	last_swing_progress = 0.0
	if vfx:
		vfx.reset_blade_ribbon(&"hunter_blade")

	if data.spirit_delta < 0.0:
		spirit_gauge = maxf(0.0, spirit_gauge + data.spirit_delta)

	if data.buffs_spirit_regen_sec > 0.0:
		spirit_regen_timer = maxf(spirit_regen_timer, data.buffs_spirit_regen_sec)
		if vfx:
			vfx.add_floating_text(world_pos, "练气自动回复+", Color(1.0, 0.88, 0.45), 0.96, true, 78.0)

	if data.spirit_level_cost > 0:
		if spirit_level >= data.spirit_level_cost:
			spirit_level = maxi(0, spirit_level - data.spirit_level_cost)
			spirit_level_timer = 75.0 if spirit_level > 0 else 0.0
		elif GameState.selected_style == GameState.HuntingStyle.BREAKER and valor_active:
			valor_gauge = maxf(0.0, valor_gauge - 35.0)

	if data.id == &"fade":
		var move_ang := facing + PI
		if fade_dir < -0.5:
			move_ang = facing - PI * 0.5
		elif fade_dir > 0.5:
			move_ang = facing + PI * 0.5
		vel = Vector2(cos(move_ang), sin(move_ang)) * absf(data.forward_lunge) * 0.90
	elif data.is_foresight:
		vel = -Vector2(cos(facing), sin(facing)) * 270.0
		AudioManager.play(&"dodge", 0.08, 0.72)
	elif data.id == &"helmBreaker":
		AudioManager.play(&"dodge", 0.06, 0.95)
		if vfx:
			vfx.spawn_ring(world_pos, 58.0, Color(1.0, 0.58, 0.28, 0.85), 0.32, 12.0)
			vfx.spawn_dust(world_pos, 8)
	else:
		vel *= 0.25


func _spawn_attack_arc_vfx(data: AttackFrameData) -> void:
	if vfx == null or data.reach <= 1.0:
		return
	var col := data.trail_color
	if col.a <= 0.01:
		if valor_active:
			col = LongbladeDB.VALOR_BLUE_COLOR
		elif data.minds_eye:
			col = LongbladeDB.SPIRIT_LEVELS[clampi(spirit_level, 0, 3)]["color"]
		else:
			col = Color(0.95, 0.88, 0.72, 0.88)
	var width := 24.0 if data.motion_value >= 40.0 else (18.0 if data.minds_eye else 13.0)
	vfx.add_slash_arc(
		world_pos,
		data.reach * 0.92,
		facing + data.arc_start,
		facing + data.arc_end,
		col,
		width,
		0.24 if data.motion_value >= 40.0 else 0.18,
		28.0
	)


func _start_fade_slash(input_buf: InputBuffer, boss_pos: Vector2) -> void:
	sheathed = false
	facing = _compute_aim_angle(input_buf, boss_pos, true)
	fade_dir = 0.0
	if input_buf.move_vec.length_squared() > 0.09:
		var rel := CombatMath.angle_diff(facing, input_buf.move_vec.angle())
		if rel < -0.55 and rel > -2.35:
			fade_dir = -1.0 # Left lateral fade slash
		elif rel > 0.55 and rel < 2.35:
			fade_dir = 1.0 # Right lateral fade slash
	_start_attack(&"fade")
	spirit_regen_timer = maxf(spirit_regen_timer, 2.0)


func _start_dodge(input_buf: InputBuffer) -> void:
	stamina = maxf(0.0, stamina - 20.0)
	var dodge_ang := input_buf.move_vec.angle() if input_buf.move_vec.length_squared() > 0.04 else facing
	facing = dodge_ang
	state = &"dodge"
	state_frame = 0.0
	dodge_evade_notified = false
	current_attack = null
	var iframes_f := GameState.get_effective_roll_iframes()
	iframe_timer = iframes_f / 60.0
	vel = Vector2(cos(dodge_ang), sin(dodge_ang)) * 565.0
	AudioManager.play(&"dodge", 0.08, 0.9)
	if vfx:
		vfx.spawn_dust(world_pos, 6)
		if GameState.selected_style == GameState.HuntingStyle.PHANTOM:
			vfx.add_afterimage(world_pos, facing, Color(1.0, 0.78, 0.32, 0.7))

	# Fireblight extinguishes after 3 rolls!
	if fireblight_timer > 0.0:
		fireblight_rolls += 1
		if fireblight_rolls >= 3:
			fireblight_timer = 0.0
			fireblight_rolls = 0
			if vfx:
				vfx.spawn_dust(world_pos, 12, Color(0.85, 0.92, 0.96, 0.65))
				vfx.add_floating_text(world_pos, "火异常解除!", Color(0.62, 0.92, 1.0), 1.0, true)


func _step_attack(dt: float, dt_frames: float, input_buf: InputBuffer, boss_pos: Vector2) -> void:
	if current_attack == null:
		state = &"idle"
		return

	var prev_f := state_frame
	state_frame += dt_frames

	# Gentle early-windup aim nudge so 1-frame turns never feel rigid
	if state_frame <= 4.0 and current_attack.id != &"fade":
		var desired := _compute_aim_angle(input_buf, boss_pos, true)
		facing = CombatMath.move_angle_toward(facing, desired, 10.0 * dt)

	# Footwork-driven 3-phase attack displacement:
	# 1) Early windup: plant back foot
	# 2) Pre-impact step-in: burst forward + emit boot dust & earth step SFX
	# 3) Impact & follow-through: firm ground-anchor friction!
	var a_start_f := float(current_attack.active_start)
	if current_attack.aerial_peak_z > 1.0:
		# Helm Breaker parabolic vault frames 1..32, crashing slam at frame 32
		if state_frame <= 32.0:
			var air_u := clampf((state_frame - 1.0) / 31.0, 0.0, 1.0)
			z = sin(air_u * PI) * current_attack.aerial_peak_z
			vel = Vector2(cos(facing), sin(facing)) * (current_attack.forward_lunge * (1.15 if state_frame < 24.0 else 0.45))
		else:
			if z > 0.0:
				z = 0.0
				AudioManager.play(&"step_dirt", 0.08, 0.72)
				if vfx:
					vfx.spawn_dust(world_pos, 10)
			vel = vel.move_toward(Vector2.ZERO, 2200.0 * dt)
	elif current_attack.is_foresight:
		# Backstep (0..12) -> plant (12..17) -> counter lunge (17..28) -> anchor
		if state_frame < 12.0:
			vel = vel.move_toward(Vector2.ZERO, 820.0 * dt)
		elif state_frame < 17.0:
			vel = vel.move_toward(Vector2.ZERO, 2400.0 * dt)
		elif state_frame <= 25.0 and not attack_hit_confirmed:
			vel = Vector2(cos(facing), sin(facing)) * (current_attack.forward_lunge * 1.35)
		else:
			vel = vel.move_toward(Vector2.ZERO, 2200.0 * dt)
	elif current_attack.id != &"fade":
		if state_frame < a_start_f - 4.0:
			vel = vel.move_toward(Vector2.ZERO, 1650.0 * dt)
		elif state_frame <= a_start_f + 3.0 and not attack_hit_confirmed:
			var dir := Vector2(cos(facing), sin(facing))
			vel = dir * (current_attack.forward_lunge * 1.48)
			if not step_in_dust_emitted and absf(current_attack.forward_lunge) >= 120.0:
				step_in_dust_emitted = true
				AudioManager.play(&"step_dirt", 0.12, 0.45)
				if vfx:
					vfx.spawn_dust(world_pos, 4, Color(0.80, 0.70, 0.50, 0.40))
		else:
			vel = vel.move_toward(Vector2.ZERO, 2200.0 * dt)
	else:
		vel = vel.move_toward(Vector2.ZERO, 1450.0 * dt)

	# Synced audible whoosh right at swing release!
	var sfx_frame := maxf(1.0, float(current_attack.active_start) - 1.0)
	if not swing_sfx_played and state_frame >= sfx_frame and current_attack.reach > 10.0:
		swing_sfx_played = true
		if current_attack.id in [&"roundslash", &"valorSpirit3", &"adeptFinisher", &"artJunctureCounter", &"artSakura", &"helmBreaker", &"iaiSpiritSlash"]:
			AudioManager.play(&"slash_heavy", 0.06, 1.05)
		elif current_attack.minds_eye:
			AudioManager.play(&"slash_spirit", 0.07, 0.95)
		else:
			AudioManager.play(&"slash_light", 0.08, 0.90)

	# Non-countered Iai Spirit Slash spends 1 spirit level on release if > 0
	if current_attack.is_iai_counter and not iai_counter_success and state_frame >= float(current_attack.active_end) and prev_f < float(current_attack.active_end):
		if spirit_level > 0:
			spirit_level = maxi(0, spirit_level - 1)
			spirit_level_timer = 75.0 if spirit_level > 0 else 0.0

	# Auto-chain (e.g. Spirit Thrust hitting Boss -> Helm Breaker!)
	if current_attack.auto_chain_on_hit != &"" and attack_hit_confirmed and state_frame >= float(current_attack.active_start + 5):
		var next_auto: StringName = current_attack.auto_chain_on_hit
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		_start_attack(next_auto)
		return

	# Sakura multi-burst visual petals during active window
	if current_attack.id == &"artSakura" and vfx and int(state_frame) in [7, 13, 20, 25, 29] and int(prev_f) < int(state_frame):
		vfx.spawn_sakura_petals(world_pos + Vector2(cos(facing), sin(facing)) * 55.0, 10, 32.0)

	# Continuous Active-Window Hit Sweeping (each hit_idx fires at most once when confirmed!)
	if current_attack.hit_frames.size() > 0:
		for idx in range(current_attack.hit_frames.size()):
			var hf: int = current_attack.hit_frames[idx]
			if not hit_triggered_indices.has(idx) and state_frame >= float(hf) and state_frame <= float(hf + 3):
				attack_hit_requested.emit(current_attack, idx)
	else:
		if not hit_triggered_indices.has(0) and state_frame >= float(current_attack.active_start) and state_frame <= float(current_attack.active_end):
			attack_hit_requested.emit(current_attack, 0)

	# Dodge Cancel Window (earlier if attack already connected!)
	if state_frame >= float(current_attack.dodge_cancel_frame) or (attack_hit_confirmed and state_frame >= float(current_attack.active_end)):
		if input_buf.consume(&"dodge") and stamina >= 18.0:
			z = 0.0
			_start_dodge(input_buf)
			return

	# Data-Driven Combo Derivation Resolution!
	if _try_branch_from_attack(input_buf, boss_pos):
		return

	# Attack End
	if state_frame >= float(current_attack.total_frames):
		z = 0.0
		if current_attack.auto_sheathe:
			sheathed = true
			AudioManager.play(&"sheathe")
		current_attack = null
		state = &"idle"
		state_frame = 0.0


func _try_branch_from_attack(input_buf: InputBuffer, boss_pos: Vector2) -> bool:
	var br: Dictionary = LongbladeDB.resolve_branch(self, input_buf)
	if br.is_empty():
		return false
	var tgt_state: StringName = br.get("target_state", &"attack")
	var tgt: StringName = br.get("target", &"")
	if tgt_state == &"special_sheathe":
		z = 0.0
		current_attack = null
		state = &"special_sheathe"
		state_frame = 0.0
		vel *= 0.25
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		AudioManager.play(&"sheathe", 0.04, 0.72)
		if vfx:
			vfx.add_floating_text(world_pos, "特殊纳刀", Color(0.68, 0.90, 1.0), 0.92, true, 76.0)
		return true
	if tgt == &"fade":
		_start_fade_slash(input_buf, boss_pos)
		return true
	if tgt != &"":
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		_start_attack(tgt)
		return true
	return false


func _step_dodge(dt: float, dt_frames: float, input_buf: InputBuffer, boss_pos: Vector2) -> void:
	state_frame += dt_frames
	if state_frame < 12.0:
		vel = vel.move_toward(Vector2.ZERO, 260.0 * dt)
	else:
		vel = vel.move_toward(Vector2.ZERO, 2100.0 * dt)
	if state_frame >= 14.0:
		if input_buf.consume(&"attack"):
			sheathed = false
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			_start_attack(&"rising")
			return
		if input_buf.consume(&"spirit"):
			sheathed = false
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			if GameState.selected_style == GameState.HuntingStyle.BREAKER and valor_active:
				_start_attack(&"valorSpirit1")
			else:
				_start_attack(&"spirit1" if spirit_gauge >= 14.0 else &"overhead")
			return
	if state_frame >= 22.0:
		state = &"idle"
		state_frame = 0.0


func _step_special_sheathe(dt: float, dt_frames: float, input_buf: InputBuffer, boss_pos: Vector2) -> void:
	state_frame += dt_frames * GameState.get_sheathe_speed_mult()
	vel = vel.move_toward(Vector2.ZERO, 1600.0 * dt)
	facing = CombatMath.move_angle_toward(facing, _compute_aim_angle(input_buf, boss_pos, true), 5.5 * dt)

	if input_buf.consume(&"spirit"):
		sheathed = false
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		_start_attack(&"iaiSpiritSlash")
		return
	if input_buf.consume(&"attack"):
		sheathed = false
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		_start_attack(&"iaiSlash")
		return
	if state_frame >= 8.0 and stamina >= 18.0 and input_buf.consume(&"dodge"):
		_start_dodge(input_buf)
		return

	if state_frame >= SPECIAL_SHEATHE_MAX_FRAMES:
		sheathed = true
		state = &"idle"
		state_frame = 0.0


func _step_valor_sheathe(dt: float, dt_frames: float, input_buf: InputBuffer, boss_pos: Vector2) -> void:
	state_frame += dt_frames * GameState.get_sheathe_speed_mult()
	vel = vel.move_toward(Vector2.ZERO, 1400.0 * dt)
	stamina = maxf(0.0, stamina - 18.0 * dt)

	# Allow slight facing adjustment while holding stance
	facing = CombatMath.move_angle_toward(facing, _compute_aim_angle(input_buf, boss_pos, true), 5.0 * dt)

	# Cancel out into Valor Cancel Attacks (fast Y-gauge fill!)
	if input_buf.consume(&"spirit"):
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		_start_attack(&"valorCancelSpirit")
		return
	if input_buf.consume(&"attack"):
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		_start_attack(&"valorCancelOverhead")
		return
	if input_buf.consume(&"fade_slash"):
		_start_fade_slash(input_buf, boss_pos)
		return

	if not input_buf.holding_valor_sheathe or stamina <= 2.0 or state_frame >= 115.0:
		sheathed = true
		state = &"idle"
		state_frame = 0.0


func _step_valor_evade(dt: float, dt_frames: float, input_buf: InputBuffer, boss_pos: Vector2) -> void:
	state_frame += dt_frames
	vel = vel.move_toward(Vector2.ZERO, 980.0 * dt)
	if vfx and int(state_frame) in [3, 8, 13] and int(state_frame - dt_frames) < int(state_frame):
		vfx.add_afterimage(world_pos, facing, LongbladeDB.VALOR_BLUE_COLOR)

	# Immediate Counter-Slash out of Valor Evade!
	if state_frame >= 10.0:
		if input_buf.consume(&"spirit"):
			sheathed = false
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			_start_attack(&"valorSpirit1" if valor_active else &"valorCancelSpirit")
			return
		if input_buf.consume(&"attack"):
			sheathed = false
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			_start_attack(&"valorCancelOverhead")
			return

	if state_frame >= 22.0:
		state = &"idle"
		state_frame = 0.0


func _step_adept_run(dt: float, dt_frames: float, input_buf: InputBuffer, boss_pos: Vector2) -> void:
	state_frame += dt_frames
	adept_run_timer -= dt
	var steer := input_buf.move_vec
	if steer.length_squared() > 0.04:
		facing = CombatMath.move_angle_toward(facing, steer.angle(), 11.0 * dt)
	else:
		facing = CombatMath.move_angle_toward(facing, (boss_pos - world_pos).angle(), 7.0 * dt)
	vel = Vector2(cos(facing), sin(facing)) * ADEPT_RUN_SPEED

	if vfx and int(state_frame) % 5 == 0 and int(state_frame - dt_frames) < int(state_frame):
		vfx.add_afterimage(world_pos, facing, Color(1.0, 0.72, 0.25))

	if input_buf.consume(&"attack") or input_buf.consume(&"spirit"):
		sheathed = false
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		_start_attack(&"adeptSlash1")
		return

	if adept_run_timer <= 0.0:
		state = &"idle"
		state_frame = 0.0


func _try_trigger_hunter_arts(input_buf: InputBuffer, boss_pos: Vector2) -> void:
	if state in [&"hurt", &"carve", &"potion", &"whetstone"]:
		return
	var slots := GameState.get_style_art_slots()
	for slot_idx in range(slots):
		var act_name: StringName = &"art_1" if slot_idx == 0 else &"art_2"
		if not input_buf.peek(act_name):
			continue
		if slot_idx >= GameState.selected_arts.size():
			continue
		var art_id: StringName = GameState.selected_arts[slot_idx]
		var info: Dictionary = LongbladeDB.HUNTER_ARTS.get(art_id, {})
		if info.is_empty():
			continue
		var cost := float(info["cost"])
		if art_charges[slot_idx] < cost:
			continue
		input_buf.consume(act_name)
		art_charges[slot_idx] = 0.0
		GameState.stats["arts_used"] = int(GameState.stats.get("arts_used", 0)) + 1
		AudioManager.play(&"art_activate")
		HitstopManager.rumble(0.4, 0.7, 0.16)
		sheathed = false
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		if vfx:
			vfx.spawn_ring(world_pos, 72.0, info["accent"], 0.38, 22.0)
			vfx.add_floating_text(world_pos, str(info["name"]), info["accent"], 1.18, true)

		if art_id == &"readiness":
			sharpness = minf(100.0, sharpness + 25.0)
			_start_attack(&"artReadiness")
		elif art_id == &"juncture":
			_start_attack(&"artJunctureStance")
		elif art_id == &"sakura":
			_start_attack(&"artSakura")
		return


func gain_resources_on_hit(data: AttackFrameData, did_level_spirit: bool = false) -> void:
	var focus_mult := GameState.get_focus_gauge_mult()
	if data.spirit_delta > 0.0:
		spirit_gauge = minf(100.0, spirit_gauge + data.spirit_delta * focus_mult)

	# Sharpness wear (halved with Razor Sharp skill!)
	sharpness = maxf(0.0, sharpness - data.sharpness_cost * GameState.get_sharpness_cost_mult())

	# Valor Y-Gauge charge
	if GameState.selected_style == GameState.HuntingStyle.BREAKER and data.valor_gain > 0.0:
		var was_active := valor_active
		valor_gauge = minf(100.0, valor_gauge + data.valor_gain * focus_mult)
		if not was_active and valor_gauge >= 100.0:
			valor_active = true
			AudioManager.play(&"valor_activate")
			HitstopManager.trigger_flash(LongbladeDB.VALOR_BLUE_COLOR, 0.28)
			HitstopManager.rumble(0.5, 0.85, 0.22)
			if vfx:
				vfx.spawn_ring(world_pos, 96.0, LongbladeDB.VALOR_BLUE_COLOR, 0.48, 26.0)
				vfx.add_floating_text(world_pos, "破势爆发 · 苍焰觉醒!", LongbladeDB.VALOR_BLUE_COLOR, 1.25, true)

	# Hunter Art Gauge Charge
	var slots := GameState.get_style_art_slots()
	for i in range(slots):
		if i < GameState.selected_arts.size():
			var art_id: StringName = GameState.selected_arts[i]
			var cost := float(LongbladeDB.HUNTER_ARTS[art_id]["cost"])
			art_charges[i] = minf(cost, art_charges[i] + data.art_gain * focus_mult)

	# Spirit Blade Level Up (Roundslash / Adept Finisher / Sakura Slash)
	if did_level_spirit and data.levels_spirit:
		if spirit_level < 3:
			spirit_level += 1
		spirit_level_timer = 75.0
		var col: Color = LongbladeDB.SPIRIT_LEVELS[spirit_level]["color"]
		var lbl: String = str(LongbladeDB.SPIRIT_LEVELS[spirit_level]["label"])
		AudioManager.play(&"spirit_up")
		HitstopManager.rumble(0.35, 0.6, 0.14)
		if vfx:
			vfx.spawn_ring(world_pos, 78.0, col, 0.42, 26.0)
			vfx.add_floating_text(world_pos, "炼气升阶 · %s!" % lbl, col, 1.15, true)


func trigger_bounce(hit_pos: Vector2) -> void:
	AudioManager.play(&"hit_bounce")
	HitstopManager.trigger_hitstop(6.0)
	HitstopManager.rumble(0.6, 0.35, 0.14)
	state = &"bounce"
	state_frame = 0.0
	current_attack = null
	vel = -Vector2(cos(facing), sin(facing)) * 180.0
	if vfx:
		vfx.spawn_hit_sparks(hit_pos, Color(1.0, 0.96, 0.78), 14, 310.0, 34.0)
		vfx.add_floating_text(hit_pos, "弹刀!", Color(0.95, 0.72, 0.38), 1.1, true)


func receive_boss_attack(
	raw_damage: float,
	attack_origin: Vector2,
	is_roar: bool = false,
	applies_fire: bool = false
) -> StringName:
	# 1. Critical Juncture Secret Technique Counter!
	if is_in_juncture_counter():
		facing = (attack_origin - world_pos).angle()
		AudioManager.play(&"valor_gp", 0.03, 1.15)
		HitstopManager.trigger_hitstop(11.0)
		HitstopManager.trigger_slowmo(0.28, 0.25)
		HitstopManager.trigger_flash(Color(1.0, 0.88, 0.42), 0.38)
		HitstopManager.rumble(0.75, 1.0, 0.28)
		if vfx:
			vfx.spawn_ring(world_pos, 118.0, Color(1.0, 0.86, 0.42), 0.45, 28.0)
			vfx.spawn_hit_sparks(world_pos, Color(1.0, 0.92, 0.55), 24, 380.0, 36.0)
			vfx.add_floating_text(world_pos, "明镜止水 · 绝反!", Color(1.0, 0.88, 0.42), 1.32, true)
		_start_attack(&"artJunctureCounter")
		juncture_counter_triggered.emit(attack_origin)
		camera_kick_requested.emit((attack_origin - world_pos).normalized(), 16.0)
		return &"juncture"

	# 1.5 Iai Spirit Slash Special Counter! (Frames 1..12)
	if is_in_iai_counter():
		iai_counter_success = true
		facing = (attack_origin - world_pos).angle()
		if spirit_level < 3:
			spirit_level += 1
		spirit_level_timer = 90.0
		iframe_timer = maxf(iframe_timer, 0.55)
		AudioManager.play(&"iai_counter", 0.04, 1.15)
		HitstopManager.trigger_hitstop(9.0)
		HitstopManager.trigger_slowmo(0.25, 0.25)
		HitstopManager.trigger_flash(Color(0.38, 0.88, 1.0), 0.36)
		HitstopManager.rumble(0.75, 0.95, 0.24)
		var lbl: String = str(LongbladeDB.SPIRIT_LEVELS[spirit_level]["label"])
		if vfx:
			vfx.spawn_ring(world_pos, 114.0, Color(0.38, 0.88, 1.0), 0.42, 30.0)
			vfx.spawn_hit_sparks(world_pos + Vector2(cos(facing), sin(facing)) * 28.0, Color(0.60, 0.95, 1.0), 22, 380.0, 36.0)
			vfx.add_floating_text(world_pos, "居合绝反 · %s!" % lbl, Color(0.42, 0.92, 1.0), 1.32, true)
		delayed_burst_requested.emit(attack_origin, &"head", 3, 22.0, Color(0.38, 0.88, 1.0))
		juncture_counter_triggered.emit(attack_origin)
		camera_kick_requested.emit((attack_origin - world_pos).normalized(), 15.0)
		return &"iai_counter"

	# 1.75 Foresight Slash Evasion Success! (Frames 2..26)
	if is_in_foresight_evade():
		foresight_counter_success = true
		spirit_gauge = 100.0
		stamina = minf(MAX_STAMINA, stamina + 20.0)
		iframe_timer = maxf(iframe_timer, 0.45)
		AudioManager.play(&"foresight_ping", 0.04, 1.12)
		HitstopManager.trigger_hitstop(5.0)
		HitstopManager.trigger_flash(Color(0.45, 0.90, 1.0), 0.24)
		HitstopManager.rumble(0.45, 0.65, 0.16)
		if vfx:
			vfx.spawn_ring(world_pos, 92.0, Color(0.45, 0.90, 1.0), 0.38, 24.0)
			vfx.add_afterimage(world_pos, facing, Color(0.45, 0.90, 1.0))
			vfx.add_floating_text(world_pos, "看破成功! 满气→右键大回旋", Color(0.48, 0.94, 1.0), 1.24, true)
		adept_evade_triggered.emit(attack_origin)
		return &"foresight"

	# 2. Breaker Style 13F Valor Guard Point (GP) Parry!
	if is_in_valor_gp():
		facing = (attack_origin - world_pos).angle()
		GameState.stats["gp_count"] = int(GameState.stats.get("gp_count", 0)) + 1
		SteamBridge.unlock_achievement("ACH_FIRST_GP")
		AudioManager.play(&"valor_gp", 0.04, 1.18)
		HitstopManager.trigger_hitstop(10.0)
		HitstopManager.trigger_slowmo(0.24, 0.28)
		HitstopManager.trigger_flash(Color(0.32, 0.78, 1.0), 0.36)
		HitstopManager.rumble(0.7, 0.95, 0.24)
		if vfx:
			vfx.spawn_ring(world_pos, 110.0, Color(0.38, 0.86, 1.0), 0.42, 30.0)
			vfx.spawn_hit_sparks(world_pos + Vector2(cos(facing), sin(facing)) * 28.0, Color(0.62, 0.94, 1.0), 26, 400.0, 36.0, (attack_origin - world_pos))
			vfx.add_floating_text(world_pos, "刚刃 GP 弹反!", Color(0.45, 0.90, 1.0), 1.30, true)
		_start_attack(&"valorGpCounter")
		valor_gp_triggered.emit(attack_origin)
		camera_kick_requested.emit((attack_origin - world_pos).normalized(), 14.0)
		return &"gp"

	# 3. Phantom Style Just-Evade!
	if is_in_adept_window():
		GameState.stats["adept_count"] = int(GameState.stats.get("adept_count", 0)) + 1
		AudioManager.play(&"adept_evade", 0.04, 1.1)
		HitstopManager.trigger_hitstop(5.0)
		HitstopManager.trigger_slowmo(0.32, 0.35)
		HitstopManager.trigger_flash(Color(1.0, 0.78, 0.30), 0.24)
		HitstopManager.rumble(0.45, 0.65, 0.16)
		state = &"adept_run"
		state_frame = 0.0
		adept_run_timer = 1.05
		iframe_timer = 0.55
		stamina = minf(MAX_STAMINA, stamina + 30.0)
		if vfx:
			vfx.spawn_ring(world_pos, 86.0, Color(1.0, 0.78, 0.32), 0.38, 22.0)
			vfx.add_afterimage(world_pos, facing, Color(1.0, 0.80, 0.36))
			vfx.add_floating_text(world_pos, "影步 · 见切!", Color(1.0, 0.84, 0.36), 1.24, true)
		adept_evade_triggered.emit(attack_origin)
		return &"adept"

	# 4. Standard Invulnerability Frames
	if is_invulnerable():
		if state == &"dodge" and not dodge_evade_notified:
			dodge_evade_notified = true
			stamina = minf(MAX_STAMINA, stamina + 8.0)
			AudioManager.play(&"dodge", 0.12, 0.72)
			if vfx:
				vfx.spawn_ring(world_pos, 46.0, Color(0.75, 0.94, 1.0, 0.75), 0.24, 18.0)
				vfx.add_floating_text(world_pos, "闪避!", Color(0.78, 0.96, 1.0), 0.92, true, 56.0)
		return &"evaded"

	# 5. Breaker Style Frontal 210° Valor Sheathe Deflect!
	if can_valor_sheathe_deflect(attack_origin):
		GameState.stats["valor_sheathe_count"] = int(GameState.stats.get("valor_sheathe_count", 0)) + 1
		var chip := raw_damage * 0.18
		hp = maxf(1.0, hp - chip)
		# Red HP stays high so chip damage is recoverable!
		stamina = maxf(0.0, stamina - 26.0)
		valor_gauge = minf(100.0, valor_gauge + 16.0 * GameState.get_focus_gauge_mult())
		if valor_gauge >= 100.0 and not valor_active:
			valor_active = true
			AudioManager.play(&"valor_activate")
		state = &"valor_evade"
		state_frame = 0.0
		iframe_timer = 0.35
		var back_dir := (world_pos - attack_origin).normalized()
		if back_dir.length_squared() < 0.01:
			back_dir = -Vector2(cos(facing), sin(facing))
		vel = back_dir * 380.0
		AudioManager.play(&"valor_sheathe", 0.05, 1.05)
		HitstopManager.trigger_hitstop(4.0)
		HitstopManager.rumble(0.4, 0.55, 0.14)
		if vfx:
			vfx.spawn_ring(world_pos, 72.0, LongbladeDB.VALOR_BLUE_COLOR, 0.34, 24.0)
			vfx.add_floating_text(world_pos, "破势受流!", LongbladeDB.VALOR_BLUE_COLOR, 1.14, true)
		valor_sheathe_deflected.emit(attack_origin)
		return &"valor_sheathe"

	# 6. Direct Hit Taken
	var dmg_scale := float(GameState.tuning.get("boss_damage_scale", 1.0))
	var final_dmg := raw_damage * dmg_scale
	if is_roar:
		# Roar causes ear-cover flinch without HP loss
		state = &"hurt"
		state_frame = 8.0
		current_attack = null
		vel = (world_pos - attack_origin).normalized() * 110.0
		HitstopManager.rumble(0.4, 0.5, 0.18)
		if vfx:
			vfx.add_floating_text(world_pos, "咆哮震慑!", Color(1.0, 0.85, 0.52), 1.0, true)
		return &"roar_flinch"

	hp = maxf(0.0, hp - final_dmg)
	red_hp = minf(MAX_HP, hp + final_dmg * 0.48)
	hurt_flash_timer = 0.32
	hit_invuln_timer = 0.72
	last_hit_origin = attack_origin
	current_attack = null
	state = &"hurt"
	state_frame = 0.0
	var knock_dir := (world_pos - attack_origin).normalized()
	if knock_dir.length_squared() < 0.01:
		knock_dir = Vector2(-1, 0)
	vel = knock_dir * 380.0

	if applies_fire:
		fireblight_timer = 11.0
		fireblight_rolls = 0
		if vfx:
			vfx.add_floating_text(world_pos, "火异常! 翻滚×3解除", Color(1.0, 0.45, 0.16), 1.05, true)

	AudioManager.play(&"hunter_hurt", 0.06, 1.05)
	HitstopManager.trigger_hitstop(4.5)
	HitstopManager.trigger_flash(Color(0.88, 0.16, 0.10), 0.28)
	HitstopManager.rumble(0.65, 0.9, 0.24)
	camera_kick_requested.emit(knock_dir, 14.0)
	if vfx:
		vfx.spawn_impact_star(world_pos, 38.0, Color(1.0, 0.36, 0.22), 0.9, 0.12)
		vfx.spawn_dust(world_pos, 8, Color(0.84, 0.72, 0.52, 0.50))
		vfx.spawn_hit_sparks(world_pos, Color(1.0, 0.34, 0.22), 14, 260.0, 34.0, knock_dir)
		vfx.add_floating_text(world_pos, "-%d" % int(roundf(final_dmg)), Color(1.0, 0.36, 0.28), 1.15, false)

	if hp <= 0.0:
		hunter_carted.emit()
		return &"carted"
	return &"hit"
