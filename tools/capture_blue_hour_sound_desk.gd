extends SceneTree
## Actual city fixture and existing bounded practical lights.
const Plan = preload("res://scripts/world_plan.gd")
const Room = preload("res://scripts/central_blue_hour_public_room.gd")
const CounterEdge = preload("res://scripts/central_blue_hour_counter_edge.gd")
const Desk = preload("res://scripts/central_blue_hour_sound_desk.gd")
const ENTRY = Vector3(18.5, 0.15, 29.0 - Plan.PUBLIC_FACADE_SETBACK)

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var output := OS.get_environment("BLUE_HOUR_DESK_OUT")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		push_error("BLUE_HOUR_DESK: Requires graphics and absolute BLUE_HOUR_DESK_OUT.")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("BLUE_HOUR_DESK: Cannot create capture directory.")
		quit(1)
		return
	var game: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.get_node("GameMenus").call("hide_for_game")
	(game.get_node("HUD") as CanvasLayer).visible = false
	game.set_process(false)
	(game.get("player") as CharacterBody3D).set_physics_process(false)
	game.get_node("CityDetails").call("set_focus", ENTRY)
	var light: Node3D = game.get_node("NightLighting")
	light.call("set_focus", ENTRY)
	var camera: Camera3D = game.get("camera")
	camera.fov = 69.0
	if not Room.enabled():
		push_error("BLUE_HOUR_DESK_CAPTURE: enable the public room in both capture modes.")
		quit(1)
		return
	var tries := [
		["threshold", Vector3(0.22, 1.66, 0.57), Vector3(0, 1.55, 5.2), 69.0],
		["approach", Vector3(-0.18, 1.73, 4.24), Vector3(1.24, 1.38, 6.21), 69.0],
		["desk", Vector3(0.68, 1.33, 4.95), Vector3(1.12, 0.75, 5.94), 59.0]]

	var mode := "hero" if Desk.enabled() else "basic"
	if OS.get_cmdline_user_args().has(Room.DAYLIGHT_FLAG):
		mode += "-lightstop"
	if CounterEdge.enabled():
		mode += "-counter-edge"
	var clock: Node = game.get("day_night")
	var phase_filter := OS.get_environment("BLUE_HOUR_DESK_PHASE")
	var hours := [12.0, 20.18]
	if phase_filter == "noon" or phase_filter == "dusk":
		hours = [12.0 if phase_filter == "noon" else 20.18]
	for hour in hours:
		clock.call("set_hour", hour)
		var phase := "noon" if hour == 12.0 else "dusk"
		for shot in tries:
			camera.fov = shot[3]
			camera.global_position = ENTRY + (shot[1] as Vector3)
			camera.look_at(ENTRY + (shot[2] as Vector3))
			for _frame in range(4):
				await process_frame
				await RenderingServer.frame_post_draw
			var still := root.get_texture().get_image()
			var path := output.path_join("%s-%s-%s.png" % [mode, phase, shot[0]])
			if still == null or still.is_empty() or still.save_png(path) != OK:
				push_error("BLUE_HOUR_DESK: failed to save real framebuffer.")
				quit(1)
				return
			print("BLUE_HOUR_DESK_FRAME: ", still.get_size(), " ", path, " ", FileAccess.get_sha256(path))
	print("BLUE_HOUR_DESK_CAPTURE PASS: ", tries.size() * hours.size())
	quit(0)
