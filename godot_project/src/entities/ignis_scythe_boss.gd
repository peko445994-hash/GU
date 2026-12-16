class_name IgnisScytheBoss
extends Node3D

## Ignis Scythe Wyvern ("炽镰龙") — M1 Vertical Slice Flagship Monster (True-3D Skeletal)
## Features 5 independent organic hitzone parts (Head, Throat, Torso, Legs, Tail),
## per-part localized recoil shudder, flinch, leg-trip & tail-sever topple,
## Enraged / Heated Tail / Exhausted (drooling + fireball misfire) / Weakened (<20%) states,
## 6 iconic telegraphed attacks (including true 360° rotating biteSpin blade wave),
## fair pre-impact telegraph lock & parry flash cue, and Sparring Forced-Attack training mode.

signal attack_hit_player(raw_damage: float, origin: Vector2, is_roar: bool, applies_fire: bool)
signal boss_slain
signal part_broken(part_id: StringName)
signal camera_shake_requested(intensity: float, dir: Vector2)

const MAX_HP: float = 4200.0
const BODY_RADIUS: float = 52.0

# Spatial state
var world_pos: Vector2 = Vector2(210.0, -25.0)
var z: float = 0.0
var vel: Vector2 = Vector2.ZERO
var facing: float = PI
var visual_side: float = -1.0

# Core Vitals & Ecology States
var hp: float = MAX_HP
var enraged: bool = false
var rage_buildup: float = 0.0
var rage_timer: float = 0.0
var boss_stamina: float = 100.0
var exhausted: bool = false
var exhausted_timer: float = 0.0
var tail_heated: bool = false
var tail_heat_timer: float = 0.0

# Part Break / Stagger / Sever State
var head_broken: bool = false
var head_damage: float = 0.0
var leg_stagger: float = 0.0
var tail_cut_damage: float = 0.0
var tail_severed: bool = false
var severed_tail_pos: Vector2 = Vector2.ZERO
var severed_tail_carved: bool = false

# Per-part localized recoil & flash timers (never full-body white washout!)
var part_recoil: Dictionary = {
	&"head": 0.0,
	&"throat": 0.0,
	&"torso": 0.0,
	&"legs": 0.0,
	&"tail": 0.0,
}

# AI State Machine
var state: StringName = &"idle" # idle, stalk, windup, active, recover, flinch, topple, dead
var state_timer: float = 0.0
var current_attack: StringName = &""
var attack_phase: int = 0 # e.g. 0/1 for enraged double tailSlam
var attack_hit_delivered: bool = false
var sweep_center_angle: float = 0.0
var spin_angle: float = 0.0
var slam_target_pos: Vector2 = Vector2.ZERO
var tail_lift_z: float = 0.0
var jaw_open: float = 0.0
var body_tilt: float = 0.0
var walk_cycle: float = 0.0
var decision_cooldown: float = 0.85
var drool_timer: float = 0.0
var _last_hit_token: int = 0
var _prev_walk_sign: float = 0.0

# Directional Impact & Living Hitstop State
var last_hit_dir: Vector2 = Vector2.ZERO
var hit_flash_timer: float = 0.0
var hit_flash_part: StringName = &""
var hit_squash: float = 0.0
var hit_recoil_vec: Vector2 = Vector2.ZERO
var attack_active_elapsed: float = 0.0
var attack_active_duration: float = 0.24
var windup_duration: float = 0.80
var last_hunter_pos: Vector2 = Vector2(-240.0, 40.0)
var strafe_dir: float = 1.0
var strafe_flip_timer: float = 2.4

# Active Projectiles & Ground Fire Pools
var fireballs: Array[Dictionary] = []
var fire_pools: Array[Dictionary] = []

# Injected by ArenaGlade
var vfx: VFXManager3D = null
var visual: BossRig3D = null


func _ready() -> void:
	visual = BossRig3D.new()
	visual.name = "BossRig3D"
	add_child(visual)
	reset_for_hunt()


