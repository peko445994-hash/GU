class_name HunterRig3D
extends Node3D

## True-3D Adult PBR Hooded Hunter ("苍铁猎人") + Odachi Longblade Skeletal Rig
## Uses Quaternius CC0 Male_Ranger.gltf (65 bones, PBR BaseColor/Normal/ORM), Mesh2Motion Odachi,
## and 28 merged CC0 swordsmanship & locomotion clips crossfaded by phase-weighted timing curves.

const RANGER_SCENE := preload("res://assets/models/hunter/Male_Ranger.gltf")
const ODACHI_SCENE := preload("res://assets/models/hunter/odache.glb")
const PAINTERLY_SHADER := preload("res://assets/shaders/painterly_3d.gdshader")
const MODEL_SCALE: float = 1.04 # Adult ~1.93m stature towering with 1.88m Odachi

const ANIM_CLIPS := {
	&"idle_subtle": "res://assets/models/hunter/anims/idle-subtle.glb",
	&"idle_sword": "res://assets/models/hunter/anims/idle-sword.glb",
	&"walk": "res://assets/models/hunter/anims/walk.glb",
	&"walk_cautious": "res://assets/models/hunter/anims/walk-cautious.glb",
	&"sprint": "res://assets/models/hunter/anims/sprint.glb",
	&"strafe_left": "res://assets/models/hunter/anims/strafe-left.glb",
	&"strafe_right": "res://assets/models/hunter/anims/strafe-right.glb",
	&"weapon_draw": "res://assets/models/hunter/anims/weapon-draw.glb",
	&"sword_block": "res://assets/models/hunter/anims/sword-block.glb",
	&"sword_regular_a": "res://assets/models/hunter/anims/sword-regular-a.glb",
	&"sword_regular_b": "res://assets/models/hunter/anims/sword-regular-b.glb",
	&"sword_regular_c": "res://assets/models/hunter/anims/sword-regular-c.glb",
	&"sword_regular_combo": "res://assets/models/hunter/anims/sword-regular-combo.glb",
	&"two_handed_horizontal_swing": "res://assets/models/hunter/anims/two-handed-horizontal-swing.glb",
	&"two_handed_overhead_slam": "res://assets/models/hunter/anims/two-handed-overhead-slam.glb",
	&"sword_attack_air_vertical": "res://assets/models/hunter/anims/sword-attack-air-vertical.glb",
	&"sword_dash_rm": "res://assets/models/hunter/anims/sword-dash-rm.glb",
	&"spear_thrust": "res://assets/models/hunter/anims/spear-thrust.glb",
	&"dodge_back": "res://assets/models/hunter/anims/dodge-back.glb",
	&"dodge_left": "res://assets/models/hunter/anims/dodge-left.glb",
	&"dodge_right": "res://assets/models/hunter/anims/dodge-right.glb",
	&"roll": "res://assets/models/hunter/anims/roll.glb",
	&"ninjajump_start": "res://assets/models/hunter/anims/ninjajump-start.glb",
	&"ninjajump_idle": "res://assets/models/hunter/anims/ninjajump-idle.glb",
	&"ninjajump_land": "res://assets/models/hunter/anims/ninjajump-land.glb",
	&"consume": "res://assets/models/hunter/anims/consume.glb",
	&"hit_chest": "res://assets/models/hunter/anims/hit-chest.glb",
	&"hit_knockback": "res://assets/models/hunter/anims/hit-knockback.glb",
}

const LOOP_CLIPS := [
	&"idle_subtle",
	&"idle_sword",
	&"walk",
	&"walk_cautious",
	&"sprint",
	&"strafe_left",
	&"strafe_right",
	&"sword_block",
	&"ninjajump_idle",
]

var model_root: Node3D = null
var skeleton: Skeleton3D = null
var anim_player: AnimationPlayer = null
var katana_hand: Node3D = null
var katana_sheathed: Node3D = null
var blade_base_marker: Marker3D = null
var blade_tip_marker: Marker3D = null

