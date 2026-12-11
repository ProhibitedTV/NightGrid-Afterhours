extends SceneTree
## Opt-in A/B diagnostic; normal gameplay and authored materials are unchanged.
const AO_SETTING = "rendering/lights_and_shadows/multi_bounce_occlusion/enabled"
const BRICKWATER_BLOCK = Vector2i(-2, 1)
const STAIR = preload("res://scripts/synaxis_staff_stair.gd")


func _initialize() -> void:
	call_deferred("_run")


func _fail(reason: String) -> void:
	push_error("AO_REVIEW FAIL: " + reason)
	quit(1)


func _xyz(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var fixture_check := "--fixture-check" in args
	var requested := OS.get_environment("NIGHTGRID_AO_MODE")
	var site := OS.get_environment("NIGHTGRID_AO_SITE")
	if requested not in ["off", "on"] or site not in ["brickwater", "hq"]:
		_fail("Require off/on mode and brickwater/hq site")
		return
	var enabled: bool = ProjectSettings.get_setting(AO_SETTING, false)
	if enabled != (requested == "on"):
		_fail("Startup override did not apply")
		return
	if fixture_check != (DisplayServer.get_name() == "headless"):
		_fail("Fixture check is headless only; images require a graphical renderer")
		return
	if not fixture_check and (RenderingServer.get_current_rendering_method() != "forward_plus" or RenderingServer.get_current_rendering_driver_name() != "vulkan"):
		_fail("Images require Forward+ Vulkan")
		return
	var output := OS.get_environment("NIGHTGRID_AO_OUT")
	if not output.is_absolute_path() or not DirAccess.dir_exists_absolute(output):
		_fail("A fresh output directory is required")
		return
	create_timer(180.0, true, false, true).timeout.connect(func() -> void: _fail("Timed out"))
	var session := root.get_node("GameSession")
	session.set("boot_menu_shown", true)
	if site == "hq":
		session.call("start_new_game")
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	var camera := world.get("camera") as Camera3D
	var player := world.get("player") as CharacterBody3D
	var hud := world.get_node_or_null("HUD") as CanvasLayer
	var menus := world.get_node_or_null("GameMenus")
	var clock := world.get("day_night") as Node
	var we := world.get("world_environment") as WorldEnvironment
	if camera == null or player == null or hud == null or menus == null or clock == null or we == null:
		_fail("Actual game scene did not initialize")
		return
	menus.call("hide_for_game")
	hud.hide()
	player.hide()
	clock.set("paused", true)
	world.set_process(false)
	world.set_physics_process(false)
	player.set_physics_process(false)
	var at := Vector3.ZERO
	var target := Vector3.ZERO
	var hour := 22.1
	if site == "brickwater":
		var origin := Vector3((BRICKWATER_BLOCK.x + 0.5) * 58.0, 0.0, (BRICKWATER_BLOCK.y + 0.5) * 58.0)
		player.global_position = origin + Vector3(0.0, 1.15, -9.5)
		var city := world.get("city_details") as Node3D
		city.call("set_focus", origin)
		world.get("street_lights").call("set_focus", origin)
		world.get("venue_system").call("set_focus", origin)
		world.get("civic_services").call("set_focus", origin)
		await physics_frame
		await physics_frame
		if city.find_child("BrickwaterServiceAlley", true, false) == null:
			_fail("Actual Brickwater alley did not stream in")
			return
		at = origin + Vector3(0.20, 1.75, -10.6)
		target = origin + Vector3(0.35, 2.6, 6.5)
	else:
		var office := world.get("_opening_office") as Node3D
		if office == null or not office.has_meta("staff_core_preview") or world.call("save_availability")["allowed"]:
			_fail("Requires isolated staff-core preview and validated campus candidate")
			return
		office.call("finish_arrival", player, camera)
		office.call("_select_floor", 1)
		var core := office.get_node_or_null("EastStaffCore") as Node3D
		if core == null:
			_fail("Actual HQ stairwell missing")
			return
		hour = 12.0
		at = core.to_global(Vector3(STAIR.LOW_X, 1.62, .75))
		target = core.to_global(Vector3(STAIR.LOW_X + .24, 1.8, 4.3))
	clock.call("set_hour", hour)
	world.get("venue_system").call("set_hour", hour)
	world.get("civic_services").call("set_hour", hour)
	# Match the normal High profile. Only force exposure in the capture camera,
	# not the shared environment; fail if SSAO is actually inactive.
	var attrs := CameraAttributesPractical.new()
	attrs.auto_exposure_enabled = false
	attrs.exposure_multiplier = 1.0
	camera.attributes = attrs
	camera.global_position = at
	camera.look_at(target, Vector3.UP)
	camera.fov = 70.0
	camera.make_current()
	paused = true
	if not we.environment.ssao_enabled:
		_fail("Capture requires the default High profile's SSAO")
		return
	var record := {
		"scene": site, "mode": requested, "startup_setting": enabled, "headless_fixture_only": fixture_check,
		"seed": session.get("world_seed"), "hour": hour, "camera": _xyz(at), "target": _xyz(target),
		"fov": camera.fov, "auto_exposure": attrs.auto_exposure_enabled, "exposure": attrs.exposure_multiplier,
		"ssao": we.environment.ssao_enabled, "ssr": we.environment.ssr_enabled,
		"tone_mapper": we.environment.tonemap_mode, "physics_hz": Engine.physics_ticks_per_second,
		"godot": Engine.get_version_info().string, "adapter": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "driver": RenderingServer.get_current_rendering_driver_name(),
	}
	if not fixture_check:
		for frame in range(32):
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image == null or image.is_empty() or image.get_width() < 1100 or image.get_height() < 600:
			_fail("Missing actual framebuffer")
			return
		var colors := {}
		for ix in range(16):
			for iy in range(10):
				colors[image.get_pixel(ix * (image.get_width() - 1) / 15, iy * (image.get_height() - 1) / 9).to_html(false)] = true
		if colors.size() < 12:
			_fail("Near-uniform framebuffer")
			return
		var png := output.path_join("frame.png")
		if image.save_png(png) != OK:
			_fail("Cannot save framebuffer")
			return
		record["sha256"] = FileAccess.get_sha256(png)
		record["resolution"] = [image.get_width(), image.get_height()]
	var file := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
	if file == null:
		_fail("Cannot write capture manifest")
		return
	file.store_string(JSON.stringify(record, "\t") + "\n")
	file.close()
	print("AO_REVIEW PASS: ", site, " ", requested, " fixture_only=", fixture_check)
	quit(0)
