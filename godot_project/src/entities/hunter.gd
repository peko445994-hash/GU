class_name Hunter
extends Node2D

## Complete MHXX-Inspired 2.5D Longblade ("苍铁长太刀") Hunter Entity.
## Implements all 3 Hunting Styles (Breaker / Phantom / Classic), 22 60fps attacks,
## 9-frame Input Buffer, directional Fade Slash, Valor Sheathe 210° deflect + counter,
## 13F Valor GP Parry, Adept J-Evade + run-in finisher, 3 Secret Techniques,
## Fireblight (3 rolls cures), Sharpness/Whetstone, Potions, Tail Carving, & Armor Skills.

signal attack_hit_requested(attack: AttackFrameData, hit_idx: int)
signal valor_gp_triggered(boss_pos: Vector2)
signal adept_evade_triggered(boss_pos: Vector2)
signal valor_sheathe_deflected(boss_pos: Vector2)
signal juncture_counter_triggered(boss_pos: Vector2)
signal hunter_carted
signal camera_kick_requested(dir: Vector2, strength: float)
signal tail_carved

const BASE_RAW: float = 210.0
const MAX_HP: float = 150.0
const MAX_STAMINA: float = 150.0
const HURT_RADIUS: float = 22.0
const WALK_SPEED: float = 205.0
const DRAWN_SPEED: float = 152.0
const SPRINT_SPEED: float = 315.0
const ADEPT_RUN_SPEED: float = 395.0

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

# External references injected by ArenaGlade
var vfx: VFXManager = null
var visual: HunterVisual = null


func _ready() -> void:
	visual = HunterVisual.new()
	visual.name = "HunterVisual"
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
	valor_gauge = 0.0
	valor_active = false
	art_charges = [0.0, 0.0]
	state = &"idle"
	state_frame = 0.0
	sheathed = true
	current_attack = null
	active_hit_index = -1
	hit_triggered_indices.clear()
	iframe_timer = 0.0
	hit_invuln_timer = 0.0
	hurt_flash_timer = 0.0
	fireblight_timer = 0.0
	fireblight_rolls = 0
	fireblight_tick = 0.0
	bounce_timer = 0.0
	adept_run_timer = 0.0
	spirit_regen_timer = 0.0
	_sync_iso_position()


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
	_sync_iso_position()


func _sync_iso_position() -> void:
	position = CombatMath.to_iso(world_pos, z)
	# Hysteresis on visual_side prevents north/south flip jitter!
	var c := cos(facing)
	if c > 0.22:
		visual_side = 1.0
	elif c < -0.22:
		visual_side = -1.0


func get_active_attack_name() -> String:
	if current_attack != null:
		return current_attack.display_name
	match state:
		&"valor_sheathe":
			return "蓄势纳刀 (210° 受流)"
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
	return "待机"


func is_in_valor_gp() -> bool:
	if state != &"attack" or current_attack == null:
		return false
	if current_attack.id != &"valorSpirit1":
		return false
	var gp_end: float = float(GameState.tuning.get("valor_gp_frames", 13.0))
	return state_frame >= float(current_attack.gp_start) and state_frame <= gp_end


