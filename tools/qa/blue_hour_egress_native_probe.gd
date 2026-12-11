extends SceneTree
const Plan = preload("res://scripts/world_plan.gd")
const StreamProfile = preload("res://scripts/streaming_profile.gd")
const Room = preload("res://scripts/central_blue_hour_public_room.gd")
const ENTRY = Vector3(18.5,.15,29.0-Plan.PUBLIC_FACADE_SETBACK)
var game: Node3D
var actor: CharacterBody3D
var mark: String = ""
var start_us := 0
var last_us := 0
var rows := []
var actions := []

func _initialize() -> void:
	call_deferred("_run")

func _abort(text: String) -> void:
	push_error("BLUE_CONTINUOUS: "+text)
	quit(1)

func _run() -> void:
	var output := OS.get_environment("BLUE_HOUR_ROUTE_REPORT")
	var movie := OS.get_cmdline_user_args().has("--fixture-movie")
	StreamProfile.enabled = true
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.get_node("GameMenus").call("hide_for_game")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if not movie:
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
	file.store_string(JSON.stringify({"spans":StreamProfile.events,"rows":rows,"actions":actions,"viewport":[root.size.x,root.size.y],"focus":root.has_focus(),"vsync":DisplayServer.window_get_vsync_mode(),"gpu":RenderingServer.get_video_adapter_name(),"mode": "detail" if OS.get_cmdline_user_args().has("--blue-hour-sound-desk") else "room","seed":root.get_node("GameSession").get("world_seed"),"movie":movie,"source":OS.get_environment("NIGHTGRID_SOURCE_REVISION")}))
	file.close()
	if movie:
		for i in range(45):
			await physics_frame
	print("BLUE_CONTINUOUS PASS ",rows.size()," sampled, ", str(actions))
	quit(0)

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
		rows.append({"us":now,"engine_frame":Engine.get_process_frames(),"mesh_pipe":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),"draw_pipe":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),"surface_pipe":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),"specialize_pipe":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),"stage":mark,"x":pos.x,"z":pos.z,"frame":(now-last_us)*0.001,"present_focus":root.has_focus(),"cpu":RenderingServer.viewport_get_measured_render_time_cpu(rid),"gpu":RenderingServer.viewport_get_measured_render_time_gpu(rid),"draws":RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)})
	last_us = now