var _body_mats: Array[ShaderMaterial] = []
var _blade_mats: Array[ShaderMaterial] = []
var _stamina_imm: ImmediateMesh = null
var _stamina_mat: StandardMaterial3D = null
var _stamina_mi: MeshInstance3D = null

var _current_clip: StringName = &""
var _current_attack_uid: int = -1
var _attack_seq_id: int = 0
var _hitstop_phase: float = 0.0
var _flash_val: float = 0.0
var _stamina_ratio: float = 1.0
var _stamina_alpha: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	model_root = RANGER_SCENE.instantiate() as Node3D
	model_root.name = "RangerModel"
	model_root.scale = Vector3(MODEL_SCALE, MODEL_SCALE, MODEL_SCALE)
	add_child(model_root)

	skeleton = model_root.find_child("Skeleton3D", true, false) as Skeleton3D
	_setup_animations()
	_apply_painterly_shader_recursive(model_root, false)
	_attach_odachi()
	_setup_diegetic_stamina_ring()

	if anim_player and anim_player.has_animation(&"idle_subtle"):
		anim_player.play(&"idle_subtle")
		_current_clip = &"idle_subtle"


func _setup_animations() -> void:
	anim_player = model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player == null:
		anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		model_root.add_child(anim_player)

	var lib := AnimationLibrary.new()
	var skel_rel := String(model_root.get_path_to(skeleton)) if skeleton else "Armature/Skeleton3D"

	for clip_key in ANIM_CLIPS.keys():
		var path: String = ANIM_CLIPS[clip_key]
		if not ResourceLoader.exists(path):
			continue
		var src_lib := load(path) as AnimationLibrary
		if src_lib == null:
			continue
		var src_names := src_lib.get_animation_list()
		if src_names.is_empty():
			continue
		var src_anim := src_lib.get_animation(src_names[0])
		if src_anim == null:
			continue
		var anim := src_anim.duplicate(true) as Animation
		# Remap track paths cleanly to our Skeleton3D & strip horizontal root-motion drift
		for ti in range(anim.get_track_count()):
			var tp := String(anim.track_get_path(ti))
			var colon := tp.find(":")
			var bone_suffix := tp.substr(colon) if colon >= 0 else ""
			if colon >= 0:
				anim.track_set_path(ti, NodePath(skel_rel + bone_suffix))
			if anim.track_get_type(ti) == Animation.TYPE_POSITION_3D:
				if bone_suffix == ":root":
					for ki in range(anim.track_get_key_count(ti)):
						var pv: Vector3 = anim.track_get_key_value(ti, ki)
						anim.track_set_key_value(ti, ki, Vector3(0.0, pv.y, 0.0))
				elif bone_suffix == ":pelvis" and anim.track_get_key_count(ti) > 0:
					var p0: Vector3 = anim.track_get_key_value(ti, 0)
					var max_xz_drift := 0.0
					for ki in range(anim.track_get_key_count(ti)):
						var pv: Vector3 = anim.track_get_key_value(ti, ki)
						max_xz_drift = maxf(max_xz_drift, Vector2(pv.x - p0.x, pv.z - p0.z).length())
					if max_xz_drift > 0.28:
						for ki in range(anim.track_get_key_count(ti)):
							var pv2: Vector3 = anim.track_get_key_value(ti, ki)
							anim.track_set_key_value(ti, ki, Vector3(p0.x, pv2.y, p0.z))

		anim.loop_mode = Animation.LOOP_LINEAR if clip_key in LOOP_CLIPS else Animation.LOOP_NONE
		lib.add_animation(clip_key, anim)

	if anim_player.has_animation_library(&""):
		anim_player.remove_animation_library(&"")
	anim_player.add_animation_library(&"", lib)


