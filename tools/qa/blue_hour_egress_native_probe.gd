extends SceneTree
const Plan = preload("res://scripts/world_plan.gd")
const StreamProfile = preload("res://scripts/streaming_profile.gd")
const EarlyLightmap = preload("blue_hour_early_lightmap_probe.gd")
const Room = preload("res://scripts/central_blue_hour_public_room.gd")
const ENTRY = Vector3(18.5,.15,29.0-Plan.PUBLIC_FACADE_SETBACK)
var game: Node3D
var actor: CharacterBody3D
var mark: String = ""
var start_us := 0
var last_us := 0
var rows := []
var actions := []
var script_started := Time.get_ticks_usec()
var route_start_counts := {}
var frozen_yaw := false
var atlas_report := {}
var native := false

func _pipeline_counts() -> Dictionary:
	return {
		"mesh": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		"surface": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		"draw": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		"specialization": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),
	}


func _initialize() -> void:
	call_deferred("_run")

func _abort(text: String) -> void:
	push_error("BLUE_CONTINUOUS: "+text)
	quit(1)

func _run() -> void:
	var output := OS.get_environment("BLUE_HOUR_ROUTE_REPORT")
	var flags := OS.get_cmdline_user_args()
	var movie := "--fixture-movie" in flags
	var fixture := "--qa-fixture-only" in flags
	var atlas_off := "--qa-hq-atlas-off" in flags
	frozen_yaw = "--qa-frozen-yaw" in flags
	native = not movie and not fixture
	if not output.is_absolute_path() or FileAccess.file_exists(output):
		_abort("Use a new absolute BLUE_HOUR_ROUTE_REPORT path")
		return
	if (DisplayServer.get_name() == "headless") != fixture or (native and RenderingServer.get_current_rendering_method() != "forward_plus"):
		_abort("Require native Forward+ or explicit headless --qa-fixture-only")
		return
	if "--synaxis-campus-preview" in flags:
		_abort("Require the normal production HQ envelope, not a campus review")
		return
	var warmup_mode := "none"
	var mode_count := 0
	for flag: String in flags:
		if flag.begins_with("--qa-early-lightmap="):
			warmup_mode = flag.trim_prefix("--qa-early-lightmap=")
			mode_count += 1
	if mode_count > 1 or warmup_mode not in ["none", "dry", "atlas"] or (warmup_mode != "none" and (atlas_off or movie)):
		_abort("Use at most one --qa-early-lightmap=none|dry|atlas; keep the real HQ atlas active and do not use Movie Maker")
		return
	var startup_counts := _pipeline_counts()
	var canary: Dictionary = await EarlyLightmap.run(self, warmup_mode, fixture)
	if canary.has("error"):
		_abort(str(canary["error"]))
		return
	canary["pipelines_after_canary"] = _pipeline_counts()
	var world_started := Time.get_ticks_usec()
	StreamProfile.enabled = true
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var world_instanced := Time.get_ticks_usec()
	var city: Node3D = game.get_node("CityDetails")
	var hq := city.call("synaxis_headquarters") as Node3D
	var gi := hq.get_node_or_null("GroundEnvelope/Indirect") as LightmapGI if is_instance_valid(hq) else null
	if not is_instance_valid(gi) or not gi.is_inside_tree() or gi.light_data == null or gi.light_data.get_user_count() <= 0:
		_abort("Expected live production HQ atlas is absent; not a valid control or treatment")
		return
	atlas_report = {"hq_path": str(hq.get_path()), "atlas": gi.light_data.resource_path,
		"authored_receivers": gi.light_data.get_user_count(), "requested_off": atlas_off}
	if atlas_off:
		gi.light_data = null
	atlas_report["active"] = gi.light_data != null
	if atlas_report["active"] == atlas_off:
		_abort("Requested QA-only atlas state did not take effect")
		return
	await process_frame
	game.get_node("GameMenus").call("hide_for_game")
	if not fixture:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if native:
		Engine.max_fps = 0
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		RenderingServer.frame_post_draw.connect(_sample)
	game.get_node("DayNight").call("set_hour", 20.18)
	actor = game.get("player")
	actor.global_position = ENTRY + Vector3(0,.96,-5.25)
	actor.velocity = Vector3.ZERO
	game.set("yaw", PI)
	game.set("pitch", .22)
	actor.set("camera_yaw", PI)
	game.call("_update_camera",0.0,true)
	for i in range(20):
		await physics_frame
	start_us = Time.get_ticks_usec()
	route_start_counts = _pipeline_counts()
	if not await _move("approach", "move_forward", 2, ENTRY.z+4.40, true, 320):
		_abort("No grounded sidewalk-to-interior approach "+str(actor.global_position))
		return
	if not await _move("desk_turn","move_left",0,ENTRY.x+1.06,true,120) or not await _move("desk_approach","move_forward",2,ENTRY.z+4.84,true,100):
		_abort("Could not reach sound desk "+str(actor.global_position))
		return
	if not await _interact("sound_desk",Room.SERVICE_NOTE):
		_abort("Sound desk interaction missing")
		return
	if not await _move("room_cross","move_right",0,ENTRY.x-1.04,false,150):
		_abort("Could not cross room")
		return
	if not await _interact("backline",Room.BACKLINE_NOTE):
		_abort("Backline interaction missing")
		return
	if not await _move("center","move_left",0,ENTRY.x-.11,true,120):
		_abort("Could not center")
		return
	if frozen_yaw:
		if not await _frozen_yaw(city, gi):
			_abort("Frozen yaw changed actor position, stream state or HQ residency")
			return
	else:
		game.set("yaw", 0.0)
		actor.set("camera_yaw", 0.0)
		if not await _move("egress","move_forward",2,ENTRY.z-2.5,false,280):
			_abort("Could not exit")
			return
		game.set("yaw", PI)
		actor.set("camera_yaw", PI)
		if not await _move("natural_return","move_forward",2,ENTRY.z+4.8,true,320):
			_abort("Could not walk back inside")
			return
		game.set("yaw", 0.0)
		actor.set("camera_yaw", 0.0)
		if not await _move("warm_exit","move_forward",2,ENTRY.z-2.5,false,280):
			_abort("Second exit failed")
			return
	mark=""
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file==null:
		_abort("Unable to write walk report")
		return
	file.store_string(JSON.stringify({"spans":StreamProfile.events,"rows":rows,"actions":actions,"viewport":[root.size.x,root.size.y],"focus":root.has_focus(),"vsync":DisplayServer.window_get_vsync_mode(),"gpu":RenderingServer.get_video_adapter_name(),"mode": "detail" if OS.get_cmdline_user_args().has("--blue-hour-sound-desk") else "room","seed":root.get_node("GameSession").get("world_seed"),"movie":movie,"source":OS.get_environment("NIGHTGRID_SOURCE_REVISION"),
		"qa_early_lightmap": canary, "world_instantiate_us": world_instanced-world_started,
		"qa_fixture_only": fixture, "qa_frozen_yaw": frozen_yaw, "qa_atlas": atlas_report,
		"script_to_route_start_us": start_us-script_started, "script_to_route_end_us": Time.get_ticks_usec()-script_started,
		"startup_pipelines": startup_counts, "route_start_pipelines": route_start_counts, "end_pipelines": _pipeline_counts()}))
	file.close()
	if movie:
		for i in range(45):
			await physics_frame
	print("BLUE_CONTINUOUS PASS ",rows.size()," sampled, ", str(actions))
	quit(0)

