class_name ArmorSkillDB
extends RefCounted

## Classic Monster Hunter Skill-Point System (+10 / +15 / +20 Activation Thresholds!)
## Provides 3 selectable Frontier Armor Loadouts in M1 Demo so players immediately experience
## real build-crafting differences (Weakness Exploit + Crit Boost vs Quick Sheathe + Focus vs Evade +2 + Razor Sharp).

const SKILL_DEFS: Dictionary = {
	&"attack_up": {
		"name": "攻击",
		"thresholds": [
			{"pts": 20, "lvl": 3, "label": "攻击力 UP【大】(+30)"},
			{"pts": 15, "lvl": 2, "label": "攻击力 UP【中】(+20)"},
			{"pts": 10, "lvl": 1, "label": "攻击力 UP【小】(+12)"},
		],
	},
	&"weakness_exploit": {
		"name": "痛击",
		"thresholds": [{"pts": 10, "lvl": 1, "label": "弱点特效 (弱点会心+50%)"}],
	},
	&"crit_boost": {
		"name": "会心强化",
		"thresholds": [{"pts": 10, "lvl": 1, "label": "超会心 (会心倍率 1.40×)"}],
	},
	&"razor_sharp": {
		"name": "斩味",
		"thresholds": [{"pts": 10, "lvl": 1, "label": "利刃 (锋利度消耗减半)"}],
	},
	&"quick_sheathe": {
		"name": "纳刀",
		"thresholds": [{"pts": 10, "lvl": 1, "label": "纳刀术 (蓄势纳刀加速)"}],
	},
	&"focus": {
		"name": "蓄力",
		"thresholds": [{"pts": 10, "lvl": 1, "label": "集中 (炼气/破势蓄槽 +25%)"}],
	},
	&"evade_window": {
		"name": "回避性能",
		"thresholds": [
			{"pts": 15, "lvl": 2, "label": "回避性能 +2 (无敌帧 +8F)"},
			{"pts": 10, "lvl": 1, "label": "回避性能 +1 (无敌帧 +4F)"},
		],
	},
}

const ARMOR_SETS: Array[Dictionary] = [
	{
		"id": &"glade_scout",
		"name": "翠林斥候混装（弱特超会）",
		"summary": "痛击+10 / 会心强化+10 / 攻击+10",
		"points": {
			&"weakness_exploit": 10,
			&"crit_boost": 10,
			&"attack_up": 10,
		},
	},
	{
		"id": &"breaker_iron",
		"name": "苍铁破势套（纳刀集中利刃）",
		"summary": "纳刀+10 / 蓄力+10 / 斩味+10",
		"points": {
			&"quick_sheathe": 10,
			&"focus": 10,
			&"razor_sharp": 10,
		},
	},
	{
		"id": &"phantom_pelt",
		"name": "岚羽影步套（回性+2 利刃）",
		"summary": "回避性能+15 / 斩味+10 / 攻击+10",
		"points": {
			&"evade_window": 15,
			&"razor_sharp": 10,
			&"attack_up": 10,
		},
	},
]


static func get_set_by_id(set_id: StringName) -> Dictionary:
	for s in ARMOR_SETS:
		if s["id"] == set_id:
			return s
	return ARMOR_SETS[0]


static func evaluate_set_skills(set_id: StringName) -> Dictionary:
	var set_data := get_set_by_id(set_id)
	var pts: Dictionary = set_data["points"]
	var active: Dictionary = {}
	for skill_key in pts.keys():
		if not SKILL_DEFS.has(skill_key):
			continue
		var total_pts: int = int(pts[skill_key])
		for th in SKILL_DEFS[skill_key]["thresholds"]:
			if total_pts >= int(th["pts"]):
				active[skill_key] = int(th["lvl"])
				break
	return active


static func get_active_skill_labels(set_id: StringName) -> PackedStringArray:
	var set_data := get_set_by_id(set_id)
	var pts: Dictionary = set_data["points"]
	var labels := PackedStringArray()
	for skill_key in pts.keys():
		if not SKILL_DEFS.has(skill_key):
			continue
		var total_pts: int = int(pts[skill_key])
		for th in SKILL_DEFS[skill_key]["thresholds"]:
			if total_pts >= int(th["pts"]):
				labels.append(str(th["label"]))
				break
	return labels