func _attach_odachi() -> void:
	if skeleton == null:
		return

	# 1. Active Right-Hand Odachi (hand_r bone: +X is up in T-pose, +Y points fingers out, +Z forward)
	var hand_slot := BoneAttachment3D.new()
	hand_slot.name = "OdachiHandSlot"
	hand_slot.bone_name = &"hand_r"
	skeleton.add_child(hand_slot)

	katana_hand = ODACHI_SCENE.instantiate() as Node3D
	katana_hand.name = "OdachiHand"
	katana_hand.scale = Vector3(0.92, 0.94, 0.92)
	katana_hand.position = Vector3(0.02, 0.09, 0.04)
	katana_hand.rotation_degrees = Vector3(92.0, 0.0, 4.0)
	hand_slot.add_child(katana_hand)
	_apply_painterly_shader_recursive(katana_hand, true)

	# Ribbon emission markers at hilt & blade tip (odache extends 0..1.76m along local +Y)
	blade_base_marker = Marker3D.new()
	blade_base_marker.name = "BladeBase"
	blade_base_marker.position = Vector3(0.0, 0.34, 0.0)
	katana_hand.add_child(blade_base_marker)

	blade_tip_marker = Marker3D.new()
	blade_tip_marker.name = "BladeTip"
	blade_tip_marker.position = Vector3(0.0, 1.72, 0.0)
	katana_hand.add_child(blade_tip_marker)

	# 2. Left-Hip / Back-Belt Sheathed Odachi on spine_01
	var waist_slot := BoneAttachment3D.new()
	waist_slot.name = "OdachiSheatheSlot"
	waist_slot.bone_name = &"spine_01"
	skeleton.add_child(waist_slot)

	katana_sheathed = ODACHI_SCENE.instantiate() as Node3D
	katana_sheathed.name = "OdachiSheathed"
	katana_sheathed.scale = Vector3(0.86, 0.88, 0.86)
	katana_sheathed.position = Vector3(-0.22, -0.06, -0.14)
	katana_sheathed.rotation_degrees = Vector3(-118.0, 12.0, 18.0)
	waist_slot.add_child(katana_sheathed)
	_apply_painterly_shader_recursive(katana_sheathed, true)


func _apply_painterly_shader_recursive(node: Node, is_blade: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				var sm := ShaderMaterial.new()
				sm.shader = PAINTERLY_SHADER
				sm.set_shader_parameter("albedo_color", Color(1.0, 1.0, 1.0, 1.0))
				sm.set_shader_parameter("albedo_lift", Vector3(0.03, 0.03, 0.03))
				sm.set_shader_parameter("shadow_tint", Color(0.24, 0.30, 0.36, 1.0))
				sm.set_shader_parameter("highlight_tint", Color(1.02, 0.95, 0.84, 1.0))
				sm.set_shader_parameter("rim_color", Color(1.0, 0.84, 0.52, 1.0))
				sm.set_shader_parameter("rim_strength", 0.30 if is_blade else 0.18)
				sm.set_shader_parameter("roughness_val", 0.28 if is_blade else 0.74)
				sm.set_shader_parameter("metallic_val", 0.82 if is_blade else 0.14)
				if orig is StandardMaterial3D:
					var std := orig as StandardMaterial3D
					sm.set_shader_parameter("albedo_color", std.albedo_color)
					if std.albedo_texture != null:
						sm.set_shader_parameter("albedo_tex", std.albedo_texture)
					if std.normal_texture != null:
						sm.set_shader_parameter("normal_tex", std.normal_texture)
						sm.set_shader_parameter("normal_strength", 0.85)
					if std.roughness_texture != null:
						sm.set_shader_parameter("orm_tex", std.roughness_texture)
						sm.set_shader_parameter("use_orm_tex", true)
				mi.set_surface_override_material(s, sm)
				if is_blade:
					_blade_mats.append(sm)
				else:
					_body_mats.append(sm)
	for child in node.get_children():
		_apply_painterly_shader_recursive(child, is_blade)


func _setup_diegetic_stamina_ring() -> void:
	_stamina_imm = ImmediateMesh.new()
	_stamina_mat = StandardMaterial3D.new()
	_stamina_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stamina_mat.vertex_color_use_as_albedo = true
	_stamina_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stamina_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_stamina_mi = MeshInstance3D.new()
	_stamina_mi.name = "DiegeticStamina3D"
	_stamina_mi.mesh = _stamina_imm
	_stamina_mi.material_override = _stamina_mat
	_stamina_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stamina_mi)


