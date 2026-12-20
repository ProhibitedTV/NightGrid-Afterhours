extends SceneTree

const DrainSceneAudio = preload("res://tools/qa/drain_scene_audio.gd")
## Real, unmodified framebuffer captures from the actual playable city.
const BLOCK = Vector2i(-2, 1)
const StreamProfile = preload("res://scripts/streaming_profile.gd")
var output: String
var world: Node3D
var camera: Camera3D
var records: Array[Dictionary] = []
var measure_native: bool = false
var walk_records: Array[Dictionary] = []
var profile_pass := ""
var profile_frames: Array[Dictionary] = []
var previous_draw_us := 0
var _traffic_reset: Dictionary = {}
var _signal_reset := 0.0
var _mist_ab := false
var _mist_gate_checks: Dictionary = {}

var _prefetch_probe := false
var _prefetch_view_review := false
var _prefetch_city: Node3D
var _prefetch_car: CharacterBody3D

func _initialize() -> void:
	call_deferred("_capture")

func _fail(reason: String) -> void:
	push_error("BRICKWATER_CAPTURE: " + reason)
	quit(1)

func _capture() -> void:
	var arguments := OS.get_cmdline_user_args()
	var chase_route_only := "--wet-night-chase" in arguments and "--verify-route-only" in arguments
	if DisplayServer.get_name() == "headless" and not chase_route_only:
		_fail("Requires a graphical renderer, not headless")
		return
	output = OS.get_environment("NIGHTGRID_ALLEY_CAPTURE_DIR")
	if not output.is_absolute_path() or DirAccess.dir_exists_absolute(output):
		_fail("Set NIGHTGRID_ALLEY_CAPTURE_DIR to a new absolute path")
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail("Could not create capture directory")
		return
	create_timer(300.0, true, false, true).timeout.connect(func() -> void: _fail("Capture timed out"))
	var wet_night_chase := "--wet-night-chase" in arguments
	var prefetch_default := "--prefetch-velocity" in arguments
	var prefetch_zero := "--prefetch-zero" in arguments
	var prefetch_corridor := "--prefetch-corridor" in arguments
	var retain_hq := "--prefetch-corridor-retain-hq" in arguments
	var prefetch_modes := int(prefetch_default) + int(prefetch_zero) + int(prefetch_corridor) + int(retain_hq)
	_prefetch_probe = prefetch_modes == 1
	_prefetch_view_review = "--prefetch-view-review" in arguments
	if (_prefetch_probe and (wet_night_chase or "--mist-ab" in arguments)) or prefetch_modes > 1 or (_prefetch_view_review and not _prefetch_probe):
		_fail("Select one explicit prefetch A/B mode")
		return
	if _prefetch_probe:
		for required in ["--measure", "--profile", "--live-traffic", "--trace-only"]:
			if required not in arguments:
				_fail("Missing prefetch replay argument: " + required)
				return
		if ("--drive-night" in arguments) == ("--drive-noon" in arguments) or "--walk" in arguments or "--sun-shadows-off" in arguments or "--sun-two-splits" in arguments or "--ssr-off" in arguments:
			_fail("Choose one unchanged-quality drive route for the prefetch diagnostic")
			return
		if RenderingServer.get_current_rendering_driver_name() != "vulkan":
			_fail("Prefetch timing requires native Vulkan")
			return
	var sun_shadows_off := "--sun-shadows-off" in arguments
	var sun_two_splits := "--sun-two-splits" in arguments
	if (sun_shadows_off and sun_two_splits) or ((sun_shadows_off or sun_two_splits) and (not "--profile" in arguments or not "--measure" in arguments or not ("--drive-night" in arguments or "--drive-noon" in arguments))):
		_fail("Use one sun-shadow treatment with --measure --profile and a drive route")
		return
	if wet_night_chase and (sun_shadows_off or sun_two_splits):
		_fail("Wet-night chase and driving shadow diagnostics are separate capture modes")
		return
	measure_native = "--measure" in arguments
	_mist_ab = "--mist-ab" in OS.get_cmdline_user_args()
	if _mist_ab and (not measure_native or "--profile" not in OS.get_cmdline_user_args() or "--trace-only" not in OS.get_cmdline_user_args()):
		_fail("Mist A/B requires --measure --profile --trace-only")
		return
	if measure_native:
		if RenderingServer.get_current_rendering_method() != "forward_plus":
			_fail("Frame timing mode requires Forward+; do not benchmark software compatibility captures")
			return
	StreamProfile.enabled = "--profile" in OS.get_cmdline_user_args()
	if StreamProfile.enabled:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		RenderingServer.frame_post_draw.connect(_profile_frame)
	var started := StreamProfile.begin()
	var scene := load("res://scenes/main.tscn") as PackedScene
	StreamProfile.end(started, "main_scene_resource_load")
	started = StreamProfile.begin()
	world = scene.instantiate()
	StreamProfile.end(started, "main_scene_instantiation")
	started = StreamProfile.begin()
	root.add_child(world)
	StreamProfile.end(started, "main_scene_activation")
	var live_traffic := "--live-traffic" in OS.get_cmdline_user_args()
	if live_traffic:
		_traffic_reset = world.get("traffic").call("snapshot")
		_signal_reset = float(world.get("signal_controller").get("elapsed"))
	await process_frame
	camera = world.get("camera")
	var hud := world.get_node_or_null("HUD") as CanvasLayer
	var menus := world.get_node_or_null("GameMenus")
	if camera == null or hud == null or menus == null:
		_fail("Actual gameplay camera/UI missing")
		return
	menus.call("hide_for_game")
	if measure_native:
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_move_to_foreground()
	hud.visible = false
	var player := world.get("player") as CharacterBody3D
	var clock: Node = world.get("day_night")
	clock.set("paused",true)
	var block := BLOCK
	var origin := Vector3((float(block.x)+0.5)*58.0,0.0,(float(block.y)+0.5)*58.0)
	var city: Node3D = world.get("city_details")
	if _prefetch_probe:
		_prefetch_city = city
		city.set("diagnostic_zero_prefetch_lead", prefetch_zero)
		city.set("diagnostic_narrow_prefetch_corridor", prefetch_corridor or retain_hq)
		city.set("diagnostic_retain_resident_hq", retain_hq)
	var scene_options := (world.get("world_environment") as WorldEnvironment).environment
	if "--ssr-off" in OS.get_cmdline_user_args():
		scene_options.ssr_enabled = false
	var sun := world.get("sun_light") as DirectionalLight3D
	if sun == null:
		_fail("Actual directional light missing")
		return
	if sun_shadows_off:
		sun.shadow_enabled = false
	elif sun_two_splits:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	var settings := {"sun_shadows": sun.shadow_enabled,
		"sun_splits_mode": int(sun.directional_shadow_mode),
		"sun_distance": sun.directional_shadow_max_distance, "ssr": scene_options.ssr_enabled, "ambient_occlusion": scene_options.ssao_enabled,
		"fog": scene_options.fog_enabled, "glow": scene_options.glow_enabled,
		"vsync": DisplayServer.window_get_vsync_mode(), "physics_hz": Engine.physics_ticks_per_second}
	if wet_night_chase:
		if not await _wet_night_chase(clock, player, city, "--taillight-trails" in arguments, chase_route_only):
			return
		if not await DrainSceneAudio.stop_and_free(self, [world]):
			_fail("Wet chase scene or audio playback did not shut down")
			return
		quit(0)
		return

	if _prefetch_probe:
		settings["prefetch_mode"] = "corridor-retain-hq" if retain_hq else ("corridor" if prefetch_corridor else ("zero" if prefetch_zero else "velocity"))
		settings["timing_eligible"] = not _prefetch_view_review
	if "--settled" in arguments:
		# Sample traversal after 60 rendered frames at the spawn camera.
		# The immediate-start run includes first-visible-frame costs.
		for frame in range(60):
			await RenderingServer.frame_post_draw
	if _mist_ab:
		if not await _mist_comparison(city, player, origin, settings):
			return
	elif "--walk" in OS.get_cmdline_user_args():
		clock.call("set_hour", 22.1)
		for pass_name in ["first", "repeat"]:
			if not await _walk(city, player, origin, pass_name):
				return
	if not _mist_ab and ("--drive-night" in arguments or "--drive-noon" in arguments):
		clock.call("set_hour", 21.5 if "--drive-night" in arguments else 12.0)
		# Keep the real roadway and vehicle/collision controllers. Disable the
		# ambient traffic process only for this reproducible lane-clear fixture.
		if not live_traffic:
			(world.get("traffic") as Node).process_mode = Node.PROCESS_MODE_DISABLED
		for pass_name in ["first", "repeat"]:
			if not await _drive(city, player, pass_name):
				return
	if StreamProfile.enabled:
		var profile := FileAccess.open(output.path_join("stream-profile.json"), FileAccess.WRITE)
		if profile == null:
			_fail("Could not save profiler evidence")
			return
		var session := root.get_node("GameSession")
		profile.store_string(JSON.stringify({"frames": profile_frames, "spans": StreamProfile.events,
			"visual_checkpoints": records, "runs": walk_records, "mist_gate_checks": _mist_gate_checks, "seed": session.get("world_seed"), "arguments": arguments,
			"resolution": [root.size.x, root.size.y], "settings": settings,
			"revision": OS.get_environment("NIGHTGRID_SOURCE_REVISION"),
			"adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name()}))
		profile.close()
	if "--trace-only" in arguments:
		if _mist_ab:
			print("BRICKWATER_MIST_AB PASS: four matched live walk passes; inspect timing and focus")
		if not _mist_ab and "--drive-evidence" in arguments:
			if not await _snapshot_drive():
				return
		quit(0)
		return
	world.set_process(false)
	world.set_physics_process(false)
	player.set_physics_process(false)
	player.global_position = origin + Vector3(0, 1.15, -9.5)
	player.velocity = Vector3.ZERO
	city.call("set_focus",origin)
	world.get("street_lights").call("set_focus",origin)
	world.get("venue_system").call("set_focus",origin)
	world.get("civic_services").call("set_focus",origin)
	await physics_frame
	await physics_frame
	var gen2_path := OS.get_environment("NIGHTGRID_REVIEW_DRAIN_GLB")
	var grate_detail := "--grate-detail" in arguments
	var alley := city.find_child("BrickwaterServiceAlley", true, false) as Node3D
	var drain := alley.get_node_or_null("FlushDrainCover") as MeshInstance3D if alley != null else null
	if grate_detail and drain == null:
		_fail("The playable alley drain did not stream")
		return
	var grate_sha := ""
	if not gen2_path.is_empty():
		if drain == null:
			_fail("The playable alley drain did not stream")
			return
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		grate_sha = FileAccess.get_sha256(gen2_path)
		if grate_sha.is_empty() or document.append_from_file(gen2_path, state) != OK:
			_fail("Gen 2 grate import failed")
			return
		var replacement := document.generate_scene(state) as Node3D
		if replacement == null:
			_fail("Gen 2 grate scene is empty")
			return
		alley.add_child(replacement)
		replacement.position = Vector3(drain.position.x, float(alley.FLOOR_Y) + .010, drain.position.z)
		drain.hide()
	# Use the same world coordinates on beta.7 and on the candidate.
	var left := -2.63
	var right := 3.05
	var middle := 0.20
	paused = true
	# Retain actual game render settings. Set only capture camera, clock,
	# and player visibility for a clean architecture inspection.
	player.hide()
	camera.make_current()
	camera.fov = 70.0

	var shots := [
		["01-alley-night-north.png",22.1,Vector3(middle,1.75,-10.6),Vector3(middle+0.15,2.6,6.5)],
		["02-alley-daylight-matched.png",12.0,Vector3(middle,1.75,-10.6),Vector3(middle+0.15,2.6,6.5)],
		["03-alley-night-south.png",22.1,Vector3(middle,1.75,7.2),Vector3(middle-0.2,2.6,-9.0)],
		["04-wet-ground-and-drain.png",22.1,Vector3(middle-0.45,0.85,-0.1),Vector3(right-0.32,0.21,-3.1)],
		["05-graffiti-and-service-front.png",22.1,Vector3(right-0.65,1.8,-5.5),Vector3(left+0.14,2.15,-3.6)],
		["06-overhead-infrastructure.png",22.1,Vector3(middle,1.85,-3.8),Vector3(middle,5.4,3.0)],
		["07-driving-height-approach.png",22.1,Vector3(middle,1.32,-12.3),Vector3(middle,1.7,7.0)],
		["08-workroom-detail.png",22.1,Vector3(right-0.50,1.7,-6.7),Vector3(left,1.55,-5.65)],
		["09-alley-dusk.png",19.15,Vector3(middle,1.75,-10.6),Vector3(middle+0.15,2.6,6.5)]
	]
	if grate_detail:
		var target := drain.global_position - origin
		shots.append(["10-grate-detail.png",12.0,target + Vector3(-.50,.53,.54),target])
	for shot in shots:
		var name: String = shot[0]
		var hour: float = shot[1]
		var at: Vector3 = shot[2]
		var look: Vector3 = shot[3]
		clock.call("set_hour",hour)
		world.get("venue_system").call("set_hour",hour)
		world.get("civic_services").call("set_hour",hour)
		camera.global_position = origin + at
		camera.look_at(origin + look, Vector3.UP)
		for frame in range(3):
			await process_frame
			await RenderingServer.frame_post_draw
		if not _save(name, hour, origin + at, origin + look):
			return
		if measure_native and name.begins_with("01-"):
			var timing: Dictionary = await _measure_frames()
			records[records.size() - 1]["stationary_frame_timing"] = timing
	if "--reference-view" in arguments:
		clock.call("set_hour", 22.10)
		var courier := origin + Vector3(0.24, 1.091, -8.0)
		player.global_position = courier
		player.rotation.y = 0.0
		player.show()
		var at := origin + Vector3(0.12, 1.96, -10.8)
		var look := origin + Vector3(0.40, 2.29, 1.5)
		camera.global_position = at
		camera.look_at(look, Vector3.UP)
		camera.fov = 65.0
		for frame in range(20):
			await RenderingServer.frame_post_draw
		if not _save("10-courier-alley-reference.png", 22.10, at, look):
			return
	var manifest := FileAccess.open(output.path_join("camera-manifest.json"), FileAccess.WRITE)
	if manifest == null:
		_fail("Cannot write manifest")
		return
	manifest.store_string(JSON.stringify({
		"block": [block.x, block.y], "origin": [origin.x, origin.y, origin.z],
		"renderer": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "adapter_api": RenderingServer.get_video_adapter_api_version(),
		"revision": OS.get_environment("NIGHTGRID_SOURCE_REVISION"), "engine": Engine.get_version_info().get("string"),
		"settings": settings,
		"render_video_memory_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"shots": records, "walk_traces": walk_records, "grate_glb_sha256": grate_sha,
		"timing_note": "Viewport frame intervals, including CPU and GPU work. Walk traces use the same recorder as F8."
	}, "\t"))
	manifest.close()
	print("BRICKWATER_CAPTURE PASS: ", records.size(), " actual framebuffer images")
	quit(0)

func _mist_comparison(city: Node3D, player: CharacterBody3D, origin: Vector3, settings: Dictionary) -> bool:
	if not world.has_method("_update_local_mist") or root.size != Vector2i(1920, 1080) or not RenderingServer.get_video_adapter_name().contains("RTX 3060") or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		_fail("Mist comparison requires candidate, RTX 3060, Vulkan and 1920x1080 fullscreen")
		return false
	var quality: RefCounted = world.get("_render_quality")
	var environment: Environment = world.get("world_environment").environment
	var options: Dictionary = preload("res://scripts/game_menu.gd").DEFAULT_SETTINGS.duplicate(true)
	options["render_quality"] = "cinematic"
	options["render_overrides"] = {}
	options["vsync_enabled"] = false
	preload("res://scripts/render_quality.gd").normalize(options)
	world.call("_apply_game_settings", options)
	world.get("day_night").call("set_hour", 22.1)
	settings.merge({"profile":"cinematic", "ssr":environment.ssr_enabled, "ssr_steps":environment.ssr_max_steps, "ambient_occlusion":environment.ssao_enabled, "ssil":environment.ssil_enabled, "fog":environment.fog_enabled, "glow":environment.glow_enabled, "scale":root.scaling_3d_scale, "vsync":DisplayServer.window_get_vsync_mode(), "comparison":"Only mist admission gate changes; all renderer options stay cinematic"}, true)
	# ABBA reduces simple warm-up/order bias. Only the gate reads this field;
	# do not reapply High renderer settings for the control case.
	for label in ["mist-off-1", "mist-on-1", "mist-on-2", "mist-off-2"]:
		var enabled: bool = label.begins_with("mist-on")
		quality.set("active_profile", "cinematic" if enabled else "high")
		world.call("_update_local_mist", Vector3.INF)
		if not await _walk(city, player, origin, label, 90):
			return false
		if not bool(walk_records.back()["reached_end"]):
			_fail("Mist comparison did not reach matched endpoint: " + label)
			return false
	quality.set("active_profile", "cinematic")
	# Exercise the real admission method between draw callbacks, with the
	# streamed owner still present. These are gate probes, not traversal timing.
	world.call("_update_local_mist", origin)
	_mist_gate_checks["near"] = environment.volumetric_fog_enabled
	world.call("_update_local_mist", origin + Vector3(0, 0, 29))
	_mist_gate_checks["retains_at_29m"] = environment.volumetric_fog_enabled
	world.call("_update_local_mist", origin + Vector3(0, 0, 35))
	_mist_gate_checks["releases_at_35m"] = not environment.volumetric_fog_enabled
	world.call("_update_local_mist", origin + Vector3(0, 0, 29))
	_mist_gate_checks["no_readmit_at_29m"] = not environment.volumetric_fog_enabled
	world.call("_update_local_mist", origin)
	_mist_gate_checks["readmits_near"] = environment.volumetric_fog_enabled
	options["fog_enabled"] = false
	world.call("_apply_game_settings", options)
	_mist_gate_checks["fog_disabled"] = not environment.volumetric_fog_enabled
	options["fog_enabled"] = true
	world.call("_apply_game_settings", options)
	world.call("_update_local_mist", origin)
	options["render_quality"] = "high"
	preload("res://scripts/render_quality.gd").normalize(options)
	world.call("_apply_game_settings", options)
	_mist_gate_checks["high_profile"] = not environment.volumetric_fog_enabled
	for key in _mist_gate_checks:
		if not bool(_mist_gate_checks[key]):
			_fail("Mist gate failed: " + str(key))
			return false
	return true

func _walk(city: Node3D, player: CharacterBody3D, origin: Vector3, label: String, settle_frames: int = 0) -> bool:
	# Drive the actual input action and keep gameplay physics, camera and
	# streaming active. A single position reset starts each matched pass.
	var start := origin + Vector3(0.20, 0.85, -13.5)
	var finish_z := origin.z + 31.0
	player.global_position = start
	player.velocity = Vector3.ZERO
	world.set("yaw", PI)
	world.set("pitch", 0.27)
	world.call("_update_camera", 0.0, true)
	for frame in range(4):
		await physics_frame
	for frame in range(settle_frames):
		await RenderingServer.frame_post_draw
	if _mist_ab:
		var environment: Environment = world.get("world_environment").environment
		if environment.volumetric_fog_enabled != label.begins_with("mist-on"):
			_fail("Unexpected mist state after warmup: " + label)
			return false
	var initial: Dictionary = city.call("get_streaming_stats")
	var recorder: RefCounted = world.get("frame_time_recorder")
	recorder.call("begin_capture", int(initial.get("loads", 0)), int(initial.get("stage_steps", 0)), int(initial.get("total_build_usec", 0)))
	profile_pass = "walk-" + label
	Input.action_press("move_forward")
	var deadline := Time.get_ticks_msec() + 40000
	while player.global_position.z < finish_z and Time.get_ticks_msec() < deadline:
		await process_frame
	Input.action_release("move_forward")
	profile_pass = ""
	recorder.call("end_capture")
	var filename := "walk-%s.csv" % label
	if str(recorder.call("export_csv", output.path_join(filename))).is_empty():
		_fail("Could not save live trace")
		return false
	walk_records.append({"file": filename, "frames": recorder.call("captured_frames"),
		"distance_z_m": player.global_position.z - start.z, "reached_end": player.global_position.z >= finish_z})
	return true

func _drive(city: Node3D, player: CharacterBody3D, label: String) -> bool:
	var car: CharacterBody3D = world.get("cars")[0]
	if _prefetch_probe:
		_prefetch_car = car
	var start := Vector3(3.35, 0.65, 203.0)
	car.global_position = start
	car.rotation = Vector3.ZERO
	car.velocity = Vector3.ZERO
	car.set("speed", 0.0)
	car.call("repair")
	if world.get("current_car") == null:
		player.global_position = start + Vector3.RIGHT * 2.8
		car.set_meta("claimed", true)
		world.call("_toggle_car")
	if world.get("current_car") != car:
		_fail("Could not enter the benchmark car")
		return false
	world.set("yaw", 0.0)
	world.call("_snap_camera")
	if _prefetch_probe and (root.get_camera_3d() != camera or not is_equal_approx(camera.fov, 68.0)):
		_fail("The matching 68-degree chase camera is not active")
		return false
	if not _traffic_reset.is_empty():
		world.get("traffic").call("restore", _traffic_reset)
		world.get("signal_controller").set("elapsed", _signal_reset)
	for frame in range(4):
		await physics_frame
	var initial: Dictionary = city.call("get_streaming_stats")
	var recorder: RefCounted = world.get("frame_time_recorder")
	recorder.call("begin_capture", int(initial["loads"]), int(initial["stage_steps"]), int(initial["total_build_usec"]))
	var begin_inventory := _prefetch_inventory(city) if _prefetch_probe else {}
	var checkpoints: Array[float] = [176.0, 116.0, 58.0, 0.0]
	var checkpoint := 0
	profile_pass = "drive-" + label
	Input.action_press("drive_accelerate")
	var road_speed := "--road-speed" in OS.get_cmdline_user_args()
	var accelerating := true
	var peak_kph := 0
	var districts: Array[String] = []
	var deadline := Time.get_ticks_msec() + (36000 if road_speed else 23000)
	while car.global_position.z > -24.0 and Time.get_ticks_msec() < deadline:
		await process_frame
		var z := car.global_position.z
		# Rotate through a full turn across the same 45 m on both revisions.
		world.set("yaw", TAU * clampf((155.0 - z) / 45.0, 0.0, 1.0))
		if _prefetch_view_review and checkpoint < checkpoints.size() and z <= checkpoints[checkpoint]:
			await RenderingServer.frame_post_draw
			var at := camera.global_position
			var hour := float(world.get("day_night").get("hour"))
			if not _save("prefetch-%s-%d.png" % [label, checkpoint], hour, at, at - camera.global_basis.z * 20.0):
				Input.action_release("drive_accelerate")
				return false
			records.back()["planned_z"] = checkpoints[checkpoint]
			records.back()["actual_z"] = car.global_position.z
			records.back()["stream_state"] = city.call("get_prefetch_probe_frame", car.global_position, Vector3.FORWARD)
			checkpoint += 1
		var speed := int(car.call("speed_kph"))
		peak_kph = maxi(peak_kph, speed)
		if road_speed and accelerating and speed >= 51:
			Input.action_release("drive_accelerate")
			accelerating = false
		elif road_speed and not accelerating and speed <= 46:
			Input.action_press("drive_accelerate")
			accelerating = true
		var district: String = city.call("get_district_at", car.global_position)
		if district not in districts:
			districts.append(district)
	Input.action_release("drive_accelerate")
	profile_pass = ""
	recorder.call("end_capture")
	var filename := "drive-%s.csv" % label
	if str(recorder.call("export_csv", output.path_join(filename))).is_empty():
		_fail("Could not save drive trace")
		return false
	walk_records.append({"file": filename, "frames": recorder.call("captured_frames"),
		"distance_z_m": start.z - car.global_position.z, "reached_end": car.global_position.z <= -24.0,
		"peak_kph": peak_kph, "districts": districts, "condition": car.get("condition"),
		"traffic":world.get("traffic").call("get_counts"),
		"pedestrians":world.get("pedestrians").call("stats") if is_instance_valid(world.get("pedestrians")) else {}})
	if _prefetch_probe:
		walk_records.back()["stream_begin"] = begin_inventory
		walk_records.back()["stream_end"] = _prefetch_inventory(city)
		walk_records.back()["checkpoints_saved"] = checkpoint
	if _prefetch_view_review and checkpoint != checkpoints.size():
		_fail("Incomplete fixed-checkpoint visual review")
		return false
	if car.global_position.z > -24.0 or peak_kph < (46 if road_speed else 125) or districts.size() < 3:
		_fail("Drive did not qualify: " + str(walk_records.back()))
		return false
	return true

func _wet_night_chase(clock: Node, player: CharacterBody3D, city: Node3D, with_trails: bool, route_only: bool) -> bool:
	# Capture-only pilot. No additional work, nodes or flags in shipping game.
	var car: CharacterBody3D
	for candidate in world.get("cars"):
		if candidate.get("model_id") == "cinder_r9":
			car = candidate
			break
	if not is_instance_valid(car):
		_fail("Wet chase fixture requires the authored Cinder R9")
		return false
	(world.get("traffic") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	clock.call("set_hour", 21.5)
	clock.call("set_weather", "rain")
	var start := Vector3(3.35, 0.65, 155.0)
	car.global_position = start
	car.rotation = Vector3.ZERO
	car.velocity = Vector3.ZERO
	car.set("speed", 0.0)
	car.call("repair")
	player.global_position = start + Vector3.RIGHT * 2.8
	car.set_meta("claimed", true)
	world.call("_toggle_car")
	if world.get("current_car") != car:
		_fail("Could not enter the chase vehicle")
		return false
	city.call("set_focus", car.global_position)
	world.set("yaw", -0.32)
	world.set("pitch", 0.21)
	world.call("_snap_camera")
	# Settle rain and gameplay first; no screenshots or GPU timing during warm-up.
	var resume_render := RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled = false
	for frame in range(180):
		await physics_frame
	RenderingServer.render_loop_enabled = resume_render
	if float(clock.call("surface_film")) < 0.65:
		_fail("Wet chase road did not reach its intended film")
		return false
	var trails: Array[Node3D] = []
	if with_trails:
		# Keep the older frozen authoring runner able to parse this shared tool.
		if not ClassDB.class_exists(&"Trail3D"):
			_fail("Wet-night taillight treatment requires Godot 4.8 or newer")
			return false
		var rig := car.get("hero_visual") as Node3D
		var lenses := rig.get_node_or_null("Coachwork/TailLenses") as MeshInstance3D
		if not is_instance_valid(lenses):
			_fail("Authored R9 tail lenses missing")
			return false
		var bounds := lenses.get_aabb()
		for side: float in [-1.0, 1.0]:
			var trail := ClassDB.instantiate(&"Trail3D") as Node3D
			trail.name = "WetChaseLeft" if side < 0.0 else "WetChaseRight"
			# Anchor to the tail mesh so coachwork height and suspension motion carry the ribbons.
			trail.position = Vector3(bounds.get_center().x + side * bounds.size.x * 0.43, bounds.get_center().y, bounds.end.z + 0.01)
			trail.set("lifetime", 0.095)
			trail.set("width", 0.045)
			trail.set("min_section_length", 0.06)
			trail.set("cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			var gradient := Gradient.new()
			gradient.colors = PackedColorArray([Color(1.0, 0.07, 0.09, 0.0), Color(1.0, 0.08, 0.09, 0.38)])
			trail.set("color_gradient", gradient)
			lenses.add_child(trail)
			trails.append(trail)
	Input.action_press("drive_accelerate")
	for frame in range(52):
		await physics_frame
	Input.action_release("drive_accelerate")
	if start.z - car.global_position.z < 3.0:
		_fail("Chase vehicle did not advance under its real drivetrain")
		return false
	if route_only:
		print("WET_NIGHT_CHASE_ROUTE_OK: ", car.call("speed_kph"), " km/h, film ", clock.call("surface_film"), ", trail anchors ", trails.size())
		return true
	await RenderingServer.frame_post_draw
	for trail in trails:
		if float(trail.call("get_current_length")) <= float(trail.get("min_section_length")):
			_fail("Native Trail3D did not form a streak")
			return false
	var at := camera.global_position
	var filename := "cinder-r9-wet-chase-trails.png" if with_trails else "cinder-r9-wet-chase-control.png"
	if not _save(filename, 21.5, at, at - camera.global_basis.z * 20.0):
		return false
	var witness := FileAccess.open(output.path_join("wet-night-chase.json"), FileAccess.WRITE)
	if witness == null:
		_fail("Could not save chase evidence")
		return false
	var lengths: Array[float] = []
	for trail in trails:
		lengths.append(float(trail.call("get_current_length")))
	witness.store_string(JSON.stringify({"trails": with_trails, "trail_lengths_m": lengths,
		"rain_film": clock.call("surface_film"), "speed_kph": car.call("speed_kph"),
		"vehicle_position": str(car.global_position), "frame": records.back(),
		"gpu": RenderingServer.get_video_adapter_name(), "engine": Engine.get_version_info()["string"]}, "	"))
	return true

func _prefetch_inventory(city: Node3D) -> Dictionary:
	return {"stream": city.call("get_frame_streaming_stats"),
		"render_batches": city.call("get_render_batch_stats")}

func _snapshot_drive() -> bool:
	# Use the same native chase camera after the timed route, with no F8
	# readback work in the measured interval.
	var car := world.get("current_car") as CharacterBody3D
	car.set_physics_process(false)
	car.global_position = Vector3(3.35, 0.65, 134.0)
	car.rotation = Vector3.ZERO
	world.set("yaw", 0.0)
	world.set("pitch", 0.23)
	world.get("city_details").call("set_focus", car.global_position)
	var signals: Node = world.get("signal_controller")
	signals.set_process(false)
	signals.set("elapsed", 12.0)
	signals.call("_refresh")
	world.call("_snap_camera")
	world.set_process(false)
	for frame in range(16):
		await RenderingServer.frame_post_draw
	var at := camera.global_position
	var hour: float = world.get("day_night").get("hour")
	return _save("southworks-driver-view.png", hour, at, at - camera.global_basis.z * 20.0)

func _profile_frame() -> void:
	var now := Time.get_ticks_usec()
	var traced := StreamProfile.take_frame_totals()
	if not profile_pass.is_empty() and previous_draw_us > 0 and profile_frames.size() < StreamProfile.MAX_EVENTS:
		var viewport := root.get_viewport_rid()
		profile_frames.append({
			"pass": profile_pass, "frame": Engine.get_process_frames(), "end_us": now,
			"frame_ms": (now - previous_draw_us) / 1000.0,
			"focused": root.has_focus(),
			"render_setup_ms": RenderingServer.get_frame_setup_time_cpu(),
			"render_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(viewport),
			"render_gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(viewport),
			"physics_process_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			"process_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			"physics_collision_pairs": Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
			"render_draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"visible_draw_calls": RenderingServer.viewport_get_render_info(viewport,
				RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"shadow_draw_calls": RenderingServer.viewport_get_render_info(viewport,
				RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"canvas_draw_calls": RenderingServer.viewport_get_render_info(viewport,
				RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"layers_usec": traced,
			"texture_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
			"mesh_pipelines": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
			"surface_pipelines": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
			"draw_pipelines": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
			"specializations": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)
		})
		if _mist_ab:
			var environment: Environment = world.get("world_environment").environment
			var mist: Node3D = world.get("_active_local_mist")
			profile_frames.back()["volumetric_fog"] = environment.volumetric_fog_enabled
			profile_frames.back()["mist_phase"] = float(mist.get("_phase")) if is_instance_valid(mist) else -1.0

		if _prefetch_probe and is_instance_valid(_prefetch_car):
			var at := _prefetch_car.global_position
			profile_frames.back()["stream_state"] = _prefetch_city.call("get_prefetch_probe_frame", at, Vector3.FORWARD)
			profile_frames.back()["route_x"] = at.x
			profile_frames.back()["route_z"] = at.z
			var eye := camera.global_position
			var aim := -camera.global_basis.z
			profile_frames.back()["camera"] = [eye.x, eye.y, eye.z, aim.x, aim.y, aim.z, camera.fov]
	previous_draw_us = now

func _save(name: String, hour: float, at: Vector3, look: Vector3) -> bool:
	var pixels: Image = root.get_texture().get_image()
	if pixels == null or pixels.is_empty() or pixels.get_width() < 1100 or pixels.get_height() < 600:
		_fail("Empty or small framebuffer: " + name)
		return false
	var colors := {}
	for ix in range(16):
		for iy in range(10):
			var color := pixels.get_pixel(int(float(ix)*(pixels.get_width()-1)/15.0),int(float(iy)*(pixels.get_height()-1)/9.0))
			colors[color.to_html(false)] = true
	if colors.size() < 12:
		_fail("Near-uniform framebuffer: " + name)
		return false
	var path := output.path_join(name)
	if pixels.save_png(path) != OK or FileAccess.get_file_as_bytes(path).size() < 16000:
		_fail("PNG write failed or suspiciously small: " + name)
		return false
	records.append({"file":name,"hour":hour,"camera":[at.x,at.y,at.z],"look":[look.x,look.y,look.z],"fov":camera.fov,"sha256":FileAccess.get_sha256(path),"resolution":[pixels.get_width(),pixels.get_height()]})
	print("ACTUAL_BRICKWATER_FRAME: ",path)
	return true

func _measure_frames() -> Dictionary:
	# Warm up before a separate interval sample. Do not include PNG encoding
	# or screenshot downloads. This is stationary rendering, not streaming.
	for frame in range(60):
		await process_frame
		await RenderingServer.frame_post_draw
	var times: Array[float] = []
	var previous := Time.get_ticks_usec()
	for frame in range(180):
		await process_frame
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append(float(now - previous) / 1000.0)
		previous = now
	times.sort()
	var total := 0.0
	for value in times:
		total += value
	return {"samples":times.size(),"mean_ms":total / float(times.size()),
		"p50_ms":times[89],"p95_ms":times[170],"p99_ms":times[178],
		"max_ms":times[179],"target_ms":1000.0 / 60.0,
		"vsync_mode":DisplayServer.window_get_vsync_mode()}
