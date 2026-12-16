class_name ArenaEnvironment3D
extends Node3D

## True-3D Painterly Oil-Paint Forest Clearing Environment ("苍林古斗技场")
## Combines our museum-grade impasto glade ground (albedo + Sobel normal map) with
## real CC0 3D pine forest perimeter, mossy rocks, bushes, grass tufts, frontier banners,
## flickering camp bonfires, ACES Filmic chiaroscuro sunlight, SSAO, and ground reticles.

const GLADE_GROUND_SHADER := preload("res://assets/shaders/painterly_3d.gdshader")

var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var _fire_lights: Array[OmniLight3D] = []
var _lock_ring: MeshInstance3D = null
var _mouse_reticle: MeshInstance3D = null
var _time: float = 0.0


func _ready() -> void:
	_setup_lighting_and_env()
	_build_ground_floor()
	_build_perimeter_props()
	_build_reticles()


func _setup_lighting_and_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.082, 0.068)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.34, 0.36)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.55
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.70
	env.fog_enabled = true
	env.fog_light_color = Color(0.14, 0.20, 0.19)
	env.fog_light_energy = 0.72
	env.fog_density = 0.013

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	# Key Sunlight: Warm Caramel-Gold Chiaroscuro directional beam from upper-left
	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunDirectionalLight"
	sun_light.light_color = Color(1.0, 0.88, 0.70)
	sun_light.light_energy = 0.92
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun_light.shadow_bias = 0.03
	sun_light.shadow_normal_bias = 1.5
	sun_light.directional_shadow_max_distance = 42.0
	sun_light.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	add_child(sun_light)

	# Cool Pine Fill Light from opposite forest canopy
	fill_light = DirectionalLight3D.new()
	fill_light.name = "PineFillLight"
	fill_light.light_color = Color(0.42, 0.58, 0.66)
	fill_light.light_energy = 0.32
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-32.0, 145.0, 0.0)
	add_child(fill_light)


func _build_ground_floor() -> void:
	# Outer dark forest floor apron so edges blend seamlessly into fog
	var outer_mesh := PlaneMesh.new()
	outer_mesh.size = Vector2(96.0, 96.0)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = Color(0.055, 0.082, 0.062)
	outer_mat.roughness = 0.96
	var outer := MeshInstance3D.new()
	outer.name = "ForestFloorApron"
	outer.mesh = outer_mesh
	outer.material_override = outer_mat
	outer.position = Vector3(0.0, -0.04, 0.0)
	add_child(outer)

	# Central Impasto Oil-Paint Glade Ground (from our AI-painted + Sobel normal textures!)
	var plane := PlaneMesh.new()
	plane.size = Vector2(31.5, 31.5)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8

	var mat := ShaderMaterial.new()
	mat.shader = GLADE_GROUND_SHADER
	mat.set_shader_parameter("albedo_tex", load("res://assets/art/glade_ground_albedo.png"))
	mat.set_shader_parameter("normal_tex", load("res://assets/art/glade_ground_normal.png"))
	mat.set_shader_parameter("albedo_color", Color(0.78, 0.78, 0.80, 1.0))
	mat.set_shader_parameter("normal_strength", 1.15)
	mat.set_shader_parameter("roughness_val", 0.88)
	mat.set_shader_parameter("metallic_val", 0.02)
	mat.set_shader_parameter("shadow_tint", Color(0.28, 0.32, 0.36, 1.0))
	mat.set_shader_parameter("highlight_tint", Color(0.88, 0.84, 0.78, 1.0))
	mat.set_shader_parameter("rim_strength", 0.0)

	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "GladeGround"
	floor_mi.mesh = plane
	floor_mi.material_override = mat
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mi)


func _harmonize_prop_materials(node: Node, tint: Color, emissive_boost: float = 0.0) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				var sm := ShaderMaterial.new()
				sm.shader = GLADE_GROUND_SHADER
				sm.set_shader_parameter("shadow_tint", Color(0.20, 0.27, 0.30, 1.0))
				sm.set_shader_parameter("highlight_tint", Color(1.10, 0.96, 0.78, 1.0))
				sm.set_shader_parameter("rim_strength", 0.18)
				sm.set_shader_parameter("roughness_val", 0.84)
				if orig is StandardMaterial3D:
					var std := orig as StandardMaterial3D
					sm.set_shader_parameter("albedo_color", std.albedo_color * tint)
					if std.albedo_texture:
						sm.set_shader_parameter("albedo_tex", std.albedo_texture)
					if std.emission_enabled or std.emission.get_luminance() > 0.25:
						sm.set_shader_parameter("emissive_color", std.emission if std.emission_enabled else Color(1.0, 0.56, 0.18))
						sm.set_shader_parameter("emissive_strength", maxf(1.2, emissive_boost))
				else:
					sm.set_shader_parameter("albedo_color", tint)
				mi.set_surface_override_material(s, sm)
	for child in node.get_children():
		_harmonize_prop_materials(child, tint, emissive_boost)