func is_in_juncture_counter() -> bool:
	if state != &"attack" or current_attack == null:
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
		&"valor_evade":
			_step_valor_evade(dt, dt_frames, input_buf, boss_pos)
		&"adept_run":
			_step_adept_run(dt, dt_frames, input_buf, boss_pos)
		&"sheathe_anim":
			state_frame += dt_frames * GameState.get_sheathe_speed_mult()
			vel = vel.move_toward(Vector2.ZERO, 950.0 * dt)
			if state_frame >= 18.0:
				sheathed = true
				state = &"idle"
				state_frame = 0.0
		&"potion":
			state_frame += dt_frames
			vel = vel.move_toward(Vector2.ZERO, 900.0 * dt)
			if state_frame >= 32.0 and state_frame - dt_frames < 32.0:
				hp = minf(MAX_HP, hp + 65.0)
				red_hp = maxf(red_hp, hp)
				AudioManager.play(&"potion")
				if vfx:
					vfx.spawn_ring(world_pos, 46.0, Color(0.42, 0.95, 0.50, 0.85), 0.35, 16.0)
					vfx.add_floating_text(world_pos, "+65 HP", Color(0.45, 0.98, 0.55), 1.0, true)
			if state_frame >= 56.0:
				state = &"idle"
				state_frame = 0.0
		&"whetstone":
			state_frame += dt_frames
			vel = vel.move_toward(Vector2.ZERO, 900.0 * dt)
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
			state_frame += dt_frames
			vel = vel.move_toward(Vector2.ZERO, 760.0 * dt)
			if state_frame >= 32.0:
				state = &"idle"
				state_frame = 0.0
				hit_invuln_timer = maxf(hit_invuln_timer, 0.45)

	# Integrate World Position & Clamp to Circular Pine Glade Clearing
	world_pos += vel * dt
	var max_r := arena_radius - 36.0
	if world_pos.length() > max_r:
		world_pos = world_pos.normalized() * max_r

	if vel.length() > 25.0 and state in [&"idle", &"move", &"adept_run"]:
		walk_cycle += dt * (11.5 if state == &"adept_run" else 8.2)
	else:
		walk_cycle = lerpf(walk_cycle, 0.0, minf(1.0, dt * 8.0))

	_sync_iso_position()
	if visual:
		visual.sync_from_hunter(self, dt)


func _compute_aim_angle(input_buf: InputBuffer, boss_pos: Vector2, allow_soft_assist: bool = true) -> float:
	var desired := facing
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

	# Subtle soft aim assist toward boss if player is already aiming roughly toward it
	if allow_soft_assist and bool(GameState.tuning.get("soft_aim_assist", true)):
		var to_boss := boss_pos - world_pos
		if to_boss.length() < 220.0:
			var diff := CombatMath.angle_diff(desired, to_boss.angle())
			if absf(diff) < deg_to_rad(24.0):
				desired = CombatMath.normalize_angle(desired + diff * 0.45)
	return desired


func _step_locomotion(dt: float, input_buf: InputBuffer, boss_pos: Vector2, can_carve_tail: bool) -> void:
	# Stamina regeneration
	var sprinting := sheathed and input_buf.holding_sprint and input_buf.move_vec.length() > 0.15 and stamina > 4.0
	if sprinting:
		stamina = maxf(0.0, stamina - 26.0 * dt)
	else:
		stamina = minf(MAX_STAMINA, stamina + 38.0 * dt)

	# Movement velocity
	var spd := SPRINT_SPEED if sprinting else (WALK_SPEED if sheathed else DRAWN_SPEED)
	if input_buf.move_vec.length_squared() > 0.02:
		var target_vel := input_buf.move_vec.normalized() * spd
		vel = vel.move_toward(target_vel, 1800.0 * dt)
		facing = CombatMath.move_angle_toward(facing, input_buf.move_vec.angle(), 14.0 * dt)
		state = &"move"
	else:
		vel = vel.move_toward(Vector2.ZERO, 1600.0 * dt)
		state = &"idle"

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
			vel = Vector2.ZERO
			return

	if input_buf.consume(&"use_whetstone"):
		if sharpness < 98.0:
			sheathed = true
			state = &"whetstone"
			state_frame = 0.0
			vel = Vector2.ZERO
			return

	# Valor Sheathe Stance (Breaker Style only!)
	if GameState.selected_style == GameState.HuntingStyle.BREAKER and input_buf.holding_valor_sheathe and stamina > 10.0:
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

	# Spirit Attack (RMB / K)
	if input_buf.consume(&"spirit"):
		sheathed = false
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		if GameState.selected_style == GameState.HuntingStyle.BREAKER and valor_active:
			_start_attack(&"valorSpirit1")
		elif spirit_gauge >= 14.0:
			_start_attack(&"spirit1")
		else:
			_start_attack(&"overhead")
		return

	# Primary Attack (LMB / J)
	if input_buf.consume(&"attack"):
		sheathed = false
		facing = _compute_aim_angle(input_buf, boss_pos, true)
		_start_attack(&"overhead")
		return