func reset_for_hunt(spawn_pos: Vector2 = Vector2(210.0, -25.0)) -> void:
	world_pos = spawn_pos
	z = 0.0
	vel = Vector2.ZERO
	facing = PI
	visual_side = -1.0
	hp = MAX_HP
	enraged = false
	rage_buildup = 0.0
	rage_timer = 0.0
	boss_stamina = 100.0
	exhausted = false
	exhausted_timer = 0.0
	tail_heated = false
	tail_heat_timer = 0.0
	head_broken = false
	head_damage = 0.0
	leg_stagger = 0.0
	tail_cut_damage = 0.0
	tail_severed = false
	severed_tail_pos = Vector2.ZERO
	severed_tail_carved = false
	for k in part_recoil.keys():
		part_recoil[k] = 0.0
	state = &"idle"
	state_timer = 0.0
	current_attack = &""
	attack_phase = 0
	attack_hit_delivered = false
	tail_lift_z = 0.0
	jaw_open = 0.0
	body_tilt = 0.0
	decision_cooldown = 1.0
	last_hit_dir = Vector2.ZERO
	hit_flash_timer = 0.0
	hit_flash_part = &""
	hit_squash = 0.0
	hit_recoil_vec = Vector2.ZERO
	attack_active_elapsed = 0.0
	attack_active_duration = 0.24
	windup_duration = 0.80
	last_hunter_pos = Vector2(-240.0, 40.0)
	_prev_walk_sign = 0.0
	fireballs.clear()
	fire_pools.clear()
	_sync_3d_transform()


func _sync_3d_transform() -> void:
	position = CombatMath.to_3d(world_pos, z)
	# GLTF local +Z forward aligned with orthogonal ground facing
	rotation.y = PI * 0.5 - facing
	var c := cos(facing)
	if c > 0.22:
		visual_side = 1.0
	elif c < -0.22:
		visual_side = -1.0


func is_parry_flash_active() -> bool:
	return state == &"windup" and state_timer <= 0.24 and current_attack in [&"tailSlam", &"tailSweep", &"biteSpin", &"lungeBite"]


func is_weakened() -> bool:
	return hp > 0.0 and (hp / MAX_HP) <= 0.20


func get_state_label() -> String:
	if state == &"dead":
		return "讨伐完成"
	if state == &"topple":
		return "倒地挣扎!"
	if state == &"flinch":
		return "受创硬直"
	match current_attack:
		&"tailSlam":
			return "炽镰重砸"
		&"tailSweep":
			return "回旋甩尾"
		&"biteSpin":
			return "衔尾熔旋斩!"
		&"fireball":
			return "熔焰吐息"
		&"lungeBite":
			return "突进撕咬"
		&"roar":
			return "威慑咆哮"
	if exhausted:
		return "疲劳喘息"
	return "巡猎"


func get_hitzone_parts() -> Array[Dictionary]:
	# Returns live world-space circles for all 5 organic body parts!
	var fwd := Vector2(cos(facing), sin(facing))
	var right := Vector2(-fwd.y, fwd.x)
	var tail_reach_mult := 0.72 if tail_severed else 1.0
	var head_pos := world_pos + fwd * 86.0
	var throat_pos := world_pos + fwd * 52.0
	var torso_pos := world_pos
	var legs_pos := world_pos - fwd * 14.0 + right * (visual_side * 12.0)
	var tail_pos := world_pos - fwd * (112.0 * tail_reach_mult)

	return [
		{
			"id": &"head", "name": "头部", "pos": head_pos, "radius": 38.0,
			"hitzone": 70.0 if enraged else 64.0, "weak": true,
		},
		{
			"id": &"throat", "name": "炽喉", "pos": throat_pos, "radius": 32.0,
			"hitzone": 76.0 if enraged else 52.0, "weak": true,
		},
		{
			"id": &"tail", "name": "镰尾", "pos": tail_pos, "radius": 44.0 * tail_reach_mult,
			"hitzone": 68.0 if tail_heated else 46.0, "weak": tail_heated,
		},
		{
			"id": &"legs", "name": "后足", "pos": legs_pos, "radius": 38.0,
			"hitzone": 48.0 if enraged else 46.0, "weak": false,
		},
		{
			"id": &"torso", "name": "背甲", "pos": torso_pos, "radius": 46.0,
			"hitzone": 40.0 if enraged else 36.0, "weak": false,
		},
	]


func can_hunter_carve_tail(hunter_pos: Vector2) -> bool:
	return tail_severed and not severed_tail_carved and hunter_pos.distance_to(severed_tail_pos) <= 78.0


func mark_tail_carved() -> void:
	severed_tail_carved = true
	GameState.stats["tail_carved"] = true


func force_enrage() -> void:
	if enraged or state == &"dead":
		return
	enraged = true
	exhausted = false
	rage_timer = 44.0
	rage_buildup = 0.0
	tail_heated = true
	tail_heat_timer = 32.0
	_start_attack(&"roar", world_pos)


