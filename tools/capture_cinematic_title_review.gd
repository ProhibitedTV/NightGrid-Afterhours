extends SceneTree
## Real title-screen framebuffer evidence. No compositing or replacement art.
var records: Array[Dictionary] = []
var _capture_menu: Node
var _failed := false

func _initialize() -> void:
	call_deferred("_capture")

func _fail(reason: String) -> void:
	if _failed:
		return
	_failed = true
	push_error("TITLE_CAPTURE: " + reason)
	if is_instance_valid(_capture_menu):
		_capture_menu.call("hide_for_game")
	quit(1)

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("A graphical renderer is required")
		return
	var output := OS.get_environment("NIGHTGRID_TITLE_CAPTURE_DIR")
	if not output.is_absolute_path() or DirAccess.dir_exists_absolute(output):
		_fail("Set NIGHTGRID_TITLE_CAPTURE_DIR to a new absolute directory")
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail("Cannot create capture output")
		return
	var software := "--software-capture" in OS.get_cmdline_user_args()
	create_timer(1500.0 if software else 900.0, true, false, true).timeout.connect(func() -> void: _fail("Capture timed out"))
	var session := root.get_node("GameSession")
	session.set("boot_menu_shown", true)
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	var menu: Node = world.get_node("GameMenus")
	_capture_menu = menu
	var clock: Node = world.get("day_night")
	# Software Vulkan can be much slower than a gaming GPU. This explicit
	# capture-only option reduces convolution resolution, not artwork.
	var sky := clock.get("_panorama_resource") as Sky
	var low_radiance := software
	if low_radiance and sky != null:
		sky.radiance_size = Sky.RADIANCE_SIZE_32
	menu.get("settings")["title_motion"] = true
	menu.call("open_title")
	var preview: Node = menu.get("_title_view")
	if preview == null or not bool(preview.get("active")) or world.get_node_or_null("TitleCinderR9") == null:
		_fail("Actual live alley title or R9 unavailable; do not capture fallback art")
		return
	preview.set_process(false)
	var overlay := menu.find_child("TitleSignalInterference", true, false) as Control
	if overlay == null:
		_fail("Missing live signal overlay")
		return
	menu.call("_clear_title_interference")
	var shots: Array[Dictionary] = [
		{"file":"01-title-night.png","hour":22.1,"phase":0.0},
		{"file":"02-title-dawn.png","hour":6.5,"phase":0.0},
		{"file":"03-title-day.png","hour":12.5,"phase":0.0},
		{"file":"04-title-signal.png","hour":22.1,"phase":0.0}
	]
	var selected := OS.get_environment("NIGHTGRID_TITLE_CAPTURE_SHOT")
	if not selected.is_empty():
		if not software:
			_fail("Single-shot mode is reserved for software CI")
			return
		shots = shots.filter(func(shot: Dictionary) -> bool: return shot["file"] == selected)
		if shots.size() != 1:
			_fail("Unknown capture shot")
			return
	for shot in shots:
		print("TITLE_CAPTURE BEGIN: ", shot["file"])
		preview.call("_set_visual_hour", float(shot["hour"]))
		var faults: RefCounted = preview.get("_neon")
		faults.call("apply", float(shot["phase"]), 1.0 - float(clock.call("daylight_amount")), true)
		if shot["file"] == "04-title-signal.png":
			menu.call("_pulse_title_interference", overlay)
			(overlay.get_node("SignalTimer") as Timer).stop()
			var pulse := overlay.get_meta("signal_tween") as Tween
			pulse.custom_step(0.10)
			pulse.pause()
		for frame in range(5):
			await process_frame
			await RenderingServer.frame_post_draw
			if _failed:
				return
		if shot["file"] == "04-title-signal.png" and (overlay.get_node("SignalStrip0") as ColorRect).modulate.a < 0.5:
			_fail("Signal pulse not visible at captured phase")
			return
		var image := root.get_texture().get_image()
		if image == null or image.is_empty():
			_fail("Empty framebuffer")
			return
		var unique := {}
		for x in range(20):
			for y in range(12):
				unique[image.get_pixel(int(x * (image.get_width()-1)/19.0), int(y * (image.get_height()-1)/11.0)).to_html(false)] = true
		if unique.size() < 20:
			_fail("Nearly blank title framebuffer")
			return
		var filename: String = shot["file"]
		var path := output.path_join(filename)
		if image.save_png(path) != OK:
			_fail("Cannot save " + filename)
			return
		records.append({"file":filename,"hour":shot["hour"],"fault_phase":shot["phase"],"sha256":FileAccess.get_sha256(path),"bytes":FileAccess.get_file_as_bytes(path).size(),"width":image.get_width(),"height":image.get_height()})
		print("TITLE_CAPTURE FRAME: ", filename)
	var file := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
	if file == null:
		_fail("Cannot save provenance")
		return
	var env: WorldEnvironment = world.get("world_environment")
	file.store_string(JSON.stringify({"source_revision":OS.get_environment("NIGHTGRID_SOURCE_REVISION"),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),"engine":Engine.get_version_info().get("string"),"volumetric_fog":env.environment.volumetric_fog_enabled,"capture_only_low_radiance":low_radiance,"shots":records}, "\t"))
	file.close()
	menu.call("hide_for_game")
	print("TITLE_CAPTURE PASS: ", records.size(), " real title framebuffers")
	quit(0)
