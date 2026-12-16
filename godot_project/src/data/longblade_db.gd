class_name LongbladeDB
extends RefCounted

## Complete Fusion Longblade ("苍铁长太刀") 60fps Frame Data, Sharpness Tiers,
## Spirit Levels, Secret Techniques, and Data-Driven Derivation Graph.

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

const KEY_HINTS: Dictionary = {
	&"attack": "左键",
	&"spirit": "右键",
	&"fade_slash": "F",
	&"sheathe_carve": "E",
	&"valor_sheathe": "Q/Alt",
	&"spirit_thrust": "Z",
	&"dodge": "Space",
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


static func _br(
	input_act: StringName,
	target: StringName,
	label: String,
	opts: Dictionary = {}
) -> Dictionary:
	return {
		"input": input_act,
		"target": target,
		"target_state": opts.get("target_state", &"attack"),
		"label": label,
		"key_hint": String(KEY_HINTS.get(input_act, String(input_act))),
		"style": int(opts.get("style", -1)),
		"require_valor": int(opts.get("require_valor", -1)),
		"min_spirit": float(opts.get("min_spirit", 0.0)),
		"min_spirit_level": int(opts.get("min_spirit_level", 0)),
		"allow_valor_helm": bool(opts.get("allow_valor_helm", false)),
		"require_foresight": bool(opts.get("require_foresight", false)),
		"require_hit": bool(opts.get("require_hit", false)),
		"cancel_frame": int(opts.get("cancel_frame", -1)),
	}


static func _std_tactical_branches() -> Array[Dictionary]:
	return [
		_br(&"fade_slash", &"fade", "袈裟斩"),
		_br(&"sheathe_carve", &"foresight", "看破斩 [见切]", {"cancel_frame": 11}),
		_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe", "cancel_frame": 12}),
		_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true}),
	]


