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
	if "--glassline-profile-baseline" in OS.get_cmdline_user_args():
		cases = [["crossing-baseline", 0, ""], ["quay-baseline", 1, ""], ["quay-repeat", 1, ""]]
	var parked_review := "--glassline-profile-hq-parked" in OS.get_cmdline_user_args()
	var shell_review := parked_review or "--glassline-profile-hq-shell" in OS.get_cmdline_user_args()
	if shell_review:
		cases = [["quay-baseline", 1, ""], ["quay-repeat", 1, ""]]
	for frame in range(60):
		if not shell_review:
			break
		await RenderingServer.frame_post_draw
	if "--glassline-hq-shell-batches" in OS.get_cmdline_user_args():
		var hqs := city.find_children("SynaxisHeadquarters", "Node3D", true, false)
		if hqs.size() != 1 or not hqs[0].has_meta("opaque_shell_batch_counts"):
			_fail("Opaque Synaxis shell experiment not active")
			return
		var batch_counts: Vector2i = hqs[0].get_meta("opaque_shell_batch_counts")
		if batch_counts.x <= batch_counts.y or batch_counts.y == 0:
			_fail("Opaque Synaxis shell did not reduce instance count")
			return
		print("SYNAXIS OPAQUE SHELL: ", batch_counts.x, " boxes / ", batch_counts.y, " batches")
	if parked_review:
		var lots := city.find_children("FounderParking", "Node3D", true, false)
		if lots.size() != 1:
			_fail("Native parking review needs exact Synaxis lot")
			return
		var sources := 0
		var batches := 0
		var cars := 0
		for child in lots[0].get_children():
			if child.has_meta("parked_detail_counts"):
				var stats: Vector2i = child.get_meta("parked_detail_counts")
				sources += stats.x
				batches += stats.y
				cars += 1
		var parked_on := "--glassline-parked-kestrel-batches" in OS.get_cmdline_user_args()
		if (parked_on and (cars != 5 or sources < 100 or batches >= sources)) or (not parked_on and cars != 0):
			_fail("Unexpected static parking inventory: %s cars, %s source, %s batches" % [cars, sources, batches])
			return
		print("PARKED KESTREL BATCH: ", cars, " cars, ", sources, " visuals / ", batches, " batches")
	var mesh_sets := {}
	var city_rids: Array[RID] = []
	var parcel_mode := "--glassline-profile-parcels" in OS.get_cmdline_user_args()
	var owner_mode := parcel_mode or "--glassline-profile-owners" in OS.get_cmdline_user_args()
	if owner_mode:
		# Let the existing streaming ring settle before the one-time census.
		for frame in range(90):
			await RenderingServer.frame_post_draw
		for top in game.get_children():
			var members: Array[Node] = top.find_children("*", "GeometryInstance3D", true, false)
			if top is GeometryInstance3D:
				members.append(top)
			mesh_sets[str(top.name)] = members.filter(func(n: Node): return (n as Node3D).is_visible_in_tree())
		for owner in city.find_children("*VisualBatches", "Node3D", true, false):
			var values: Variant = owner.get("_instances")
			if values is Array:
				city_rids.append_array(values)
		cases = [["quay-baseline", 1, ""], ["quay-hide-city-scene", 1, "mesh:CityDetails"],
			["quay-hide-city-server-batches", 1, "rids"], ["quay-hide-flora", 1, "mesh:CityFlora"],
			["quay-hide-perimeter", 1, "mesh:MorrowBayPerimeter"], ["quay-hide-venues", 1, "mesh:SocialVenues"],
			["quay-hide-rail", 1, "mesh:MorrowLine"], ["quay-restored", 1, ""]]
		if parcel_mode:
			mesh_sets["WalkInDecor"] = []
			mesh_sets["WalkInShell"] = []
			mesh_sets["OtherParcelScene"] = []
			for mesh in mesh_sets.get("CityDetails", []):
				var ancestor: Node = mesh.get_parent()
				while ancestor != null and ancestor != city and not str(ancestor.name).begins_with("WalkInLot_"):
					ancestor = ancestor.get_parent()
				if ancestor == null or ancestor == city:
					mesh_sets["OtherParcelScene"].append(mesh)
				elif str(mesh.name).begins_with("InteriorBatch"):
					mesh_sets["WalkInDecor"].append(mesh)
				else:
					mesh_sets["WalkInShell"].append(mesh)
			cases = [["quay-baseline", 1, ""], ["quay-hide-walkin-shell", 1, "mesh:WalkInShell"],
				["quay-hide-walkin-decor", 1, "mesh:WalkInDecor"],
				["quay-hide-other-parcel-scene", 1, "mesh:OtherParcelScene"], ["quay-restored", 1, ""]]
			if "--glassline-profile-authored-owners" in OS.get_cmdline_user_args():
				var authored_groups := {"HQ": [], "Afterimage": [], "OtherAuthored": []}
				var by_block := {}
				for mesh in mesh_sets["OtherParcelScene"]:
					var path := str(mesh.get_path())
					var chunk: Node = mesh
					while chunk != null and chunk.get_parent() != city:
						chunk = chunk.get_parent()
					if chunk != null:
						var block_key := "block:" + str(chunk.name)
						if not by_block.has(block_key):
							by_block[block_key] = []
						by_block[block_key].append(mesh)
					if "/SynaxisHeadquarters/" in path or "/SynaxisForecourt/" in path:
						authored_groups["HQ"].append(mesh)
					elif "/Block_1_-2/" in path:
						authored_groups["Afterimage"].append(mesh)
					else:
						authored_groups["OtherAuthored"].append(mesh)
				mesh_sets.merge(by_block)
				mesh_sets.merge(authored_groups)
				cases = [["quay-baseline", 1, ""], ["quay-hide-hq", 1, "mesh:HQ"],
					["quay-hide-afterimage-block", 1, "mesh:Afterimage"],
					["quay-hide-other-parcel-branches", 1, "mesh:OtherAuthored"], ["quay-restored", 1, ""]]
				if "--glassline-profile-hq-components" in OS.get_cmdline_user_args():
					var campus := {"HQForecourt": [], "HQEnclosedCandidates": [], "HQOther": []}
					for mesh: GeometryInstance3D in authored_groups["HQ"]:
						var point: Node = mesh
						while point != null and str(point.name) not in ["SynaxisHeadquarters", "SynaxisForecourt"]:
							point = point.get_parent()
						if point == null:
							_fail("HQ geometry lost its owner")
							return
						if point.name == "SynaxisForecourt":
							campus["HQForecourt"].append(mesh)
						else:
							# Diagnostic only: keep any mesh that could touch the
							# shell, rooftop, exposed parking or entry out of this group.
							var relative: Transform3D = (point as Node3D).global_transform.affine_inverse() * mesh.global_transform
							var bounds: AABB = relative * mesh.get_aabb()
							var enclosed := AABB(Vector3(-8.20, 0.20, -7.30), Vector3(16.40, 51.50, 16.90))
							var key := "HQEnclosedCandidates" if enclosed.encloses(bounds) else "HQOther"
							campus[key].append(mesh)
					for component in campus:
						if campus[component].is_empty():
							_fail("HQ component has no members: " + component)
							return
					mesh_sets.merge(campus)
					cases = [["quay-baseline", 1, ""], ["quay-hide-hq-forecourt", 1, "mesh:HQForecourt"],
						["quay-hide-hq-enclosed", 1, "mesh:HQEnclosedCandidates"],
						["quay-hide-hq-other", 1, "mesh:HQOther"], ["quay-restored", 1, ""]]
					if "--glassline-profile-hq-envelope" in OS.get_cmdline_user_args():
						var buckets := {"HQCurtain": [], "HQParking": [], "HQBakedBase": [], "HQExposedOther": []}
						for mesh: GeometryInstance3D in campus["HQOther"]:
							var path := str(mesh.get_path())
							var key := "HQExposedOther"
							if "/FounderParking/" in path:
								key = "HQParking"
							elif "/GroundEnvelope/" in path:
								key = "HQBakedBase"
							elif "/ArchitecturalFinish/tower_" in path or mesh.name == "TowerCore":
								key = "HQCurtain"
							buckets[key].append(mesh)
						for key in buckets:
							if buckets[key].is_empty():
								_fail("Empty Synaxis envelope bucket: " + key)
								return
							var shadow_nodes := 0
							for mesh: GeometryInstance3D in buckets[key]:
								if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
									shadow_nodes += 1
							print("SYNAXIS ENVELOPE ", key, " ", buckets[key].size(), " visuals, ", shadow_nodes, " shadow-capable")
						mesh_sets.merge(buckets)
						cases = [["quay-baseline", 1, ""], ["quay-hide-curtain", 1, "mesh:HQCurtain"],
							["quay-hide-parking", 1, "mesh:HQParking"], ["quay-hide-baked-base", 1, "mesh:HQBakedBase"],
							["quay-hide-exposed-other", 1, "mesh:HQExposedOther"], ["quay-restored", 1, ""]]
	var census := {}
	for owner_name in mesh_sets:
		var count: int = mesh_sets[owner_name].size()
		if count > 0:
			census[owner_name] = count
	var masked: Array[Node] = []
	var rids_masked := false
	var records: Array[Dictionary] = []
	for mode in cases:
		for mesh in masked:
			if is_instance_valid(mesh):
				(mesh as Node3D).show()
		masked = []
		if rids_masked:
			for rid in city_rids:
				RenderingServer.instance_set_visible(rid, true)
			rids_masked = false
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
		elif selector.begins_with("mesh:"):
			masked.assign(mesh_sets.get(selector.trim_prefix("mesh:"), []))
			for mesh in masked:
				(mesh as Node3D).hide()
		elif selector == "rids":
			for rid in city_rids:
				RenderingServer.instance_set_visible(rid, false)
			rids_masked = true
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
	if "--glassline-profile-baseline" in OS.get_cmdline_user_args():
		camera.global_position = Vector3(128.2, 14.0, -52.6)
		camera.look_at(Vector3(108.5, 13.25, -54.9))
		for frame in range(35):
			await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(output.path_join("helix-platform.png")) != OK:
			_fail("Station screenshot output failed")
			return
	if shell_review:
		camera.global_position = Vector3(99.5,3.5,-56.9)
		camera.look_at(Vector3(76.5,14.5,-34.0))
		if parked_review:
			camera.global_position = Vector3(90.5,3.8,-6.2)
			camera.look_at(Vector3(75.2,1.1,-17.8))
		for frame in range(35):
			await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(output.path_join("synaxis-frontage.png")) != OK:
			_fail("Synaxis screenshot output failed")
			return
	var rail_stats: Dictionary = game.get("rail").call("get_station_visual_stats")
	var trim_on := "--mline-static-batches" in OS.get_cmdline_user_args()
	if trim_on != (int(rail_stats["platform_trim_batches"]) > 0):
		_fail("Unexpected M-Line trim mode")
		return
	var result := FileAccess.open(output.path_join("profile.json"), FileAccess.WRITE)
	if result == null:
		_fail("Profile report could not open")
		return
	result.store_string(JSON.stringify({"revision": OS.get_environment("NIGHTGRID_SOURCE_REVISION"),
		"adapter": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"resolution": str(root.size), "baseline_effects": base, "occlusion_culling": root.use_occlusion_culling, "baseline_sun_shadows": base_sun,
		"rail": rail_stats, "batches": city.call("get_render_batch_stats"), "records": records, "scene_geometry_nodes": census, "city_rendering_server_rids": city_rids.size()}, "	"))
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
