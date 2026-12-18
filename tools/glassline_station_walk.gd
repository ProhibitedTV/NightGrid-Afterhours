extends SceneTree
## Exercise the real player controller from Helix to the existing interaction
## areas. Do not teleport between waypoints, jump, or modify the city.
const HQ = preload("res://scripts/synaxis_office.gd")
const TOLERANCE = 0.60
const AFTERIMAGE_TOLERANCE = 0.08
var player: CharacterBody3D
var world: Node3D
var _profile_native := false
var _active_leg := ""
var _last_draw := 0
var _frames := {}
var _draws := {}
var _shadows := {}
var _gpu := {}
var _viewport := RID()
var _profile_hitches := false
var _profile_started_usec := 0
var _stream_city: Node
var _stream_previous := {}
var _prior_physics_frame := 0
var _leg_waypoint := ""
var _hitches: Array[Dictionary] = []
var _pipeline_previous := {}
var _pipeline_at_control := {}
var _first_view := {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(85.0).timeout.connect(func():
		Input.action_release("move_forward")
		push_error("Glassline walking survey timed out")
		quit(2))
	world = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	world.get_node("HUD").hide()
	_profile_native = "--glassline-walk-profile" in OS.get_cmdline_user_args()
	if _profile_native:
		if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
			push_error("Glassline walking profiler requires native Forward+")
			quit(2)
			return
		world.call("_apply_game_settings", {"ssr_enabled": true, "ao_enabled": true, "glow_enabled": true,
			"fog_enabled": true, "vsync_enabled": false})
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		var clock: Node = world.get("day_night")
		clock.call("set_weather", "clear")
		clock.call("set_hour", 19.15)
		clock.set("paused", true)
		_viewport = root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(_viewport, true)
		RenderingServer.frame_post_draw.connect(_sample_frame)
	var traffic_on := "--glassline-traffic-on" in OS.get_cmdline_user_args()
	if not traffic_on:
		world.get_node("SurfaceTraffic").process_mode = Node.PROCESS_MODE_DISABLED
	player = world.get("player")
	var rail: Node3D = world.get("rail")
	var ground: Vector3 = rail.call("station_entrance", 3)
	var city: Node = world.get("city_details")
	_profile_hitches = _profile_native and "--glassline-walk-hitches" in OS.get_cmdline_user_args()
	_profile_started_usec = Time.get_ticks_usec()
	_stream_city = city
	var venues: Node = world.get("venue_system")
	var afterimage: Vector3 = venues.call("venue_position", "afterimage")
	player.global_position = ground
	city.call("set_focus", ground)
	for tick in range(22):
		await physics_frame

	var legs: Array[Dictionary] = []
	var helix_to_synaxis: Array[Vector2] = [Vector2(ground.x,-47.7), Vector2(106.0,-47.7),
		Vector2(106.0,-49.45), Vector2(HQ.ENTRY.x,-49.45), Vector2(HQ.ENTRY.x,HQ.ENTRY.z)]
	if _profile_hitches:
		var warm := "--glassline-walk-first-view" in OS.get_cmdline_user_args()
		var setup_started := Time.get_ticks_usec()
		var pipeline_before := _pipeline_counts()
		var origin := player.global_position
		if warm:
			var setup_delta := helix_to_synaxis[0] - Vector2(origin.x, origin.z)
			var setup_heading := atan2(-setup_delta.x, -setup_delta.y)
			world.set("yaw", setup_heading)
			player.set("camera_yaw", setup_heading)
		var setup_frame_ms: Array[float] = []
		var prev := Time.get_ticks_usec()
		for i in range(3):
			await RenderingServer.frame_post_draw
			var frame_now := Time.get_ticks_usec()
			setup_frame_ms.append((frame_now - prev) / 1000.0)
			prev = frame_now
		_pipeline_at_control = _pipeline_counts()
		_first_view = {"warm": warm, "setup_ms": (Time.get_ticks_usec() - setup_started) / 1000.0,
			"setup_frames_ms": setup_frame_ms, "pipeline_delta": _pipeline_delta(pipeline_before, _pipeline_at_control),
			"player_displacement_m": origin.distance_to(player.global_position)}
	var synaxis_ok := await _walk_section("Synaxis", helix_to_synaxis, legs)
	synaxis_ok = synaxis_ok and HQ.entrance_reachable(player.global_position)

	# Cross the service street at the existing paint. Take the building side
	# of the corner mast rather than walking directly into it.
	var synaxis_to_afterimage: Array[Vector2] = [Vector2(76.5,-49.45), Vector2(68.3,-49.45),
		Vector2(68.3,-67.0), Vector2(66.8,-69.0), Vector2(66.8,-103.9), Vector2(71.0,-103.9),
		Vector2(afterimage.x, afterimage.z)]
	var afterimage_ok := false
	var afterimage_distance := -1.0
	if synaxis_ok and afterimage != Vector3.ZERO:
		afterimage_ok = await _walk_section("Afterimage", synaxis_to_afterimage, legs, AFTERIMAGE_TOLERANCE)
		afterimage_distance = player.global_position.distance_to(afterimage)
		var venue: Dictionary = venues.call("nearest_venue", player.global_position)
		# Match the world interaction's legacy anchor check, not just frontage.
		afterimage_ok = afterimage_ok and venue.get("id", "") == "afterimage" and afterimage_distance < 0.3

	var afterimage_to_quay: Array[Vector2] = [Vector2(105.5,-105.7), Vector2(126.5,-105.7),
		Vector2(134.5,-105.7), Vector2(134.5,-103.4)]
	var quay_ok := false
	var fitted_door := false
	var expect_pilot := "--glassline-quay-pilot" in OS.get_cmdline_user_args()
	if afterimage_ok:
		quay_ok = await _walk_section("Quay Coffee", afterimage_to_quay, legs)
		var lot: Node3D = city.call("nearby_walk_in", player.global_position)
		if lot != null:
			fitted_door = lot.has_node("EntryDoor/FittedDoorArt")
		quay_ok = quay_ok and lot != null and lot.name == &"WalkInLot_0" \
			and lot.call("doorway_reachable", player.global_position) and fitted_door == expect_pilot

	print("GLASSLINE_STATION_WALK ", JSON.stringify({"live_station_ground_point": str(ground),
		"synaxis_entry_reachable": synaxis_ok, "afterimage_anchor_reachable": afterimage_ok,
		"afterimage_anchor_distance_m": afterimage_distance, "quay_entry_reachable": quay_ok,
		"quay_fitted_door": fitted_door, "legs": legs, "traffic": "enabled" if traffic_on else "disabled"}))
	if _profile_native:
		RenderingServer.frame_post_draw.disconnect(_sample_frame)
		var report := _frame_report(legs)
		if report.is_empty():
			push_error("No valid rolling render samples")
			quit(2)
			return
		report["route_passed"] = synaxis_ok and afterimage_ok and quay_ok
		report["traffic"] = traffic_on
		report["batch_enabled"] = "--glassline-parked-kestrel-batches" in OS.get_cmdline_user_args()
		report["resolution"] = str(root.size)
		report["adapter"] = RenderingServer.get_video_adapter_name()
		report["driver"] = RenderingServer.get_current_rendering_driver_name()
		if _profile_hitches:
			report["hitches"] = _hitches
			report["first_view"] = _first_view
			report["walk_pipeline_delta"] = _pipeline_delta(_pipeline_at_control, _pipeline_counts())
		print("GLASSLINE_WALK_PROFILE ", JSON.stringify(report))
	quit(0 if synaxis_ok and afterimage_ok and quay_ok else 1)

func _walk_section(section: String, goals: Array[Vector2], results: Array[Dictionary],
		final_tolerance: float = TOLERANCE) -> bool:
	for index in goals.size():
		var tolerance := final_tolerance if index == goals.size() - 1 else TOLERANCE
		if _profile_native:
			_active_leg = section
			_last_draw = 0
			_leg_waypoint = str(goals[index])
			_stream_previous.clear()
		var leg := await _walk_to(goals[index], tolerance)
		_active_leg = ""
		leg["section"] = section
		results.append(leg)
		if not leg["ok"]:
			return false
	return true


func _walk_to(goal: Vector2, tolerance: float) -> Dictionary:
	var from := Vector2(player.global_position.x, player.global_position.z)
	var max_ticks := ceili(from.distance_to(goal) / 7.5 * 60.0) + 100
	var lowest_feet := INF
	var highest_feet := -INF
	var ticks := 0
	while ticks < max_ticks:
		var at := Vector2(player.global_position.x, player.global_position.z)
		var offset := goal - at
		if offset.length() <= tolerance:
			break
		var heading := atan2(-offset.x, -offset.y)
		world.set("yaw", heading)
		player.set("camera_yaw", heading)
		Input.action_press("move_forward")
		await physics_frame
		ticks += 1
		lowest_feet = minf(lowest_feet, player.global_position.y)
		highest_feet = maxf(highest_feet, player.global_position.y)
	Input.action_release("move_forward")
	var finish := Vector2(player.global_position.x, player.global_position.z)
	var contact := ""
	if player.get_slide_collision_count() > 0:
		var collider := player.get_slide_collision(0).get_collider() as Node
		if collider != null:
			contact = str(collider.get_path())
	return {"start": str(from), "waypoint": str(goal), "finish": str(finish),
		"ok": finish.distance_to(goal) <= tolerance, "physics_ticks": ticks,
		"last_contact": contact, "min_player_y": lowest_feet if ticks > 0 else player.global_position.y,
		"max_player_y": highest_feet if ticks > 0 else player.global_position.y}

func _sample_frame() -> void:
	if _active_leg.is_empty() or not Input.is_action_pressed("move_forward"):
		_last_draw = 0
		return
	var now := Time.get_ticks_usec()
	if _last_draw > 0:
		if not _frames.has(_active_leg):
			_frames[_active_leg] = []
			_draws[_active_leg] = []
			_shadows[_active_leg] = []
			_gpu[_active_leg] = []
		_frames[_active_leg].append(float(now-_last_draw)/1000.0)
		_draws[_active_leg].append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		_shadows[_active_leg].append(root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		_gpu[_active_leg].append(RenderingServer.viewport_get_measured_render_time_gpu(_viewport))
	if _profile_hitches:
		_record_hitch(now, float(now-_last_draw)/1000.0 if _last_draw > 0 else 0.0, float(_gpu[_active_leg].back()) if _last_draw > 0 else 0.0)
	_last_draw = now

func _frame_report(legs: Array[Dictionary]) -> Dictionary:
	var all: Array = []
	var render: Array = []
	var visible: Array = []
	var shadow: Array = []
	var sections := {}
	var ticks := 0
	for leg in legs:
		ticks += int(leg["physics_ticks"])
	for key in ["Synaxis", "Afterimage", "Quay Coffee"]:
		if not _frames.has(key) or _frames[key].size() < 100:
			return {}
		all.append_array(_frames[key])
		render.append_array(_gpu[key])
		visible.append_array(_draws[key])
		shadow.append_array(_shadows[key])
		sections[key] = _summary(_frames[key],_gpu[key],_draws[key],_shadows[key])
	return {"sections": sections, "total": _summary(all,render,visible,shadow),
		"physics_ticks": ticks, "legs": legs.size()}

func _summary(frames: Array, gpu: Array, visible: Array, shadow: Array) -> Dictionary:
	var slow := 0
	for ms: float in frames:
		if ms > 1000.0/60.0:
			slow += 1
	return {"frames":frames.size(),"p50_ms":_quantile(frames,.50),"p95_ms":_quantile(frames,.95),
		"p99_ms":_quantile(frames,.99),"gpu_p95_ms":_quantile(gpu,.95),
		"visible_p50":_quantile(visible,.50),"shadow_p50":_quantile(shadow,.50),
		"over_60fps_budget_pct":100.0*slow/frames.size()}

func _quantile(values: Array, q: float) -> float:
	values.sort()
	return float(values[clampi(ceili(values.size()*q)-1,0,values.size()-1)])
func _record_hitch(now: int, interval_ms: float, gpu_ms: float) -> void:
	var current: Dictionary = _stream_city.call("get_frame_streaming_stats")
	var pipeline := _pipeline_counts()
	if interval_ms >= 50.0 and (not _stream_previous.is_empty()) and (_hitches.size() < 12 or interval_ms > float(_hitches.back()["wall_ms"])):
		var camera := root.get_camera_3d()
		var at := player.global_position
		_hitches.append({
			"wall_ms": interval_ms, "section": _active_leg, "waypoint": _leg_waypoint,
			"player_xyz": [at.x, at.y, at.z], "camera_xyz": str(camera.global_position) if camera != null else "",
			"elapsed_ms": (now - _profile_started_usec) / 1000.0,
			"viewport_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(_viewport),
			"viewport_gpu_ms": gpu_ms, "visible_draws": _draws[_active_leg].back(), "shadow_draws": _shadows[_active_leg].back(),
			"physics_ticks_delta": Engine.get_physics_frames() - _prior_physics_frame,
			"pipeline_delta": _pipeline_delta(_pipeline_previous, pipeline),
			"stream_stage_steps_delta": int(current["stage_steps"]) - int(_stream_previous["stage_steps"]),
			"stream_build_ms_delta": (int(current["total_build_usec"]) - int(_stream_previous["total_build_usec"])) / 1000.0,
			"stream_loads_delta": int(current["loads"]) - int(_stream_previous["loads"]),
			"loaded_blocks": current["loaded_blocks"], "pending_blocks": current["pending_blocks"],
			"staging_blocks": current["staging_blocks"]
		})
		_hitches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["wall_ms"]) > float(b["wall_ms"]))
		if _hitches.size() > 12:
			_hitches.pop_back()
	_stream_previous = current
	_pipeline_previous = pipeline
	_prior_physics_frame = Engine.get_physics_frames()

func _pipeline_counts() -> Dictionary:
	return {
		"canvas": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS),
		"mesh": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		"surface": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		"draw": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		"specialization": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)
	}

func _pipeline_delta(before: Dictionary, after: Dictionary) -> Dictionary:
	var delta := {}
	for key in after:
		delta[key] = int(after[key]) - int(before.get(key, after[key]))
	return delta
