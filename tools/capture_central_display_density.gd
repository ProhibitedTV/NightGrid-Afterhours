extends SceneTree
## Reviewer screenshots of the original walk-in bays, not stand-alone mockups.
const WorldPlan = preload("res://scripts/world_plan.gd")
const STREET_FRONT = 29.0 - WorldPlan.PUBLIC_FACADE_SETBACK
var captures := 0

func _initialize() -> void:
	call_deferred("_review")

func _review() -> void:
	var output := OS.get_environment("CENTRAL_DISPLAY_OUT")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Set CENTRAL_DISPLAY_OUT and use a graphical renderer.")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Cannot create Central Exchange display capture directory.")
		quit(1)
		return
	var game: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.get_node("GameMenus").call("hide_for_game")
	(game.get_node("HUD") as CanvasLayer).visible = false
	game.set_process(false)
	(game.get("player") as CharacterBody3D).set_physics_process(false)
	game.get_node("CityDetails").call("set_focus", Vector3(0.0, 0.0, 29.0))
	var camera: Camera3D = game.get("camera")
	camera.fov = 51.0
	var clock: Node = game.get("day_night")
	var mode := "pilot" if OS.get_cmdline_user_args().has("--central-display-density") else "baseline"
	for hour in [12.0, 20.18]:
		clock.call("set_hour", hour)
		for x in [-18.5, 18.5]:
			camera.global_position = Vector3(x + 3.4, 1.89, 6.9)
			camera.look_at(Vector3(x, 1.76, 14.67))
			var store := "brickwater" if x < 0 else "repair"
			var time := "noon" if hour == 12.0 else "dusk"
			if not await _save(output.path_join("%s-%s-%s.png" % [mode, store, time])):
				return
			if OS.get_cmdline_user_args().has("--review-shop-interiors"):
				var exterior_fov := camera.fov
				camera.fov = 65.0
				camera.global_position = Vector3(x + 0.53, 1.73, STREET_FRONT + 0.69)
				camera.look_at(Vector3(x - 0.58, 1.64, STREET_FRONT + 3.17))
				if not await _save(output.path_join("%s-%s-%s-inside.png" % [mode, store, time])):
					return
				camera.fov = exterior_fov
	print("CENTRAL_DISPLAY_CAPTURE PASS: ", captures)
	quit(0)

func _save(path: String) -> bool:
	for frame in range(4):
		await process_frame
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(path) != OK:
		push_error("Missing real framebuffer: " + path)
		quit(1)
		return false
	captures += 1
	print("CENTRAL_DISPLAY_CAPTURE: ", image.get_size(), " ", path, " ", FileAccess.get_sha256(path))
	return true
