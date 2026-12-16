class_name BossVisual
extends Node2D

## Sculptural Painterly 3/4 Ignis Scythe Wyvern ("炽镰龙") Visual Renderer
## Authentic Route 2 Organic Palette: dark charcoal basalt-hide scales, weathered bone crests,
## molten-heated serrated keratin scythe tail (continuous unified curved blade — zero blocky seams!),
## localized per-part recoil shudder, snapped horns when head broken, vertical Z tail-slam lift,
## ground telegraph ribbons, dynamic PointLight2D on heated tail/throat, and carvable severed tail!

var _boss: IgnisScytheBoss = null
var _time: float = 0.0
var _heat_light: PointLight2D = null


func _ready() -> void:
	_heat_light = PointLight2D.new()
	_heat_light.texture = load("res://assets/art/light_radial_soft.png")
	_heat_light.texture_scale = 1.15
	_heat_light.energy = 0.45
	_heat_light.color = Color(1.0, 0.46, 0.16)
	_heat_light.position = Vector2(0, -48)
	add_child(_heat_light)


func sync_from_boss(boss: IgnisScytheBoss, dt: float) -> void:
	_boss = boss
	_time += dt

	if _heat_light:
		var pulse := 0.88 + sin(_time * 7.5) * 0.14
		if boss.enraged or boss.tail_heated:
			_heat_light.color = Color(1.0, 0.44, 0.14)
			_heat_light.energy = (1.35 if boss.enraged else 0.95) * pulse
			_heat_light.texture_scale = 1.45
		else:
			_heat_light.color = Color(0.95, 0.62, 0.28)
			_heat_light.energy = 0.32
			_heat_light.texture_scale = 0.90

	queue_redraw()


