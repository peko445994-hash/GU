extends Node

## Global persistent state for Ashblade Covenant M1 Vertical Slice.
## Holds selected hunting style, secret techniques, armor loadout, live tuning, and hunt stats.

signal mode_changed(new_mode: StringName)
signal hud_dirty

enum HuntingStyle { BREAKER, PHANTOM, CLASSIC } # 破势流 / 影步流 / 古剑流

var mode: StringName = &"loadout" # &"loadout", &"playing", &"paused", &"victory", &"defeat"
var selected_style: int = HuntingStyle.CLASSIC
var selected_arts: Array[StringName] = [&"readiness", &"juncture"]
var selected_armor_set_id: StringName = &"glade_scout"

var max_carts: int = 3

# Live tunable combat parameters (editable at runtime in Tab Debug Drawer!)
var tuning: Dictionary = {
	"roll_iframes": 15.0,
	"adept_window_frames": 16.0,
	"valor_gp_frames": 13.0,
	"hitstop_scale": 1.0,
	"boss_speed_scale": 1.0,
	"boss_damage_scale": 1.0,
	"hunter_damage_scale": 1.0,
	"show_hitboxes": false,
	"show_telegraphs": true,
	"soft_aim_assist": true,
	"boss_forced_attack": &"auto",
}

var active_skills: Dictionary = {}
var stats: Dictionary = {}


func _ready() -> void:
	reset_stats()
	recompute_skills()


func reset_stats() -> void:
	stats = {
		"elapsed_sec": 0.0,
		"total_damage": 0,
		"max_hit": 0,
		"gp_count": 0,
		"adept_count": 0,
		"valor_sheathe_count": 0,
		"arts_used": 0,
		"carts": 0,
		"head_broken": false,
		"tail_severed": false,
		"tail_carved": false,
		"potions_used": 0,
		"topples": 0,
	}


func recompute_skills() -> void:
	active_skills = ArmorSkillDB.evaluate_set_skills(selected_armor_set_id)


func set_mode(next_mode: StringName) -> void:
	mode = next_mode
	mode_changed.emit(mode)


func get_style_name(style_id: int = -1) -> String:
	var s := selected_style if style_id < 0 else style_id
	match s:
		HuntingStyle.BREAKER:
			return "破势流"
		HuntingStyle.PHANTOM:
			return "影步流"
		HuntingStyle.CLASSIC:
			return "苍铁本家 · 专注太刀"
	return "破势流"


func get_style_art_slots(style_id: int = -1) -> int:
	var s := selected_style if style_id < 0 else style_id
	return 2 if s == HuntingStyle.CLASSIC else 1


func get_effective_roll_iframes() -> float:
	var bonus := 0.0
	var evade_lvl: int = active_skills.get(&"evade_window", 0)
	if evade_lvl == 1:
		bonus = 4.0
	elif evade_lvl >= 2:
		bonus = 8.0
	return float(tuning["roll_iframes"]) + bonus


func get_effective_crit_mult() -> float:
	return 1.40 if active_skills.get(&"crit_boost", 0) >= 1 else 1.25


func get_weakness_exploit_affinity() -> float:
	return 50.0 if active_skills.get(&"weakness_exploit", 0) >= 1 else 25.0


func get_sharpness_cost_mult() -> float:
	return 0.50 if active_skills.get(&"razor_sharp", 0) >= 1 else 1.0


func get_attack_flat_bonus() -> float:
	var lvl: int = active_skills.get(&"attack_up", 0)
	if lvl == 1:
		return 12.0
	elif lvl == 2:
		return 20.0
	elif lvl >= 3:
		return 30.0
	return 0.0


func get_focus_gauge_mult() -> float:
	return 1.25 if active_skills.get(&"focus", 0) >= 1 else 1.0


func get_sheathe_speed_mult() -> float:
	return 1.30 if active_skills.get(&"quick_sheathe", 0) >= 1 else 1.0