func _stop_tree_callbacks(node: Node) -> void:
	# PROCESS_MODE_DISABLED can remove CollisionObject3D from the physics
	# world. Stop ticks without changing collision layers/shapes or raycasts.
	node.set_process(false)
	node.set_physics_process(false)
	node.set_process_internal(false)
	node.set_physics_process_internal(false)
	for child: Node in node.get_children(true):
		_stop_tree_callbacks(child)

func _frozen_yaw(city: Node3D, gi: LightmapGI) -> bool:
	# Same approach and interactions as natural route; stop only at first turn.
	# Invoke the normal camera function manually on a fixed actor; no street
	# rendering before the first turn to seed the device or driver caches.
	var position := actor.global_position
	var camera := game.get("camera") as Camera3D
	var original := camera.global_transform
	_stop_tree_callbacks(game)
	var node_count := get_node_count()
	var stream: Dictionary = city.call("get_frame_streaming_stats")
	for phase: String in ["frozen_room", "frozen_egress", "frozen_room_repeat", "frozen_egress_repeat"]:
		mark = phase
		last_us = Time.get_ticks_usec()
		game.set("yaw", 0.0 if phase.begins_with("frozen_egress") else PI)
		actor.set("camera_yaw", game.get("yaw"))
		for i in range(36):
			# Use matched fixed time steps so a slow frame cannot jump the
			# diagnostic camera ahead compared with the other arm.
			game.call("_update_camera", 1.0/60.0)
			if native:
				await RenderingServer.frame_post_draw
			await process_frame
		var at := camera.global_position
		var forward := -camera.global_basis.z
		actions.append({"leg": phase, "at": [position.x, position.y, position.z],
			"camera": [at.x, at.y, at.z], "forward": [forward.x, forward.y, forward.z]})
	mark = ""
	return (actor.global_position.is_equal_approx(position) and city.call("get_frame_streaming_stats") == stream
		and get_node_count() == node_count and is_instance_valid(gi) and (gi.light_data != null) == atlas_report["active"]
		and not camera.global_transform.is_equal_approx(original))

