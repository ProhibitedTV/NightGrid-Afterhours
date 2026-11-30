extends SceneTree
## Fixed-shell indirect witness only; not production visual acceptance.
const MIN_GAIN = 1.0 / 255.0
const SIZE = Vector2i(1920, 1080)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or RenderingServer.get_current_rendering_method() != "forward_plus" or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		_fail("Require native Forward+ Vulkan and one output directory")
		return
	var out := args[0]
	if not out.is_absolute_path() or DirAccess.dir_exists_absolute(out) or DirAccess.make_dir_recursive_absolute(out) != OK:
		_fail("Use fresh absolute evidence directory")
		return
	var inputs: Variant = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("inputs.json")))
	if not inputs is Dictionary or inputs.get("profile") != "synaxis-campus":
		_fail("Missing campus manifest")
		return
	var packed := load("res://" + str(inputs["scene"])) as PackedScene
	if packed == null:
		_fail("Missing staged scene")
		return
	var room := packed.instantiate() as Node3D
	root.add_child(room)
	var gi := room.get_node_or_null("Indirect") as LightmapGI
	if gi == null or gi.light_data == null or gi.get_child_count() != int(inputs["probes"]):
		_fail("Missing matched GI or probes")
		return
	var data := gi.light_data
	if data.get_user_count() != int(inputs["receivers"]) or not data.is_using_spherical_harmonics():
		_fail("Missing directional assignments")
		return
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025, 0.031, 0.037)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	# Keep the same color-only background and disabled ambient source as the reception witness.
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	room.add_child(world)
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.fov = 64.0
	camera.make_current()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	var mat := StandardMaterial3D.new()
	mat.roughness = 1.0
	var marker := MeshInstance3D.new()
	marker.mesh = sphere
	marker.material_override = mat
	marker.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	room.add_child(marker)
	var records := {}
	var rejected := []
	# Separate fixed cameras because opaque partitions prevent one global view.
	for child in gi.get_children():
		var probe := child as LightmapProbe
		if probe == null:
			_fail("Unexpected probe child")
			return
		marker.global_position = probe.global_position
		camera.global_position = marker.global_position + Vector3(0, 0.10, 0.75)
		camera.look_at(marker.global_position)
		var lower := Vector2i(camera.unproject_position(marker.global_position - Vector3(0, 0.10, 0)))
		var center := Vector2i(camera.unproject_position(marker.global_position))
		var safe := Rect2i(Vector2i(2, 2), SIZE - Vector2i(4, 4))
		if not safe.has_point(lower) or not safe.has_point(center):
			_fail("Witness outside image")
			return
		var views := {}
		for mode: String in ["baked", "realtime_only", "visibility_control"]:
			gi.light_data = data if mode == "baked" else null
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if mode == "visibility_control" else BaseMaterial3D.SHADING_MODE_PER_PIXEL
			mat.albedo_color = Color.WHITE if mode == "visibility_control" else Color(0.5, 0.5, 0.5)
			for frame in 60:
				await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var file := out.path_join(str(probe.name) + "_" + mode + ".png")
			if image.get_size() != SIZE or image.save_png(file) != OK:
				_fail("Could not save native 1080p view")
				return
			views[mode] = {"sha256": FileAccess.get_sha256(file), "lower": _luminance(image, lower), "center": _luminance(image, center)}
		var gain: float = views.baked.lower - views.realtime_only.lower
		var visible: bool = views.visibility_control.lower > 0.8 and views.visibility_control.center > 0.8
		if not visible or gain <= MIN_GAIN or views.baked.sha256 == views.realtime_only.sha256:
			rejected.append(str(probe.name))
		records[str(probe.name)] = {"world": [probe.global_position.x, probe.global_position.y, probe.global_position.z], "lower_pixel": [lower.x, lower.y], "center_pixel": [center.x, center.y], "views": views, "lower_gain": gain, "visibility_ok": visible}
	gi.light_data = data
	var report := {"scope": "shell and breakroom fitout indirect only" if inputs.get("experiment") == "breakroom-fitout" else "fixed-shell indirect only", "godot": Engine.get_version_info().string, "adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(), "receivers": data.get_user_count(), "experiment": inputs.get("experiment", "baseline"), "probes": records, "minimum_lower_gain": MIN_GAIN, "rejected": rejected, "shell_sha256": inputs["campus_shell_sha256"], "staged_scene_sha256": inputs["unbaked_scene_sha256"], "capture_script_sha256": FileAccess.get_sha256(get_script().resource_path), "baked_scene_sha256": FileAccess.get_sha256("res://" + str(inputs["scene"]))}
	if not _write(out.path_join("diagnostic.json"), report):
		_fail("Cannot write diagnostic report")
		return
	if not rejected.is_empty():
		_fail("Campus indirect witness rejected: " + str(rejected), 42)
		return
	if not _write(out.path_join("pilot.json"), report):
		_fail("Cannot write passing report")
		return
	print("CAMPUS NATIVE INDIRECT WITNESSES PASS: ", records.size())
	quit(0)

func _luminance(image: Image, point: Vector2i) -> float:
	var result := 0.0
	for x in range(-2, 3):
		for y in range(-2, 3):
			result += image.get_pixelv(point + Vector2i(x, y)).get_luminance()
	return result / 25.0

func _write(path: String, report: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	return true

func _fail(message: String, code: int = 1) -> void:
	push_error(message)
	quit(code)