static func _init_attacks() -> void:
	var std_tac := _std_tactical_branches()

	var defs: Array[Dictionary] = [
		# Draw & Basic Combo Chain
		{
			"id": &"drawOverhead", "name": "拔刀踏步纵斩", "total_frames": 29,
			"active_start": 8, "active_end": 14, "combo_cancel_frame": 14, "dodge_cancel_frame": 15,
			"motion_value": 28.0, "spirit_delta": 19.0, "valor_gain": 10.0, "art_gain": 9.0,
			"reach": 112.0, "arc_start": -0.82, "arc_end": 0.82, "forward_lunge": 240.0,
			"hitstop_frames": 4.8, "sharpness_cost": 1.1,
			"branches": [
				_br(&"attack", &"overhead2", "纵斩 II"),
				_br(&"spirit", &"valorSpirit1", "刚刃一式 [GP]", {"require_valor": 1}),
				_br(&"spirit", &"spirit1", "气刃斩 I", {"require_valor": 0, "min_spirit": 14.0}),
			] + std_tac,
		},
		{
			"id": &"drawSpirit1", "name": "拔刀气刃斩 I", "total_frames": 27,
			"active_start": 7, "active_end": 14, "combo_cancel_frame": 14, "dodge_cancel_frame": 15,
			"motion_value": 31.0, "spirit_delta": -16.0, "valor_gain": 11.0, "art_gain": 10.0,
			"reach": 116.0, "arc_start": 1.28, "arc_end": -1.18, "forward_lunge": 190.0,
			"hitstop_frames": 5.2, "sharpness_cost": 1.1, "minds_eye": true,
			"branches": [
				_br(&"attack", &"thrust", "突刺"),
				_br(&"spirit", &"valorSpirit2", "刚刃二式", {"require_valor": 1}),
				_br(&"spirit", &"spirit2", "气刃斩 II", {"require_valor": 0, "min_spirit": 12.0}),
			] + std_tac,
		},
		{
			"id": &"overhead", "name": "踏步纵斩", "total_frames": 29,
			"active_start": 8, "active_end": 14, "combo_cancel_frame": 14, "dodge_cancel_frame": 15,
			"motion_value": 26.0, "spirit_delta": 17.0, "valor_gain": 9.0, "art_gain": 8.0,
			"reach": 108.0, "arc_start": -0.78, "arc_end": 0.78, "forward_lunge": 225.0,
			"hitstop_frames": 4.5, "sharpness_cost": 1.1,
			"branches": [
				_br(&"attack", &"overhead2", "纵斩 II"),
				_br(&"spirit", &"valorSpirit1", "刚刃一式 [GP]", {"require_valor": 1}),
				_br(&"spirit", &"spirit1", "气刃斩 I", {"require_valor": 0, "min_spirit": 14.0}),
			] + std_tac,
		},
		{
			"id": &"overhead2", "name": "纵斩 II", "total_frames": 26,
			"active_start": 7, "active_end": 13, "combo_cancel_frame": 13, "dodge_cancel_frame": 14,
			"motion_value": 23.0, "spirit_delta": 15.0, "valor_gain": 8.0, "art_gain": 7.0,
			"reach": 104.0, "arc_start": -0.72, "arc_end": 0.72, "forward_lunge": 120.0,
			"hitstop_frames": 4.0, "sharpness_cost": 1.0,
			"branches": [
				_br(&"attack", &"thrust", "突刺"),
				_br(&"spirit", &"valorSpirit1", "刚刃一式 [GP]", {"require_valor": 1}),
				_br(&"spirit", &"spirit1", "气刃斩 I", {"require_valor": 0, "min_spirit": 14.0}),
			] + std_tac,
		},
		{
			"id": &"thrust", "name": "突刺", "total_frames": 20,
			"active_start": 5, "active_end": 10, "combo_cancel_frame": 10, "dodge_cancel_frame": 11,
			"motion_value": 16.0, "spirit_delta": 11.0, "valor_gain": 6.0, "art_gain": 6.0,
			"reach": 112.0, "arc_start": -0.40, "arc_end": 0.40, "forward_lunge": 140.0,
			"hitstop_frames": 3.0, "sharpness_cost": 0.8,
			"branches": [
				_br(&"attack", &"rising", "上挑斩"),
				_br(&"spirit", &"valorSpirit1", "刚刃一式 [GP]", {"require_valor": 1}),
				_br(&"spirit", &"spirit1", "气刃斩 I", {"require_valor": 0, "min_spirit": 14.0}),
			] + std_tac,
		},
		{
			"id": &"rising", "name": "上挑斩", "total_frames": 23,
			"active_start": 6, "active_end": 12, "combo_cancel_frame": 12, "dodge_cancel_frame": 13,
			"motion_value": 20.0, "spirit_delta": 13.0, "valor_gain": 7.0, "art_gain": 7.0,
			"reach": 104.0, "arc_start": 0.68, "arc_end": -0.88, "forward_lunge": 90.0,
			"hitstop_frames": 3.5, "sharpness_cost": 0.9,
			"branches": [
				_br(&"attack", &"overhead2", "纵斩 II"),
				_br(&"spirit", &"valorSpirit1", "刚刃一式 [GP]", {"require_valor": 1}),
				_br(&"spirit", &"spirit1", "气刃斩 I", {"require_valor": 0, "min_spirit": 14.0}),
			] + std_tac,
		},
		{
			"id": &"fade", "name": "袈裟斩", "total_frames": 30,
			"active_start": 7, "active_end": 14, "combo_cancel_frame": 16, "dodge_cancel_frame": 18,
			"motion_value": 24.0, "spirit_delta": 22.0, "valor_gain": 10.0, "art_gain": 10.0,
			"reach": 106.0, "arc_start": -1.18, "arc_end": 1.18, "forward_lunge": -295.0,
			"hitstop_frames": 4.5, "sharpness_cost": 1.0,
			"branches": [
				_br(&"spirit", &"spiritStep", "气刃踏步斩", {"min_spirit": 10.0}),
				_br(&"attack", &"thrust", "突刺"),
				_br(&"sheathe_carve", &"foresight", "看破斩 [见切]", {"cancel_frame": 14}),
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe", "cancel_frame": 15}),
			],
		},
		{
			"id": &"spiritStep", "name": "气刃踏步斩", "total_frames": 32,
			"active_start": 9, "active_end": 16, "combo_cancel_frame": 17, "dodge_cancel_frame": 20,
			"motion_value": 30.0, "spirit_delta": -14.0, "valor_gain": 12.0, "art_gain": 11.0,
			"reach": 118.0, "arc_start": -1.25, "arc_end": 1.08, "forward_lunge": 295.0,
			"hitstop_frames": 5.5, "sharpness_cost": 1.2, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"valorSpirit2", "刚刃二式", {"require_valor": 1}),
				_br(&"spirit", &"spirit2", "气刃斩 II", {"require_valor": 0, "min_spirit": 12.0}),
				_br(&"attack", &"rising", "上挑斩"),
			] + std_tac,
		},
		# Standard Spirit Combo
		{
			"id": &"spirit1", "name": "气刃斩 I", "total_frames": 27,
			"active_start": 7, "active_end": 14, "combo_cancel_frame": 14, "dodge_cancel_frame": 15,
			"motion_value": 29.0, "spirit_delta": -18.0, "valor_gain": 10.0, "art_gain": 10.0,
			"reach": 114.0, "arc_start": 1.28, "arc_end": -1.18, "forward_lunge": 160.0,
			"hitstop_frames": 5.0, "sharpness_cost": 1.1, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"spirit2", "气刃斩 II", {"min_spirit": 12.0}),
				_br(&"attack", &"thrust", "突刺"),
			] + std_tac,
		},
		{
			"id": &"spirit2", "name": "气刃斩 II", "total_frames": 27,
			"active_start": 7, "active_end": 14, "combo_cancel_frame": 14, "dodge_cancel_frame": 15,
			"motion_value": 34.0, "spirit_delta": -18.0, "valor_gain": 11.0, "art_gain": 11.0,
			"reach": 118.0, "arc_start": -1.38, "arc_end": 1.22, "forward_lunge": 180.0,
			"hitstop_frames": 5.5, "sharpness_cost": 1.2, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"spirit3", "气刃斩 III", {"min_spirit": 14.0}),
				_br(&"attack", &"rising", "上挑斩"),
			] + std_tac,
		},
		{
			"id": &"spirit3", "name": "气刃斩 III", "total_frames": 42,
			"active_start": 8, "active_end": 24, "hit_frames": [9, 17, 23],
			"combo_cancel_frame": 25, "dodge_cancel_frame": 26,
			"motion_value": 19.0, "spirit_delta": -22.0, "valor_gain": 14.0, "art_gain": 14.0,
			"reach": 120.0, "arc_start": -1.42, "arc_end": 1.42, "forward_lunge": 190.0,
			"hitstop_frames": 4.5, "sharpness_cost": 1.4, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"roundslash", "苍穹大回旋 [升刃]", {"min_spirit": 14.0}),
				_br(&"sheathe_carve", &"foresight", "看破斩 [见切]", {"cancel_frame": 24}),
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe", "cancel_frame": 24}),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true}),
			],
		},
		{
			"id": &"roundslash", "name": "苍穹大回旋", "total_frames": 48,
			"active_start": 11, "active_end": 21, "combo_cancel_frame": 24, "dodge_cancel_frame": 32,
			"motion_value": 48.0, "spirit_delta": -25.0, "valor_gain": 18.0, "art_gain": 18.0,
			"reach": 134.0, "arc_start": -PI, "arc_end": PI, "forward_lunge": 215.0,
			"hitstop_frames": 9.0, "levels_spirit": true, "auto_sheathe": true,
			"sharpness_cost": 1.5, "minds_eye": true,
			"branches": [
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe", "cancel_frame": 22}),
				_br(&"sheathe_carve", &"foresight", "看破斩 [见切]", {"cancel_frame": 24}),
			],
		},
		# Modern MH Fusion Derivations: Foresight Slash, Special Sheathe -> Iai Double Derivations, Helm Breaker!
		{
			"id": &"foresight", "name": "看破斩 · 见切", "total_frames": 38,
			"active_start": 19, "active_end": 27, "combo_cancel_frame": 24, "dodge_cancel_frame": 26,
			"iframe_start": 2, "iframe_end": 26, "is_foresight": true,
			"motion_value": 36.0, "spirit_delta": 18.0, "valor_gain": 20.0, "art_gain": 18.0,
			"reach": 128.0, "arc_start": -1.35, "arc_end": 1.35, "forward_lunge": 245.0,
			"hitstop_frames": 7.5, "trail_color": Color(0.45, 0.90, 1.0), "sharpness_cost": 1.0, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"roundslash", "苍穹大回旋 [直连升刃!]", {"require_foresight": true, "cancel_frame": 22}),
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe", "cancel_frame": 22}),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true}),
				_br(&"attack", &"overhead2", "纵斩 II"),
			],
		},
		{
			"id": &"iaiSlash", "name": "居合拔刀斩", "total_frames": 30,
			"active_start": 5, "active_end": 14, "hit_frames": [6, 12],
			"combo_cancel_frame": 14, "dodge_cancel_frame": 16,
			"buffs_spirit_regen_sec": 12.0,
			"motion_value": 24.0, "spirit_delta": 14.0, "valor_gain": 16.0, "art_gain": 14.0,
			"reach": 126.0, "arc_start": -1.25, "arc_end": 1.25, "forward_lunge": 290.0,
			"hitstop_frames": 5.5, "trail_color": Color(1.0, 0.88, 0.56), "sharpness_cost": 1.0, "minds_eye": true,
			"branches": [
				_br(&"attack", &"overhead2", "纵斩 II"),
				_br(&"spirit", &"valorSpirit2", "刚刃二式", {"require_valor": 1}),
				_br(&"spirit", &"spirit2", "气刃斩 II", {"require_valor": 0, "min_spirit": 12.0}),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true}),
				_br(&"sheathe_carve", &"foresight", "看破斩 [见切]", {"cancel_frame": 14}),
				_br(&"valor_sheathe", &"", "再入特殊纳刀", {"target_state": &"special_sheathe", "cancel_frame": 15}),
			],
		},
		{
			"id": &"iaiSpiritSlash", "name": "居合拔刀气刃斩 [绝反]", "total_frames": 36,
			"active_start": 5, "active_end": 14, "combo_cancel_frame": 18, "dodge_cancel_frame": 20,
			"counter_start": 1, "counter_end": 12, "iframe_start": 1, "iframe_end": 14,
			"is_iai_counter": true, "delayed_burst_count": 3, "delayed_burst_mv": 22.0,
			"motion_value": 56.0, "spirit_delta": 0.0, "valor_gain": 28.0, "art_gain": 24.0,
			"reach": 148.0, "arc_start": -1.85, "arc_end": 1.85, "forward_lunge": 420.0,
			"hitstop_frames": 11.0, "trail_color": Color(0.38, 0.88, 1.0), "sharpness_cost": 1.2, "minds_eye": true,
			"branches": [
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true, "cancel_frame": 16}),
				_br(&"spirit", &"spirit3", "气刃斩 III", {"min_spirit": 14.0}),
				_br(&"valor_sheathe", &"", "再入特殊纳刀", {"target_state": &"special_sheathe", "cancel_frame": 18}),
				_br(&"sheathe_carve", &"foresight", "看破斩 [见切]", {"cancel_frame": 18}),
			],
		},
		{
			"id": &"spiritThrust", "name": "气刃突刺", "total_frames": 30,
			"active_start": 7, "active_end": 13, "combo_cancel_frame": 16, "dodge_cancel_frame": 18,
			"auto_chain_on_hit": &"helmBreaker",
			"motion_value": 26.0, "spirit_delta": 0.0, "valor_gain": 12.0, "art_gain": 12.0,
			"reach": 128.0, "arc_start": -0.48, "arc_end": 0.48, "forward_lunge": 310.0,
			"hitstop_frames": 4.5, "trail_color": Color(1.0, 0.72, 0.28), "sharpness_cost": 1.0, "minds_eye": true,
			"branches": [
				_br(&"sheathe_carve", &"foresight", "看破斩 [见切]"),
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe"}),
			],
		},
		{
			"id": &"helmBreaker", "name": "气刃兜割 · 登龙", "total_frames": 54,
			"active_start": 26, "active_end": 34, "combo_cancel_frame": 38, "dodge_cancel_frame": 40,
			"iframe_start": 1, "iframe_end": 16, "aerial_peak_z": 118.0, "spirit_level_cost": 1,
			"delayed_burst_count": 5, "delayed_burst_mv": 24.0,
			"motion_value": 52.0, "spirit_delta": 0.0, "valor_gain": 25.0, "art_gain": 26.0,
			"reach": 142.0, "arc_start": -1.45, "arc_end": 1.45, "forward_lunge": 220.0,
			"hitstop_frames": 10.5, "trail_color": Color(1.0, 0.42, 0.24), "sharpness_cost": 1.6, "minds_eye": true,
			"branches": [
				_br(&"valor_sheathe", &"", "特殊纳刀 [落地续接!]", {"target_state": &"special_sheathe", "cancel_frame": 36}),
				_br(&"sheathe_carve", &"foresight", "看破斩 [见切]", {"cancel_frame": 38}),
			],
		},
		# Breaker Style (破势流)
		{
			"id": &"valorCancelOverhead", "name": "纳刀连斩·纵", "total_frames": 30,
			"active_start": 7, "active_end": 14, "combo_cancel_frame": 14, "dodge_cancel_frame": 16,
			"motion_value": 31.0, "spirit_delta": 24.0, "valor_gain": 34.0, "art_gain": 12.0,
			"reach": 116.0, "arc_start": -0.98, "arc_end": 0.98, "forward_lunge": 300.0,
			"hitstop_frames": 5.5, "trail_color": Color(0.35, 0.78, 1.0), "sharpness_cost": 1.1,
			"branches": [
				_br(&"attack", &"overhead2", "纵斩 II"),
				_br(&"spirit", &"valorSpirit1", "刚刃一式 [GP]", {"require_valor": 1}),
				_br(&"spirit", &"spirit1", "气刃斩 I", {"require_valor": 0, "min_spirit": 14.0}),
			] + std_tac,
		},
		{
			"id": &"valorCancelSpirit", "name": "纳刀连斩·气刃", "total_frames": 34,
			"active_start": 8, "active_end": 16, "combo_cancel_frame": 16, "dodge_cancel_frame": 18,
			"motion_value": 35.0, "spirit_delta": 14.0, "valor_gain": 42.0, "art_gain": 14.0,
			"reach": 124.0, "arc_start": 1.45, "arc_end": -1.35, "forward_lunge": 330.0,
			"hitstop_frames": 6.5, "trail_color": Color(0.25, 0.72, 1.0), "sharpness_cost": 1.2, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"valorSpirit2", "刚刃二式", {"require_valor": 1}),
				_br(&"spirit", &"spirit2", "气刃斩 II", {"require_valor": 0, "min_spirit": 12.0}),
				_br(&"attack", &"rising", "上挑斩"),
			] + std_tac,
		},
		{
			"id": &"valorSpirit1", "name": "刚刃一式 [GP]", "total_frames": 29,
			"active_start": 6, "active_end": 14, "combo_cancel_frame": 15, "dodge_cancel_frame": 17,
			"gp_start": 1, "gp_end": 13,
			"motion_value": 35.0, "spirit_delta": -15.0, "valor_gain": 10.0, "art_gain": 12.0,
			"reach": 122.0, "arc_start": 1.42, "arc_end": -1.38, "forward_lunge": 180.0,
			"hitstop_frames": 6.5, "trail_color": Color(0.25, 0.74, 1.0), "sharpness_cost": 1.1, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"valorSpirit2", "刚刃二式"),
				_br(&"attack", &"valorSpirit2", "刚刃二式"),
			] + std_tac,
		},
		{
			"id": &"valorGpCounter", "name": "刚刃·当身绝反", "total_frames": 28,
			"active_start": 3, "active_end": 11, "combo_cancel_frame": 12, "dodge_cancel_frame": 14,
			"iframe_start": 1, "iframe_end": 17,
			"motion_value": 54.0, "spirit_delta": 18.0, "valor_gain": 22.0, "art_gain": 20.0,
			"reach": 138.0, "arc_start": -1.68, "arc_end": 1.68, "forward_lunge": 250.0,
			"hitstop_frames": 10.0, "trail_color": Color(0.55, 0.90, 1.0), "sharpness_cost": 1.0, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"valorSpirit2", "刚刃二式"),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true}),
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe"}),
			],
		},
		{
			"id": &"valorSpirit2", "name": "刚刃二式", "total_frames": 29,
			"active_start": 7, "active_end": 14, "combo_cancel_frame": 14, "dodge_cancel_frame": 16,
			"motion_value": 40.0, "spirit_delta": -14.0, "valor_gain": 12.0, "art_gain": 13.0,
			"reach": 126.0, "arc_start": -1.48, "arc_end": 1.48, "forward_lunge": 205.0,
			"hitstop_frames": 6.5, "trail_color": Color(0.25, 0.74, 1.0), "sharpness_cost": 1.2, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"valorSpirit3", "刚刃三式·破岳"),
				_br(&"attack", &"rising", "上挑斩"),
			] + std_tac,
		},
		{
			"id": &"valorSpirit3", "name": "刚刃三式·破岳", "total_frames": 42,
			"active_start": 8, "active_end": 24, "hit_frames": [9, 17, 23],
			"combo_cancel_frame": 28, "dodge_cancel_frame": 28,
			"motion_value": 27.0, "spirit_delta": -18.0, "valor_gain": 18.0, "art_gain": 18.0,
			"reach": 136.0, "arc_start": -1.78, "arc_end": 1.78, "forward_lunge": 255.0,
			"hitstop_frames": 7.5, "trail_color": Color(0.35, 0.80, 1.0), "sharpness_cost": 1.5, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"valorSpirit1", "刚刃一式 [续连GP]"),
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe"}),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true}),
			],
		},
		# Phantom Style (影步流)
		{
			"id": &"adeptSlash1", "name": "追影一文字", "total_frames": 28,
			"active_start": 6, "active_end": 13, "combo_cancel_frame": 14, "dodge_cancel_frame": 18,
			"iframe_start": 1, "iframe_end": 10,
			"motion_value": 42.0, "spirit_delta": 22.0, "valor_gain": 0.0, "art_gain": 16.0,
			"reach": 132.0, "arc_start": -1.32, "arc_end": 1.32, "forward_lunge": 340.0,
			"hitstop_frames": 7.5, "trail_color": Color(1.0, 0.72, 0.28), "sharpness_cost": 1.0, "minds_eye": true,
			"branches": [
				_br(&"spirit", &"adeptFinisher", "无双断刃 [升刃!]"),
				_br(&"attack", &"adeptFinisher", "无双断刃 [升刃!]"),
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe"}),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1}),
			],
		},
		{
			"id": &"adeptFinisher", "name": "无双断刃", "total_frames": 42,
			"active_start": 8, "active_end": 21, "hit_frames": [9, 18],
			"combo_cancel_frame": 28, "dodge_cancel_frame": 26,
			"motion_value": 44.0, "spirit_delta": 12.0, "valor_gain": 0.0, "art_gain": 22.0,
			"reach": 144.0, "arc_start": -2.15, "arc_end": 2.15, "forward_lunge": 275.0,
			"hitstop_frames": 10.0, "levels_spirit": true, "trail_color": Color(1.0, 0.38, 0.25),
			"sharpness_cost": 1.4, "minds_eye": true,
			"branches": [
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe"}),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1}),
			],
		},
		# Secret Techniques (奥义)
		{
			"id": &"artReadiness", "name": "奥义·瞬影临战", "total_frames": 24,
			"active_start": 99, "active_end": 99, "combo_cancel_frame": 18, "dodge_cancel_frame": 18,
			"iframe_start": 1, "iframe_end": 22,
			"motion_value": 0.0, "spirit_delta": 0.0, "valor_gain": 0.0, "art_gain": 0.0,
			"reach": 0.0, "arc_start": 0.0, "arc_end": 0.0, "forward_lunge": 610.0,
			"hitstop_frames": 0.0, "sharpness_cost": 0.0,
			"branches": [
				_br(&"attack", &"overhead", "踏步纵斩"),
				_br(&"spirit", &"spirit1", "气刃斩 I", {"min_spirit": 14.0}),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true}),
			],
		},
		{
			"id": &"artJunctureStance", "name": "明镜止水·构", "total_frames": 66,
			"active_start": 99, "active_end": 99, "combo_cancel_frame": 50, "dodge_cancel_frame": 48,
			"counter_start": 2, "counter_end": 58,
			"motion_value": 0.0, "spirit_delta": 0.0, "valor_gain": 0.0, "art_gain": 0.0,
			"reach": 0.0, "arc_start": 0.0, "arc_end": 0.0, "forward_lunge": 0.0,
			"hitstop_frames": 0.0, "sharpness_cost": 0.0,
			"branches": [],
		},
		{
			"id": &"artJunctureCounter", "name": "明镜止水·十字绝斩", "total_frames": 38,
			"active_start": 4, "active_end": 16, "hit_frames": [5, 11],
			"combo_cancel_frame": 24, "dodge_cancel_frame": 24,
			"iframe_start": 1, "iframe_end": 28,
			"motion_value": 76.0, "spirit_delta": 30.0, "valor_gain": 30.0, "art_gain": 0.0,
			"reach": 164.0, "arc_start": -2.4, "arc_end": 2.4, "forward_lunge": 340.0,
			"hitstop_frames": 13.0, "trail_color": Color(1.0, 0.86, 0.42), "sharpness_cost": 1.5, "minds_eye": true,
			"branches": [
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe"}),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true}),
			],
		},
		{
			"id": &"artSakura", "name": "奥义·绯樱断空", "total_frames": 46,
			"active_start": 6, "active_end": 30, "hit_frames": [7, 13, 20, 25, 29],
			"combo_cancel_frame": 32, "dodge_cancel_frame": 32,
			"iframe_start": 1, "iframe_end": 14,
			"motion_value": 24.0, "spirit_delta": 20.0, "valor_gain": 24.0, "art_gain": 0.0,
			"reach": 148.0, "arc_start": -2.05, "arc_end": 2.05, "forward_lunge": 460.0,
			"hitstop_frames": 5.5, "levels_spirit": true, "trail_color": Color(1.0, 0.56, 0.72),
			"sharpness_cost": 2.0, "minds_eye": true,
			"branches": [
				_br(&"valor_sheathe", &"", "特殊纳刀 [特纳]", {"target_state": &"special_sheathe"}),
				_br(&"spirit_thrust", &"spiritThrust", "气刃突刺→登龙", {"min_spirit_level": 1, "allow_valor_helm": true}),
			],
		},
	]
	for d in defs:
		var a := AttackFrameData.create(d)
		_attacks[a.id] = a


