extends SceneTree
## Matched single-factor render diagnostics; never changes persistent quality.
## Settled fixed viewpoints are a render budget sample, not traversal FPS.
const VIEWS = [
	["crossing", Vector3(106.3, 2.05, -107.2), Vector3(127.0, 2.20, -104.9)],
	["quay", Vector3(141.5, 2.05, -110.4), Vector3(134.5, 2.30, -101.88)]
]

const SAMPLE_COUNT = 120

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var output := OS.get_environment("NIGHTGRID_GLASSLINE_PROFILE_DIR")
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		_fail("Forward+ graphical run required")
		return
	if not output.is_absolute_path() or DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail("Set a new absolute NIGHTGRID_GLASSLINE_PROFILE_DIR")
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


	var clock_node: Node = game.get("day_night")
	clock_node.call("set_weather", "clear")
	clock_node.call("set_hour", 19.15)
	game.get("street_lights").call("set_focus", player.global_position)
	game.get("venue_system").call("set_hour", 19.15)
	var we: WorldEnvironment = game.get("world_environment")
	var env := we.environment
	var sun: DirectionalLight3D = clock_node.get("_sun")
	if not is_instance_valid(sun):
		_fail("Day/night sun unavailable")
		return
	var base := {"ssr_enabled": env.ssr_enabled, "ssao_enabled": env.ssao_enabled,
		"fog_enabled": env.fog_enabled, "glow_enabled": env.glow_enabled,
		"volumetric_fog_enabled": env.volumetric_fog_enabled}
	var base_sun := sun.shadow_enabled
	var base_shadow_distance := sun.directional_shadow_max_distance
	var base_camera_far := camera.far
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var cases = [["crossing-baseline", 0, ""], ["quay-baseline", 1, ""],
		["quay-no-sun-shadow", 1, "sun"], ["quay-no-ssr", 1, "ssr_enabled"],
		["quay-no-ao", 1, "ssao_enabled"], ["quay-no-fog", 1, "fog_enabled"],
		["quay-no-glow", 1, "glow_enabled"], ["quay-no-volumetric", 1, "volumetric_fog_enabled"],
		["quay-shadow-96m", 1, "shadow-distance"], ["quay-view-200m", 1, "view-distance"],
		["quay-restored", 1, ""], ["crossing-restored", 0, ""]]
	if "--glassline-profile-distance" in OS.get_cmdline_user_args():
		cases = [cases[1], cases[8], cases[9], cases[10]]
	var records: Array[Dictionary] = []
	for mode in cases:
		for key in base:
			env.set(key, base[key])
		sun.shadow_enabled = base_sun
		clock_node.set("_original_shadow_distance", base_shadow_distance)
		sun.directional_shadow_max_distance = base_shadow_distance
		camera.far = base_camera_far
		var selector: String = mode[2]
		if selector == "sun":
			sun.shadow_enabled = false
		elif selector == "shadow-distance":
			clock_node.set("_original_shadow_distance", 96.0)
			sun.directional_shadow_max_distance = 96.0
		elif selector == "view-distance":
			camera.far = 200.0
		elif not selector.is_empty():
			env.set(selector, false)
		var view: Array = VIEWS[mode[1]]
		camera.global_position = view[1]
		camera.look_at(view[2])
		for frame in range(55):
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
		var vis := _counts(Viewport.RENDER_INFO_TYPE_VISIBLE)
		var shadow := _counts(Viewport.RENDER_INFO_TYPE_SHADOW)
		var rec := {"mode": mode[0], "visible": vis, "shadow": shadow,
			"wall_p50_ms": _percentile(wall,.5), "wall_p95_ms": _percentile(wall,.95),
			"cpu_p95_ms": _percentile(cpu,.95), "gpu_p95_ms": _percentile(gpu,.95)}
		records.append(rec)
		print("GLASSLINE_PROFILE ", JSON.stringify(rec))
	var result := FileAccess.open(output.path_join("profile.json"), FileAccess.WRITE)
	if result == null:
		_fail("Profile report could not open")
		return
	result.store_string(JSON.stringify({"revision": OS.get_environment("NIGHTGRID_SOURCE_REVISION"),
		"adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"resolution": str(root.size), "baseline_effects": base, "baseline_sun_shadows": base_sun,
		"batches": city.call("get_render_batch_stats"), "records": records}, "	"))
	result.close()
	print("GLASSLINE_PROFILE PASS")
	quit()

func _counts(view: Viewport.RenderInfoType) -> Dictionary:
	return {"draws": root.get_render_info(view, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"objects": root.get_render_info(view, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		"primitives": root.get_render_info(view, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)}

func _percentile(values: Array[float], percentile: float) -> float:
	values.sort()
	return values[clampi(ceili(values.size() * percentile) - 1, 0, values.size() - 1)]

func _fail(message: String) -> void:
	push_error("GLASSLINE_VISUAL: " + message)
	quit(1)
