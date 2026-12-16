class_name HunterVisual
extends Node2D

## Sculptural Painterly 3/4 Standing Frontier Hunter Renderer
## Matches the authentic No Rest for the Wicked chunky painterly silhouette:
## - Broad sculpted scale-and-leather pauldrons, heavy cuffed gauntlets & boots
## - Wind-whipped indigo/ochre hand-dyed frontier scarf (organic physics trail)
## - Forged iron-and-bone Ashblade Longblade with Spirit / Valor Blue edge gleam
## - Unmistakable electric-cobalt 4-point Valor GP glint & frontal 210° sheathe arc
## - Dynamic PointLight2D illumination that brightens on blade bursts and GP parries!

var _hunter: Hunter = null
var _time: float = 0.0
var _scarf_sway: float = 0.0
var _blade_light: PointLight2D = null


func _ready() -> void:
	_blade_light = PointLight2D.new()
	_blade_light.texture = load("res://assets/art/light_radial_soft.png")
	_blade_light.texture_scale = 0.72
	_blade_light.energy = 0.45
	_blade_light.color = Color(1.0, 0.82, 0.56)
	_blade_light.position = Vector2(0, -34)
	add_child(_blade_light)


func sync_from_hunter(hunter: Hunter, dt: float) -> void:
	_hunter = hunter
	_time += dt
	var speed_ratio := clampf(hunter.vel.length() / 320.0, 0.0, 1.0)
	_scarf_sway = lerpf(_scarf_sway, sin(_time * (5.5 + speed_ratio * 6.0)) * (6.0 + speed_ratio * 10.0), minf(1.0, dt * 10.0))

	if _blade_light:
		if hunter.is_in_valor_gp():
			_blade_light.color = Color(0.38, 0.86, 1.0)
			_blade_light.energy = 1.65
			_blade_light.texture_scale = 1.05
		elif hunter.is_in_juncture_counter():
			_blade_light.color = Color(1.0, 0.86, 0.42)
			_blade_light.energy = 1.50
			_blade_light.texture_scale = 1.0
		elif hunter.valor_active:
			_blade_light.color = LongbladeDB.VALOR_BLUE_COLOR
			_blade_light.energy = 0.95
			_blade_light.texture_scale = 0.85
		elif hunter.spirit_level > 0:
			_blade_light.color = LongbladeDB.SPIRIT_LEVELS[hunter.spirit_level]["color"]
			_blade_light.energy = 0.60 + float(hunter.spirit_level) * 0.16
			_blade_light.texture_scale = 0.78
		else:
			_blade_light.color = Color(1.0, 0.84, 0.60)
			_blade_light.energy = 0.40
			_blade_light.texture_scale = 0.68

	queue_redraw()


