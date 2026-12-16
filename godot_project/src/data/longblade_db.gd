class_name LongbladeDB
extends RefCounted

## Complete Longblade ("苍铁长太刀") 60fps Frame Data, Sharpness Tiers, Spirit Levels, and Secret Techniques.

const VALOR_BLUE_MULT: float = 1.18
const VALOR_BLUE_COLOR: Color = Color(0.28, 0.74, 1.0, 1.0)

static var _attacks: Dictionary = {}

static var SHARPNESS_TIERS: Array[Dictionary] = [
	{"id": &"white", "label": "白斩", "mult": 1.32, "color": Color(0.95, 0.97, 1.0), "threshold": 75.0},
	{"id": &"blue", "label": "蓝斩", "mult": 1.20, "color": Color(0.32, 0.66, 1.0), "threshold": 48.0},
	{"id": &"green", "label": "绿斩", "mult": 1.05, "color": Color(0.36, 0.84, 0.45), "threshold": 26.0},
	{"id": &"yellow", "label": "黄斩", "mult": 1.00, "color": Color(0.94, 0.78, 0.30), "threshold": 10.0},
	{"id": &"orange", "label": "橙斩", "mult": 0.75, "color": Color(0.92, 0.48, 0.22), "threshold": 0.0},
]

static var SPIRIT_LEVELS: Array[Dictionary] = [
	{"label": "素铁", "mult": 1.00, "color": Color(0.84, 0.80, 0.72)},
	{"label": "白炽", "mult": 1.05, "color": Color(0.95, 0.97, 1.0)},
	{"label": "金锋", "mult": 1.10, "color": Color(1.0, 0.82, 0.32)},
	{"label": "绯红", "mult": 1.20, "color": Color(1.0, 0.34, 0.24)},
]

static var HUNTER_ARTS: Dictionary = {
	&"readiness": {
		"id": &"readiness",
		"name": "奥义 · 瞬影临战",
		"short_name": "瞬影临战",
		"cost": 100.0,
		"accent": Color(0.39, 0.82, 1.0),
		"desc": "超长无敌帧疾风突进，同时淬炼回复 25 点锋利度，保持拔刀态立刻追击。",
	},
	&"juncture": {
		"id": &"juncture",
		"name": "奥义 · 明镜止水",
		"short_name": "明镜止水",
		"cost": 160.0,
		"accent": Color(1.0, 0.81, 0.36),
		"desc": "摆出绝剑反制架势，受击瞬间免疫伤害并爆发超高倍率十字断斩。",
	},
	&"sakura": {
		"id": &"sakura",
		"name": "奥义 · 绯樱断空",
		"short_name": "绯樱断空",
		"cost": 140.0,
		"accent": Color(1.0, 0.56, 0.70),
		"desc": "疾风双斩并引发绯红延迟五连爆，命中后直接提升 1 阶刃色！",
	},
}


static func get_sharpness_info(sharpness: float) -> Dictionary:
	for tier in SHARPNESS_TIERS:
		if sharpness >= float(tier["threshold"]):
			return tier
	return SHARPNESS_TIERS[SHARPNESS_TIERS.size() - 1]


static func get_attack(attack_id: StringName) -> AttackFrameData:
	if _attacks.is_empty():
		_init_attacks()
	return _attacks.get(attack_id, null)