func step(dt: float, hunter_pos: Vector2, arena_radius: float) -> void:
	last_hunter_pos = hunter_pos
	# Decay per-part localized shudder & directional hit reactions
	for k in part_recoil.keys():
		part_recoil[k] = maxf(0.0, float(part_recoil[k]) - dt * 5.2)
	hit_flash_timer = maxf(0.0, hit_flash_timer - dt)
	hit_squash = maxf(0.0, hit_squash - dt * 2.6)
	hit_recoil_vec = hit_recoil_vec.move_toward(Vector2.ZERO, dt * 6.5)

	_step_projectiles_and_pools(dt, hunter_pos)

	if state == &"dead":
		body_tilt = lerpf(body_tilt, visual_side * 1.25, minf(1.0, dt * 4.0))
		jaw_open = lerpf(jaw_open, 0.25, minf(1.0, dt * 4.0))
		tail_lift_z = lerpf(tail_lift_z, 0.0, minf(1.0, dt * 5.0))
		_sync_3d_transform()
		if visual:
			visual.sync_from_boss(self, dt)
		return

	var spd_scale := float(GameState.tuning.get("boss_speed_scale", 1.0))
	if enraged:
		spd_scale *= 1.18
	elif exhausted:
		spd_scale *= 0.76
	elif is_weakened():
		spd_scale *= 0.88

	var eff_dt := dt * spd_scale

	# Ecology Timers (Rage / Exhausted / Heated Tail)
	if enraged:
		rage_timer -= dt
		if rage_timer <= 0.0:
			enraged = false
			boss_stamina = maxf(0.0, boss_stamina - 35.0)
			if boss_stamina <= 10.0:
				_enter_exhausted()

	if exhausted:
		exhausted_timer -= dt
		drool_timer += dt
		if drool_timer >= 0.48 and vfx:
			drool_timer = 0.0
			var head_p := world_pos + Vector2(cos(facing), sin(facing)) * 84.0
			vfx.spawn_dust(head_p, 2, Color(0.84, 0.90, 0.96, 0.55))
		if exhausted_timer <= 0.0:
			exhausted = false
			boss_stamina = 100.0
			if vfx:
				vfx.add_floating_text(world_pos, "炽镰龙体力恢复!", Color(1.0, 0.72, 0.35), 1.05, true)

	if tail_heated:
		tail_heat_timer -= dt
		if tail_heat_timer <= 0.0 and not enraged:
			tail_heated = false

	# Main AI State Machine
	match state:
		&"idle", &"stalk":
			_step_stalk(dt, eff_dt, hunter_pos)
		&"windup":
			_step_windup(dt, eff_dt, hunter_pos)
		&"active":
			_step_active_attack(dt, eff_dt, hunter_pos)
		&"recover":
			_step_recover(dt, eff_dt, hunter_pos)
		&"flinch":
			state_timer -= dt
			vel = vel.move_toward(Vector2.ZERO, 950.0 * dt)
			jaw_open = lerpf(jaw_open, 0.85, minf(1.0, dt * 12.0))
			body_tilt = lerpf(body_tilt, -visual_side * 0.24, minf(1.0, dt * 10.0))
			if state_timer <= 0.0:
				state = &"stalk"
				decision_cooldown = 0.35
		&"topple":
			state_timer -= dt
			vel = vel.move_toward(Vector2.ZERO, 1100.0 * dt)
			body_tilt = lerpf(body_tilt, visual_side * 1.15, minf(1.0, dt * 7.5))
			jaw_open = 0.55 + sin(state_timer * 9.0) * 0.25
			tail_lift_z = lerpf(tail_lift_z, 0.0, minf(1.0, dt * 8.0))
			if state_timer <= 0.0:
				state = &"recover"
				state_timer = 0.55
				current_attack = &""

	# Integrate Position & Clamp to Glade
	world_pos += vel * dt
	var max_r := arena_radius - 68.0
	if world_pos.length() > max_r:
		world_pos = world_pos.normalized() * max_r

	if vel.length() > 28.0 and state == &"stalk":
		walk_cycle += dt * (4.6 if is_weakened() else 6.8)
		var s := sin(walk_cycle)
		if absf(s) > 0.88 and signf(s) != _prev_walk_sign:
			_prev_walk_sign = signf(s)
			AudioManager.play(&"boss_stomp", 0.10, 0.36)
			if vfx:
				vfx.spawn_dust(world_pos, 3, Color(0.84, 0.78, 0.64, 0.38))
	else:
		walk_cycle = lerpf(walk_cycle, 0.0, minf(1.0, dt * 6.0))
		_prev_walk_sign = 0.0

	_sync_3d_transform()
	if visual:
		visual.sync_from_boss(self, dt)


func _enter_exhausted() -> void:
	exhausted = true
	exhausted_timer = 11.5
	if vfx:
		vfx.add_floating_text(world_pos, "炽镰龙进入疲劳态!", Color(0.62, 0.86, 0.96), 1.15, true, 92.0)