func _build_perimeter_props() -> void:
	var props_root := Node3D.new()
	props_root.name = "GladeProps"
	add_child(props_root)

	var pine_scenes: Array[PackedScene] = [
		load("res://assets/models/env/PineTree_1.glb"),
		load("res://assets/models/env/PineTree_2.glb"),
		load("res://assets/models/env/PineTree_3.glb"),
		load("res://assets/models/env/PineTree_4.glb"),
	]
	var rock_scenes: Array[PackedScene] = [
		load("res://assets/models/env/Rock_Moss_1.glb"),
		load("res://assets/models/env/Rock_Moss_2.glb"),
		load("res://assets/models/env/Rock_Moss_3.glb"),
		load("res://assets/models/env/Rock_1.glb"),
	]
	var bush_scene: PackedScene = load("res://assets/models/env/Bush_1.glb")
	var grass_scenes: Array[PackedScene] = [
		load("res://assets/models/env/Grass.glb"),
		load("res://assets/models/env/Grass_2.glb"),
	]
	var bonfire_scene: PackedScene = load("res://assets/models/env/Bonfire_Lit.glb")
	var banner_scene: PackedScene = load("res://assets/models/env/Banner.glb")

	var rng := RandomNumberGenerator.new()
	rng.seed = 42081

	# 1. Perimeter Pine Forest Canopy (keep southern front camera corridor open!)
	for i in range(30):
		var ang := (float(i) / 30.0) * TAU + rng.randf_range(-0.08, 0.08)
		# Open sightline window toward camera (+Z = angle +PI/2 in XZ plane)
		var cam_diff := absf(CombatMath.angle_diff(ang, PI * 0.5))
		var r := rng.randf_range(13.8, 19.8)
		if cam_diff < 0.72:
			r += 7.5
		var pos := Vector3(cos(ang) * r, -0.05, sin(ang) * r)
		var sc_idx := i % pine_scenes.size()
		var tree := pine_scenes[sc_idx].instantiate() as Node3D
		var s := rng.randf_range(2.3, 3.4)
		tree.position = pos
		tree.rotation.y = rng.randf_range(0.0, TAU)
		tree.scale = Vector3(s, s * rng.randf_range(0.92, 1.16), s)
		_harmonize_prop_materials(tree, Color(0.86, 0.94, 0.84))
		props_root.add_child(tree)

	# 2. Mossy Boulders ringing the battleground edge
	for i in range(18):
		var ang := (float(i) / 18.0) * TAU + 0.14
		var cam_diff := absf(CombatMath.angle_diff(ang, PI * 0.5))
		var r := rng.randf_range(12.2, 15.2) + (3.8 if cam_diff < 0.65 else 0.0)
		var rock := rock_scenes[i % rock_scenes.size()].instantiate() as Node3D
		var s := rng.randf_range(1.9, 3.1)
		rock.position = Vector3(cos(ang) * r, -0.06, sin(ang) * r)
		rock.rotation.y = rng.randf_range(0.0, TAU)
		rock.scale = Vector3(s, s * rng.randf_range(0.82, 1.2), s)
		_harmonize_prop_materials(rock, Color(0.88, 0.90, 0.86))
		props_root.add_child(rock)

	# 3. Bushes & 3D Grass Tufts around outer edge of arena
	for i in range(34):
		var ang := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(10.8, 14.8)
		var use_bush := (i % 4 == 0)
		var prop: Node3D = (bush_scene if use_bush else grass_scenes[i % grass_scenes.size()]).instantiate() as Node3D
		var s := rng.randf_range(1.2, 1.8) if use_bush else rng.randf_range(0.75, 1.15)
		prop.position = Vector3(cos(ang) * r, -0.02, sin(ang) * r)
		prop.rotation.y = rng.randf_range(0.0, TAU)
		prop.scale = Vector3(s, s, s)
		_harmonize_prop_materials(prop, Color(0.86, 0.92, 0.78))
		props_root.add_child(prop)

	# 4. 4 Frontier Camp Braziers (3D Bonfire_Lit + warm flickering OmniLight3D) & Banners
	var brazier_world_spots: Array[Vector2] = [
		Vector2(-375.0, -250.0),
		Vector2(380.0, -245.0),
		Vector2(-390.0, 225.0),
		Vector2(385.0, 230.0),
	]
	for idx in range(brazier_world_spots.size()):
		var p3 := CombatMath.to_3d(brazier_world_spots[idx], 0.0)
		var bf := bonfire_scene.instantiate() as Node3D
		bf.position = p3
		bf.scale = Vector3(2.8, 2.8, 2.8)
		_harmonize_prop_materials(bf, Color(1.0, 0.95, 0.90), 1.4)
		props_root.add_child(bf)

		var ol := OmniLight3D.new()
		ol.position = p3 + Vector3(0.0, 1.35, 0.0)
		ol.light_color = Color(1.0, 0.56, 0.22)
		ol.light_energy = 1.4
		ol.omni_range = 7.5
		ol.omni_attenuation = 1.4
		props_root.add_child(ol)
		_fire_lights.append(ol)

		var bn := banner_scene.instantiate() as Node3D
		bn.position = p3 + (p3.normalized() * 1.15)
		bn.rotation.y = atan2(-p3.x, -p3.z)
		bn.scale = Vector3(3.4, 3.6, 3.4)
		_harmonize_prop_materials(bn, Color(0.82, 0.34, 0.26) if idx % 2 == 0 else Color(0.28, 0.44, 0.72))
		props_root.add_child(bn)

	# 5. Weathered Ruin Monolith Pillars framing the ancient glade
	var pillar_angles := [-2.35, -1.70, -1.15, -0.55, 2.55, 0.45]
	for pi in range(pillar_angles.size()):
		var pang: float = pillar_angles[pi]
		var pr: float = 13.6 + float(pi % 2) * 1.2
		var p_node := MeshInstance3D.new()
		var p_mesh := BoxMesh.new()
		var ph := 3.2 + float(pi % 3) * 1.15
		p_mesh.size = Vector3(0.95, ph, 0.95)
		p_node.mesh = p_mesh
		var p_mat := ShaderMaterial.new()
		p_mat.shader = GLADE_GROUND_SHADER
		p_mat.set_shader_parameter("albedo_color", Color(0.26, 0.28, 0.25))
		p_mat.set_shader_parameter("roughness_val", 0.90)
		p_mat.set_shader_parameter("rim_strength", 0.14)
		p_mat.set_shader_parameter("shadow_tint", Color(0.14, 0.18, 0.20))
		p_node.material_override = p_mat
		p_node.position = Vector3(cos(pang) * pr, ph * 0.42, sin(pang) * pr)
		p_node.rotation = Vector3(rng.randf_range(-0.08, 0.08), pang + 0.4, rng.randf_range(-0.10, 0.10))
		props_root.add_child(p_node)