func _move(leg: String, action: String, axis: int, value: float, positive: bool, cap: int) -> bool:
	mark = leg
	last_us = 0
	Input.action_press(action,.70)
	var reached := false
	for index in range(cap):
		await physics_frame
		if (positive and actor.global_position[axis]>=value) or (not positive and actor.global_position[axis]<=value):
			reached = true
			break
	Input.action_release(action)
	mark = ""
	last_us = 0
	for index in range(8):
		await physics_frame
	var at := actor.global_position
	actions.append({"leg":leg,"at":[at.x,at.y,at.z],"floor":actor.is_on_floor(),"reached":reached})
	return reached and actor.is_on_floor()

func _interact(leg: String, expected: String) -> bool:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventAction.new()
	event.action = &"interact"
	event.pressed = false
	Input.parse_input_event(event)
	var actual := str(game.get("notification"))
	var dispatched := "input-event"
	if actual != expected:
		dispatched = "world-gameplay-interaction-dispatch"
		game.call("_toggle_interaction")
		actual = str(game.get("notification"))
	if actual != expected:
		print("INTERACTION_DIVERGED ",actor.global_position, " city ", game.get_node("CityDetails").call("blue_hour_notice_at",actor.global_position)," notification ",actual)
	print("INTERACTION_TRANSPORT ",leg," ",dispatched)
	actions.append({"leg":leg,"actual":actual,"match":actual==expected})
	for index in range(58):
		await physics_frame
	return actual == expected

func _sample() -> void:
	if mark.is_empty() or not is_instance_valid(actor):
		last_us = 0
		return
	var now := Time.get_ticks_usec()
	if last_us>0:
		var rid := root.get_viewport_rid()
		var pos := actor.global_position
		var view := game.get("camera") as Camera3D
		var at := view.global_position
		var forward := -view.global_basis.z
		rows.append({"us":now,"engine_frame":Engine.get_process_frames(),"mesh_pipe":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),"draw_pipe":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),"surface_pipe":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),"specialize_pipe":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),"stage":mark,"x":pos.x,"z":pos.z,"camera":[at.x,at.y,at.z],"forward":[forward.x,forward.y,forward.z],"frame":(now-last_us)*0.001,"present_focus":root.has_focus(),"cpu":RenderingServer.viewport_get_measured_render_time_cpu(rid),"gpu":RenderingServer.viewport_get_measured_render_time_gpu(rid),"draws":RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)})
	last_us = now