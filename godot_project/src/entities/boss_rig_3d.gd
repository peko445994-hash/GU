class_name BossRig3D
extends Node3D

## True-3D 99-Bone Obsidian-Crimson Winged Dragon Boss ("炽镰龙·苍林暴君")
## Merges 11 dedicated CC0 Dragon Skeletal Animations + Procedural Tail-Whip Coil Overrides,
## Built-In Horn Break Scaling, Articulated Molten Scythe Tail on tail_6, and Grounded Severed Tail Prop.

const DRAGON_SCENE := preload("res://assets/models/boss/dragon_model.glb")
const PAINTERLY_SHADER := preload("res://assets/shaders/painterly_3d.gdshader")
const MODEL_SCALE: float = 1.46 # Commanding ~11.7m wingspan wyvern predator towering over Hunter

const DRAGON_ANIMS := {
	&"idle": "res://assets/models/boss/anims/idle.glb",
	&"walk": "res://assets/models/boss/anims/walk.glb",
	&"attack": "res://assets/models/boss/anims/attack.glb",
	&"fire_breath": "res://assets/models/boss/anims/fire-breath.glb",
	&"roar": "res://assets/models/boss/anims/roar.glb",
	&"hurt": "res://assets/models/boss/anims/hurt.glb",
	&"take_off": "res://assets/models/boss/anims/take-off.glb",
	&"fly_flap": "res://assets/models/boss/anims/fly-flap.glb",
	&"fly_glide": "res://assets/models/boss/anims/fly-glide.glb",
	&"land": "res://assets/models/boss/anims/land.glb",
	&"death": "res://assets/models/boss/anims/death.glb",
}

const LOOP_ANIMS := [&"idle", &"walk", &"fly_flap", &"fly_glide"]

var model_root: Node3D = null
var skeleton: Skeleton3D = null
var anim_player: AnimationPlayer = null
var scythe_attach: Node3D = null
var horns_group: Node3D = null # Kept for compatibility with structural break checks
var severed_prop: Node3D = null

var _body_mats: Array[ShaderMaterial] = []
var _scythe_mat: ShaderMaterial = null

var _tail_bone_indices: Array[int] = []
var _tail_stump_indices: Array[int] = []
var _horn_bone_indices: Array[int] = []

var _telegraph_imm: ImmediateMesh = null
var _telegraph_mat: StandardMaterial3D = null
var _telegraph_mi: MeshInstance3D = null