func _draw() -> void:
	if _hunter == null:
		return

	var side := _hunter.visual_side
	var facing := _hunter.facing
	var bob := absf(sin(_hunter.walk_cycle)) * 4.5 if _hunter.state in [&"move", &"adept_run"] else sin(_time * 2.6) * 1.4
	var crouch := 8.0 if _hunter.state in [&"valor_sheathe", &"dodge", &"carve", &"whetstone"] else 0.0
	var hurt_tint := Color(1.0, 0.55, 0.48) if _hunter.hurt_flash_timer > 0.0 else Color.WHITE

	# 1. Soft Painterly Ground Contact Shadow
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, CombatMath.ISO_Y))
	draw_circle(Vector2.ZERO, 26.0, Color(0.06, 0.08, 0.06, 0.54))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. Subtle Ground Aim Direction Chevron (helps 2.5D spatial aiming!)
	var aim_iso := Vector2(cos(facing) * 34.0, sin(facing) * 34.0 * CombatMath.ISO_Y)
	var perp_iso := Vector2(-sin(facing) * 7.0, cos(facing) * 7.0 * CombatMath.ISO_Y)
	var tip_iso := aim_iso * 1.24
	draw_colored_polygon(
		PackedVector2Array([tip_iso, aim_iso + perp_iso, aim_iso - perp_iso]),
		Color(0.95, 0.84, 0.56, 0.42)
	)

	# 3. Frontal 210° Valor Sheathe Deflect Arc Indicator (crystal clear tactical feedback!)
	if _hunter.state == &"valor_sheathe":
		var pts := PackedVector2Array()
		var span := deg_to_rad(105.0)
		for k in range(25):
			var a := facing - span + (float(k) / 24.0) * span * 2.0
			pts.append(Vector2(cos(a) * 56.0, sin(a) * 56.0 * CombatMath.ISO_Y))
		draw_polyline(pts, Color(0.32, 0.82, 1.0, 0.72), 4.5, true)

	# 4. Sculpted Chunky Frontier Hunter Body (No Rest for the Wicked silhouette!)
	var body_y := -bob + crouch

	# Wind-swept Indigo & Ochre Hand-Dyed Cloth Scarf (behind shoulder)
	var scarf_dir := -side
	var scarf_pts := PackedVector2Array([
		Vector2(scarf_dir * 4.0, body_y - 44.0),
		Vector2(scarf_dir * 26.0, body_y - 40.0 + _scarf_sway * 0.4),
		Vector2(scarf_dir * 42.0, body_y - 26.0 + _scarf_sway),
		Vector2(scarf_dir * 32.0, body_y - 18.0 + _scarf_sway * 0.8),
		Vector2(scarf_dir * 10.0, body_y - 32.0),
	])
	draw_colored_polygon(scarf_pts, Color(0.22, 0.34, 0.46).darkened(0.08) * hurt_tint)
	draw_polyline(scarf_pts, Color(0.84, 0.64, 0.32, 0.65), 2.0, true)

	# Heavy Leather Boots & Striding Legs
	var stride := sin(_hunter.walk_cycle) * 8.0 if _hunter.state in [&"move", &"adept_run"] else 0.0
	var leg_col := Color(0.24, 0.19, 0.15) * hurt_tint
	var boot_col := Color(0.34, 0.24, 0.16) * hurt_tint
	# Back leg
	draw_line(Vector2(-side * 6.0, body_y - 18.0), Vector2(-side * 9.0 - stride, body_y - 1.0), leg_col, 9.0, true)
	draw_circle(Vector2(-side * 9.0 - stride, body_y - 1.0), 5.5, boot_col)
	# Front leg
	draw_line(Vector2(side * 6.0, body_y - 18.0), Vector2(side * 9.0 + stride, body_y), leg_col, 9.5, true)
	draw_circle(Vector2(side * 10.0 + stride, body_y), 6.0, boot_col)

	# Chunky Quilted Frontier Hunter Tunic & Leather Harness
	var torso_poly := PackedVector2Array([
		Vector2(-15.0, body_y - 16.0),
		Vector2(-17.0, body_y - 46.0),
		Vector2(17.0, body_y - 46.0),
		Vector2(15.0, body_y - 16.0),
	])
	draw_colored_polygon(torso_poly, Color(0.36, 0.30, 0.22) * hurt_tint)
	# Sunlit top-left impasto highlight on chest leather
	var chest_hi := PackedVector2Array([
		Vector2(-13.0, body_y - 44.0),
		Vector2(5.0, body_y - 44.0),
		Vector2(2.0, body_y - 24.0),
		Vector2(-12.0, body_y - 24.0),
	])
	draw_colored_polygon(chest_hi, Color(0.56, 0.46, 0.32, 0.68) * hurt_tint)
	# Utility Belt + Potion Gourd
	draw_line(Vector2(-15.0, body_y - 20.0), Vector2(15.0, body_y - 20.0), Color(0.22, 0.14, 0.09), 5.0, true)
	draw_circle(Vector2(-side * 12.0, body_y - 18.0), 4.5, Color(0.46, 0.68, 0.36))

	# Broad Sculpted Bone-and-Iron Pauldrons (chunky Moon Studios proportions!)
	draw_circle(Vector2(-16.0, body_y - 43.0), 10.5, Color(0.46, 0.42, 0.36) * hurt_tint)
	draw_circle(Vector2(-17.5, body_y - 45.0), 6.0, Color(0.70, 0.64, 0.54, 0.72) * hurt_tint)
	draw_circle(Vector2(16.0, body_y - 43.0), 10.5, Color(0.38, 0.35, 0.30) * hurt_tint)
	draw_circle(Vector2(14.5, body_y - 45.0), 5.5, Color(0.62, 0.56, 0.46, 0.65) * hurt_tint)

	# Hunter Head & Weathered Iron-and-Leather Hood/Helm
	draw_circle(Vector2(side * 1.5, body_y - 57.0), 11.5, Color(0.76, 0.60, 0.46) * hurt_tint)
	var hood := PackedVector2Array([
		Vector2(-12.0, body_y - 58.0),
		Vector2(-9.0, body_y - 71.0),
		Vector2(9.0, body_y - 71.0),
		Vector2(12.5, body_y - 59.0),
		Vector2(side * 8.0, body_y - 63.0),
		Vector2(-side * 6.0, body_y - 62.0),
	])
	draw_colored_polygon(hood, Color(0.28, 0.36, 0.34) * hurt_tint)
	# Warm bone crest pin
	draw_line(Vector2(-side * 4.0, body_y - 68.0), Vector2(side * 7.0, body_y - 66.0), Color(0.86, 0.78, 0.60), 2.8, true)

	# 5. Longblade ("苍铁长太刀") Rendering (Sheathed on Back vs Active Swing Pose)
	_draw_longblade(body_y, side, facing)

	# 6. Active Defensive Glints (Valor GP Cobalt Star / Critical Juncture Golden Halo / Fireblight Flame)
	if _hunter.is_in_valor_gp():
		var glint_pos := Vector2(side * 16.0, body_y - 36.0)
		_draw_four_point_glint(glint_pos, 26.0, Color(0.45, 0.92, 1.0, 0.95))
	elif _hunter.is_in_juncture_counter():
		var glint_pos := Vector2(side * 12.0, body_y - 36.0)
		_draw_four_point_glint(glint_pos, 30.0, Color(1.0, 0.88, 0.42, 0.95))

	if _hunter.fireblight_timer > 0.0:
		var fl := sin(_time * 18.0) * 3.0
		draw_circle(Vector2(fl, body_y - 32.0), 10.0, Color(1.0, 0.46, 0.14, 0.42))


