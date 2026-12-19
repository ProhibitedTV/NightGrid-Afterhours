extends RefCounted
## Installs one shared action map for keyboard and standard Xbox/XInput-style
## gamepads. The rest of gameplay never reads hard-coded hardware input.
const DaylightPath = preload("res://scripts/daylight_path.gd")
const ACTIONS = [
	"photo_mode", "photo_down", "photo_up", "cinematic_hold", "cinematic_skip",
	"move_left", "move_right", "move_forward", "move_backward",
	"look_left", "look_right", "look_up", "look_down",
	"skate_load", "skate_pop", "skate_left", "skate_right", "skate_slide", "skate_spin_left", "skate_spin_right", "skate_manual",
	"ev_charge", "skate_toggle", "sprint", "jump", "drive_accelerate", "drive_reverse", "drive_brake",
	"interact", "car_toggle", "transit_toggle", "interior_toggle",
	"use_supply", "service_one", "service_two", "service_three", "radio_toggle", "radio_next",
	"game_pause", "game_back", "map_open", "journal_open", "phone_open", "game_save", "game_load", "game_new",
	"advance_clock", "pause_clock", "sky_weather_cycle", "toggle_fps", "toggle_ssr", "record_frame_trace",
	"capture_playtest_frame", "playtest_mark", "compare_render_look", "vehicle_view",
	"weapon_cycle", "weapon_aim", "weapon_fire", "weapon_reload", "weapon_wheel"
]

