class_name VFXManager3D
extends Node3D

## True-3D Painterly Combat VFX Manager
## Renders live Bone-Tracked 3D Katana Ribbons, Tapered Calligraphic Slash Crescents,
## 3D Cross-Slash Laceration Bursts, Directional Sparks, Impact Starbursts, Shockwave Rings,
## Dust & Sakura Camera-Facing Billboards, Ground Cracks, Boss Fireballs, and Screen-Projected Damage Typography.

var camera: Camera3D = null

var particles: Array[Dictionary] = []
var slash_arcs: Array[Dictionary] = []
var blade_ribbons: Dictionary = {}
var impact_stars: Array[Dictionary] = []
var cross_slashes: Array[Dictionary] = []
var fireballs_cache: Array[Dictionary] = []
var texts: Array[Dictionary] = []
var afterimages: Array[Dictionary] = []
var ground_cracks: Array[Dictionary] = []

var _ribbon_imm: ImmediateMesh = null
var _ribbon_mi: MeshInstance3D = null
var _puff_imm: ImmediateMesh = null
var _puff_mi: MeshInstance3D = null
var _puff_tex: ImageTexture = null
var _text_layer: CanvasLayer = null
var _text_ctrl: Control = null
var _time: float = 0.0


func _ready() -> void:
	_bake_puff_texture()

	_ribbon_imm = ImmediateMesh.new()
	var r_mat := ShaderMaterial.new()
	r_mat.shader = load("res://assets/shaders/slash_vfx_3d.gdshader")
	r_mat.set_shader_parameter("noise_tex", load("res://assets/art/canvas_grain.png"))
	r_mat.set_shader_parameter("grain_strength", 1.15)
	_ribbon_mi = MeshInstance3D.new()
	_ribbon_mi.name = "VFXRibbons3D"
	_ribbon_mi.mesh = _ribbon_imm
	_ribbon_mi.material_override = r_mat
	_ribbon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon_mi)

	_puff_imm = ImmediateMesh.new()
	var p_mat := StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.albedo_texture = _puff_tex
	p_mat.vertex_color_use_as_albedo = true
	p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_puff_mi = MeshInstance3D.new()
	_puff_mi.name = "VFXBillboards3D"
	_puff_mi.mesh = _puff_imm
	_puff_mi.material_override = p_mat
	_puff_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_puff_mi)

	_text_layer = CanvasLayer.new()
	_text_layer.name = "VFXTextLayer"
	_text_layer.layer = 8
	add_child(_text_layer)

	_text_ctrl = Control.new()
	_text_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_ctrl.draw.connect(_on_draw_text_overlay)
	_text_layer.add_child(_text_ctrl)


