extends SceneTree
## Actual city fixture and existing bounded practical lights.
const Plan = preload("res://scripts/world_plan.gd")
const Room = preload("res://scripts/central_blue_hour_public_room.gd")
const ENTRY = Vector3(18.5, 0.15, 29.0 - Plan.PUBLIC_FACADE_SETBACK)

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var output := OS.get_environment("BLUE_HOUR_ROOM_OUT")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		push_error("BLUE_HOUR_ROOM: Requires graphics and absolute BLUE_HOUR_ROOM_OUT.")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("BLUE_HOUR_ROOM: Cannot create capture directory.")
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
	var tries := [
		["sidewalk", Vector3(1.1, 1.66, -4.4), Vector3(0, 1.51, 3.20)],
		["threshold", Vector3(0.22, 1.66, 0.57), Vector3(0, 1.55, 5.2)]]
	if Room.enabled():
		var city: Node3D = game.get("city_details")
		if str(city.call("blue_hour_notice_at", ENTRY + Vector3(0, 1, 4.5))).is_empty():
			push_error("BLUE_HOUR_ROOM: Review flag did not stage the actual city room.")
			quit(1)
			return
		tries.append(["lobby", Vector3(0.12, 1.67, 3.75), Vector3(0.22, 1.83, 6.62)])
		tries.append(["egress", Vector3(-0.36, 1.67, 5.77), Vector3(0, 1.48, -0.41)])
	var mode := "candidate" if Room.enabled() else "baseline"
	var clock: Node = game.get("day_night")
	for hour in [12.0, 20.18]:
		clock.call("set_hour", hour)
		var phase := "noon" if hour == 12.0 else "dusk"
		for shot in tries:
			camera.global_position = ENTRY + (shot[1] as Vector3)
			camera.look_at(ENTRY + (shot[2] as Vector3))
			for _frame in range(4):
				await process_frame
				await RenderingServer.frame_post_draw
			var still := root.get_texture().get_image()
			var path := output.path_join("%s-%s-%s.png" % [mode, phase, shot[0]])
			if still == null or still.is_empty() or still.save_png(path) != OK:
				push_error("BLUE_HOUR_ROOM: failed to save real framebuffer.")
				quit(1)
				return
			print("BLUE_HOUR_ROOM_FRAME: ", still.get_size(), " ", path, " ", FileAccess.get_sha256(path))
	print("BLUE_HOUR_ROOM_CAPTURE PASS: ", tries.size() * 2)
	quit(0)
