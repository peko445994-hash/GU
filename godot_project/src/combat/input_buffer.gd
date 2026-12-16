class_name InputBuffer
extends RefCounted

## 9-Frame (150ms) Action Input Buffer + 2.5D Inverse Mouse Projection + Gamepad Support
## Guarantees crisp, never-dropped combo chains, GP parries, and J-Evades.

const BUFFER_FRAMES: float = 9.0

const TRACKED_ACTIONS: Array[StringName] = [
	&"attack",
	&"spirit",
	&"fade_slash",
	&"dodge",
	&"sheathe_carve",
	&"valor_sheathe",
	&"spirit_thrust",
	&"art_1",
	&"art_2",
	&"use_potion",
	&"use_whetstone",
	&"lock_on",
]

var _timers: Dictionary = {}
var move_vec: Vector2 = Vector2.ZERO
var mouse_world: Vector2 = Vector2.ZERO
var use_mouse_aim: bool = false
var holding_sprint: bool = false
var holding_valor_sheathe: bool = false
var gamepad_connected: bool = false


func _init() -> void:
	for act in TRACKED_ACTIONS:
		_timers[act] = 0.0


func clear() -> void:
	for act in TRACKED_ACTIONS:
		_timers[act] = 0.0


func handle_input_event(event: InputEvent) -> void:
	if GameState.mode == &"playing":
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
				use_mouse_aim = true
		elif event is InputEventMouseMotion and event.relative.length_squared() > 4.0:
			use_mouse_aim = true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_J, KEY_K, KEY_F, KEY_Q, KEY_C]:
			use_mouse_aim = false
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		use_mouse_aim = false


func update(dt: float, world_mouse_ground: Vector2) -> void:
	var dt_frames := dt * 60.0
	for act in TRACKED_ACTIONS:
		var rem: float = float(_timers.get(act, 0.0))
		if rem > 0.0:
			_timers[act] = maxf(0.0, rem - dt_frames)
		if Input.is_action_just_pressed(act):
			_timers[act] = BUFFER_FRAMES

	# Simultaneous LMB + RMB triggers Fade Slash (classic MH feel!)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		if Input.is_action_just_pressed(&"attack") or Input.is_action_just_pressed(&"spirit"):
			_timers[&"fade_slash"] = BUFFER_FRAMES
			_timers[&"attack"] = 0.0
			_timers[&"spirit"] = 0.0

	mouse_world = world_mouse_ground

	var mv := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	move_vec = mv.limit_length(1.0)
	holding_sprint = Input.is_action_pressed(&"sprint") or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.45
	holding_valor_sheathe = Input.is_action_pressed(&"valor_sheathe") or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.45
	gamepad_connected = Input.get_connected_joypads().size() > 0


func consume(action: StringName) -> bool:
	if float(_timers.get(action, 0.0)) > 0.0:
		_timers[action] = 0.0
		return true
	return false


func peek(action: StringName) -> bool:
	return float(_timers.get(action, 0.0)) > 0.0
