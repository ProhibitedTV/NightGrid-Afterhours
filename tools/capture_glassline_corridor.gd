extends SceneTree
## Matched root-viewport captures of the playable Glassline corridor.
## Settled fixed viewpoints are a render budget sample, not traversal FPS.
const VIEWS = [
	["crossing", Vector3(106.3, 2.05, -107.2), Vector3(127.0, 2.20, -104.9)],
	["quay", Vector3(141.5, 2.05, -110.4), Vector3(134.5, 2.30, -101.88)]
]
const MODES = [["day", 12.0, "clear"], ["dusk", 19.15, "clear"], ["wet", 19.15, "rain"]]
const SAMPLE_COUNT = 120

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var output := OS.get_environment("NIGHTGRID_GLASSLINE_VISUAL_DIR")
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		_fail("Forward+ graphical run required")
		return
	if not output.is_absolute_path() or DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail("Set a new absolute NIGHTGRID_GLASSLINE_VISUAL_DIR")
		return
	create_timer(120.0, true, false, true).timeout.connect(func(): _fail("Timed out"))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(game)
	await process_frame
	game.get_node("GameMenus").call("hide_for_game")
	game.get_node("HUD").hide()
	game.call("_apply_game_settings", {"ssr_enabled": true, "ao_enabled": true, "glow_enabled": true,
		"fog_enabled": true, "vsync_enabled": false})
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game.set_process_input(false)
	game.set_process(false)
	game.get_node("SurfaceTraffic").process_mode = Node.PROCESS_MODE_DISABLED
	var player: CharacterBody3D = game.get("player")
	var camera: Camera3D = game.get("camera")
	var city: Node = game.get("city_details")
	var clock: Node = game.get("day_night")
	player.set_physics_process(false)
	player.global_position = Vector3(116.0, 1.15, -106.0)
	city.call("set_focus", player.global_position)
	game.get("street_lights").call("set_focus", player.global_position)
	game.get("venue_system").call("set_focus", player.global_position)
	game.get("civic_services").call("set_focus", player.global_position)
	clock.set("paused", true)
	camera.make_current()
	camera.fov = 58.0

	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var records: Array[Dictionary] = []
	for mode in MODES:
		var hour: float = mode[1]
		var weather: String = mode[2]
		if not clock.call("set_weather", weather):
			_fail("Weather rejected: " + weather)
			return
		clock.call("set_hour", hour)
		game.get("venue_system").call("set_hour", hour)
		game.get("civic_services").call("set_hour", hour)
		var wait_until := Time.get_ticks_msec() + 3600
		while Time.get_ticks_msec() < wait_until:
			await RenderingServer.frame_post_draw
		var film: float = clock.call("surface_film")
		if (weather == "rain" and film < 0.70) or (weather == "clear" and film > 0.02):
			_fail("Unexpected surface film for " + weather)
			return
		for view in VIEWS:
			var eye: Vector3 = view[1]
			var aim: Vector3 = view[2]
			camera.global_position = eye
			camera.look_at(aim)
			for frame in range(40):
				await RenderingServer.frame_post_draw
			var wall: Array[float] = []
			var gpu: Array[float] = []
			var cpu: Array[float] = []
			var then := Time.get_ticks_usec()
			for frame in range(SAMPLE_COUNT):
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				wall.append((now - then) / 1000.0)
				then = now
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
			var label := "%s-%s" % [view[0], mode[0]]
			var path := output.path_join(label + ".png")
			var image := root.get_texture().get_image()
			if image == null or image.is_empty() or image.save_png(path) != OK:
				_fail("Framebuffer read/save failed for " + label)
				return
			records.append({"shot": label, "eye": str(eye), "aim": str(aim), "hour": hour,
				"weather": weather, "film": film, "size": str(image.get_size()),
				"sha256": FileAccess.get_sha256(path), "frames": SAMPLE_COUNT,
				"wall_p50_ms": _percentile(wall, .5), "wall_p95_ms": _percentile(wall, .95),
				"wall_p99_ms": _percentile(wall, .99), "viewport_cpu_p95_ms": _percentile(cpu, .95),
				"viewport_gpu_p95_ms": _percentile(gpu, .95),
				"above_33_ms": wall.filter(func(ms: float): return ms > 33.33).size()})
	var manifest := FileAccess.open(output.path_join("manifest.json"), FileAccess.WRITE)
	if manifest == null:
		_fail("Manifest open failed")
		return
	manifest.store_string(JSON.stringify({"device": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "engine": Engine.get_version_info()["string"],
		"revision": OS.get_environment("NIGHTGRID_SOURCE_REVISION"), "stationary": true, "traffic": "disabled",
		"pilot": "--glassline-quay-pilot" in OS.get_cmdline_user_args(), "captures": records}, "\t"))
	manifest.close()
	print("GLASSLINE_VISUAL PASS")
	quit()

func _percentile(values: Array[float], percentile: float) -> float:
	values.sort()
	return values[clampi(ceili(values.size() * percentile) - 1, 0, values.size() - 1)]

func _fail(message: String) -> void:
	push_error("GLASSLINE_VISUAL: " + message)
	quit(1)