func _start_attack(attack_id: StringName) -> void:
	var data := LongbladeDB.get_attack(attack_id)
	if data == null:
		return
	current_attack = data
	state = &"attack"
	state_frame = 0.0
	active_hit_index = -1
	hit_triggered_indices.clear()
	last_swing_progress = 0.0

	# Spend spirit cost immediately if negative spirit_delta
	if data.spirit_delta < 0.0:
		spirit_gauge = maxf(0.0, spirit_gauge + data.spirit_delta)

	# Audible swing whoosh
	if data.id in [&"roundslash", &"valorSpirit3", &"adeptFinisher", &"artJunctureCounter", &"artSakura"]:
		AudioManager.play(&"slash_heavy", 0.06, 1.05)
	elif data.minds_eye:
		AudioManager.play(&"slash_spirit", 0.07, 0.95)
	else:
		AudioManager.play(&"slash_light", 0.08, 0.90)

	# Initial lunge impulse
	var dir := Vector2(cos(facing), sin(facing))
	if data.id == &"fade":
		var move_ang := facing + PI
		if fade_dir < -0.5:
			move_ang = facing - PI * 0.5
		elif fade_dir > 0.5:
			move_ang = facing + PI * 0.5
		vel = Vector2(cos(move_ang), sin(move_ang)) * absf(data.forward_lunge)
	else:
		vel = dir * data.forward_lunge

	# Visual slash ribbon preview on swing start for snappy feedback
	if vfx and data.reach > 10.0 and data.hit_frames.is_empty():
		_spawn_attack_arc_vfx(data)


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
	current_attack = null
	var iframes_f := GameState.get_effective_roll_iframes()
	iframe_timer = iframes_f / 60.0
	vel = Vector2(cos(dodge_ang), sin(dodge_ang)) * 410.0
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
	vel = vel.move_toward(Vector2.ZERO, 1250.0 * dt)

	# Sakura multi-burst visual petals during active window
	if current_attack.id == &"artSakura" and vfx and int(state_frame) in [7, 13, 20, 25, 29] and int(prev_f) < int(state_frame):
		vfx.spawn_sakura_petals(world_pos + Vector2(cos(facing), sin(facing)) * 55.0, 10, 32.0)

	# Emit active hit windows
	if current_attack.hit_frames.size() > 0:
		for idx in range(current_attack.hit_frames.size()):
			var hf: int = current_attack.hit_frames[idx]
			if not hit_triggered_indices.has(idx) and state_frame >= float(hf):
				hit_triggered_indices[idx] = true
				_spawn_attack_arc_vfx(current_attack)
				attack_hit_requested.emit(current_attack, idx)
	else:
		if not hit_triggered_indices.has(0) and state_frame >= float(current_attack.active_start) and state_frame <= float(current_attack.active_end):
			hit_triggered_indices[0] = true
			attack_hit_requested.emit(current_attack, 0)

	# Valor Sheathe Cancel out of almost any attack (classic Breaker style feel!)
	if GameState.selected_style == GameState.HuntingStyle.BREAKER and state_frame >= float(current_attack.combo_cancel_frame) - 2.0:
		if input_buf.holding_valor_sheathe and stamina > 10.0 and current_attack.id not in [&"artReadiness", &"artJunctureStance"]:
			current_attack = null
			state = &"valor_sheathe"
			state_frame = 0.0
			vel = Vector2.ZERO
			AudioManager.play(&"sheathe", 0.04, 0.72)
			return

	# Dodge Cancel Window
	if state_frame >= float(current_attack.dodge_cancel_frame):
		if input_buf.consume(&"dodge") and stamina >= 18.0:
			_start_dodge(input_buf)
			return

	# Combo Cancel Window
	if state_frame >= float(current_attack.combo_cancel_frame):
		var next_id := _resolve_next_combo(input_buf, boss_pos)
		if next_id != &"":
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			_start_attack(next_id)
			return

	# Attack End
	if state_frame >= float(current_attack.total_frames):
		if current_attack.auto_sheathe:
			sheathed = true
			AudioManager.play(&"sheathe")
		current_attack = null
		state = &"idle"
		state_frame = 0.0