func _step_stalk(dt: float, eff_dt: float, hunter_pos: Vector2) -> void:
	body_tilt = lerpf(body_tilt, 0.0, minf(1.0, dt * 7.0))
	jaw_open = lerpf(jaw_open, 0.22 if exhausted else 0.0, minf(1.0, dt * 6.0))
	tail_lift_z = lerpf(tail_lift_z, 0.0, minf(1.0, dt * 6.0))

	strafe_flip_timer -= eff_dt
	if strafe_flip_timer <= 0.0:
		strafe_flip_timer = randf_range(1.8, 3.4)
		strafe_dir = -strafe_dir

	var to_h := hunter_pos - world_pos
	var dist := to_h.length()
	var desired_ang := to_h.angle()
	facing = CombatMath.move_angle_toward(facing, desired_ang, (2.2 if exhausted else 3.2) * eff_dt)

	var fwd_v := Vector2(cos(facing), sin(facing))
	var tang_v := Vector2(-fwd_v.y, fwd_v.x)
	var move_spd := 115.0 if is_weakened() else (130.0 if exhausted else (190.0 if enraged else 158.0))
	if dist > 280.0:
		vel = vel.move_toward(fwd_v * move_spd, 620.0 * dt)
		state = &"stalk"
	elif dist > 145.0:
		# Predatory flank-circling prowl instead of robotic straight march!
		var prowl_dir := (fwd_v * 0.45 + tang_v * (strafe_dir * 0.72)).normalized()
		vel = vel.move_toward(prowl_dir * move_spd, 620.0 * dt)
		state = &"stalk"
		if tail_heated and vfx and randf() < dt * 8.0:
			vfx.spawn_hit_sparks(world_pos - fwd_v * 125.0, Color(1.0, 0.62, 0.22), 2, 160.0, 12.0)
	else:
		vel = vel.move_toward(Vector2.ZERO, 720.0 * dt)
		state = &"idle"

	decision_cooldown -= eff_dt
	if decision_cooldown <= 0.0:
		_choose_next_attack(hunter_pos)


func _choose_next_attack(hunter_pos: Vector2) -> void:
	var forced: StringName = GameState.tuning.get("boss_forced_attack", &"auto")
	if forced != &"auto":
		_start_attack(forced, hunter_pos)
		return

	var to_h := hunter_pos - world_pos
	var dist := to_h.length()
	var rel_ang := absf(CombatMath.angle_diff(facing, to_h.angle()))

	# Punish rear campers with an immediate tailSweep!
	if rel_ang > deg_to_rad(105.0) and dist < 245.0:
		_start_attack(&"tailSweep", hunter_pos)
		return

	var roll := randf()
	if dist > 280.0:
		if roll < 0.55:
			_start_attack(&"fireball", hunter_pos)
		elif roll < 0.85:
			_start_attack(&"lungeBite", hunter_pos)
		else:
			_start_attack(&"tailSlam", hunter_pos)
	elif dist > 155.0:
		if roll < 0.34:
			_start_attack(&"tailSlam", hunter_pos)
		elif roll < 0.62:
			_start_attack(&"biteSpin", hunter_pos)
		elif roll < 0.84:
			_start_attack(&"lungeBite", hunter_pos)
		else:
			_start_attack(&"fireball", hunter_pos)
	else:
		if roll < 0.36:
			_start_attack(&"biteSpin", hunter_pos)
		elif roll < 0.68:
			_start_attack(&"tailSlam", hunter_pos)
		elif roll < 0.88:
			_start_attack(&"tailSweep", hunter_pos)
		else:
			_start_attack(&"roar", hunter_pos)