var _current_clip: StringName = &""
var _hitstop_phase: float = 0.0
var _recoil_offset: Vector3 = Vector3.ZERO
var _flash_val: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	model_root = DRAGON_SCENE.instantiate() as Node3D
	model_root.name = "DragonModel"
	model_root.scale = Vector3(MODEL_SCALE, MODEL_SCALE, MODEL_SCALE)
	add_child(model_root)

	skeleton = model_root.find_child("Skeleton3D", true, false) as Skeleton3D
	_setup_animations()
	_apply_dragon_shader(model_root)

	if skeleton:
		for bn in ["tail_1", "tail_2", "tail_3", "tail_4", "tail_5", "tail_6"]:
			var bi := skeleton.find_bone(bn)
			if bi >= 0:
				_tail_bone_indices.append(bi)
		for bn in ["tail_5", "tail_6", "tail_tip"]:
			var bi := skeleton.find_bone(bn)
			if bi >= 0:
				_tail_stump_indices.append(bi)
		for bn in ["horn_base_l", "horn_base_r"]:
			var bi := skeleton.find_bone(bn)
			if bi >= 0:
				_horn_bone_indices.append(bi)

		# Logical horns proxy node + physical articulated Scythe attached cleanly to tail_6
		horns_group = Node3D.new()
		horns_group.name = "WyvernHornsProxy"
		skeleton.add_child(horns_group)

		var tail_slot := BoneAttachment3D.new()
		tail_slot.name = "DragonTailScytheSlot"
		tail_slot.bone_name = &"tail_6"
		skeleton.add_child(tail_slot)

		scythe_attach = Node3D.new()
		scythe_attach.name = "ScytheBladeAttach"
		# On dragon tail_6, +Y points straight backward along tail tip and +Z points upward
		scythe_attach.rotation_degrees = Vector3(12.0, 0.0, 0.0)
		tail_slot.add_child(scythe_attach)

		_scythe_mat = _make_shader_mat(Color(0.24, 0.24, 0.28), 0.34, 0.72, Color(1.0, 0.44, 0.10))
		var blade_mi := MeshInstance3D.new()
		blade_mi.mesh = _build_scythe_blade_mesh()
		blade_mi.material_override = _scythe_mat
		scythe_attach.add_child(blade_mi)

	# Grounded Severed Tail Carve Prop
	severed_prop = Node3D.new()
	severed_prop.name = "SeveredTail3D"
	severed_prop.visible = false
	var stub := MeshInstance3D.new()
	var smesh := CylinderMesh.new()
	smesh.top_radius = 0.16; smesh.bottom_radius = 0.24; smesh.height = 0.65
	stub.mesh = smesh
	stub.material_override = _make_shader_mat(Color(0.26, 0.22, 0.24), 0.78, 0.08, Color(0.95, 0.45, 0.2))
	stub.rotation_degrees = Vector3(0, 0, 88)
	severed_prop.add_child(stub)
	var sev_blade := MeshInstance3D.new()
	sev_blade.mesh = _build_scythe_blade_mesh()
	sev_blade.material_override = _scythe_mat
	sev_blade.position = Vector3(0.35, 0.05, 0.0)
	sev_blade.rotation_degrees = Vector3(25, 0, -78)
	severed_prop.add_child(sev_blade)
	add_child(severed_prop)

	_setup_telegraph_mesh()

	if anim_player and anim_player.has_animation(&"idle"):
		anim_player.play(&"idle")
		_current_clip = &"idle"


func _setup_animations() -> void:
	anim_player = model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player == null:
		anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		model_root.add_child(anim_player)

	var lib := AnimationLibrary.new()
	var skel_rel := String(model_root.get_path_to(skeleton)) if skeleton else "Armature/Skeleton3D"

	for clip_key in DRAGON_ANIMS.keys():
		var path: String = DRAGON_ANIMS[clip_key]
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
		for ti in range(anim.get_track_count()):
			var tp := String(anim.track_get_path(ti))
			var colon := tp.find(":")
			var bone_suffix := tp.substr(colon) if colon >= 0 else ""
			if colon >= 0:
				anim.track_set_path(ti, NodePath(skel_rel + bone_suffix))
			if anim.track_get_type(ti) == Animation.TYPE_POSITION_3D and bone_suffix == ":root":
				for ki in range(anim.track_get_key_count(ti)):
					var pv: Vector3 = anim.track_get_key_value(ti, ki)
					anim.track_set_key_value(ti, ki, Vector3(0.0, pv.y, 0.0))
		anim.loop_mode = Animation.LOOP_LINEAR if clip_key in LOOP_ANIMS else Animation.LOOP_NONE
		lib.add_animation(clip_key, anim)

	if anim_player.has_animation_library(&""):
		anim_player.remove_animation_library(&"")
	anim_player.add_animation_library(&"", lib)