func _build_reticles() -> void:
	var lock_torus := TorusMesh.new()
	lock_torus.inner_radius = 1.48
	lock_torus.outer_radius = 1.62
	lock_torus.rings = 32
	var lock_mat := StandardMaterial3D.new()
	lock_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lock_mat.albedo_color = Color(1.0, 0.80, 0.28, 0.82)
	lock_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lock_ring = MeshInstance3D.new()
	_lock_ring.name = "LockOnRing"
	_lock_ring.mesh = lock_torus
	_lock_ring.material_override = lock_mat
	_lock_ring.scale = Vector3(1.0, 0.15, 1.0)
	_lock_ring.visible = false
	add_child(_lock_ring)

	var m_torus := TorusMesh.new()
	m_torus.inner_radius = 0.26
	m_torus.outer_radius = 0.34
	m_torus.rings = 24
	var m_mat := StandardMaterial3D.new()
	m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_mat.albedo_color = Color(0.98, 0.88, 0.56, 0.65)
	m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mouse_reticle = MeshInstance3D.new()
	_mouse_reticle.name = "MouseReticle"
	_mouse_reticle.mesh = m_torus
	_mouse_reticle.material_override = m_mat
	_mouse_reticle.scale = Vector3(1.0, 0.15, 1.0)
	_mouse_reticle.visible = false
	add_child(_mouse_reticle)


func step(dt: float) -> void:
	_time += dt
	for i in range(_fire_lights.size()):
		var l := _fire_lights[i]
		l.light_energy = 1.35 + sin(_time * 6.5 + float(i) * 1.7) * 0.28 + sin(_time * 14.2 + float(i)) * 0.12


func update_lock_on_indicator(active: bool, boss_pos: Vector2, _dt: float) -> void:
	if _lock_ring == null:
		return
	_lock_ring.visible = active
	if active:
		_lock_ring.position = CombatMath.to_3d(boss_pos, 3.0)
		var pulse := 1.0 + sin(_time * 4.5) * 0.06
		_lock_ring.scale = Vector3(pulse, 0.15, pulse)


func update_mouse_reticle(active: bool, mouse_pos: Vector2, _dt: float) -> void:
	if _mouse_reticle == null:
		return
	_mouse_reticle.visible = active
	if active:
		_mouse_reticle.position = CombatMath.to_3d(mouse_pos, 2.5)