static func install(photo_key := 0) -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.18)
		else:
			InputMap.action_erase_events(action)
			InputMap.action_set_deadzone(action, 0.18)
	bind_photo(photo_key)
	_key("cinematic_hold", KEY_BRACKETLEFT)
	_button("cinematic_hold", JOY_BUTTON_LEFT_SHOULDER)
	_key("cinematic_skip", KEY_BRACKETRIGHT)
	_button("cinematic_skip", JOY_BUTTON_RIGHT_SHOULDER)
	_key("photo_down", KEY_Q)
	_key("photo_up", KEY_E)
	_button("photo_down", JOY_BUTTON_LEFT_SHOULDER)
	_button("photo_up", JOY_BUTTON_RIGHT_SHOULDER)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("move_forward", KEY_W)
	_key("move_backward", KEY_S)
	_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis("move_backward", JOY_AXIS_LEFT_Y, 1.0)
	_axis("look_left", JOY_AXIS_RIGHT_X, -1.0)
	_axis("look_right", JOY_AXIS_RIGHT_X, 1.0)
	_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0)
	_key("ev_charge",KEY_J)
	_button("ev_charge",JOY_BUTTON_RIGHT_STICK)
	_key("skate_toggle", KEY_K)
	_key("skate_load", KEY_DOWN)
	_key("skate_pop", KEY_UP)
	_key("skate_left", KEY_LEFT)
	_key("skate_right", KEY_RIGHT)
	_key("skate_slide", KEY_CTRL)
	_button("skate_slide", JOY_BUTTON_B)
	_key("skate_manual", KEY_C)
	_button("skate_manual", JOY_BUTTON_RIGHT_STICK)
	_key("skate_spin_left", KEY_Z)
	_key("skate_spin_right", KEY_X)
	_axis("skate_spin_left", JOY_AXIS_TRIGGER_LEFT, 1.)
	_axis("skate_spin_right", JOY_AXIS_TRIGGER_RIGHT, 1.)
	# D-pad right belongs to the radio only in a vehicle.
	_button("skate_toggle", JOY_BUTTON_DPAD_RIGHT)
	_key("sprint", KEY_SHIFT)
	_button("sprint", JOY_BUTTON_LEFT_STICK)
	_key("jump", KEY_SPACE)
	_button("jump", JOY_BUTTON_A)
	_key("drive_accelerate", KEY_W)
	_axis("drive_accelerate", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_key("drive_reverse", KEY_S)
	_axis("drive_reverse", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_key("drive_brake", KEY_SPACE)
	_button("drive_brake", JOY_BUTTON_B)
	_key("interact", KEY_G)
	_button("interact", JOY_BUTTON_X)
	_key("vehicle_view", KEY_V)
	_button("vehicle_view", JOY_BUTTON_DPAD_LEFT) # context-specific, weapon cycle on foot
	_key("car_toggle", KEY_E)
	_button("car_toggle", JOY_BUTTON_Y)
	_key("transit_toggle", KEY_F)
	_button("transit_toggle", JOY_BUTTON_RIGHT_SHOULDER)
	_key("interior_toggle", KEY_H)
	_button("interior_toggle", JOY_BUTTON_LEFT_SHOULDER)
	_key("use_supply", KEY_R)
	_key("weapon_cycle", KEY_Q)
	_key("weapon_wheel", KEY_C)
	_button("weapon_wheel", JOY_BUTTON_RIGHT_STICK)
	_key("weapon_reload", KEY_Z)
	_mouse("weapon_aim", MOUSE_BUTTON_RIGHT)
	_mouse("weapon_fire", MOUSE_BUTTON_LEFT)
	_button("weapon_cycle", JOY_BUTTON_DPAD_LEFT)
	_button("weapon_reload", JOY_BUTTON_DPAD_UP)
	_axis("weapon_aim", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis("weapon_fire", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_key("radio_toggle", KEY_B)
	_key("radio_next", KEY_N)
	_button("radio_toggle", JOY_BUTTON_DPAD_RIGHT)
	_button("radio_next", JOY_BUTTON_DPAD_UP)
	_button("use_supply", JOY_BUTTON_DPAD_DOWN)
	_key("service_one", KEY_1)
	_button("service_one", JOY_BUTTON_A)
	_key("service_two", KEY_2)
	_button("service_two", JOY_BUTTON_X)
	# Y is a venue-menu shortcut only when a venue dialogue is open.
	# Outside the panel, Y remains the car toggle.
	_key("service_three", KEY_3)
	_button("service_three", JOY_BUTTON_Y)
	_key("game_pause", KEY_ESCAPE)
	_button("game_pause", JOY_BUTTON_START)
	_button("game_back", JOY_BUTTON_B)
	_key("map_open", KEY_M)
	_button("map_open", JOY_BUTTON_BACK)
	_key("journal_open", KEY_TAB)
	_key("phone_open", KEY_P)
	_key("game_save", KEY_F5)
	_key("game_new", KEY_F6)
	_key("game_load", KEY_F9)
	_key("advance_clock", KEY_T)
	_key("sky_weather_cycle", KEY_F2)
	_key("pause_clock", KEY_Y)
	_key("toggle_fps", KEY_F3)
	_key("toggle_ssr", KEY_F4)
	_key("record_frame_trace", KEY_F8)
	_key("playtest_mark", KEY_F7)
	_key("capture_playtest_frame", KEY_F10)
	_key("compare_render_look", KEY_F11)
	# Explicit UI navigation on typical controllers; native focusable buttons,
	# sliders and checkboxes then support the same D-pad and accept controls.
	_ensure_ui_key("ui_accept", KEY_ENTER)
	_ensure_ui_button("ui_accept", JOY_BUTTON_A)
	_ensure_ui_button("ui_cancel", JOY_BUTTON_B)
	_ensure_ui_button("ui_up", JOY_BUTTON_DPAD_UP)
	_ensure_ui_button("ui_down", JOY_BUTTON_DPAD_DOWN)
	_ensure_ui_button("ui_left", JOY_BUTTON_DPAD_LEFT)
	_ensure_ui_button("ui_right", JOY_BUTTON_DPAD_RIGHT)

static func bind_photo(index: int) -> void:
	InputMap.action_erase_events("photo_mode")
	_key("photo_mode", DaylightPath.KEYS[index])

static func walk_vector() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_forward", "move_backward")

static func look_vector() -> Vector2:
	return Input.get_vector("look_left", "look_right", "look_up", "look_down")

static func is_gamepad_event(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return true
	if event is InputEventJoypadMotion:
		return absf(event.axis_value) > 0.32
	return false

static func _mouse(action: String, index: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	InputMap.action_add_event(action, event)

static func _key(action: String, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	InputMap.action_add_event(action, event)

static func _button(action: String, index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	InputMap.action_add_event(action, event)

static func _axis(action: String, index: JoyAxis, direction: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = index
	event.axis_value = direction
	InputMap.action_add_event(action, event)

static func _ensure_ui_key(action: String, code: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = code
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey and existing.physical_keycode == code:
			return
	InputMap.action_add_event(action, event)

static func _ensure_ui_button(action: String, index: JoyButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadButton and existing.button_index == index:
			return
	var event := InputEventJoypadButton.new()
	event.button_index = index
	InputMap.action_add_event(action, event)
