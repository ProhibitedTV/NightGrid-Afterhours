extends SceneTree
## Map-independent late LightmapGI feature transition, with no external assets.
const Canary = preload("blue_hour_early_lightmap_probe.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("LIGHTMAP_TRANSITION: " + message)
	quit(1)

func _counts() -> Array[int]:
	return [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),
	]

func _run() -> void:
	var started := Time.get_ticks_usec()
	var args := OS.get_cmdline_user_args()
	if args.size() not in [3, 4] or args[0] not in ["dry", "atlas"] or not args[1].is_valid_int():
		_fail("usage: -- dry|atlas <0..4096 background surfaces> <new absolute report> [--fixture]")
		return
	var fixture := args.size() == 4 and args[3] == "--fixture"
	var count := int(args[1])
	var output: String = args[2]
	if count < 0 or count > 4096 or not output.is_absolute_path() or FileAccess.file_exists(output) or (
		args.size() == 4 and not fixture) or (DisplayServer.get_name() == "headless") != fixture or (
		not fixture and RenderingServer.get_current_rendering_method() != "forward_plus"):
		_fail("need valid bounded args and native Forward+ or explicit headless --fixture")
		return
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.2
	root.add_child(env)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0
	camera.position.z = 2.0
	camera.current = true
	root.add_child(camera)
	var mesh := QuadMesh.new()
	var mag := maxi(1, ceili(sqrt(count)))
	mesh.size = Vector2.ONE / float(mag)
	mesh.material = StandardMaterial3D.new()
	var world := Node3D.new()
	root.add_child(world)
	# Each background node has one identical cached geometry surface with no
	# lightmap RID or captured SH; texture/material/vertex flags cannot vary
	# over this sweep. The independent canary below has its own World3D.
	for i in count:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = Vector3((float(i % mag) - 0.5 * mag) / mag, (float(i / mag) - 0.5 * mag) / mag, 0)
		world.add_child(node)
	if world.get_child_count() != count or (count > 0 and world.get_child(0).mesh != mesh):
		_fail("background workload differs from requested shared-mesh fixture")
		return
	var installed := Time.get_ticks_usec()
	if not fixture:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		for i in range(12):
			await process_frame
			await RenderingServer.frame_post_draw
	var before := Time.get_ticks_usec()
	var counts_before := _counts()
	var events := []
	# First independent viewport draw triggers the feature; the second pass
	# exercises the same transient fixture after the global feature is known.
	for i in range(2):
		var result: Dictionary = await Canary.run(self, args[0], fixture)
		if result.has("error"):
			_fail(str(result["error"]))
			return
		result["cumulative_pipelines"] = _counts()
		events.append(result)
		if not fixture:
			await process_frame
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		_fail("could not write report")
		return
	file.store_string(JSON.stringify({"source_revision": OS.get_environment("NIGHTGRID_SOURCE_REVISION"),
		"engine": Engine.get_version_info()["string"], "adapter": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "fixture_only": fixture,
		"bulk_surfaces": count, "shared_bulk_mesh": true, "mode": args[0],
		"counter_order": ["mesh", "surface", "draw", "specialization"],
		"counts_before": counts_before, "canaries": events, "setup_us": installed - started,
		"before_first_canary_us": before - started, "total_us": Time.get_ticks_usec() - started}))
	file.close()
	print("LIGHTMAP_TRANSITION ", "FIXTURE ONLY" if fixture else "RENDERED", " ", count, " ", args[0])
	quit(0)