func _bake_puff_texture() -> void:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var dy := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
		for x in range(sz):
			var dx := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(pow(1.0 - smoothstep(0.15, 0.98, r), 1.4), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_puff_tex = ImageTexture.create_from_image(img)


func clear_all() -> void:
	particles.clear()
	slash_arcs.clear()
	blade_ribbons.clear()
	impact_stars.clear()
	cross_slashes.clear()
	fireballs_cache.clear()
	texts.clear()
	afterimages.clear()
	ground_cracks.clear()
	_rebuild_meshes()


func reset_blade_ribbon(id: StringName) -> void:
	blade_ribbons[id] = []


func append_blade_ribbon(
	id: StringName,
	base_pos: Vector2,
	tip_pos: Vector2,
	base_z: float,
	tip_z: float,
	col: Color
) -> void:
	append_blade_ribbon_3d(id, CombatMath.to_3d(base_pos, base_z), CombatMath.to_3d(tip_pos, tip_z), col)


func append_blade_ribbon_3d(
	id: StringName,
	base_3d: Vector3,
	tip_3d: Vector3,
	col: Color
) -> void:
	var arr: Array = blade_ribbons.get(id, [])
	arr.append({
		"base": base_3d,
		"tip": tip_3d,
		"color": col,
		"life": 0.18,
		"max_life": 0.18,
	})
	if arr.size() > 16:
		arr.pop_front()
	blade_ribbons[id] = arr


func add_slash_arc(
	world_pos: Vector2,
	radius: float,
	start_angle: float,
	end_angle: float,
	color: Color,
	width: float = 18.0,
	duration: float = 0.22,
	z: float = 28.0
) -> void:
	slash_arcs.append({
		"pos": world_pos,
		"z": z,
		"radius": radius,
		"start": start_angle,
		"end": end_angle,
		"color": color,
		"width": width,
		"life": duration,
		"max_life": duration,
	})


func add_ground_crack(world_pos: Vector2, radius: float, angle: float) -> void:
	ground_cracks.append({
		"pos": world_pos,
		"radius": radius,
		"angle": angle,
		"life": 6.5,
		"max_life": 6.5,
	})
	if ground_cracks.size() > 12:
		ground_cracks.pop_front()


func add_afterimage(world_pos: Vector2, facing: float, color: Color, z: float = 0.0) -> void:
	afterimages.append({
		"pos": world_pos,
		"z": z,
		"facing": facing,
		"color": color,
		"life": 0.30,
		"max_life": 0.30,
	})


func add_floating_text(
	world_pos: Vector2,
	text: String,
	color: Color,
	scale_mult: float = 1.0,
	is_callout: bool = false,
	z: float = 64.0
) -> void:
	texts.append({
		"pos": world_pos + Vector2(randf_range(-14.0, 14.0), randf_range(-6.0, 6.0)),
		"z": z,
		"vz": 56.0 if is_callout else 84.0,
		"text": text,
		"color": color,
		"scale": scale_mult,
		"is_callout": is_callout,
		"life": 1.15 if is_callout else 0.80,
		"max_life": 1.15 if is_callout else 0.80,
	})


func spawn_impact_star(
	world_pos: Vector2,
	z: float = 36.0,
	color: Color = Color(1.0, 0.92, 0.56),
	scale_mult: float = 1.0,
	duration: float = 0.16
) -> void:
	impact_stars.append({
		"pos": world_pos,
		"z": z,
		"color": color,
		"scale": scale_mult,
		"angle": randf_range(0.0, PI),
		"life": duration,
		"max_life": duration,
	})


func spawn_cross_slash_burst(
	world_pos: Vector2,
	z: float = 44.0,
	color: Color = Color(1.0, 0.86, 0.38)
) -> void:
	cross_slashes.append({
		"pos": world_pos + Vector2(randf_range(-24.0, 24.0), randf_range(-18.0, 18.0)),
		"z": z + randf_range(-8.0, 24.0),
		"color": color,
		"angle": randf_range(-0.6, 0.6),
		"length": randf_range(64.0, 96.0),
		"life": 0.24,
		"max_life": 0.24,
	})


func spawn_hit_sparks(
	world_pos: Vector2,
	color: Color,
	count: int = 16,
	speed: float = 290.0,
	z: float = 36.0,
	bias_dir: Vector2 = Vector2.ZERO
) -> void:
	for i in range(count):
		var ang := randf_range(0.0, TAU)
		var dir := Vector2(cos(ang), sin(ang))
		if bias_dir.length_squared() > 0.01:
			dir = (dir * 0.55 + bias_dir.normalized() * 0.75).normalized()
		var spd := randf_range(speed * 0.35, speed)
		particles.append({
			"kind": &"spark",
			"pos": world_pos,
			"z": z + randf_range(-8.0, 12.0),
			"vel": dir * spd,
			"vz": randf_range(65.0, 230.0),
			"gravity": 520.0,
			"size": randf_range(3.0, 6.2),
			"color": color,
			"drag": 0.90,
			"life": randf_range(0.18, 0.38),
			"max_life": 0.38,
		})


func spawn_ring(world_pos: Vector2, radius: float, color: Color, duration: float = 0.34, z: float = 6.0) -> void:
	particles.append({
		"kind": &"ring",
		"pos": world_pos,
		"z": z,
		"vel": Vector2.ZERO,
		"vz": 0.0,
		"gravity": 0.0,
		"size": radius,
		"color": color,
		"drag": 1.0,
		"life": duration,
		"max_life": duration,
	})


func spawn_embers(world_pos: Vector2, count: int = 10, color: Color = Color(1.0, 0.48, 0.16), z: float = 24.0) -> void:
	for i in range(count):
		var a := randf_range(0.0, TAU)
		var spd := randf_range(24.0, 140.0)
		particles.append({
			"kind": &"ember",
			"pos": world_pos + Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0)),
			"z": z + randf_range(0.0, 18.0),
			"vel": Vector2(cos(a), sin(a)) * spd,
			"vz": randf_range(45.0, 145.0),
			"gravity": 55.0,
			"size": randf_range(3.0, 6.0),
			"color": color,
			"drag": 0.95,
			"life": randf_range(0.35, 0.82),
			"max_life": 0.82,
		})


