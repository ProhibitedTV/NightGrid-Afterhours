extends SceneTree
## Repeatable full-world F8 replay. Writes only to a new QA directory.
var world
var player: CharacterBody3D
var destination: String
var failed := false
var samples := []

func _initialize() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error("VEHICLE REPLAY "+reason)
		failed = true

func _barrier(car: Node3D) -> StaticBody3D:
	var walls := StaticBody3D.new()
	world.add_child(walls)
	walls.global_transform = car.global_transform
	for sign_x in [-1.,1.]:
		var part := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(.65,2.4,3.5)
		part.shape = box
		part.position.x = sign_x*1.76
		walls.add_child(part)
	return walls

func _sample(action: String, car: Node3D, round_id: int) -> void:
	var event := {"action":action,"cycle":round_id,"vehicle":car.get_meta("vehicle_id"),
		"first_frame":world.frame_time_recorder.captured_frames(),
		"pipelines_before":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)}
	var wall := []
	var previous := Time.get_ticks_usec()
	world._toggle_car()
	for i in 15:
		await process_frame
		var now := Time.get_ticks_usec()
		if i<12:
			wall.append(float(now-previous)/1000.)
		previous = now
	event["wall_ms"] = wall
	event["pipelines_after"] = Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
	event["camera"] = str(world.camera.global_position)
	_check(world.camera.global_position.is_finite(),"camera")
	samples.append(event)

func _run() -> void:
	destination = OS.get_environment("NIGHTGRID_TRANSITION_QA").replace("\\","/").simplify_path()
	if not destination.is_absolute_path() or DirAccess.dir_exists_absolute(destination) or not destination.contains("/qa-output/") or DirAccess.make_dir_recursive_absolute(destination)!=OK:
		push_error("Set NIGHTGRID_TRANSITION_QA to a fresh absolute qa-output subdirectory")
		quit(1)
		return
	var started := Time.get_ticks_usec()
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var launch_ms := float(Time.get_ticks_usec()-started)/1000.
	world.game_menu.hide_for_game()
	world.day_night.paused = true
	world.day_night.set_hour(15.0)
	world.traffic.process_mode = Node.PROCESS_MODE_DISABLED
	player = world.player
	var rig: Node3D = player.get("visual")
	var recorder: RefCounted = world.frame_time_recorder
	var stream: Dictionary = world.city_details.get_streaming_stats()
	recorder.call("begin_capture",stream.loads,stream.stage_steps,stream.total_build_usec)
	for slot in [0,2]:
		var car: CharacterBody3D = world.cars[slot]
		car.set_meta("claimed",true)
		var origin := car.global_position
		world.city_details.set_focus(origin)
		for cycle in 10:
			if failed:
				break
			var at := origin
			if cycle%2:
				at.x -= 1.75
			car.global_position = at
			car.rotation = Vector3.ZERO
			car.velocity = Vector3.ZERO
			car.set("speed",0.)
			player.global_position = at + Vector3(-2.1,.18,-.43)
			player.velocity = Vector3.ZERO
			world._snap_camera()
			Input.action_press("move_forward")
			await physics_frame
			await physics_frame
			Input.action_release("move_forward")
			await _frames(16)
			await _sample("entry",car,cycle)
			_check(world.current_car==car and player.get("driving") and rig.get_parent()==car and not player.visible and player.collision_layer==0 and player.collision_mask==0,"single rider ownership")
			if cycle==0:
				Input.action_press("drive_accelerate")
				for tick in 60:
					await physics_frame
					if car.call("speed_kph")>24:
						break
				Input.action_release("drive_accelerate")
				_check(car.call("speed_kph")>15,"accelerate before test")
				await _sample("moving",car,cycle)
				_check(world.current_car==car and rig.get_parent()==car,"moving exit")
				car.set("speed",0.)
				car.velocity = Vector3.ZERO
			if cycle==1:
				var walls := _barrier(car)
				await physics_frame
				await _sample("blocked",car,cycle)
				_check(world.current_car==car and rig.get_parent()==car,"obstructed exit")
				walls.queue_free()
				await _frames(3)
			await _sample("exit",car,cycle)
			_check(world.current_car==null and not player.get("driving") and rig.get_parent()==player and player.visible and player.collision_layer==1 and player.collision_mask==1,"restore walker")
			_check(player.global_position.distance_to(car.global_position)<4.0,"exit beside car")
	recorder.call("end_capture")
	var csv: String = recorder.call("export_csv",destination.path_join("frames.csv"))
	_check(not csv.is_empty() and not str(recorder.call("export_vehicle_trace",csv)).is_empty(),"write F8 pair")
	var rows: Array = recorder.call("vehicle_evidence")
	_check(rows.size()==44 and rows.size()==samples.size(),"transition count")
	for i in mini(rows.size(),samples.size()):
		var expected: String = {"moving":"blocked_speed","blocked":"blocked_clearance"}.get(samples[i].action,"ok")
		_check(rows[i].result==expected and rows[i].complete_window,"result "+str(i))
	var file := FileAccess.open(destination.path_join("replay.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"revision":OS.get_environment("NIGHTGRID_SOURCE_REVISION"),
		"startup_ms":launch_ms,"rig_source":FileAccess.get_sha256("res://scripts/courier_visual.gd"),
		"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),
		"resolution":str(root.get_visible_rect().size),"engine":Engine.get_version_info().string,"samples":samples}, "  "))
	file.close()
	print("VEHICLE REPLAY ", "FAIL" if failed else "PASS", " transitions=",rows.size())
	await preload("res://tests/retire_fixture.gd").finish(self,world,1 if failed else 0)
