extends "res://tools/qa/quay_live_placement_proof.gd"
## Launch Main, then use the real player and first parked vehicle in a controlled
## fixture. Only the initial placements are staged. No kinematic path following.
const A = preload("res://scripts/tideway_alignment.gd")
const Session = preload("res://scripts/game_session.gd")

var trace: RefCounted

func _initialize() -> void:
	if "--tideway-trace" in OS.get_cmdline_user_args():
		if "--drive-photos" in OS.get_cmdline_user_args() or not "--tideway-drive" in OS.get_cmdline_user_args():
			_fail("Use a separate native drive for timing")
			return
		trace = preload("res://tools/qa/tideway_trace.gd").new()
		trace.set("initialized",Time.get_ticks_usec())
	if "--tideway-drive" in OS.get_cmdline_user_args():
		call_deferred("_live")
	else:
		call_deferred("_tideway")

func _live() -> void:
	var out := OS.get_environment("TIDEWAY_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless" or not OS.get_user_data_dir().replace("\\","/").contains("quay-placement-audit") or not "--tideway-pilot" in OS.get_cmdline_user_args():
		_fail("The live run requires the pilot, native renderer and isolated profile")
		return
	root.get_node("GameSession").set("boot_menu_shown",true)
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		_fail("Launch failed")
		return
	var deadline := Time.get_ticks_msec()+120000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn":
			break
	_world = current_scene as Node3D
	if _world == null or not _world.has_node("MorrowBayPerimeter/Tideway"):
		_fail("No playable pier")
		return
	_city = _world.get_node("CityDetails")
	var actor: CharacterBody3D = _world.get("player")
	if trace:
		trace.set("staging",Time.get_ticks_usec())
	actor.global_position = Vector3(.15,1.15,-218)
	_city.call("set_focus",actor.global_position)
	if trace:
		trace.set("focused",Time.get_ticks_usec())
	_world.get("day_night").call("set_hour",16.25)
	_world.set("pitch",.30)
	_world.set("yaw",0.0)
	_world.call("_snap_camera")
	await _drive(out)

func _tideway() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().replace("\\","/").contains("quay-placement-audit"):
		_fail("Use an isolated quay-placement-audit profile and headless Godot")
		return
	if Session.save_path_for_args(OS.get_cmdline_user_args()) != "user://saves/tideway_pilot.json":
		_fail("Pass -- --tideway-pilot")
		return
	if "--tideway-restore" in OS.get_cmdline_user_args():
		var loader := root.get_node("GameSession")
		if not loader.call("prepare_load") or change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
			_fail("Pilot save or entry scene missing")
			return
		for i in 600:
			await physics_frame
			if current_scene != null and current_scene.has_node("MorrowBayPerimeter/Tideway"):
				break
		if current_scene == null or not current_scene.has_node("MorrowBayPerimeter/Tideway"):
			_fail("No landing on relaunch")
			return
		var restored: CharacterBody3D = current_scene.get("player")
		for i in 30:
			await physics_frame
		if not restored.is_on_floor() or restored.global_position.distance_to(Vector3(-29,A.TOP+.95,-340.5)) > .4:
			_fail("Landing restore displaced player to %s" % restored.global_position)
			return
		print("TIDEWAY restored on floor ",restored.global_position)
		quit(0)
		return
	_world = load("res://scenes/main.tscn").instantiate()
	root.add_child(_world)
	_world.set_process(false)
	_world.set_physics_process(false)
	_city = _world.get_node("CityDetails")
	_city.set_process(false)
	_city.call("set_focus",Vector3(-29,1,-203))
	var pier := _world.get_node_or_null("MorrowBayPerimeter/Tideway")
	if pier == null or not Vector2i(-1,-4) in _city.get("_loaded"):
		_fail("Missing landing or market")
		return
	var actor := _world.get("player") as CharacterBody3D
	actor.set("input_blocked",false)
	actor.set("camera_yaw",0.0)
	actor.global_position = Vector3(-29,1.15,-203)
	actor.velocity = Vector3.ZERO
	for i in 30:
		await physics_frame
	_space = _world.get_world_3d().direct_space_state
	if not _check_geometry():
		return
	var goals: Array[Vector2] = [Vector2(-14.4,-203),Vector2(-10.3,-203),
		Vector2(-10.3,-219),Vector2(-10.3,-237.5),Vector2(-5.4,-242.3)]
	for i in range(0,105,4):
		var p := A.point(i,-A.WALK)
		goals.append(Vector2(p.x,p.z))
	goals.append_array([Vector2(-29,-328),Vector2(-29,-340.5),Vector2(-29,-343),Vector2(-29,-328)])
	for i in range(104,210,4):
		var p := A.point(i,-A.WALK)
		goals.append(Vector2(p.x,p.z))
	goals.append(Vector2(-52.6,-239))
	var frames := 0
	var grounded := 0
	for goal in goals:
		var result := await _navigate(actor,goal)
		if not result["reached"]:
			_fail("Walk stopped before %s at %s" % [goal,actor.global_position])
			return
		if goal == Vector2(-29,-340.5):
			var session := root.get_node("GameSession")
			if not session.call("save_snapshot",_world.call("_capture_snapshot")):
				_fail("Landing save failed")
				return
			var saved: Dictionary = session.call("read_snapshot")
			if saved.is_empty() or absf(float(saved["player_position"][2])+340.5) > .35:
				_fail("Landing record missing or invalid")
				return
			print("TIDEWAY isolated landing save read back ",saved["player_position"])
		frames += int(result["frames"])
		grounded += int(result["floor_frames"])
	print("TIDEWAY walk goals=",goals.size()," grounded=",grounded,"/",frames)
	if grounded != frames:
		_fail("Lost floor contact")
		return
	await _drive("")

func _drive(out: String) -> void:
	var car: CharacterBody3D = _world.get("cars")[0]
	car.global_position = Vector3(2,1.2,-218)
	car.rotation.y = 0.0
	car.velocity = Vector3.ZERO
	if trace:
		trace.call("start",self,car)
	for i in 30:
		await physics_frame
	var recorder: RefCounted = _world.get("frame_time_recorder")
	if out.is_empty():
		car.set("occupied",true)
	else:
		var stats: Dictionary = _city.call("get_streaming_stats")
		recorder.call("begin_capture",stats["loads"],stats.get("stage_steps",0),stats.get("total_build_usec",0))
		if trace:
			trace.set("input",Time.get_ticks_usec())
		_world.call("_toggle_car")
		if _world.get("current_car") != car:
			_fail("Unable to board")
			return
		_world.call("_snap_camera")
	var shots: Array[Image] = []
	var marks := [25,76,107,157]
	var pictures := "--drive-photos" in OS.get_cmdline_user_args()
	var deviation := 0.0
	var airborne := 0
	for tick in 2600:
		var pos := Vector2(car.global_position.x,car.global_position.z)
		var s := A.nearest(pos)
		if not out.is_empty():
			_world.set("yaw",car.rotation.y)
			if pictures and shots.size() < marks.size() and s >= marks[shots.size()]:
				shots.append(root.get_texture().get_image())
		if s > A.LENGTH+6.0:
			if not out.is_empty():
				_release_walk()
				Input.action_release("drive_accelerate")
				var end := Time.get_ticks_usec()
				recorder.call("end_capture")
				if trace and not trace.call("finish",out,end):
					_fail("Pacing capture failed or truncated")
					return
				var csv: String = recorder.call("export_csv",out.path_join("photos.csv" if pictures else "drive.csv"))
				print("LIVE frames=",recorder.call("captured_frames")," image_readbacks=",shots.size()," size=",root.size)
				for i in shots.size():
					shots[i].save_png(out.path_join("drive_%d.png" % marks[i]))
				if csv.is_empty():
					_fail("Could not export F8 trace")
					return
			print("TIDEWAY drive frames=",tick," max_lane_error_m=",deviation," airborne=",airborne," condition=",car.get("condition"))
			quit(0 if deviation < 1.1 and airborne == 0 and car.get("condition") == 100.0 else 1)
			return
		if s >= 0.0 and s <= A.LENGTH:
			var lane := A.point(s,2.0)
			deviation = maxf(deviation,pos.distance_to(Vector2(lane.x,lane.z)))
		if not car.is_on_floor():
			airborne += 1
		var toward := A.point(s+5.0,2.0)-car.global_position
		var turn := clampf(wrapf(atan2(-toward.x,-toward.z)-car.rotation.y,-PI,PI)*3.6,-1,1)
		_release_walk()
		Input.action_press("move_left" if turn>0 else "move_right",absf(turn))
		if float(car.get("speed")) < 8.5:
			Input.action_press("drive_accelerate")
		else:
			Input.action_release("drive_accelerate")
		await physics_frame
	_fail("Drive stopped at %s" % car.global_position)

func _check_geometry() -> bool:
	var atlas: Dictionary = _world.call("get_map_state")
	var radar: Dictionary = _world.call("get_radar_state")
	var line: PackedVector2Array = atlas.get("tideway",PackedVector2Array())
	if line.size() != 28 or line != radar.get("tideway") or line[0] != Vector2(0,-232) or line[-1] != Vector2(-58,-232):
		_fail("Atlas and radar must both connect to the existing streets")
		return false
	var count := 0
	var grade := 0.0
	var prev := 0.0
	for i in range(ceili(A.LENGTH*2)+1):
		var station := minf(A.LENGTH,float(i)*.5)
		if absf(A.nearest(A.xy(station))-station) > .001:
			_fail("Projection mismatch at %s" % station)
			return false
		for offset: float in [-5.4,-2,0,2,5.4]:
			var p := A.point(station,offset)
			var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.4,p-Vector3.UP*.4,1))
			if hit.is_empty() or absf(hit["position"].y-p.y)>.002:
				_fail("Missing or uneven floor at %s" % p)
				return false
			if offset == 0.0:
				if i > 0:
					grade = maxf(grade,absf(hit["position"].y-prev)/.5)
				prev = hit["position"].y
			count += 1
	for side: float in [-1.0,1.0]:
		for i in range(209):
			var p := A.point(i,side*2.0)+Vector3.UP
			var q := A.point(i+1,side*2.0)+Vector3.UP
			var hit := _sweep(p,q,Vector3(2.2,1.6,4.6),atan2(q.x-p.x,q.z-p.z))
			if hit["safe_fraction"] < 1.0:
				_fail("Lane blocked %s %s" % [p,hit])
				return false
	for i in range(1,209):
		for side: float in [-1,1]:
			var p := A.point(i,side*6.0)+Vector3.UP*.65
			var q := A.point(i,side*7.6)+Vector3.UP*.65
			var opening := side > 0 and i > A.CROWN and i < A.CROWN+A.WHARF
			var rail := _space.intersect_ray(PhysicsRayQueryParameters3D.create(p,q,1))
			if rail.is_empty() != opening:
				_fail("Unexpected parapet or missing rail at %s" % p)
				return false
	var restrictions: RefCounted = _world.get("road_restrictions")
	for gate: float in A.GATES:
		var destination := Vector2(gate,-174)
		_world.set("navigation_waypoint",destination)
		var route: Dictionary = _world.call("_navigation_route",Vector2(-29,-340))
		if route.is_empty() or absf(float(route["road_m"])-(A.LENGTH*.5+71.0))>.15:
			_fail("Navigation failed to join %s" % destination)
			return false
	restrictions.call("add",Vector2i(0,-4),Vector2i(0,-3),"test","roadworks",20.0)
	var detour: Dictionary = _world.call("_navigation_route",Vector2(-29,-340))
	if detour.is_empty() or float(detour["road_m"]) < A.LENGTH*.5+100:
		_fail("Road closure ignored")
		return false
	print("TIDEWAY rays=",count," peak_grade=",grade," sweeps=418 detour=",detour["road_m"])
	if grade > .05:
		_fail("Excessive grade")
		return false
	return true