func spawn_dust(world_pos: Vector2, count: int = 8, color: Color = Color(0.82, 0.72, 0.52, 0.48)) -> void:
	for i in range(count):
		var a := randf_range(0.0, TAU)
		var spd := randf_range(22.0, 105.0)
		particles.append({
			"kind": &"smoke",
			"pos": world_pos + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)),
			"z": randf_range(4.0, 14.0),
			"vel": Vector2(cos(a), sin(a)) * spd,
			"vz": randf_range(20.0, 62.0),
			"gravity": 18.0,
			"size": randf_range(10.0, 22.0),
			"color": color,
			"drag": 0.91,
			"life": randf_range(0.32, 0.62),
			"max_life": 0.62,
		})


func spawn_sakura_petals(world_pos: Vector2, count: int = 20, z: float = 36.0) -> void:
	for i in range(count):
		var a := randf_range(0.0, TAU)
		var spd := randf_range(60.0, 220.0)
		particles.append({
			"kind": &"sakura",
			"pos": world_pos + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0)),
			"z": z + randf_range(-6.0, 24.0),
			"vel": Vector2(cos(a), sin(a)) * spd,
			"vz": randf_range(40.0, 145.0),
			"gravity": 105.0,
			"size": randf_range(6.0, 10.0),
			"color": Color(1.0, 0.64, 0.78) if i % 2 == 0 else Color(1.0, 0.84, 0.90),
			"drag": 0.94,
			"life": randf_range(0.50, 0.95),
			"max_life": 0.95,
		})


func render_fireballs(balls: Array[Dictionary]) -> void:
	fireballs_cache = balls.duplicate()


func step_during_hitstop(dt: float) -> void:
	_time += dt
	for i in range(impact_stars.size() - 1, -1, -1):
		impact_stars[i]["life"] = float(impact_stars[i]["life"]) - dt * 0.45
		if float(impact_stars[i]["life"]) <= 0.0:
			impact_stars.remove_at(i)
	_rebuild_meshes()


func step(dt: float) -> void:
	_time += dt
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["life"] = float(p["life"]) - dt
		if float(p["life"]) <= 0.0:
			particles.remove_at(i)
			continue
		p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * dt
		p["z"] = float(p["z"]) + float(p["vz"]) * dt
		p["vz"] = float(p["vz"]) - float(p["gravity"]) * dt
		if float(p["z"]) < 0.0:
			p["z"] = 0.0
			p["vz"] = absf(float(p["vz"])) * 0.25
		var dpow := pow(float(p["drag"]), dt * 60.0)
		p["vel"] = Vector2(p["vel"]) * dpow

	for i in range(slash_arcs.size() - 1, -1, -1):
		slash_arcs[i]["life"] = float(slash_arcs[i]["life"]) - dt
		if float(slash_arcs[i]["life"]) <= 0.0:
			slash_arcs.remove_at(i)

	for id_key in blade_ribbons.keys():
		var arr: Array = blade_ribbons[id_key]
		for j in range(arr.size() - 1, -1, -1):
			arr[j]["life"] = float(arr[j]["life"]) - dt
			if float(arr[j]["life"]) <= 0.0:
				arr.remove_at(j)

	for i in range(impact_stars.size() - 1, -1, -1):
		impact_stars[i]["life"] = float(impact_stars[i]["life"]) - dt
		if float(impact_stars[i]["life"]) <= 0.0:
			impact_stars.remove_at(i)

	for i in range(cross_slashes.size() - 1, -1, -1):
		cross_slashes[i]["life"] = float(cross_slashes[i]["life"]) - dt
		if float(cross_slashes[i]["life"]) <= 0.0:
			cross_slashes.remove_at(i)

	for i in range(texts.size() - 1, -1, -1):
		var t: Dictionary = texts[i]
		t["life"] = float(t["life"]) - dt
		if float(t["life"]) <= 0.0:
			texts.remove_at(i)
			continue
		t["z"] = float(t["z"]) + float(t["vz"]) * dt
		t["vz"] = float(t["vz"]) * pow(0.92, dt * 60.0)

	for i in range(afterimages.size() - 1, -1, -1):
		afterimages[i]["life"] = float(afterimages[i]["life"]) - dt
		if float(afterimages[i]["life"]) <= 0.0:
			afterimages.remove_at(i)

	for i in range(ground_cracks.size() - 1, -1, -1):
		ground_cracks[i]["life"] = float(ground_cracks[i]["life"]) - dt
		if float(ground_cracks[i]["life"]) <= 0.0:
			ground_cracks.remove_at(i)

	_rebuild_meshes()