func _start_attack(atk_id: StringName, hunter_pos: Vector2) -> void:
	current_attack = atk_id
	state = &"windup"
	attack_phase = 0
	attack_hit_delivered = false
	vel = Vector2.ZERO
	boss_stamina = maxf(0.0, boss_stamina - 8.5)
	if boss_stamina <= 0.0 and not enraged and not exhausted:
		_enter_exhausted()

	var to_h := hunter_pos - world_pos
	match atk_id:
		&"tailSlam":
			state_timer = 0.90
			facing = CombatMath.move_angle_toward(facing, to_h.angle(), 1.1)
			slam_target_pos = world_pos + Vector2(cos(facing), sin(facing)) * minf(215.0, maxf(135.0, to_h.length()))
			AudioManager.play(&"boss_grind", 0.06, 0.92)
			if vfx:
				vfx.spawn_hit_sparks(world_pos - Vector2(cos(facing), sin(facing)) * 95.0, Color(1.0, 0.64, 0.22), 10, 220.0, 54.0)
		&"tailSweep":
			state_timer = 0.76
			sweep_center_angle = to_h.angle()
			AudioManager.play(&"boss_swing", 0.08, 0.72)
		&"biteSpin":
			state_timer = 1.18
			spin_angle = facing + PI
			tail_heated = true
			tail_heat_timer = 26.0
			AudioManager.play(&"boss_grind", 0.04, 1.15)
			if vfx:
				vfx.add_floating_text(world_pos, "衔尾蓄力 · 熔旋斩!", Color(1.0, 0.56, 0.18), 1.15, true, 96.0)
		&"fireball":
			state_timer = 0.74
			facing = CombatMath.move_angle_toward(facing, to_h.angle(), 1.3)
		&"lungeBite":
			state_timer = 0.72
			facing = CombatMath.move_angle_toward(facing, to_h.angle(), 1.2)
		&"roar":
			state_timer = 0.66
			AudioManager.play(&"boss_roar", 0.05, 1.0)
		_:
			state_timer = 0.65
	windup_duration = maxf(0.1, state_timer)


func _step_windup(dt: float, eff_dt: float, hunter_pos: Vector2) -> void:
	state_timer -= eff_dt
	var to_h := hunter_pos - world_pos

	match current_attack:
		&"tailSlam":
			if state_timer > 0.24:
				facing = CombatMath.move_angle_toward(facing, to_h.angle(), 2.2 * eff_dt)
				slam_target_pos = world_pos + Vector2(cos(facing), sin(facing)) * (165.0 if tail_severed else 210.0)
			tail_lift_z = lerpf(tail_lift_z, 138.0, minf(1.0, dt * 6.5))
		&"biteSpin":
			# Iconic tail-bite metal grind sparks!
			jaw_open = 0.72
			body_tilt = sin(state_timer * 24.0) * 0.08
			if vfx and randf() < dt * 16.0:
				var spark_p := world_pos + Vector2(cos(facing), sin(facing)) * 75.0
				vfx.spawn_hit_sparks(spark_p, Color(1.0, 0.62, 0.18), 4, 240.0, 48.0)
		&"fireball":
			if state_timer > 0.24:
				facing = CombatMath.move_angle_toward(facing, to_h.angle(), 2.8 * eff_dt)
			jaw_open = lerpf(jaw_open, 0.85, minf(1.0, dt * 7.0))
			if vfx and not exhausted and randf() < dt * 12.0:
				vfx.spawn_embers(world_pos + Vector2(cos(facing), sin(facing)) * 84.0, 2, Color(1.0, 0.50, 0.14), 52.0)
		&"lungeBite":
			if state_timer > 0.24:
				facing = CombatMath.move_angle_toward(facing, to_h.angle(), 3.2 * eff_dt)
			jaw_open = lerpf(jaw_open, 0.92, minf(1.0, dt * 8.0))
		&"roar":
			jaw_open = lerpf(jaw_open, 1.0, minf(1.0, dt * 9.0))
			body_tilt = lerpf(body_tilt, -visual_side * 0.16, minf(1.0, dt * 8.0))

	if state_timer <= 0.0:
		state = &"active"
		attack_hit_delivered = false
		_enter_active_attack(hunter_pos)