func _play_anim(clip: StringName, blend: float = 0.12, speed: float = 1.0, force_restart: bool = false) -> void:
	if anim_player == null or not anim_player.has_animation(clip):
		return
	if force_restart or _current_clip != clip:
		_current_clip = clip
		anim_player.play(clip, blend, speed)
	else:
		anim_player.speed_scale = speed


func step_hitstop_vibration(dt: float) -> void:
	_hitstop_phase += dt * 78.0
	if anim_player:
		anim_player.speed_scale = 0.0
	if model_root:
		model_root.position.x = sin(_hitstop_phase) * 0.042
	_update_shader_params(dt, true, Color(0.95, 0.90, 0.78), 0.25)


func sync_from_hunter(hunter: Hunter, dt: float) -> void:
	if model_root == null:
		return
	_time += dt
	model_root.position = Vector3.ZERO
	model_root.rotation = Vector3.ZERO

	var is_sheathed_pose: bool = hunter.sheathed or hunter.state in [&"special_sheathe", &"valor_sheathe", &"potion", &"whetstone", &"carve"]
	if hunter.state == &"attack" and hunter.current_attack != null and hunter.current_attack.id == &"artJunctureStance":
		is_sheathed_pose = true
	if katana_hand:
		katana_hand.visible = not is_sheathed_pose
	if katana_sheathed:
		katana_sheathed.visible = is_sheathed_pose

	match hunter.state:
		&"idle":
			_play_anim(&"idle_subtle" if hunter.sheathed else &"idle_sword", 0.14, 1.0)
		&"move":
			var spd := hunter.vel.length()
			if spd > Hunter.WALK_SPEED * 1.15:
				_play_anim(&"sprint", 0.10, 1.15)
			elif not hunter.sheathed and hunter.locked_on:
				var rel := CombatMath.angle_diff(hunter.facing, hunter.vel.angle())
				if absf(rel) > 0.70:
					_play_anim(&"strafe_right" if rel > 0.0 else &"strafe_left", 0.10, 1.05)
				else:
					_play_anim(&"walk_cautious", 0.10, 1.25)
			elif not hunter.sheathed:
				_play_anim(&"walk_cautious", 0.12, 1.20)
			else:
				_play_anim(&"walk", 0.12, 1.18)
		&"dodge":
			var d_ang := hunter.vel.angle() if hunter.vel.length_squared() > 16.0 else hunter.facing
			var rel_d := CombatMath.angle_diff(hunter.facing, d_ang)
			if absf(rel_d) > 2.15:
				_play_anim(&"dodge_back", 0.05, 1.25)
			elif rel_d > 0.75:
				_play_anim(&"dodge_right", 0.05, 1.25)
			elif rel_d < -0.75:
				_play_anim(&"dodge_left", 0.05, 1.25)
			else:
				_play_anim(&"roll", 0.05, 1.30)
		&"special_sheathe", &"valor_sheathe":
			_play_anim(&"sword_block", 0.08, 0.65)
			model_root.position.y = -0.06
		&"valor_evade":
			_play_anim(&"dodge_back", 0.05, 1.2)
		&"adept_run":
			_play_anim(&"sprint", 0.08, 1.35)
		&"sheathe_anim":
			_play_anim(&"weapon_draw", 0.08, 1.5)
		&"potion":
			_play_anim(&"consume", 0.10, 1.25)
		&"whetstone", &"carve":
			_play_anim(&"weapon_draw", 0.10, 0.85)
		&"hurt":
			_play_anim(&"hit_chest", 0.05, 1.25)
		&"bounce":
			_play_anim(&"hit_knockback", 0.05, 1.2)
		&"attack":
			var atk := hunter.current_attack
			if atk != null:
				_sync_attack_clip(hunter, atk)

	_stamina_ratio = clampf(hunter.stamina / Hunter.MAX_STAMINA, 0.0, 1.0)
	var show_stam: bool = _stamina_ratio < 0.985 or hunter.state in [&"dodge", &"special_sheathe", &"valor_sheathe"]
	_stamina_alpha = lerpf(_stamina_alpha, 1.0 if show_stam else 0.0, minf(1.0, dt * 10.0))
	_draw_stamina_arc(hunter.z)

	var sp_col: Color = LongbladeDB.SPIRIT_LEVELS[clampi(hunter.spirit_level, 0, 3)]["color"]
	var glow_str: float = 0.0
	if hunter.valor_active:
		sp_col = LongbladeDB.VALOR_BLUE_COLOR
		glow_str = 0.85 + 0.25 * sin(_time * 8.0)
	elif hunter.spirit_level > 0:
		glow_str = 0.28 + float(hunter.spirit_level) * 0.22
	if hunter.state == &"special_sheathe" and hunter.state_frame <= 18.0:
		sp_col = Color(0.45, 0.90, 1.0)
		glow_str = 0.90
	elif hunter.state == &"attack" and hunter.current_attack != null and hunter.current_attack.minds_eye:
		glow_str = maxf(glow_str, 1.05)
	_flash_val = lerpf(_flash_val, 1.0 if hunter.hurt_flash_timer > 0.0 else 0.0, minf(1.0, dt * 18.0))
	_update_shader_params(dt, false, sp_col, glow_str)

	if hunter.vfx and hunter.state == &"attack" and hunter.current_attack != null and katana_hand and katana_hand.visible:
		var atk := hunter.current_attack
		if atk.reach > 10.0 and hunter.state_frame >= float(atk.active_start) - 1.5 and hunter.state_frame <= float(atk.active_end) + 2.5:
			if blade_base_marker and blade_tip_marker:
				var r_col: Color = atk.trail_color if atk.has_trail_override else sp_col
				hunter.vfx.append_blade_ribbon_3d(
					&"hunter_blade",
					blade_base_marker.global_position,
					blade_tip_marker.global_position,
					r_col
				)