func _make_shader_mat(col: Color, rough: float, metal: float, rim_col: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = PAINTERLY_SHADER
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("albedo_lift", Vector3(0.14, 0.11, 0.12))
	sm.set_shader_parameter("roughness_val", rough)
	sm.set_shader_parameter("metallic_val", metal)
	sm.set_shader_parameter("shadow_tint", Color(0.32, 0.38, 0.44, 1.0))
	sm.set_shader_parameter("highlight_tint", Color(1.08, 0.96, 0.84, 1.0))
	sm.set_shader_parameter("rim_color", rim_col)
	sm.set_shader_parameter("rim_strength", 0.42)
	return sm


func _apply_dragon_shader(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				var sm := _make_shader_mat(Color(1.0, 1.0, 1.0), 0.72, 0.14, Color(1.0, 0.62, 0.28))
				if orig is StandardMaterial3D:
					var std := orig as StandardMaterial3D
					sm.set_shader_parameter("albedo_color", std.albedo_color)
					if std.albedo_texture != null:
						sm.set_shader_parameter("albedo_tex", std.albedo_texture)
					if std.normal_texture != null:
						sm.set_shader_parameter("normal_tex", std.normal_texture)
						sm.set_shader_parameter("normal_strength", 0.90)
				mi.set_surface_override_material(s, sm)
				_body_mats.append(sm)
	for child in node.get_children():
		_apply_dragon_shader(child)


func _build_scythe_blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 14
	var arc := PackedVector3Array()
	for i in range(rings + 1):
		var u := float(i) / float(rings)
		var y := u * 1.65
		var bend := sin(u * PI * 0.72) * 0.40 + pow(u, 2.2) * 0.54
		var thick := 0.11 * (1.0 - u * 0.78)
		var width := (0.24 + sin(u * PI) * 0.18) * (1.0 - u * 0.82)
		var tooth := 0.09 if (i % 3 == 1 and u > 0.25 and u < 0.85) else 0.0
		var center := Vector3(0.0, y, bend)
		arc.append(center + Vector3(-thick, 0.0, 0.0))
		arc.append(center + Vector3(0.0, 0.0, width + tooth))
		arc.append(center + Vector3(thick, 0.0, 0.0))
		arc.append(center + Vector3(0.0, 0.0, -width * 0.65))

	for i in range(rings):
		var r0 := i * 4
		var r1 := (i + 1) * 4
		for k in range(4):
			var kn := (k + 1) % 4
			var a := arc[r0 + k]
			var b := arc[r0 + kn]
			var c := arc[r1 + kn]
			var d := arc[r1 + k]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
	st.generate_normals()
	return st.commit()


func _setup_telegraph_mesh() -> void:
	_telegraph_imm = ImmediateMesh.new()
	_telegraph_mat = StandardMaterial3D.new()
	_telegraph_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_mat.vertex_color_use_as_albedo = true
	_telegraph_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_telegraph_mi = MeshInstance3D.new()
	_telegraph_mi.name = "BossTelegraph3D"
	_telegraph_mi.mesh = _telegraph_imm
	_telegraph_mi.material_override = _telegraph_mat
	_telegraph_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_telegraph_mi)


func _play_anim(clip: StringName, blend: float = 0.14, speed: float = 1.0, force_restart: bool = false) -> void:
	if anim_player == null or not anim_player.has_animation(clip):
		return
	if force_restart or _current_clip != clip:
		_current_clip = clip
		anim_player.play(clip, blend, speed)
	else:
		anim_player.speed_scale = speed


func step_hitstop_vibration(boss: IgnisScytheBoss, dt: float) -> void:
	_hitstop_phase += dt * 66.0
	if anim_player:
		anim_player.speed_scale = 0.0
	if model_root:
		model_root.position.x = sin(_hitstop_phase) * 0.06
	_update_materials(boss, dt)


func sync_from_boss(boss: IgnisScytheBoss, dt: float) -> void:
	if model_root == null:
		return
	_time += dt

	var local_recoil := Vector3(boss.hit_recoil_vec.x, 0.0, boss.hit_recoil_vec.y) * CombatMath.SCALE_3D * 0.45
	_recoil_offset = _recoil_offset.lerp(local_recoil, minf(1.0, dt * 16.0))
	var sq := boss.hit_squash * 0.18
	model_root.position = _recoil_offset
	model_root.scale = Vector3(MODEL_SCALE * (1.0 + sq), MODEL_SCALE * (1.0 - sq), MODEL_SCALE * (1.0 + sq))
	model_root.rotation = Vector3.ZERO

	var spd_scale := 1.18 if boss.enraged else (0.76 if boss.exhausted else 1.0)
	var extra_tail_yaw := 0.0
	match boss.state:
		&"idle":
			_play_anim(&"idle", 0.18, 0.92 * spd_scale)
		&"stalk":
			_play_anim(&"walk", 0.16, (1.42 if boss.enraged else 1.12) * spd_scale)
		&"windup":
			var prog := clampf(1.0 - boss.state_timer / maxf(0.05, boss.windup_duration), 0.0, 1.0)
			if boss.current_attack == &"roar":
				_play_anim(&"roar", 0.12, 1.1 * spd_scale)
			elif boss.current_attack == &"fireball":
				_play_anim(&"fire_breath", 0.12, 1.0 * spd_scale)
			elif boss.current_attack == &"tailSlam":
				_play_anim(&"take_off", 0.10, 0.95 * spd_scale)
			elif boss.current_attack in [&"tailSweep", &"biteSpin"]:
				_play_anim(&"attack", 0.12, 0.62 * spd_scale)
				extra_tail_yaw = -1.15 * prog
			else:
				_play_anim(&"attack", 0.10, 0.78 * spd_scale)
		&"active":
			if boss.current_attack == &"roar":
				_play_anim(&"roar", 0.10, 1.2 * spd_scale)
			elif boss.current_attack == &"fireball":
				_play_anim(&"fire_breath", 0.08, 1.25 * spd_scale)
			elif boss.current_attack == &"tailSlam":
				_play_anim(&"land", 0.06, 1.45 * spd_scale)
			elif boss.current_attack in [&"tailSweep", &"biteSpin"]:
				_play_anim(&"attack", 0.08, 1.45 * spd_scale)
				var act_p := clampf(1.0 - boss.state_timer / 0.25, 0.0, 1.0)
				extra_tail_yaw = lerpf(-1.15, 1.35, act_p)
			else:
				_play_anim(&"attack", 0.08, 1.35 * spd_scale)
		&"recover":
			_play_anim(&"idle", 0.18, 1.05)
		&"flinch":
			_play_anim(&"hurt", 0.08, 1.1)
		&"topple", &"dead":
			_play_anim(&"death", 0.18, 0.85)

	# Apply procedural skeletal tail-whip & anatomical break overrides AFTER AnimationPlayer ticks
	if skeleton:
		var tail_seg := 0
		for bi in _tail_bone_indices:
			var base_rot := skeleton.get_bone_pose_rotation(bi)
			if absf(extra_tail_yaw) > 0.01:
				var seg_yaw := extra_tail_yaw * (0.28 + float(tail_seg) * 0.04)
				skeleton.set_bone_pose_rotation(bi, base_rot * Quaternion(Vector3.RIGHT, seg_yaw))
			tail_seg += 1

		var horn_sc := Vector3(0.34, 0.34, 0.34) if boss.head_broken else Vector3.ONE
		for bi in _horn_bone_indices:
			skeleton.set_bone_pose_scale(bi, horn_sc)

		var stump_sc := Vector3(0.24, 0.24, 0.24) if boss.tail_severed else Vector3.ONE
		for bi in _tail_stump_indices:
			skeleton.set_bone_pose_scale(bi, stump_sc)

	if horns_group:
		horns_group.visible = not boss.head_broken
	if scythe_attach:
		scythe_attach.visible = not boss.tail_severed
	if severed_prop:
		severed_prop.visible = boss.tail_severed and not boss.severed_tail_carved
		if severed_prop.visible:
			severed_prop.global_position = CombatMath.to_3d(boss.severed_tail_pos, 4.0)

	if boss.vfx:
		boss.vfx.render_fireballs(boss.fireballs)

	_update_materials(boss, dt)
	_update_telegraphs(boss)


func _update_materials(boss: IgnisScytheBoss, dt: float) -> void:
	_flash_val = lerpf(_flash_val, 1.0 if boss.hit_flash_timer > 0.04 else 0.0, minf(1.0, dt * 32.0))
	var rage_em := (0.24 + 0.12 * sin(_time * 6.0)) if boss.enraged else 0.0
	for sm in _body_mats:
		sm.set_shader_parameter("hit_flash", _flash_val)
		sm.set_shader_parameter("emissive_color", Color(1.0, 0.34, 0.10))
		sm.set_shader_parameter("emissive_strength", rage_em)
	if _scythe_mat:
		_scythe_mat.set_shader_parameter("hit_flash", _flash_val)
		var heat_str := 1.60 + 0.40 * sin(_time * 10.0) if boss.tail_heated else (0.70 if boss.enraged else 0.42 + 0.08 * sin(_time * 4.0))
		_scythe_mat.set_shader_parameter("emissive_color", Color(1.0, 0.42, 0.08))
		_scythe_mat.set_shader_parameter("emissive_strength", heat_str)


func _update_telegraphs(boss: IgnisScytheBoss) -> void:
	if _telegraph_imm == null or _telegraph_mi == null:
		return
	_telegraph_imm.clear_surfaces()
	if boss.state != &"windup" or not bool(GameState.tuning.get("show_telegraphs", true)):
		_telegraph_mi.visible = false
		return

	_telegraph_mi.visible = true
	var prog := clampf(1.0 - boss.state_timer / maxf(0.05, boss.windup_duration), 0.0, 1.0)
	var inner_c := Color(1.0, 0.36, 0.12, 0.025 + 0.05 * prog)
	var rim_c := Color(1.0, 0.50, 0.18, 0.34 + 0.38 * prog)
	var atk := boss.current_attack

	if atk in [&"biteSpin", &"roar", &"tailSweep"]:
		var r_world := 215.0 if atk == &"biteSpin" else (275.0 if atk == &"roar" else 195.0)
		var r := r_world * CombatMath.SCALE_3D
		var r_in := maxf(0.2, r - 0.14)
		_telegraph_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(28):
			var a0 := (float(i) / 28.0) * TAU
			var a1 := (float(i + 1) / 28.0) * TAU
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			_telegraph_imm.surface_set_color(inner_c)
			_telegraph_imm.surface_add_vertex(Vector3(0.0, 0.05, 0.0))
			_telegraph_imm.surface_set_color(inner_c)
			_telegraph_imm.surface_add_vertex(Vector3(d0.x * r_in, 0.05, d0.z * r_in))
			_telegraph_imm.surface_set_color(inner_c)
			_telegraph_imm.surface_add_vertex(Vector3(d1.x * r_in, 0.05, d1.z * r_in))
			var o0 := Vector3(d0.x * r_in, 0.06, d0.z * r_in)
			var o1 := Vector3(d0.x * r, 0.06, d0.z * r)
			var o2 := Vector3(d1.x * r, 0.06, d1.z * r)
			var o3 := Vector3(d1.x * r_in, 0.06, d1.z * r_in)
			for v in [o0, o1, o2, o0, o2, o3]:
				_telegraph_imm.surface_set_color(rim_c)
				_telegraph_imm.surface_add_vertex(v)
		_telegraph_imm.surface_end()
	elif atk in [&"tailSlam", &"lungeBite"]:
		var len_r := (250.0 if atk == &"lungeBite" else 210.0) * CombatMath.SCALE_3D
		var hw := (56.0 if atk == &"lungeBite" else 76.0) * CombatMath.SCALE_3D
		var bw := 0.12
		var p0 := Vector3(-hw, 0.05, 0.0)
		var p1 := Vector3( hw, 0.05, 0.0)
		var p2 := Vector3( hw, 0.05, len_r)
		var p3 := Vector3(-hw, 0.05, len_r)
		_telegraph_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [p0, p1, p2, p0, p2, p3]:
			_telegraph_imm.surface_set_color(inner_c)
			_telegraph_imm.surface_add_vertex(v)
		var strips := [
			[Vector3(-hw, 0.06, 0.0), Vector3(-hw + bw, 0.06, 0.0), Vector3(-hw + bw, 0.06, len_r), Vector3(-hw, 0.06, len_r)],
			[Vector3(hw - bw, 0.06, 0.0), Vector3(hw, 0.06, 0.0), Vector3(hw, 0.06, len_r), Vector3(hw - bw, 0.06, len_r)],
			[Vector3(-hw, 0.06, len_r - bw), Vector3(hw, 0.06, len_r - bw), Vector3(hw, 0.06, len_r), Vector3(-hw, 0.06, len_r)],
			[Vector3(-hw, 0.06, 0.0), Vector3(hw, 0.06, 0.0), Vector3(hw, 0.06, bw), Vector3(-hw, 0.06, bw)],
		]
		for st in strips:
			for v in [st[0], st[1], st[2], st[0], st[2], st[3]]:
				_telegraph_imm.surface_set_color(rim_c)
				_telegraph_imm.surface_add_vertex(v)
		_telegraph_imm.surface_end()