func _add_quad_3d(
	imm: ImmediateMesh,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	col_a: Color, col_b: Color,
	u0: float = 0.0, u1: float = 1.0,
	v0: float = 0.0, v1: float = 1.0
) -> void:
	imm.surface_set_uv(Vector2(u0, v0)); imm.surface_set_color(col_a); imm.surface_add_vertex(a)
	imm.surface_set_uv(Vector2(u0, v1)); imm.surface_set_color(col_b); imm.surface_add_vertex(b)
	imm.surface_set_uv(Vector2(u1, v1)); imm.surface_set_color(col_b); imm.surface_add_vertex(c)
	imm.surface_set_uv(Vector2(u0, v0)); imm.surface_set_color(col_a); imm.surface_add_vertex(a)
	imm.surface_set_uv(Vector2(u1, v1)); imm.surface_set_color(col_b); imm.surface_add_vertex(c)
	imm.surface_set_uv(Vector2(u1, v0)); imm.surface_set_color(col_a); imm.surface_add_vertex(d)


func _rebuild_meshes() -> void:
	if _ribbon_imm:
		_ribbon_imm.clear_surfaces()
		var has_ribbon_tris := false
		for id_key in blade_ribbons.keys():
			if (blade_ribbons[id_key] as Array).size() >= 2:
				has_ribbon_tris = true
				break
		if not slash_arcs.is_empty() or not cross_slashes.is_empty() or not ground_cracks.is_empty() or not afterimages.is_empty():
			has_ribbon_tris = true
		for p in particles:
			if p["kind"] == &"ring":
				has_ribbon_tris = true
				break

		if has_ribbon_tris:
			_ribbon_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

			# 1. Live 3D Katana Bone-Tracked Ribbons
			for id_key in blade_ribbons.keys():
				var arr: Array = blade_ribbons[id_key]
				if arr.size() < 2:
					continue
				var n_pts := maxi(1, arr.size() - 1)
				for j in range(1, arr.size()):
					var s0: Dictionary = arr[j - 1]
					var s1: Dictionary = arr[j]
					var t := clampf(float(s1["life"]) / float(s1["max_life"]), 0.0, 1.0)
					var col: Color = s1["color"]
					var b0: Vector3 = s0["base"]
					var t0: Vector3 = s0["tip"]
					var b1: Vector3 = s1["base"]
					var t1: Vector3 = s1["tip"]
					if t0.distance_squared_to(t1) > 2.25 or b0.distance_squared_to(b1) > 2.25:
						continue
					var u0 := float(j - 1) / float(n_pts)
					var u1 := float(j) / float(n_pts)
					var mid0 := t0.lerp(b0, 0.56)
					var mid1 := t1.lerp(b1, 0.56)
					var c_in := Color(col.r, col.g, col.b, t * 0.12)
					var c_tip := Color(col.r, col.g, col.b, t * 0.92)
					_add_quad_3d(_ribbon_imm, mid0, t0, t1, mid1, c_in, c_tip, u0, u1, 0.0, 1.0)

			# 2. Tapered Calligraphic 3D Slash Crescents
			for s in slash_arcs:
				var t := clampf(float(s["life"]) / float(s["max_life"]), 0.0, 1.0)
				var center := CombatMath.to_3d(Vector2(s["pos"]), float(s["z"]))
				var r: float = float(s["radius"]) * CombatMath.SCALE_3D
				var a0: float = float(s["start"])
				var a1: float = float(s["end"])
				var max_w: float = float(s["width"]) * CombatMath.SCALE_3D * (0.55 + t * 0.85)
				var col: Color = s["color"]
				col.a = minf(1.0, t * 1.35)
				var segs := 20
				for k in range(segs):
					var u0 := float(k) / float(segs)
					var u1 := float(k + 1) / float(segs)
					var ang0 := lerpf(a0, a1, u0)
					var ang1 := lerpf(a0, a1, u1)
					var w0 := max_w * pow(sin(u0 * PI), 0.72)
					var w1 := max_w * pow(sin(u1 * PI), 0.72)
					var d0 := Vector3(cos(ang0), 0.0, sin(ang0))
					var d1 := Vector3(cos(ang1), 0.0, sin(ang1))
					var p0 := center + d0 * (r - w0 * 0.5)
					var p1 := center + d0 * (r + w0 * 0.5)
					var p2 := center + d1 * (r + w1 * 0.5)
					var p3 := center + d1 * (r - w1 * 0.5)
					_add_quad_3d(_ribbon_imm, p0, p1, p2, p3, Color(col.r, col.g, col.b, col.a * 0.18), col, u0, u1, 0.0, 1.0)

			# 3. Cross-Slash Delayed Laceration Bursts (3D crossed luminous blades!)
			for cs in cross_slashes:
				var t := clampf(float(cs["life"]) / float(cs["max_life"]), 0.0, 1.0)
				var center := CombatMath.to_3d(Vector2(cs["pos"]), float(cs["z"]))
				var half_l := float(cs["length"]) * CombatMath.SCALE_3D * (1.15 - t * 0.3)
				var hw := (0.14 * t + 0.04)
				var ang: float = float(cs["angle"])
				var col: Color = cs["color"]
				col.a = t
				for k in range(2):
					var a := ang + (1.15 if k == 1 else 0.0)
					var fwd := Vector3(cos(a), 0.35 if k == 0 else -0.35, sin(a)).normalized()
					var perp := fwd.cross(Vector3.UP).normalized() * hw
					_add_quad_3d(_ribbon_imm, center - fwd * half_l - perp, center - fwd * half_l + perp, center + fwd * half_l + perp, center + fwd * half_l - perp, col, Color(1.0, 0.98, 0.92, t))

			# 4. Ground Cracks & Afterimages & Shockwave Rings
			for c in ground_cracks:
				var t := clampf(float(c["life"]) / float(c["max_life"]), 0.0, 1.0)
				var center := CombatMath.to_3d(Vector2(c["pos"]), 2.5)
				var rad := float(c["radius"]) * CombatMath.SCALE_3D
				var base_a := float(c["angle"])
				var cc := Color(0.08, 0.06, 0.05, 0.65 * t)
				for k in range(6):
					var a := base_a + (float(k) / 6.0) * TAU + 0.2
					var d := Vector3(cos(a), 0.0, sin(a))
					var perp := Vector3(-d.z, 0.0, d.x) * 0.06
					_add_quad_3d(_ribbon_imm, center - perp, center + perp, center + d * rad + perp * 0.3, center + d * rad - perp * 0.3, cc, cc)

			for af in afterimages:
				var alpha := (float(af["life"]) / float(af["max_life"])) * 0.45
				var p3 := CombatMath.to_3d(Vector2(af["pos"]), float(af["z"]))
				var col: Color = af["color"]
				col.a = alpha
				_add_quad_3d(_ribbon_imm, p3 + Vector3(-0.35, 0.0, 0.0), p3 + Vector3(0.35, 0.0, 0.0), p3 + Vector3(0.22, 1.85, 0.0), p3 + Vector3(-0.22, 1.85, 0.0), col, Color(col.r, col.g, col.b, 0.0))

			for p in particles:
				if p["kind"] != &"ring":
					continue
				var t := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
				var center := CombatMath.to_3d(Vector2(p["pos"]), float(p["z"]))
				var cur_r := float(p["size"]) * CombatMath.SCALE_3D * (1.0 - t * 0.72)
				var rw := maxf(0.05, 0.22 * t)
				var col: Color = p["color"]
				col.a *= minf(1.0, t * 1.4)
				for k in range(24):
					var a0 := (float(k) / 24.0) * TAU
					var a1 := (float(k + 1) / 24.0) * TAU
					var d0 := Vector3(cos(a0), 0.0, sin(a0))
					var d1 := Vector3(cos(a1), 0.0, sin(a1))
					_add_quad_3d(_ribbon_imm, center + d0 * (cur_r - rw), center + d0 * (cur_r + rw), center + d1 * (cur_r + rw), center + d1 * (cur_r - rw), col, col)

			_ribbon_imm.surface_end()

	# 5. Camera-Facing Painterly Billboards (Sparks, Embers, Dust, Sakura, Impact Stars, Fireballs)
	if _puff_imm:
		_puff_imm.clear_surfaces()
		var cam_basis := camera.global_transform.basis if camera else Basis.IDENTITY
		var right := cam_basis.x
		var up := cam_basis.y
		var has_puffs := not impact_stars.is_empty() or not fireballs_cache.is_empty()
		if not has_puffs:
			for p in particles:
				if p["kind"] != &"ring":
					has_puffs = true
					break
		if has_puffs:
			_puff_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			for st in impact_stars:
				var t := clampf(float(st["life"]) / float(st["max_life"]), 0.0, 1.0)
				var c3 := CombatMath.to_3d(Vector2(st["pos"]), float(st["z"]))
				var col: Color = st["color"]
				col.a = t
				var sz := 0.85 * float(st["scale"]) * t
				_emit_billboard_diamond(_puff_imm, c3, right, up, sz * 1.6, sz * 0.35, float(st["angle"]), col)
				_emit_billboard_diamond(_puff_imm, c3, right, up, sz * 1.1, sz * 0.28, float(st["angle"]) + PI * 0.5, Color(1.0, 0.99, 0.92, t))
			for fb in fireballs_cache:
				var f3 := CombatMath.to_3d(Vector2(fb["pos"]), float(fb.get("z", 22.0)))
				_emit_billboard(_puff_imm, f3, right, up, 0.62, Color(1.0, 0.40, 0.10, 0.55))
				_emit_billboard(_puff_imm, f3, right, up, 0.36, Color(1.0, 0.82, 0.32, 0.95))
			for p in particles:
				var kind: StringName = p["kind"]
				if kind == &"ring":
					continue
				var t := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
				var p3 := CombatMath.to_3d(Vector2(p["pos"]), float(p["z"]))
				var col: Color = p["color"]
				col.a *= minf(1.0, t * 1.4)
				var sz := float(p["size"]) * CombatMath.SCALE_3D
				if kind == &"smoke":
					sz *= (1.45 - t * 0.4)
					col.a *= 0.52
				elif kind == &"ember" or kind == &"spark":
					sz *= (0.45 + t * 0.75)
				_emit_billboard(_puff_imm, p3, right, up, sz, col)
			_puff_imm.surface_end()

	if _text_ctrl:
		_text_ctrl.queue_redraw()