func _sync_attack_clip(hunter: Hunter, atk: AttackFrameData) -> void:
	if anim_player == null:
		return

	var is_new := (hunter.state_frame <= 2.5 and _current_attack_uid != int(atk.id.hash()))
	if hunter.state_frame <= 1.2:
		_attack_seq_id += 1
		is_new = true

	var clip: StringName = &"sword_regular_a"
	var blend: float = 0.07
	var force_restart: bool = false

	match atk.id:
		&"drawOverhead", &"overhead":
			clip = &"sword_regular_a"
		&"overhead2", &"rising":
			clip = &"sword_regular_b"
		&"thrust", &"spiritThrust":
			clip = &"spear_thrust"
		&"fade", &"roundslash", &"adeptFinisher", &"artJunctureCounter":
			clip = &"two_handed_horizontal_swing"
		&"drawSpirit1", &"spirit1", &"spiritStep", &"valorSpirit1":
			clip = &"sword_regular_c"
		&"spirit2", &"spirit3", &"valorSpirit2", &"valorSpirit3", &"artSakura":
			clip = &"sword_regular_combo"
		&"iaiSlash", &"iaiSpiritSlash", &"valorGpCounter":
			clip = &"sword_dash_rm"
		&"artReadiness":
			clip = &"sword_dash_rm"
		&"artJunctureStance":
			clip = &"sword_block"
		&"foresight":
			if hunter.state_frame < 16.0:
				clip = &"dodge_back"
			else:
				clip = &"sword_dash_rm"
				blend = 0.05
		&"helmBreaker":
			if hunter.state_frame < 12.0:
				clip = &"ninjajump_start"
			elif hunter.state_frame < 34.0:
				clip = &"sword_attack_air_vertical"
				blend = 0.06
			else:
				clip = &"two_handed_overhead_slam"
				blend = 0.06

	if _current_clip != clip or (is_new and hunter.state_frame <= 1.2):
		force_restart = true
		_current_attack_uid = int(atk.id.hash())

	# Phase-weighted rhythm curve: coiled anticipation -> explosive slash snap -> weighted follow-through
	var base_dur := maxf(0.22, float(atk.total_frames) / 60.0)
	var spd := 1.0
	if anim_player.has_animation(clip):
		var clen: float = anim_player.get_animation(clip).length
		if atk.id == &"foresight":
			spd = (clen / 0.28) if clip == &"dodge_back" else (clen / 0.36)
		elif atk.id == &"helmBreaker":
			spd = (clen / 0.24) if clip == &"ninjajump_start" else ((clen / 0.36) if clip == &"sword_attack_air_vertical" else (clen / 0.34))
		else:
			spd = clampf(clen / base_dur, 0.75, 2.2)
			if hunter.state_frame < float(atk.active_start):
				spd *= 0.78
			elif hunter.state_frame <= float(atk.active_end):
				spd *= 1.55
			else:
				spd *= 0.85

	_play_anim(clip, blend, spd, force_restart)