func _enter_active_attack(hunter_pos: Vector2) -> void:
	attack_active_elapsed = 0.0
	match current_attack:
		&"tailSlam":
			state_timer = 0.24
			attack_active_duration = 0.24
			hit_squash = maxf(hit_squash, 0.22)
			AudioManager.play(&"boss_swing", 0.05, 1.1)
			tail_lift_z = 0.0
			# Heavy Slam Impact VFX + Ground Cracks!
			if vfx:
				vfx.add_ground_crack(slam_target_pos, 72.0, facing)
				vfx.spawn_dust(slam_target_pos, 16)
				vfx.spawn_hit_sparks(slam_target_pos, Color(1.0, 0.56, 0.18), 18, 330.0, 14.0)
				vfx.spawn_ring(slam_target_pos, 118.0, Color(1.0, 0.54, 0.20, 0.88), 0.36, 8.0)
			AudioManager.play(&"boss_explosion", 0.06, 0.95)
			camera_shake_requested.emit(15.0, Vector2(0, 1))
			HitstopManager.rumble(0.45, 0.85, 0.18)
		&"tailSweep":
			state_timer = 0.30
			attack_active_duration = 0.30
			AudioManager.play(&"boss_swing", 0.06, 1.05)
			if vfx:
				var reach := 165.0 if tail_severed else 212.0
				vfx.add_slash_arc(world_pos, reach, sweep_center_angle - 1.35, sweep_center_angle + 1.35, Color(1.0, 0.52, 0.18, 0.82), 26.0, 0.28, 28.0)
		&"biteSpin":
			state_timer = 0.42
			attack_active_duration = 0.42
			spin_angle = facing
			AudioManager.play(&"boss_swing", 0.04, 1.2)
			AudioManager.play(&"boss_explosion", 0.05, 0.82)
			camera_shake_requested.emit(13.0, Vector2(1, 0))
		&"fireball":
			state_timer = 0.22
			attack_active_duration = 0.22
			# Exhausted Boss has a 45% chance to misfire a pathetic black smoke puff!
			if exhausted and randf() < 0.45:
				AudioManager.play(&"dodge", 0.15, 0.7)
				if vfx:
					var mouth := world_pos + Vector2(cos(facing), sin(facing)) * 88.0
					vfx.spawn_dust(mouth, 14, Color(0.20, 0.20, 0.22, 0.72))
					vfx.add_floating_text(mouth, "吐息哑火!", Color(0.75, 0.82, 0.88), 1.05, true)
			else:
				AudioManager.play(&"boss_explosion", 0.08, 0.88)
				var shots := 3 if enraged else 1
				for i in range(shots):
					var spread := (float(i) - float(shots - 1) * 0.5) * 0.34
					var ang := (hunter_pos - world_pos).angle() + spread
					var mouth := world_pos + Vector2(cos(ang), sin(ang)) * 88.0
					fireballs.append({
						"pos": mouth,
						"vel": Vector2(cos(ang), sin(ang)) * 410.0,
						"z": 52.0,
						"vz": 150.0,
						"life": 1.35,
					})
		&"lungeBite":
			state_timer = 0.28
			attack_active_duration = 0.28
			AudioManager.play(&"boss_swing", 0.07, 1.0)
			vel = Vector2(cos(facing), sin(facing)) * 520.0
		&"roar":
			state_timer = 0.36
			attack_active_duration = 0.36
			camera_shake_requested.emit(11.0, Vector2(0, 1))
			if vfx:
				vfx.spawn_ring(world_pos, 285.0, Color(1.0, 0.82, 0.44, 0.75), 0.44, 34.0)


func _step_active_attack(dt: float, eff_dt: float, hunter_pos: Vector2) -> void:
	state_timer -= eff_dt
	attack_active_elapsed += eff_dt
	var tail_reach := 168.0 if tail_severed else 218.0

	match current_attack:
		&"tailSlam":
			if not attack_hit_delivered and attack_active_elapsed <= 0.10:
				var hit_line := CombatMath.circle_intersects_capsule(hunter_pos, Hunter.HURT_RADIUS, world_pos, slam_target_pos, 40.0)
				var hit_tip := hunter_pos.distance_to(slam_target_pos) <= 76.0
				if hit_line or hit_tip:
					attack_hit_delivered = true
					attack_hit_player.emit(44.0 if enraged else 36.0, slam_target_pos, false, tail_heated)
		&"tailSweep":
			var sweep_r := 158.0 if tail_severed else 200.0
			if not attack_hit_delivered and attack_active_elapsed <= 0.16:
				if CombatMath.circle_intersects_arc(hunter_pos, Hunter.HURT_RADIUS, world_pos, sweep_r, sweep_center_angle, -1.35, 1.35):
					attack_hit_delivered = true
					attack_hit_player.emit(32.0 if enraged else 26.0, world_pos, false, tail_heated)
		&"biteSpin":
			# TRUE 360° ROTATING SWEEPING BLADE WAVE!
			var prev_spin := spin_angle
			spin_angle += (TAU / 0.40) * eff_dt
			facing = CombatMath.normalize_angle(spin_angle)
			if vfx:
				vfx.add_slash_arc(world_pos, tail_reach + 26.0, prev_spin, spin_angle, Color(1.0, 0.44, 0.14, 0.88), 32.0, 0.22, 32.0)
			if not attack_hit_delivered:
				if CombatMath.circle_intersects_arc(hunter_pos, Hunter.HURT_RADIUS, world_pos, tail_reach + 32.0, prev_spin, -0.35, (spin_angle - prev_spin) + 0.35):
					attack_hit_delivered = true
					attack_hit_player.emit(54.0 if enraged else 46.0, world_pos, false, true)
		&"lungeBite":
			vel = vel.move_toward(Vector2.ZERO, 980.0 * dt)
			if not attack_hit_delivered and attack_active_elapsed <= 0.18:
				var jaw_pos := world_pos + Vector2(cos(facing), sin(facing)) * 84.0
				if hunter_pos.distance_to(jaw_pos) <= 62.0:
					attack_hit_delivered = true
					attack_hit_player.emit(30.0 if enraged else 24.0, jaw_pos, false, false)
		&"roar":
			if not attack_hit_delivered and attack_active_elapsed <= 0.12:
				if hunter_pos.distance_to(world_pos) <= 275.0:
					attack_hit_delivered = true
					attack_hit_player.emit(0.0, world_pos, true, false)

	if state_timer <= 0.0:
		# Enraged Double Tail Slam combo!
		if current_attack == &"tailSlam" and enraged and attack_phase == 0:
			attack_phase = 1
			state = &"windup"
			state_timer = 0.62
			windup_duration = 0.62
			attack_hit_delivered = false
			facing = CombatMath.move_angle_toward(facing, (hunter_pos - world_pos).angle(), 1.4)
			slam_target_pos = world_pos + Vector2(cos(facing), sin(facing)) * (165.0 if tail_severed else 210.0)
			AudioManager.play(&"boss_grind", 0.05, 1.02)
			return

		state = &"recover"
		state_timer = 1.05 if current_attack == &"biteSpin" else (0.78 if current_attack == &"tailSlam" else 0.58)
		if exhausted:
			state_timer *= 1.45