func _emit_billboard(imm: ImmediateMesh, c: Vector3, r: Vector3, u: Vector3, half_sz: float, col: Color) -> void:
	var rx := r * half_sz
	var uy := u * half_sz
	_add_quad_3d(imm, c - rx - uy, c + rx - uy, c + rx + uy, c - rx + uy, col, col)


func _emit_billboard_diamond(imm: ImmediateMesh, c: Vector3, r: Vector3, u: Vector3, hl: float, hw: float, ang: float, col: Color) -> void:
	var dir := (r * cos(ang) + u * sin(ang)).normalized()
	var perp := (-r * sin(ang) + u * cos(ang)).normalized()
	_add_quad_3d(imm, c - dir * hl - perp * hw, c + dir * hl - perp * hw, c + dir * hl + perp * hw, c - dir * hl + perp * hw, col, col)


func _on_draw_text_overlay() -> void:
	if camera == null or texts.is_empty():
		return
	var font := ThemeDB.fallback_font
	for t_item in texts:
		var ratio := clampf(float(t_item["life"]) / float(t_item["max_life"]), 0.0, 1.0)
		var p3 := CombatMath.to_3d(Vector2(t_item["pos"]), float(t_item["z"]))
		if camera.is_position_behind(p3):
			continue
		var screen_p := camera.unproject_position(p3)
		var col: Color = t_item["color"]
		col.a = minf(1.0, ratio * 1.7)
		var sc: float = float(t_item["scale"])
		var fsize := int((22.0 if bool(t_item["is_callout"]) else 24.0) * sc)
		var pop := 1.0 + sin(minf(1.0, (1.0 - ratio) * 4.0) * PI) * 0.14
		fsize = maxi(14, int(float(fsize) * pop))
		var txt: String = String(t_item["text"])
		_text_ctrl.draw_string(_text_ctrl.get_theme_default_font() if _text_ctrl.get_theme_default_font() else font, screen_p + Vector2(2.0, 2.0), txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, Color(0.05, 0.04, 0.03, col.a * 0.9))
		_text_ctrl.draw_string(_text_ctrl.get_theme_default_font() if _text_ctrl.get_theme_default_font() else font, screen_p, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, col)
