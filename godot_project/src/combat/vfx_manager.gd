class_name VFXManager
extends Node2D

## High-Craft Painterly 2.5D Combat VFX Manager
## Renders tilted 2.5D katana crescent ribbons, directional friction/impact sparks,
## sunlit dust billows, sakura petals, standing silhouette afterimages, shockwave rings,
## and bold floating damage & callout numbers with crisp pop animation.

var particles: Array[Dictionary] = []
var slash_arcs: Array[Dictionary] = []
var texts: Array[Dictionary] = []
var afterimages: Array[Dictionary] = []
var ground_cracks: Array[Dictionary] = []


func clear_all() -> void:
	particles.clear()
	slash_arcs.clear()
	texts.clear()
	afterimages.clear()
	ground_cracks.clear()
	queue_redraw()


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
			"size": randf_range(2.6, 5.6),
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
			"size": randf_range(2.5, 5.2),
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
			"z": randf_range(2.0, 12.0),
			"vel": Vector2(cos(a), sin(a)) * spd,
			"vz": randf_range(20.0, 62.0),
			"gravity": 18.0,
			"size": randf_range(9.0, 20.0),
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
			"size": randf_range(5.0, 9.0),
			"color": Color(1.0, 0.64, 0.78) if i % 2 == 0 else Color(1.0, 0.84, 0.90),
			"drag": 0.94,
			"life": randf_range(0.50, 0.95),
			"max_life": 0.95,
		})


func step(dt: float) -> void:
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

	queue_redraw()


func _draw() -> void:
	# 1. Impact Ground Cracks (heavy slams leave cracked stones!)
	for c in ground_cracks:
		var t := clampf(float(c["life"]) / float(c["max_life"]), 0.0, 1.0)
		var iso := CombatMath.to_iso(Vector2(c["pos"]), 0.0)
		var rad: float = float(c["radius"])
		var base_a: float = float(c["angle"])
		for k in range(6):
			var a := base_a + (float(k) / 6.0) * TAU + 0.2
			var p2 := iso + Vector2(cos(a) * rad, sin(a) * rad * CombatMath.ISO_Y)
			draw_line(iso, p2, Color(0.11, 0.09, 0.07, 0.65 * t), 3.0, true)

	# 2. Standing 3/4 Silhouette Afterimages (J-Evade & Valor Step)
	for a in afterimages:
		var alpha := (float(a["life"]) / float(a["max_life"])) * 0.56
		var iso := CombatMath.to_iso(Vector2(a["pos"]), float(a["z"]))
		var dir_x := 1.0 if cos(float(a["facing"])) >= 0.0 else -1.0
		var col: Color = a["color"]
		col.a = alpha
		var poly := PackedVector2Array([
			iso + Vector2(-dir_x * 20.0, -6.0),
			iso + Vector2(-dir_x * 10.0, -40.0),
			iso + Vector2(dir_x * 10.0, -44.0),
			iso + Vector2(dir_x * 12.0, -18.0),
			iso + Vector2(dir_x * 6.0, 0.0),
			iso + Vector2(-dir_x * 10.0, 0.0),
		])
		draw_colored_polygon(poly, col)
		draw_circle(iso + Vector2(dir_x * 2.0, -48.0), 8.0, col)

	# 3. 2.5D Oblique Tilted Katana Crescent Slash Ribbons!
	for s in slash_arcs:
		var t := clampf(float(s["life"]) / float(s["max_life"]), 0.0, 1.0)
		var center := CombatMath.to_iso(Vector2(s["pos"]), float(s["z"]))
		var r: float = float(s["radius"])
		var a0: float = float(s["start"])
		var a1: float = float(s["end"])
		var w: float = float(s["width"]) * (0.55 + t * 0.85)
		var col: Color = s["color"]
		col.a = minf(1.0, t * 1.45)

		var segs := 22
		var pts := PackedVector2Array()
		for k in range(segs + 1):
			var u := float(k) / float(segs)
			var ang := lerpf(a0, a1, u)
			pts.append(center + Vector2(cos(ang) * r, sin(ang) * r * CombatMath.ISO_Y))

		# Outer painterly glow ribbon
		var outer_col := col
		outer_col.a *= 0.42
		draw_polyline(pts, outer_col, w * 1.55, true)
		# Main colored crescent
		draw_polyline(pts, col, w, true)
		# Razor bright core
		var core_col := Color(1.0, 0.98, 0.92, minf(1.0, t * 1.5))
		draw_polyline(pts, core_col, maxf(2.5, w * 0.34 * t), true)

	# 4. 3D-Elevated Particles & Isometric Shockwave Rings
	for p in particles:
		var t := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var iso := CombatMath.to_iso(Vector2(p["pos"]), float(p["z"]))
		var col: Color = p["color"]
		col.a *= minf(1.0, t * 1.35)
		var kind: StringName = p["kind"]

		if kind == &"ring":
			var cur_r: float = float(p["size"]) * (1.0 - t * 0.72)
			var ring_pts := PackedVector2Array()
			for k in range(29):
				var ang := (float(k) / 28.0) * TAU
				ring_pts.append(iso + Vector2(cos(ang) * cur_r, sin(ang) * cur_r * CombatMath.ISO_Y))
			draw_polyline(ring_pts, col, maxf(2.0, 7.5 * t), true)
		elif kind == &"spark":
			var vel: Vector2 = p["vel"]
			var vz: float = float(p["vz"])
			var tail := iso - Vector2(vel.x, vel.y * CombatMath.ISO_Y - vz) * 0.036
			draw_line(iso, tail, col, float(p["size"]) * 0.78, true)
		elif kind == &"smoke":
			draw_circle(iso, float(p["size"]) * (1.55 - t * 0.55), col)
		else:
			draw_circle(iso, maxf(1.5, float(p["size"]) * t), col)

	# 5. Bold Floating Damage Numbers & Combat Callouts
	var font := ThemeDB.fallback_font
	if font:
		for ft in texts:
			var t := clampf(float(ft["life"]) / float(ft["max_life"]), 0.0, 1.0)
			var pop := 1.0 + (t - 0.85) * 2.4 if t > 0.85 else 1.0
			var base_sz := 20.0 if bool(ft["is_callout"]) else 23.0
			var fsize := int(roundf(base_sz * float(ft["scale"]) * pop))
			var iso := CombatMath.to_iso(Vector2(ft["pos"]), float(ft["z"]))
			var txt: String = str(ft["text"])
			var col: Color = ft["color"]
			var alpha := minf(1.0, t * 2.2)
			col.a = alpha
			var outline := Color(0.08, 0.06, 0.05, alpha)
			draw_string_outline(font, iso, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, 6, outline)
			draw_string(font, iso, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, col)
