extends Node

## Precision Hitstop ("卡肉顿帧") & Dramatic Time-Dilation Slow-Motion Manager
## plus Native Gamepad Haptic Rumble for heavy tactile Monster Hunter combat feel!

var hitstop_timer: float = 0.0
var hitstop_max: float = 0.0
var slowmo_timer: float = 0.0
var slowmo_scale: float = 1.0
var screen_flash: float = 0.0
var screen_flash_color: Color = Color.WHITE


func reset() -> void:
	hitstop_timer = 0.0
	hitstop_max = 0.0
	slowmo_timer = 0.0
	slowmo_scale = 1.0
	screen_flash = 0.0


func trigger_hitstop(frames_60fps: float) -> void:
	var scale: float = float(GameState.tuning.get("hitstop_scale", 1.0))
	var sec: float = (frames_60fps / 60.0) * scale
	if sec >= hitstop_timer:
		hitstop_max = maxf(0.001, sec)
	hitstop_timer = maxf(hitstop_timer, sec)


func is_hitstop_active() -> bool:
	return hitstop_timer > 0.0


func get_hitstop_ratio() -> float:
	if hitstop_timer <= 0.0:
		return 0.0
	return clampf(hitstop_timer / maxf(0.001, hitstop_max), 0.0, 1.0)


func trigger_slowmo(duration_sec: float, scale: float) -> void:
	slowmo_timer = maxf(slowmo_timer, duration_sec)
	slowmo_scale = minf(slowmo_scale, scale)


func trigger_flash(color: Color, intensity: float = 0.4) -> void:
	screen_flash_color = color
	screen_flash = maxf(screen_flash, intensity)


func rumble(weak: float, strong: float, duration_sec: float) -> void:
	var pads := Input.get_connected_joypads()
	if pads.size() > 0:
		Input.start_joy_vibration(pads[0], clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration_sec)


func is_frozen() -> bool:
	return hitstop_timer > 0.0


func step(raw_dt: float) -> float:
	if screen_flash > 0.0:
		screen_flash = maxf(0.0, screen_flash - raw_dt * 2.8)

	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - raw_dt)
		return 0.0

	if slowmo_timer > 0.0:
		slowmo_timer = maxf(0.0, slowmo_timer - raw_dt)
		if slowmo_timer <= 0.0:
			slowmo_scale = 1.0
		return raw_dt * slowmo_scale

	return raw_dt