func _step_recover(dt: float, eff_dt: float, _hunter_pos: Vector2) -> void:
	state_timer -= eff_dt
	vel = vel.move_toward(Vector2.ZERO, 900.0 * dt)
	jaw_open = lerpf(jaw_open, 0.15 if exhausted else 0.0, minf(1.0, dt * 6.0))
	body_tilt = lerpf(body_tilt, 0.0, minf(1.0, dt * 6.0))
	if state_timer <= 0.0:
		current_attack = &""
		state = &"stalk"
		var forced: StringName = GameState.tuning.get("boss_forced_attack", &"auto")
		decision_cooldown = 0.55 if forced != &"auto" else (1.05 if exhausted else (0.48 if enraged else 0.72))


func _step_projectiles_and_pools(dt: float, hunter_pos: Vector2) -> void:
	for i in range(fireballs.size() - 1, -1, -1):
		var fb: Dictionary = fireballs[i]
		fb["life"] = float(fb["life"]) - dt
		fb["pos"] = Vector2(fb["pos"]) + Vector2(fb["vel"]) * dt
		fb["z"] = float(fb["z"]) + float(fb["vz"]) * dt
		fb["vz"] = float(fb["vz"]) - 420.0 * dt

		if vfx and randf() < dt * 22.0:
			vfx.spawn_embers(Vector2(fb["pos"]), 1, Color(1.0, 0.48, 0.16), float(fb["z"]))

		var hit_h := hunter_pos.distance_to(Vector2(fb["pos"])) <= 44.0 and float(fb["z"]) < 68.0
		var hit_ground := float(fb["z"]) <= 0.0 or float(fb["life"]) <= 0.0
		if hit_h or hit_ground:
			var p: Vector2 = fb["pos"]
			AudioManager.play(&"boss_explosion", 0.08, 0.90)
			camera_shake_requested.emit(8.0, Vector2(0, 1))
			if vfx:
				vfx.spawn_ring(p, 78.0, Color(1.0, 0.46, 0.14, 0.85), 0.34, 6.0)
				vfx.spawn_embers(p, 14, Color(1.0, 0.52, 0.16), 16.0)
			if hunter_pos.distance_to(p) <= 68.0:
				attack_hit_player.emit(32.0 if enraged else 26.0, p, false, true)
			fire_pools.append({"pos": p, "radius": 52.0, "life": 4.2, "tick": 0.0})
			fireballs.remove_at(i)

	for i in range(fire_pools.size() - 1, -1, -1):
		var fp: Dictionary = fire_pools[i]
		fp["life"] = float(fp["life"]) - dt
		fp["tick"] = float(fp["tick"]) + dt
		if float(fp["tick"]) >= 0.55:
			fp["tick"] = 0.0
			if vfx:
				vfx.spawn_embers(Vector2(fp["pos"]), 2, Color(1.0, 0.46, 0.14), 8.0)
			if hunter_pos.distance_to(Vector2(fp["pos"])) <= float(fp["radius"]):
				attack_hit_player.emit(9.0, Vector2(fp["pos"]), false, true)
		if float(fp["life"]) <= 0.0:
			fire_pools.remove_at(i)