static func get_available_branches(hunter: Hunter) -> Array[Dictionary]:
	if _attacks.is_empty():
		_init_attacks()
	var out: Array[Dictionary] = []
	var is_valor_on: bool = (GameState.selected_style == GameState.HuntingStyle.BREAKER and hunter.valor_active)

	if hunter.state in [&"idle", &"move"]:
		if hunter.sheathed:
			out.append(_make_ui_entry(&"attack", &"drawOverhead", &"attack", "拔刀踏步纵斩", true, "", true))
			out.append(_make_ui_entry(&"spirit", &"drawSpirit1", &"attack", "拔刀气刃斩 I", hunter.spirit_gauge >= 14.0, "气刃不足" if hunter.spirit_gauge < 14.0 else "", hunter.spirit_gauge >= 14.0))
			out.append(_make_ui_entry(&"fade_slash", &"fade", &"attack", "拔刀袈裟斩", true, "", false))
		else:
			out.append(_make_ui_entry(&"attack", &"overhead", &"attack", "踏步纵斩", true, "", true))
			if is_valor_on:
				out.append(_make_ui_entry(&"spirit", &"valorSpirit1", &"attack", "刚刃一式 [GP]", true, "", true))
			else:
				out.append(_make_ui_entry(&"spirit", &"spirit1", &"attack", "气刃斩 I", hunter.spirit_gauge >= 14.0, "气刃不足" if hunter.spirit_gauge < 14.0 else "", hunter.spirit_gauge >= 14.0))
			out.append(_make_ui_entry(&"fade_slash", &"fade", &"attack", "袈裟斩", true, "", false))
			var can_helm: bool = hunter.spirit_level >= 1 or (is_valor_on and hunter.valor_gauge >= 35.0)
			out.append(_make_ui_entry(&"spirit_thrust", &"spiritThrust", &"attack", "气刃突刺→登龙", can_helm, "" if can_helm else "需1阶刃色", can_helm))
		if GameState.selected_style == GameState.HuntingStyle.BREAKER:
			out.append(_make_ui_entry(&"valor_sheathe", &"", &"valor_sheathe", "蓄势纳刀 [受流]", hunter.stamina >= 10.0, "耐力不足" if hunter.stamina < 10.0 else "", false))
		elif GameState.selected_style == GameState.HuntingStyle.CLASSIC and not hunter.sheathed:
			out.append(_make_ui_entry(&"valor_sheathe", &"", &"special_sheathe", "特殊纳刀 [双居合]", hunter.stamina >= 10.0, "耐力不足" if hunter.stamina < 10.0 else "", hunter.stamina >= 10.0))
		return out

	if hunter.state == &"dodge":
		var win_ok: bool = hunter.state_frame >= 14.0
		out.append(_make_ui_entry(&"attack", &"rising", &"attack", "翻滚上挑斩", win_ok, "" if win_ok else "翻滚中", win_ok))
		if is_valor_on:
			out.append(_make_ui_entry(&"spirit", &"valorSpirit1", &"attack", "刚刃一式 [GP]", win_ok, "" if win_ok else "翻滚中", win_ok))
		else:
			var sp_ok: bool = win_ok and hunter.spirit_gauge >= 14.0
			out.append(_make_ui_entry(&"spirit", &"spirit1", &"attack", "气刃斩 I", sp_ok, "气刃不足" if hunter.spirit_gauge < 14.0 else ("" if win_ok else "翻滚中"), sp_ok))
		return out

	if hunter.state == &"special_sheathe":
		out.append(_make_ui_entry(&"attack", &"iaiSlash", &"attack", "居合拔刀斩 [+回气]", true, "", true))
		out.append(_make_ui_entry(&"spirit", &"iaiSpiritSlash", &"attack", "居合拔刀气刃斩 [绝反]", true, "", true))
		out.append(_make_ui_entry(&"dodge", &"", &"dodge", "翻滚取消", hunter.stamina >= 18.0, "", false))
		return out

	if hunter.state == &"valor_sheathe":
		out.append(_make_ui_entry(&"attack", &"valorCancelOverhead", &"attack", "纳刀连斩·纵", true, "", true))
		out.append(_make_ui_entry(&"spirit", &"valorCancelSpirit", &"attack", "纳刀连斩·气刃", true, "", true))
		return out

	if hunter.state == &"adept_run":
		out.append(_make_ui_entry(&"attack", &"adeptSlash1", &"attack", "追影一文字", true, "", true))
		out.append(_make_ui_entry(&"spirit", &"adeptSlash1", &"attack", "追影一文字", true, "", true))
		return out

	if hunter.state == &"attack" and hunter.current_attack != null:
		var atk := hunter.current_attack
		for raw_b in atk.branches:
			var b: Dictionary = raw_b
			var st_req: int = int(b.get("style", -1))
			if st_req >= 0 and int(GameState.selected_style) != st_req:
				continue
			var v_req: int = int(b.get("require_valor", -1))
			if v_req == 1 and not is_valor_on:
				continue
			if v_req == 0 and is_valor_on:
				continue

			var req_fs: bool = bool(b.get("require_foresight", false))
			if req_fs and not hunter.foresight_counter_success:
				out.append(_make_ui_entry(b["input"], b["target"], b["target_state"], String(b["label"]), false, "需看破成功", false))
				continue

			var min_sp: float = float(b.get("min_spirit", 0.0))
			var min_lv: int = int(b.get("min_spirit_level", 0))
			var allow_val: bool = bool(b.get("allow_valor_helm", false))
			var cancel_f: int = int(b.get("cancel_frame", -1))
			if cancel_f < 0:
				cancel_f = atk.combo_cancel_frame

			var window_open: bool = hunter.state_frame >= float(cancel_f)
			var res_ok: bool = true
			var reason: String = ""
			if min_sp > 0.0 and hunter.spirit_gauge < min_sp:
				res_ok = false
				reason = "气刃不足"
			elif min_lv > 0:
				var helm_ok: bool = hunter.spirit_level >= min_lv or (allow_val and is_valor_on and hunter.valor_gauge >= 35.0)
				if not helm_ok:
					res_ok = false
					reason = "需1阶刃色"
			if res_ok and not window_open:
				reason = "动作中"

			var can_fire: bool = res_ok and window_open
			out.append(_make_ui_entry(b["input"], b["target"], b["target_state"], String(b["label"]), res_ok, reason, can_fire))

	return out


static func resolve_branch(hunter: Hunter, input_buf: InputBuffer) -> Dictionary:
	var branches := get_available_branches(hunter)
	for entry in branches:
		if not bool(entry["window_open"]):
			continue
		var act: StringName = entry["input"]
		if input_buf.peek(act):
			if input_buf.consume(act):
				return entry
	return {}


static func _make_ui_entry(
	input_act: StringName,
	target: StringName,
	target_state: StringName,
	label: String,
	res_ok: bool,
	reason: String,
	window_open: bool
) -> Dictionary:
	return {
		"input": input_act,
		"target": target,
		"target_state": target_state,
		"label": label,
		"key_hint": String(KEY_HINTS.get(input_act, String(input_act))),
		"enabled": res_ok,
		"window_open": res_ok and window_open,
		"reason": reason,
		"highlight": res_ok and window_open,
	}