func _update_shader_params(_dt: float, _paused: bool, sp_col: Color, glow_str: float) -> void:
	for sm in _body_mats:
		sm.set_shader_parameter("hit_flash", _flash_val * 0.45)
		sm.set_shader_parameter("emissive_strength", 0.0)
	for sm in _blade_mats:
		sm.set_shader_parameter("hit_flash", _flash_val * 0.25)
		sm.set_shader_parameter("emissive_color", sp_col)
		sm.set_shader_parameter("emissive_strength", glow_str * 1.15)
		sm.set_shader_parameter("rim_color", sp_col)


func _draw_stamina_arc(hunter_z: float) -> void:
	if _stamina_imm == null or _stamina_mi == null:
		return
	_stamina_imm.clear_surfaces()
	if _stamina_alpha < 0.03:
		_stamina_mi.visible = false
		return

	_stamina_mi.visible = true
	var y_off := 0.07 - hunter_z * CombatMath.SCALE_3D
	var r_in := 0.70
	var r_out := 0.80
	var segs := 24
	var start_a := -PI * 0.75
	var full_span := PI * 1.5
	var active_segs := int(ceil(float(segs) * _stamina_ratio))

	var bg_col := Color(0.10, 0.08, 0.06, 0.45 * _stamina_alpha)
	var fill_col := Color(0.95, 0.35, 0.25, 0.90 * _stamina_alpha) if _stamina_ratio < 0.28 else Color(0.96, 0.82, 0.38, 0.88 * _stamina_alpha)

	_stamina_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0 := start_a + (float(i) / float(segs)) * full_span
		var a1 := start_a + (float(i + 1) / float(segs)) * full_span
		var p0 := Vector3(cos(a0) * r_in, y_off, sin(a0) * r_in)
		var p1 := Vector3(cos(a0) * r_out, y_off, sin(a0) * r_out)
		var p2 := Vector3(cos(a1) * r_out, y_off, sin(a1) * r_out)
		var p3 := Vector3(cos(a1) * r_in, y_off, sin(a1) * r_in)
		var c := fill_col if i < active_segs else bg_col
		for v in [p0, p1, p2, p0, p2, p3]:
			_stamina_imm.surface_set_color(c)
			_stamina_imm.surface_add_vertex(v)
	_stamina_imm.surface_end()
