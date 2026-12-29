extends SceneTree
## Fixed-camera Windows replay from the playable scene and its normal city generator.

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var output := OS.get_environment("NIGHTGRID_PHYSICAL_CAPTURE_DIR")
	if DisplayServer.get_name() == "headless" or not output.is_absolute_path() or DirAccess.dir_exists_absolute(output):
		push_error("Requires a graphical run and a new absolute NIGHTGRID_PHYSICAL_CAPTURE_DIR")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	world.get_node("HUD").hide()
	var city: Node3D = world.get("city_details")
	var clock: Node = world.get("day_night")
	var player: CharacterBody3D = world.get("player")
	var camera: Camera3D = world.get("camera")
	clock.set("paused", true)
	world.set_process(false)
	camera.fov = 70.0
	var shots := [
		["m-line-and-signals", Vector3(208, 0.7, -57), Vector3(209, 3.0, -62), Vector3(231, 10, -51), 12.0],
		["east-gardens", Vector3(243, 0.7, -45), Vector3(234, 2.8, -39), Vector3(246, 8, -48), 18.5],
		["pier-storage", Vector3(-203, 0.7, -51), Vector3(-199, 3.4, -54), Vector3(-193.5, 7, -34), 12.0],
		["horizon-commons", Vector3(203, 0.7, 52), Vector3(201, 3.05, 55), Vector3(202, 4.1, 39), 2.02],
		["north-quay-market", Vector3(-29, 0.7, -192), Vector3(-34, 3.0, -191), Vector3(-29, 2.9, -201), 6.48],
	]
	if OS.get_cmdline_user_args().has("--corridor"):
		var docks := Vector3(-203, .7, -51)
		var glass := Vector3(121, .7, -124)
		var park := Vector3(203, .7, 35)
		shots = [
			["dock-front",docks,Vector3(-193,3,-54),Vector3(-192.5,4.3,-43.88),12.0],
			["dock-east",docks,Vector3(-175,5,-46),Vector3(-192.5,6,-34),12.0],
			["dock-roof",docks,Vector3(-211,32,-55),Vector3(-192.5,10,-34),12.0],
			["dock-back",docks,Vector3(-192,6,-5),Vector3(-192.5,7,-25),12.0],
			["dock-west",docks,Vector3(-202.9,3,-46),Vector3(-198.4,4,-35),12.0],
			["dock-night",docks,Vector3(-193,3,-54),Vector3(-192.5,4.3,-43.88),22.0],
			["glassline-west",glass,Vector3(121,1.6,-125.7),Vector3(125.3,1,-125.2),19.6667],
			["glassline-east",glass,Vector3(128,1.6,-125.7),Vector3(125.3,1,-125.2),19.6667],
			["glassline-north",glass,Vector3(125.3,1.6,-129),Vector3(125.3,1,-125.2),12.0],
			["glassline-south",glass,Vector3(125.3,1.6,-121),Vector3(125.3,1,-125.2),22.0],
			["glassline-outreach",glass,Vector3(109,1.7,-121),Vector3(107.6,1.2,-124.6),19.6667],
			["commons-face",park,Vector3(203,3,28),Vector3(203,5.4,35.74),12.0],
			["commons-reverse",park,Vector3(203,3,52),Vector3(203,5.4,35.74),22.0],
			["glassline-revisit",glass,Vector3(121,1.6,-125.7),Vector3(125.3,1,-125.2),19.6667],
		]
	var manifest: Array[Dictionary] = []
	for shot in shots:
		player.global_position = shot[1]
		player.velocity = Vector3.ZERO
		city.call("set_focus", shot[1])
		clock.call("set_hour", shot[4])
		camera.global_position = shot[2]
		camera.look_at(shot[3])
		for frame in range(100):
			await RenderingServer.frame_post_draw
		if not _save_frame(output, manifest, shot[0], camera, shot[3], shot[4]):
			quit(1)
			return
	var car: CharacterBody3D = world.get("cars")[0]
	car.global_position = Vector3(203.0, 0.65, 38.0)
	car.rotation = Vector3.ZERO
	car.velocity = Vector3.ZERO
	car.set("speed", 0.0)
	car.set_meta("claimed", true)
	player.global_position = car.global_position + Vector3.RIGHT * 2.6
	city.call("set_focus", car.global_position)
	clock.call("set_hour", 2.02)
	world.call("_toggle_car")
	for frame in range(10):
		await physics_frame
	world.set("yaw", 0.0)
	world.set("pitch", 0.58)
	world.call("_snap_camera")
	for frame in range(60):
		await RenderingServer.frame_post_draw
	if world.get("current_car") != car or not _save_frame(output, manifest, "horizon-gameplay-camera",
			camera, world.call("_camera_focus"), 2.02):
		quit(1)
		return
	var file := FileAccess.open(output.path_join("manifest.json"), FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify({"shots": manifest, "revision": OS.get_environment("NIGHTGRID_SOURCE_REVISION"),
		"adapter": RenderingServer.get_video_adapter_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "seed": root.get_node("GameSession").get("world_seed")}, "\t"))
	file.close()
	print("PHYSICAL_COHERENCE_CAPTURE_PASS")
	await preload("res://tests/retire_fixture.gd").finish(self,world,0)

func _save_frame(output: String, manifest: Array[Dictionary], name: String, camera: Camera3D,
		look: Vector3, hour: float) -> bool:
	var pixels := root.get_texture().get_image()
	var path := output.path_join(name + ".png")
	if pixels == null or pixels.is_empty() or pixels.save_png(path) != OK:
		push_error("Could not capture " + path)
		return false
	manifest.append({"file": name + ".png", "sha256": FileAccess.get_sha256(path),
		"resolution": [pixels.get_width(), pixels.get_height()], "camera": str(camera.global_position),
		"look": str(look), "hour": hour, "fov": camera.fov})
	return true