func receive_hunter_damage(
	part_id: StringName,
	dmg: float,
	hit_pos: Vector2,
	is_weak: bool,
	hit_dir: Vector2 = Vector2.ZERO,
	is_crit: bool = false
) -> void:
	if state == &"dead":
		return
	hp = maxf(0.0, hp - dmg)

	# Directional localized per-part recoil, 2-frame Impact Hit Flash & Squash!
	part_recoil[part_id] = 1.0
	last_hit_dir = hit_dir
	hit_flash_part = part_id
	hit_flash_timer = 0.075 if (is_weak or is_crit) else 0.045
	hit_squash = 0.24 if (is_weak or is_crit) else 0.13
	var r_dir := hit_dir if hit_dir.length_squared() > 0.01 else Vector2(cos(facing), sin(facing))
	hit_recoil_vec = r_dir * (1.0 if is_weak else 0.62)
	if is_weak or is_crit:
		if vfx:
			vfx.spawn_dust(world_pos, 5, Color(0.76, 0.66, 0.48, 0.44))
	if part_id == &"head" or part_id == &"throat":
		jaw_open = maxf(jaw_open, 0.55 if is_weak else 0.38)

	# Rage buildup
	if not enraged:
		rage_buildup += dmg
		if rage_buildup >= 540.0:
			force_enrage()

	# Part Break / Stagger / Topple / Tail Sever thresholds!
	if part_id == &"head" and not head_broken:
		head_damage += dmg
		if head_damage >= 620.0:
			head_broken = true
			GameState.stats["head_broken"] = true
			part_broken.emit(&"head")
			_trigger_flinch(hit_pos, "头部破坏!", Color(1.0, 0.86, 0.36))

	elif part_id == &"legs":
		leg_stagger += dmg
		if leg_stagger >= 460.0 and state != &"topple":
			leg_stagger = 0.0
			_trigger_topple(hit_pos, "失衡倒地!")

	elif part_id == &"tail" and not tail_severed:
		tail_cut_damage += dmg
		if tail_cut_damage >= 780.0:
			tail_severed = true
			severed_tail_pos = world_pos - Vector2(cos(facing), sin(facing)) * 124.0
			GameState.stats["tail_severed"] = true
			SteamBridge.unlock_achievement("ACH_TAIL_SEVER")
			part_broken.emit(&"tail")
			_trigger_topple(severed_tail_pos, "断尾成功!! [E] 剥取")

	elif is_weak and dmg >= 135.0 and state in [&"stalk", &"idle", &"recover"] and randf() < 0.24:
		_trigger_flinch(hit_pos, "", Color.WHITE)

	if hp <= 0.0:
		state = &"dead"
		current_attack = &""
		vel = Vector2.ZERO
		AudioManager.play(&"boss_roar", 0.08, 0.9)
		AudioManager.play(&"victory")
		HitstopManager.trigger_slowmo(0.85, 0.25)
		HitstopManager.rumble(0.6, 1.0, 0.45)
		camera_shake_requested.emit(18.0, Vector2(0, 1))
		boss_slain.emit()


func _trigger_flinch(pos: Vector2, callout: String, color: Color) -> void:
	if state == &"topple" or state == &"dead":
		return
	state = &"flinch"
	state_timer = 0.82
	current_attack = &""
	vel = -Vector2(cos(facing), sin(facing)) * 165.0
	AudioManager.play(&"part_break")
	HitstopManager.trigger_hitstop(8.0)
	HitstopManager.rumble(0.55, 0.85, 0.22)
	camera_shake_requested.emit(13.0, Vector2(1, 0))
	if vfx:
		vfx.spawn_hit_sparks(pos, Color(1.0, 0.88, 0.52), 20, 340.0, 42.0)
		if not callout.is_empty():
			vfx.add_floating_text(pos, callout, color, 1.30, true, 76.0)


func _trigger_topple(pos: Vector2, callout: String) -> void:
	state = &"topple"
	state_timer = 3.65
	current_attack = &""
	vel = Vector2.ZERO
	GameState.stats["topples"] = int(GameState.stats.get("topples", 0)) + 1
	AudioManager.play(&"part_break", 0.04, 1.15)
	AudioManager.play(&"boss_explosion", 0.06, 0.90)
	HitstopManager.trigger_hitstop(10.0)
	HitstopManager.trigger_slowmo(0.35, 0.35)
	HitstopManager.rumble(0.7, 1.0, 0.35)
	camera_shake_requested.emit(18.0, Vector2(0, 1))
	if vfx:
		vfx.add_ground_crack(world_pos, 92.0, facing)
		vfx.spawn_dust(world_pos, 22)
		vfx.spawn_hit_sparks(pos, Color(1.0, 0.84, 0.42), 24, 360.0, 34.0)
		vfx.add_floating_text(pos, callout, Color(1.0, 0.86, 0.38), 1.38, true, 84.0)