static func _init_attacks() -> void:
	var defs: Array[Dictionary] = [
		{
			"id": &"overhead", "name": "踏步纵斩", "total_frames": 32,
			"active_start": 9, "active_end": 15, "combo_cancel_frame": 18, "dodge_cancel_frame": 21,
			"motion_value": 26.0, "spirit_delta": 17.0, "valor_gain": 9.0, "art_gain": 8.0,
			"reach": 108.0, "arc_start": -0.78, "arc_end": 0.78, "forward_lunge": 225.0,
			"hitstop_frames": 4.5, "sharpness_cost": 1.1,
		},
		{
			"id": &"overhead2", "name": "纵斩", "total_frames": 28,
			"active_start": 8, "active_end": 14, "combo_cancel_frame": 16, "dodge_cancel_frame": 19,
			"motion_value": 23.0, "spirit_delta": 15.0, "valor_gain": 8.0, "art_gain": 7.0,
			"reach": 104.0, "arc_start": -0.72, "arc_end": 0.72, "forward_lunge": 120.0,
			"hitstop_frames": 4.0, "sharpness_cost": 1.0,
		},
		{
			"id": &"thrust", "name": "突刺", "total_frames": 22,
			"active_start": 6, "active_end": 11, "combo_cancel_frame": 13, "dodge_cancel_frame": 15,
			"motion_value": 16.0, "spirit_delta": 11.0, "valor_gain": 6.0, "art_gain": 6.0,
			"reach": 112.0, "arc_start": -0.40, "arc_end": 0.40, "forward_lunge": 140.0,
			"hitstop_frames": 3.0, "sharpness_cost": 0.8,
		},
		{
			"id": &"rising", "name": "上挑斩", "total_frames": 25,
			"active_start": 7, "active_end": 13, "combo_cancel_frame": 15, "dodge_cancel_frame": 18,
			"motion_value": 20.0, "spirit_delta": 13.0, "valor_gain": 7.0, "art_gain": 7.0,
			"reach": 104.0, "arc_start": 0.68, "arc_end": -0.88, "forward_lunge": 90.0,
			"hitstop_frames": 3.5, "sharpness_cost": 0.9,
		},
		{
			"id": &"fade", "name": "袈裟斩", "total_frames": 34,
			"active_start": 8, "active_end": 15, "combo_cancel_frame": 21, "dodge_cancel_frame": 24,
			"motion_value": 24.0, "spirit_delta": 22.0, "valor_gain": 10.0, "art_gain": 10.0,
			"reach": 106.0, "arc_start": -1.18, "arc_end": 1.18, "forward_lunge": -295.0,
			"hitstop_frames": 4.5, "sharpness_cost": 1.0,
		},
		{
			"id": &"spiritStep", "name": "气刃踏步斩", "total_frames": 32,
			"active_start": 9, "active_end": 16, "combo_cancel_frame": 19, "dodge_cancel_frame": 22,
			"motion_value": 30.0, "spirit_delta": -14.0, "valor_gain": 12.0, "art_gain": 11.0,
			"reach": 118.0, "arc_start": -1.25, "arc_end": 1.08, "forward_lunge": 295.0,
			"hitstop_frames": 5.5, "sharpness_cost": 1.2, "minds_eye": true,
		},
		# Standard Spirit Combo
		{
			"id": &"spirit1", "name": "气刃斩 I", "total_frames": 30,
			"active_start": 8, "active_end": 15, "combo_cancel_frame": 17, "dodge_cancel_frame": 21,
			"motion_value": 29.0, "spirit_delta": -18.0, "valor_gain": 10.0, "art_gain": 10.0,
			"reach": 114.0, "arc_start": 1.28, "arc_end": -1.18, "forward_lunge": 160.0,
			"hitstop_frames": 5.0, "sharpness_cost": 1.1, "minds_eye": true,
		},
		{
			"id": &"spirit2", "name": "气刃斩 II", "total_frames": 30,
			"active_start": 8, "active_end": 15, "combo_cancel_frame": 17, "dodge_cancel_frame": 21,
			"motion_value": 34.0, "spirit_delta": -18.0, "valor_gain": 11.0, "art_gain": 11.0,
			"reach": 118.0, "arc_start": -1.38, "arc_end": 1.22, "forward_lunge": 180.0,
			"hitstop_frames": 5.5, "sharpness_cost": 1.2, "minds_eye": true,
		},
		{
			"id": &"spirit3", "name": "气刃斩 III", "total_frames": 42,
			"active_start": 8, "active_end": 24, "hit_frames": [9, 17, 23],
			"combo_cancel_frame": 27, "dodge_cancel_frame": 31,
			"motion_value": 19.0, "spirit_delta": -22.0, "valor_gain": 14.0, "art_gain": 14.0,
			"reach": 120.0, "arc_start": -1.42, "arc_end": 1.42, "forward_lunge": 190.0,
			"hitstop_frames": 4.5, "sharpness_cost": 1.4, "minds_eye": true,
		},
		{
			"id": &"roundslash", "name": "苍穹大回旋", "total_frames": 48,
			"active_start": 11, "active_end": 21, "combo_cancel_frame": 46, "dodge_cancel_frame": 34,
			"motion_value": 48.0, "spirit_delta": -25.0, "valor_gain": 18.0, "art_gain": 18.0,
			"reach": 134.0, "arc_start": -PI, "arc_end": PI, "forward_lunge": 215.0,
			"hitstop_frames": 9.0, "levels_spirit": true, "auto_sheathe": true,
			"sharpness_cost": 1.5, "minds_eye": true,
		},
		# Breaker Style (破势流)
		{
			"id": &"valorCancelOverhead", "name": "纳刀连斩·纵", "total_frames": 30,
			"active_start": 7, "active_end": 14, "combo_cancel_frame": 17, "dodge_cancel_frame": 20,
			"motion_value": 31.0, "spirit_delta": 24.0, "valor_gain": 28.0, "art_gain": 12.0,
			"reach": 116.0, "arc_start": -0.98, "arc_end": 0.98, "forward_lunge": 300.0,
			"hitstop_frames": 5.5, "trail_color": Color(0.35, 0.78, 1.0), "sharpness_cost": 1.1,
		},
		{
			"id": &"valorCancelSpirit", "name": "纳刀连斩·气刃", "total_frames": 34,
			"active_start": 8, "active_end": 16, "combo_cancel_frame": 19, "dodge_cancel_frame": 23,
			"motion_value": 35.0, "spirit_delta": 14.0, "valor_gain": 34.0, "art_gain": 14.0,
			"reach": 124.0, "arc_start": 1.45, "arc_end": -1.35, "forward_lunge": 330.0,
			"hitstop_frames": 6.5, "trail_color": Color(0.25, 0.72, 1.0), "sharpness_cost": 1.2, "minds_eye": true,
		},
		{
			"id": &"valorSpirit1", "name": "刚刃一式 [GP]", "total_frames": 32,
			"active_start": 7, "active_end": 15, "combo_cancel_frame": 18, "dodge_cancel_frame": 22,
			"gp_start": 1, "gp_end": 13,
			"motion_value": 35.0, "spirit_delta": -15.0, "valor_gain": 10.0, "art_gain": 12.0,
			"reach": 122.0, "arc_start": 1.42, "arc_end": -1.38, "forward_lunge": 180.0,
			"hitstop_frames": 6.5, "trail_color": Color(0.25, 0.74, 1.0), "sharpness_cost": 1.1, "minds_eye": true,
		},
		{
			"id": &"valorGpCounter", "name": "刚刃·当身绝反", "total_frames": 28,
			"active_start": 3, "active_end": 11, "combo_cancel_frame": 14, "dodge_cancel_frame": 17,
			"iframe_start": 1, "iframe_end": 17,
			"motion_value": 54.0, "spirit_delta": 18.0, "valor_gain": 22.0, "art_gain": 20.0,
			"reach": 138.0, "arc_start": -1.68, "arc_end": 1.68, "forward_lunge": 250.0,
			"hitstop_frames": 10.0, "trail_color": Color(0.55, 0.90, 1.0), "sharpness_cost": 1.0, "minds_eye": true,
		},
		{
			"id": &"valorSpirit2", "name": "刚刃二式", "total_frames": 29,
			"active_start": 7, "active_end": 14, "combo_cancel_frame": 16, "dodge_cancel_frame": 20,
			"motion_value": 40.0, "spirit_delta": -14.0, "valor_gain": 12.0, "art_gain": 13.0,
			"reach": 126.0, "arc_start": -1.48, "arc_end": 1.48, "forward_lunge": 205.0,
			"hitstop_frames": 6.5, "trail_color": Color(0.25, 0.74, 1.0), "sharpness_cost": 1.2, "minds_eye": true,
		},
		{
			"id": &"valorSpirit3", "name": "刚刃三式·破岳", "total_frames": 42,
			"active_start": 8, "active_end": 24, "hit_frames": [9, 17, 23],
			"combo_cancel_frame": 30, "dodge_cancel_frame": 29,
			"motion_value": 27.0, "spirit_delta": -18.0, "valor_gain": 18.0, "art_gain": 18.0,
			"reach": 136.0, "arc_start": -1.78, "arc_end": 1.78, "forward_lunge": 255.0,
			"hitstop_frames": 7.5, "trail_color": Color(0.35, 0.80, 1.0), "sharpness_cost": 1.5, "minds_eye": true,
		},
		# Phantom Style (影步流)
		{
			"id": &"adeptSlash1", "name": "追影一文字", "total_frames": 28,
			"active_start": 6, "active_end": 13, "combo_cancel_frame": 14, "dodge_cancel_frame": 18,
			"iframe_start": 1, "iframe_end": 10,
			"motion_value": 42.0, "spirit_delta": 22.0, "valor_gain": 0.0, "art_gain": 16.0,
			"reach": 132.0, "arc_start": -1.32, "arc_end": 1.32, "forward_lunge": 340.0,
			"hitstop_frames": 7.5, "trail_color": Color(1.0, 0.72, 0.28), "sharpness_cost": 1.0, "minds_eye": true,
		},
		{
			"id": &"adeptFinisher", "name": "无双断刃", "total_frames": 42,
			"active_start": 8, "active_end": 21, "hit_frames": [9, 18],
			"combo_cancel_frame": 36, "dodge_cancel_frame": 28,
			"motion_value": 44.0, "spirit_delta": 12.0, "valor_gain": 0.0, "art_gain": 22.0,
			"reach": 144.0, "arc_start": -2.15, "arc_end": 2.15, "forward_lunge": 275.0,
			"hitstop_frames": 10.0, "levels_spirit": true, "trail_color": Color(1.0, 0.38, 0.25),
			"sharpness_cost": 1.4, "minds_eye": true,
		},
		# Secret Techniques (奥义)
		{
			"id": &"artReadiness", "name": "奥义·瞬影临战", "total_frames": 24,
			"active_start": 99, "active_end": 99, "combo_cancel_frame": 20, "dodge_cancel_frame": 20,
			"iframe_start": 1, "iframe_end": 22,
			"motion_value": 0.0, "spirit_delta": 0.0, "valor_gain": 0.0, "art_gain": 0.0,
			"reach": 0.0, "arc_start": 0.0, "arc_end": 0.0, "forward_lunge": 610.0,
			"hitstop_frames": 0.0, "sharpness_cost": 0.0,
		},
		{
			"id": &"artJunctureStance", "name": "明镜止水·构", "total_frames": 66,
			"active_start": 99, "active_end": 99, "combo_cancel_frame": 62, "dodge_cancel_frame": 52,
			"counter_start": 2, "counter_end": 58,
			"motion_value": 0.0, "spirit_delta": 0.0, "valor_gain": 0.0, "art_gain": 0.0,
			"reach": 0.0, "arc_start": 0.0, "arc_end": 0.0, "forward_lunge": 0.0,
			"hitstop_frames": 0.0, "sharpness_cost": 0.0,
		},
		{
			"id": &"artJunctureCounter", "name": "明镜止水·十字绝斩", "total_frames": 38,
			"active_start": 4, "active_end": 16, "hit_frames": [5, 11],
			"combo_cancel_frame": 30, "dodge_cancel_frame": 28,
			"iframe_start": 1, "iframe_end": 28,
			"motion_value": 76.0, "spirit_delta": 30.0, "valor_gain": 30.0, "art_gain": 0.0,
			"reach": 164.0, "arc_start": -2.4, "arc_end": 2.4, "forward_lunge": 340.0,
			"hitstop_frames": 13.0, "trail_color": Color(1.0, 0.86, 0.42), "sharpness_cost": 1.5, "minds_eye": true,
		},
		{
			"id": &"artSakura", "name": "奥义·绯樱断空", "total_frames": 46,
			"active_start": 6, "active_end": 30, "hit_frames": [7, 13, 20, 25, 29],
			"combo_cancel_frame": 36, "dodge_cancel_frame": 34,
			"iframe_start": 1, "iframe_end": 14,
			"motion_value": 24.0, "spirit_delta": 20.0, "valor_gain": 24.0, "art_gain": 0.0,
			"reach": 148.0, "arc_start": -2.05, "arc_end": 2.05, "forward_lunge": 460.0,
			"hitstop_frames": 5.5, "levels_spirit": true, "trail_color": Color(1.0, 0.56, 0.72),
			"sharpness_cost": 2.0, "minds_eye": true,
		},
	]
	for d in defs:
		var a := AttackFrameData.create(d)
		_attacks[a.id] = a
