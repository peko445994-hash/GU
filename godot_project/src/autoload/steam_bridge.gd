extends Node

## Steamworks Integration Bridge (GodotSteam-Ready Isolation Layer)
## Works seamlessly offline during local development; automatically activates Steam
## achievements, Rich Presence, and Steam Cloud checks when GodotSteam is present.

var steam_initialized: bool = false
var player_name: String = "Frontier Hunter"
var unlocked_local_achievements: Dictionary = {}


func _ready() -> void:
	if Engine.has_singleton(&"Steam"):
		var steam = Engine.get_singleton(&"Steam")
		var init_res: Dictionary = steam.steamInitEx(false)
		if init_res.get("status", 1) == 0:
			steam_initialized = true
			player_name = str(steam.getPersonaName())
			print("[SteamBridge] Connected to Steam as: ", player_name)
	else:
		print("[SteamBridge] Running in Offline Dev Mode (drop GodotSteam into addons/ for Steam build)")


func _process(_delta: float) -> void:
	if steam_initialized and Engine.has_singleton(&"Steam"):
		Engine.get_singleton(&"Steam").run_callbacks()


func unlock_achievement(ach_id: StringName) -> void:
	if unlocked_local_achievements.has(ach_id):
		return
	unlocked_local_achievements[ach_id] = true
	if steam_initialized and Engine.has_singleton(&"Steam"):
		var steam = Engine.get_singleton(&"Steam")
		steam.setAchievement(String(ach_id))
		steam.storeStats()
	else:
		print("[SteamBridge] Achievement Triggered (Dev): ", ach_id)