func _draw() -> void:
	if _boss == null:
		return

	var side := _boss.visual_side
	var facing := _boss.facing
	var fwd_iso := Vector2(cos(facing), sin(facing) * CombatMath.ISO_Y)
	var breathe := sin(_time * (5.2 if _boss.exhausted else 2.6)) * (4.5 if _boss.exhausted else 2.2)

	# 1. Severed Tail on the Glade Floor (rendered in local coordinates relative to boss)
	if _boss.tail_severed:
		var rel_iso := CombatMath.to_iso(_boss.severed_tail_pos - _boss.world_pos, 0.0)
		_draw_severed_tail(rel_iso)

	# 2. Ground Fire Pools & Fireballs (rendered cleanly in boss pass)
	for fp in _boss.fire_pools:
		var rel := CombatMath.to_iso(Vector2(fp["pos"]) - _boss.world_pos, 0.0)
		var r: float = float(fp["radius"])
		var life_t := clampf(float(fp["life"]) / 4.2, 0.0, 1.0)
		draw_set_transform(rel, 0.0, Vector2(1.0, CombatMath.ISO_Y))
		draw_circle(Vector2.ZERO, r, Color(0.95, 0.34, 0.10, 0.36 * life_t))
		draw_circle(Vector2.ZERO, r * 0.62, Color(1.0, 0.66, 0.22, 0.48 * life_t))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for fb in _boss.fireballs:
		var rel_g := CombatMath.to_iso(Vector2(fb["pos"]) - _boss.world_pos, 0.0)
		var rel_air := CombatMath.to_iso(Vector2(fb["pos"]) - _boss.world_pos, float(fb["z"]))
		draw_set_transform(rel_g, 0.0, Vector2(1.0, CombatMath.ISO_Y))
		draw_circle(Vector2.ZERO, 20.0, Color(0.08, 0.05, 0.04, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(rel_air, 19.0, Color(1.0, 0.38, 0.12, 0.85))
		draw_circle(rel_air, 11.0, Color(1.0, 0.84, 0.38, 0.96))

	# 3. Ground Attack Telegraph Indicators (readable painterly diegetic danger cues!)
	_draw_attack_telegraph()

	# 4. Ground Contact Shadow
	draw_set_transform(Vector2(0, 10), 0.0, Vector2(1.0, CombatMath.ISO_Y))
	draw_circle(Vector2.ZERO, 76.0, Color(0.05, 0.07, 0.05, 0.56))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Apply Topple / Flinch Body Tilt Transform
	draw_set_transform(Vector2(0, 18.0 if _boss.state in [&"topple", &"dead"] else 0.0), _boss.body_tilt, Vector2.ONE)

	# Localized part recoil offsets & warm impact highlights
	var r_head := float(_boss.part_recoil.get(&"head", 0.0))
	var r_throat := float(_boss.part_recoil.get(&"throat", 0.0))
	var r_torso := float(_boss.part_recoil.get(&"torso", 0.0))
	var r_legs := float(_boss.part_recoil.get(&"legs", 0.0))
	var r_tail := float(_boss.part_recoil.get(&"tail", 0.0))

	var hide_dark := Color(0.18, 0.20, 0.22)
	var hide_mid := Color(0.28, 0.31, 0.34)
	var carapace := Color(0.46, 0.20, 0.16) if _boss.enraged else Color(0.36, 0.22, 0.19)
	var belly_ochre := Color(0.62, 0.50, 0.36)
	var bone_col := Color(0.78, 0.72, 0.58)

	# --- A. Unified Continuous Curved Serrated Scythe Tail (Zero Blocky Seams!) ---
	_draw_scythe_tail(side, fwd_iso, r_tail, hide_dark, carapace, bone_col)

	# --- B. Muscular Hind Legs with Stride & Buckling Recoil ---
	var stride := sin(_boss.walk_cycle) * 14.0
	var leg_col := hide_dark.lerp(Color(0.85, 0.56, 0.34), r_legs * 0.55)
	var leg_j := Vector2(sin(_time * 42.0) * r_legs * 5.0, r_legs * 4.0)
	# Far leg
	draw_line(Vector2(-side * 12.0, -34.0) + leg_j, Vector2(-side * 24.0 - stride, -6.0) + leg_j, leg_col.darkened(0.22), 20.0, true)
	draw_circle(Vector2(-side * 24.0 - stride, -3.0) + leg_j, 11.0, bone_col.darkened(0.28))
	# Near leg
	draw_line(Vector2(side * 6.0, -32.0) + leg_j, Vector2(side * 14.0 + stride, 2.0) + leg_j, leg_col, 23.0, true)
	draw_circle(Vector2(side * 14.0 + stride, 4.0) + leg_j, 12.0, bone_col.darkened(0.18))

	# --- C. Heavy Sculpted Torso & Dorsal Carapace Ridge Plates ---
	var torso_j := Vector2(sin(_time * 48.0) * r_torso * 5.0, -breathe)
	var torso_c := hide_mid.lerp(Color(0.88, 0.62, 0.38), r_torso * 0.45)
	var torso_pts := PackedVector2Array([
		Vector2(-side * 54.0, -36.0) + torso_j,
		Vector2(-side * 22.0, -78.0) + torso_j,
		Vector2(side * 36.0, -80.0) + torso_j,
		Vector2(side * 58.0, -48.0) + torso_j,
		Vector2(side * 34.0, -18.0) + torso_j,
		Vector2(-side * 36.0, -16.0) + torso_j,
	])
	draw_colored_polygon(torso_pts, torso_c)
	# Warm Caravaggio sunlit top carapace plates
	var dorsal_pts := PackedVector2Array([
		Vector2(-side * 44.0, -48.0) + torso_j,
		Vector2(-side * 18.0, -84.0) + torso_j,
		Vector2(side * 32.0, -85.0) + torso_j,
		Vector2(side * 44.0, -64.0) + torso_j,
		Vector2(-side * 14.0, -58.0) + torso_j,
	])
	draw_colored_polygon(dorsal_pts, carapace.lerp(Color(0.95, 0.62, 0.34), r_torso * 0.35))
	# Sculpted bone dorsal spines
	for k in range(4):
		var u := float(k) / 3.0
		var sp_base := Vector2(lerpf(-side * 32.0, side * 28.0, u), -76.0 - sin(u * PI) * 8.0) + torso_j
		var sp_tip := sp_base + Vector2(-side * 10.0, -18.0)
		draw_line(sp_base, sp_tip, bone_col, 6.5, true)
	# Underbelly ochre scales
	draw_line(Vector2(-side * 24.0, -24.0) + torso_j, Vector2(side * 34.0, -28.0) + torso_j, belly_ochre, 11.0, true)

	# --- D. Glowing Heated Throat Pouch (Enraged Weakpoint 76!) ---
	var throat_pos := Vector2(side * 54.0, -58.0) + torso_j * 0.8 + Vector2(sin(_time * 45.0) * r_throat * 6.0, 0.0)
	var throat_col := Color(1.0, 0.42, 0.14) if _boss.enraged else Color(0.54, 0.30, 0.22)
	throat_col = throat_col.lerp(Color(1.0, 0.88, 0.56), r_throat * 0.65)
	draw_circle(throat_pos, 22.0, throat_col)
	if _boss.enraged:
		draw_circle(throat_pos, 13.0, Color(1.0, 0.78, 0.32, 0.78))

	# --- E. Armored Brute Wyvern Head, Articulated Jaw & Breakable Horns ---
	var head_j := Vector2(-side * r_head * 11.0, -r_head * 7.0) + torso_j * 0.6
	var head_base := Vector2(side * 76.0, -76.0) + head_j
	var head_col := hide_mid.lerp(Color(0.95, 0.68, 0.42), r_head * 0.60)
	# Upper Skull
	var skull := PackedVector2Array([
		head_base + Vector2(-side * 22.0, -14.0),
		head_base + Vector2(side * 12.0, -22.0),
		head_base + Vector2(side * 34.0, -6.0),
		head_base + Vector2(side * 24.0, 6.0),
		head_base + Vector2(-side * 16.0, 4.0),
	])
	draw_colored_polygon(skull, head_col)
	# Articulated Lower Jaw (opens wide during Roar / Fireball / BiteSpin / Topple!)
	var jaw_drop := _boss.jaw_open * 22.0
	var jaw := PackedVector2Array([
		head_base + Vector2(-side * 12.0, 4.0),
		head_base + Vector2(side * 26.0, 6.0 + jaw_drop),
		head_base + Vector2(side * 16.0, 16.0 + jaw_drop),
		head_base + Vector2(-side * 14.0, 12.0),
	])
	draw_colored_polygon(jaw, hide_dark)
	# Fierce Molten Eye
	var eye_col := Color(1.0, 0.32, 0.12) if _boss.enraged else Color(0.98, 0.80, 0.24)
	draw_circle(head_base + Vector2(side * 10.0, -9.0), 4.2, eye_col)
	# Heavy Curved Brow Horns (Visibly snapped jagged stubs when Head Broken!)
	var horn_len := 13.0 if _boss.head_broken else 34.0
	draw_line(
		head_base + Vector2(-side * 6.0, -16.0),
		head_base + Vector2(-side * (10.0 + horn_len * 0.7), -18.0 - horn_len * 0.65),
		bone_col,
		7.5,
		true
	)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Debug Hitzone Overlay (toggled live in Tab Debug Drawer!)
	if bool(GameState.tuning.get("show_hitboxes", false)):
		for part in _boss.get_hitzone_parts():
			var rel := CombatMath.to_iso(Vector2(part["pos"]) - _boss.world_pos, 26.0)
			var col := Color(1.0, 0.78, 0.22, 0.65) if bool(part["weak"]) else Color(0.45, 0.82, 1.0, 0.55)
			draw_arc(rel, float(part["radius"]), 0.0, TAU, 24, col, 2.2, true)


func _draw_scythe_tail(
	side: float,
	_fwd_iso: Vector2,
	r_tail: float,
	hide_dark: Color,
	carapace: Color,
	bone_col: Color
) -> void:
	var sway := sin(_time * 3.4) * 14.0
	var lift := _boss.tail_lift_z
	var tail_mult := 0.54 if _boss.tail_severed else 1.0
	var jitter := Vector2(sin(_time * 46.0) * r_tail * 8.0, cos(_time * 40.0) * r_tail * 5.0)

	var p0 := Vector2(-side * 42.0, -38.0)
	var p1 := Vector2(-side * 86.0, -44.0 + sway * 0.35 - lift * 0.35) + jitter * 0.4
	var p2 := Vector2(-side * (132.0 * tail_mult), -58.0 + sway * 0.75 - lift * 0.82) + jitter * 0.8
	var p3 := Vector2(-side * (178.0 * tail_mult), -38.0 + sway - lift) + jitter

	# Thick muscular dark-scale tail base
	var spine := PackedVector2Array([p0, p1, p2, p3])
	draw_polyline(spine, hide_dark.lerp(Color(0.95, 0.56, 0.24), r_tail * 0.45), 24.0, true)
	draw_polyline(PackedVector2Array([p0, p1, p2]), carapace, 13.0, true)

	# Unified Continuous Serrated Iron-Bone Scythe Blade (only full length before tail sever!)
	if not _boss.tail_severed:
		var edge_col := Color(1.0, 0.48, 0.14) if _boss.tail_heated else Color(0.76, 0.74, 0.68)
		var blade_poly := PackedVector2Array([
			p1 + Vector2(0, -10.0),
			p2 + Vector2(-side * 8.0, -24.0),
			p3 + Vector2(-side * 22.0, -12.0),
			p3 + Vector2(-side * 12.0, 14.0),
			p2 + Vector2(0, 10.0),
		])
		draw_colored_polygon(blade_poly, Color(0.28, 0.26, 0.28).lerp(edge_col, 0.55 if _boss.tail_heated else 0.18))
		draw_polyline(
			PackedVector2Array([p1 + Vector2(0, -10.0), p2 + Vector2(-side * 8.0, -24.0), p3 + Vector2(-side * 22.0, -12.0)]),
			edge_col,
			5.5,
			true
		)
		# Heated molten inner edge highlight
		if _boss.tail_heated:
			draw_polyline(
				PackedVector2Array([p2 + Vector2(-side * 6.0, -18.0), p3 + Vector2(-side * 18.0, -9.0)]),
				Color(1.0, 0.90, 0.52, 0.92),
				2.8,
				true
			)
	else:
		# Jagged bone stump after tail sever!
		draw_circle(p2, 10.0, bone_col)
		draw_circle(p2, 6.0, Color(0.68, 0.18, 0.14))


func _draw_severed_tail(rel_iso: Vector2) -> void:
	draw_set_transform(rel_iso + Vector2(0, 4), 0.0, Vector2(1.0, CombatMath.ISO_Y))
	draw_circle(Vector2.ZERO, 28.0, Color(0.06, 0.08, 0.06, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var tail_pts := PackedVector2Array([
		rel_iso + Vector2(-24.0, -8.0),
		rel_iso + Vector2(8.0, -18.0),
		rel_iso + Vector2(36.0, -4.0),
		rel_iso + Vector2(22.0, 10.0),
		rel_iso + Vector2(-18.0, 8.0),
	])
	draw_colored_polygon(tail_pts, Color(0.32, 0.24, 0.22))
	draw_polyline(tail_pts, Color(0.84, 0.68, 0.42, 0.85), 2.5, true)

	if not _boss.severed_tail_carved:
		var pulse := 0.72 + sin(_time * 5.0) * 0.28
		draw_circle(rel_iso + Vector2(0, -16.0), 6.0 * pulse, Color(1.0, 0.86, 0.36, 0.9))
		var font := ThemeDB.fallback_font
		if font:
			draw_string_outline(font, rel_iso + Vector2(-38, -28), "[E] 剥取断尾", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, 5, Color(0.08, 0.06, 0.04))
			draw_string(font, rel_iso + Vector2(-38, -28), "[E] 剥取断尾", HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(1.0, 0.88, 0.44))


func _draw_attack_telegraph() -> void:
	if _boss.state != &"windup":
		return
	var warn_col := Color(1.0, 0.44, 0.16, 0.48)
	var edge_col := Color(1.0, 0.76, 0.32, 0.78)
	match _boss.current_attack:
		&"tailSlam":
			var target_rel := CombatMath.to_iso(_boss.slam_target_pos - _boss.world_pos, 0.0)
			draw_line(Vector2.ZERO, target_rel, warn_col, 24.0, true)
			draw_set_transform(target_rel, 0.0, Vector2(1.0, CombatMath.ISO_Y))
			draw_circle(Vector2.ZERO, 64.0, Color(1.0, 0.38, 0.12, 0.24))
			draw_arc(Vector2.ZERO, 64.0, 0.0, TAU, 28, edge_col, 3.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		&"biteSpin":
			var r := 196.0 if _boss.tail_severed else 244.0
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, CombatMath.ISO_Y))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, edge_col, 4.0, true)
			draw_circle(Vector2.ZERO, r, Color(1.0, 0.36, 0.10, 0.12))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		&"tailSweep":
			var r := 168.0 if _boss.tail_severed else 216.0
			var pts := PackedVector2Array()
			for k in range(21):
				var a := _boss.sweep_center_angle - 1.35 + (float(k) / 20.0) * 2.70
				pts.append(Vector2(cos(a) * r, sin(a) * r * CombatMath.ISO_Y))
			draw_polyline(pts, edge_col, 4.0, true)