func _resolve_next_combo(input_buf: InputBuffer, boss_pos: Vector2) -> StringName:
	if current_attack == null:
		return &""
	var cur := current_attack.id
	var is_valor_on := GameState.selected_style == GameState.HuntingStyle.BREAKER and valor_active

	if input_buf.consume(&"fade_slash"):
		_start_fade_slash(input_buf, boss_pos)
		return &""

	if input_buf.consume(&"spirit"):
		if is_valor_on:
			match cur:
				&"valorSpirit1", &"valorGpCounter":
					return &"valorSpirit2"
				&"valorSpirit2":
					return &"valorSpirit3"
				&"valorSpirit3":
					return &"valorSpirit1"
				&"fade":
					return &"spiritStep"
				&"spiritStep":
					return &"valorSpirit2"
				_:
					return &"valorSpirit1"
		else:
			match cur:
				&"fade":
					return &"spiritStep" if spirit_gauge >= 10.0 else &"overhead"
				&"spiritStep":
					return &"spirit2" if spirit_gauge >= 12.0 else &"rising"
				&"spirit1", &"valorCancelSpirit":
					return &"spirit2" if spirit_gauge >= 12.0 else &"rising"
				&"spirit2":
					return &"spirit3" if spirit_gauge >= 14.0 else &"rising"
				&"spirit3":
					return &"roundslash" if spirit_gauge >= 14.0 else &"overhead"
				&"adeptSlash1":
					return &"adeptFinisher"
				_:
					return &"spirit1" if spirit_gauge >= 14.0 else &"overhead"

	if input_buf.consume(&"attack"):
		match cur:
			&"overhead", &"valorCancelOverhead":
				return &"overhead2"
			&"overhead2":
				return &"thrust"
			&"thrust":
				return &"rising"
			&"rising":
				return &"overhead2"
			&"adeptSlash1":
				return &"adeptFinisher"
			&"spirit1":
				return &"thrust"
			&"spirit2":
				return &"rising"
			&"valorSpirit1", &"valorGpCounter":
				return &"valorSpirit2"
			_:
				return &"overhead"
	return &""


func _step_dodge(dt: float, dt_frames: float, input_buf: InputBuffer, boss_pos: Vector2) -> void:
	state_frame += dt_frames
	vel = vel.move_toward(Vector2.ZERO, 920.0 * dt)
	if state_frame >= 18.0:
		if input_buf.consume(&"attack"):
			sheathed = false
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			_start_attack(&"overhead")
			return
		if input_buf.consume(&"spirit"):
			sheathed = false
			facing = _compute_aim_angle(input_buf, boss_pos, true)
			if GameState.selected_style == GameState.HuntingStyle.BREAKER and valor_active:
				_start_attack(&"valorSpirit1")
			else:
				_start_attack(&"spirit1" if spirit_gauge >= 14.0 else &"overhead")
			return
	if state_frame >= 24.0:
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
	current_attack = null
	state = &"hurt"
	state_frame = 0.0
	var knock_dir := (world_pos - attack_origin).normalized()
	if knock_dir.length_squared() < 0.01:
		knock_dir = Vector2(-1, 0)
	vel = knock_dir * 340.0

	if applies_fire:
		fireblight_timer = 11.0
		fireblight_rolls = 0
		if vfx:
			vfx.add_floating_text(world_pos, "火异常! 翻滚×3解除", Color(1.0, 0.45, 0.16), 1.05, true)

	AudioManager.play(&"hunter_hurt", 0.06, 1.05)
	HitstopManager.trigger_hitstop(5.0)
	HitstopManager.trigger_flash(Color(0.88, 0.16, 0.10), 0.28)
	HitstopManager.rumble(0.65, 0.9, 0.24)
	camera_kick_requested.emit(knock_dir, 14.0)
	if vfx:
		vfx.spawn_hit_sparks(world_pos, Color(1.0, 0.34, 0.22), 14, 260.0, 34.0, knock_dir)
		vfx.add_floating_text(world_pos, "-%d" % int(roundf(final_dmg)), Color(1.0, 0.36, 0.28), 1.15, false)

	if hp <= 0.0:
		hunter_carted.emit()
		return &"carted"
	return &"hit"