func _draw_longblade(body_y: float, side: float, facing: float) -> void:
	var blade_tint := Color(0.84, 0.86, 0.88)
	var aura_col := Color(0.0, 0.0, 0.0, 0.0)
	if _hunter.valor_active:
		aura_col = LongbladeDB.VALOR_BLUE_COLOR
		blade_tint = Color(0.76, 0.92, 1.0)
	elif _hunter.spirit_level > 0:
		aura_col = LongbladeDB.SPIRIT_LEVELS[_hunter.spirit_level]["color"]
		blade_tint = blade_tint.lerp(aura_col, 0.32)

	if _hunter.sheathed:
		# Iconic diagonal sheathed scabbard across the hunter's back!
		var p0 := Vector2(-side * 24.0, body_y - 68.0)
		var p1 := Vector2(side * 22.0, body_y - 14.0)
		draw_line(p0, p1, Color(0.24, 0.18, 0.14), 6.5, true)
		draw_line(p0, p1, Color(0.68, 0.56, 0.34, 0.7), 1.8, true)
		# Wrapped hilt sticking above shoulder
		var hilt := p0 + (p0 - p1).normalized() * 18.0
		draw_line(p0, hilt, Color(0.32, 0.22, 0.18), 5.0, true)
		return

	# Drawn Blade Pose Angle
	var blade_ang := facing - side * 0.65
	var blade_len := 78.0
	var hand_pos := Vector2(side * 12.0, body_y - 34.0)

	if _hunter.state == &"valor_sheathe":
		# Tensed crouching iai-draw posture with scabbard glow
		blade_ang = facing + PI * 0.85 * side
		hand_pos = Vector2(side * 6.0, body_y - 26.0)
		blade_len = 66.0
	elif _hunter.state == &"attack" and _hunter.current_attack != null:
		var atk := _hunter.current_attack
		var f := _hunter.state_frame
		if f < float(atk.active_start):
			# Clear raised windup anticipation!
			var u := clampf(f / maxf(1.0, float(atk.active_start)), 0.0, 1.0)
			blade_ang = lerpf(facing + atk.arc_start * 1.15, facing + atk.arc_start, u)
		elif f <= float(atk.active_end):
			# Fast snapping swing through active arc!
			var u := clampf((f - float(atk.active_start)) / maxf(1.0, float(atk.active_end - atk.active_start)), 0.0, 1.0)
			blade_ang = lerpf(facing + atk.arc_start, facing + atk.arc_end, u)
		else:
			# Weighty follow-through pose!
			blade_ang = facing + atk.arc_end * 1.06

	var tip := hand_pos + Vector2(cos(blade_ang) * blade_len, sin(blade_ang) * blade_len * CombatMath.ISO_Y)
	var hilt_end := hand_pos - Vector2(cos(blade_ang) * 18.0, sin(blade_ang) * 18.0 * CombatMath.ISO_Y)

	# Spirit / Valor Blade Aura Stroke
	if aura_col.a > 0.05:
		var glow := aura_col
		glow.a = 0.45
		draw_line(hand_pos, tip, glow, 9.5, true)

	# Forged Iron Katana Spine + Bright Cutting Edge + Bronze Tsuba Guard
	draw_line(hilt_end, hand_pos, Color(0.24, 0.16, 0.12), 5.0, true)
	draw_line(hand_pos, tip, Color(0.32, 0.34, 0.38), 5.8, true)
	draw_line(hand_pos, tip, blade_tint, 2.8, true)
	draw_circle(hand_pos, 5.2, Color(0.76, 0.58, 0.28))


func _draw_four_point_glint(center: Vector2, radius: float, col: Color) -> void:
	draw_circle(center, radius * 0.42, Color(col.r, col.g, col.b, 0.45))
	draw_line(center - Vector2(radius, 0), center + Vector2(radius, 0), col, 4.0, true)
	draw_line(center - Vector2(0, radius), center + Vector2(0, radius), col, 4.0, true)
	var d := radius * 0.55
	draw_line(center - Vector2(d, d), center + Vector2(d, d), Color(1, 1, 1, 0.85), 2.2, true)
	draw_line(center - Vector2(-d, d), center + Vector2(-d, d), Color(1, 1, 1, 0.85), 2.2, true)
