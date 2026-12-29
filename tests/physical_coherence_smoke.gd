extends SceneTree
## Native or headless integration using real permanently addressed city fixtures.
const Rail = preload("res://scripts/rail_system.gd")
var world: Node3D
var city: Node3D
var rail: Node3D
var player: CharacterBody3D
var car: CharacterBody3D
var failures: Array[String] = []
var measurements: Dictionary = {}
var capture_dir := ""

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error("PHYSICAL_COHERENCE: " + message)

func _run() -> void:
	world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	# Leave the actual vehicle, player, camera, collision and transit simulators
	# enabled. Keep the lane clear of variable ambient traffic for this replay.
	world.get_node("SurfaceTraffic").process_mode = Node.PROCESS_MODE_DISABLED
	city = world.get("city_details")
	rail = world.get_node("MorrowLine")
	player = world.get("player")
	car = world.get("cars")[0]
	car.set_meta("claimed", true)
	capture_dir = OS.get_environment("NIGHTGRID_PHYSICAL_PLAYTEST_DIR")
	if not capture_dir.is_empty() and (DisplayServer.get_name() == "headless" or
			not capture_dir.is_absolute_path() or DirAccess.dir_exists_absolute(capture_dir) or
			DirAccess.make_dir_recursive_absolute(capture_dir) != OK):
		_expect(false, "Gameplay evidence requires a new absolute directory and native renderer")
		quit(1)
		return
	_check_rail_clearance()
	await _check_west_docks_drive()
	await _check_rail_corridor()
	await _check_horizon_camera()
	await _check_market()
	await _check_station()
	await _check_envelope()
	print("PHYSICAL_COHERENCE_MEASUREMENTS ", JSON.stringify(measurements))
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	print("PHYSICAL_COHERENCE_SMOKE ", "PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)

func _wait_ticks(count: int) -> void:
	for i in range(count):
		await physics_frame

func _capture(name: String) -> void:
	if capture_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := capture_dir.path_join(name + ".png")
	_expect(not frame.is_empty() and frame.save_png(path) == OK, "Capture " + name)

func _ray(origin: Vector3, finish: Vector3) -> Node3D:
	var query := PhysicsRayQueryParameters3D.create(origin, finish, 1, [player.get_rid(), car.get_rid()])
	return world.get_world_3d().direct_space_state.intersect_ray(query).get("collider")

func _set_driving(at: Vector3, heading: float, speed: float) -> void:
	city.call("set_focus", at)
	car.global_position = at
	car.rotation.y = heading
	car.velocity = Vector3.ZERO
	car.call("repair")
	car.set("speed", speed)
	if world.get("current_car") == null:
		player.global_position = at + Vector3(2.6, 0.0, 0.0)
		world.call("_toggle_car")

func _exit_car() -> void:
	car.set("speed", 0.0)
	car.velocity = Vector3.ZERO
	if world.get("current_car") == car:
		world.call("_toggle_car")

func _check_bus_sweep(bounds: AABB) -> void:
	# The half diagonal contains the complete 2.7 by 8.3 m coach for
	# every heading, including while it turns around a loop corner.
	var radius := Vector2(1.35,4.15).length()
	var obstacle := Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)
	for bus in world.get_node("SurfaceTraffic").get("buses"):
		var route: Array = bus.get("route")
		_expect(route.size()>=4,"Missing live coach route")
		for i in route.size():
			var a: Vector3 = route[i]
			var b: Vector3 = route[(i+1)%route.size()]
			var lo := Vector2(minf(a.x,b.x),minf(a.z,b.z))
			var hi := Vector2(maxf(a.x,b.x),maxf(a.z,b.z))
			var gap := (lo-obstacle.end).max(obstacle.position-hi).max(Vector2.ZERO)
			_expect(gap.length()>radius, "Coach sweep meets M-Line structure "+str(bus.name))

func _check_rail_clearance() -> void:
	for x in range(-203,204,58):
		for prefix in ["MLinePier_", "PierFooting_", "PierGirder_"]:
			var support := rail.get_node_or_null(prefix+str(x)) as StaticBody3D
			_expect(support != null, "Missing structural member "+prefix+str(x))
			if support == null:
				continue
			var shape := support.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D
			var skin := support.find_children("*","MeshInstance3D",false,false)[0] as MeshInstance3D
			var size := (shape.shape as BoxShape3D).size
			var bounds := shape.global_transform * AABB(-size*.5,size)
			if bounds.position.y <= 5:
				_check_bus_sweep(bounds)
			_expect(bounds.is_equal_approx(skin.global_transform * skin.get_aabb()),"Pier render and collider must match")
			_expect(bounds.position.y > 5 or (bounds.position.z > Rail.TRACK_Z+7 and absf(bounds.get_center().x-x)<.01),
				"Pier inside a traffic lane or intersection")
	for i in Rail.STATIONS.size():
		var entry: Vector3 = rail.call("station_entrance",i)
		var lift := rail.get_node("MLineStation_%02d/AccessibleLift"%i) as Node3D
		_expect(entry.x-Rail.STATIONS[i]>7 and entry.z-Rail.TRACK_Z>7,"Boarding point inside intersection")
		for collider: CollisionShape3D in lift.find_children("*","CollisionShape3D",true,false):
			if collider.disabled or not collider.shape is BoxShape3D:
				continue
			var size := (collider.shape as BoxShape3D).size
			var bounds := collider.global_transform * AABB(-size*.5,size)
			if bounds.position.y>5 or bounds.end.y<=.24:
				continue # Above the vehicle envelope or a flush curb ramp.
			_check_bus_sweep(bounds)
			_expect(bounds.position.z>Rail.TRACK_Z+7 and bounds.position.x>Rail.STATIONS[i]+7,
				"Station entrance impedes a through lane at "+str(i))

func _check_west_docks_drive() -> void:
	var clock: Node = world.get("day_night")
	var initial: float = clock.get("hour")
	for hour in [12.0,22.0]:
		clock.call("set_hour",hour)
		_set_driving(Vector3(-221,.65,Rail.TRACK_Z+5.25),-PI*.5,30.0)
		world.set("yaw",-PI*.5)
		world.set("pitch",.20)
		world.call("_snap_camera")
		await _wait_ticks(2)
		var recorder: RefCounted = world.get("frame_time_recorder")
		var stream: Dictionary = city.call("get_streaming_stats")
		if not capture_dir.is_empty():
			recorder.call("begin_capture",int(stream.loads),int(stream.stage_steps),int(stream.total_build_usec))
		Input.action_press("drive_accelerate")
		await _wait_ticks(68)
		Input.action_release("drive_accelerate")
		var key := "west-docks-"+str(int(hour))
		measurements[key] = [car.global_position.x,car.get("condition")]
		_expect(world.get("current_car")==car and car.global_position.x > -191 and car.get("condition")==100.0,
			"West Docks through lane must clear the pier without contact")
		if not capture_dir.is_empty():
			recorder.call("end_capture")
			_expect(not str(recorder.call("export_csv",capture_dir.path_join(key+".csv"))).is_empty(),"Native F8 trace")
			await _capture(key)
	clock.call("set_hour",initial)

func _check_rail_corridor() -> void:
	_set_driving(Vector3(175, 0.65, Rail.TRACK_Z + 5.25), -PI * 0.5, 30.0)
	Input.action_press("drive_accelerate")
	var peak := 0
	for i in range(69):
		await physics_frame
		peak = maxi(peak, int(car.call("speed_kph")))
	Input.action_release("drive_accelerate")
	measurements["rail_road"] = {"peak_kph": peak, "end_x": car.global_position.x, "condition": car.get("condition")}
	_expect(world.get("current_car") == car and peak >= 125 and car.global_position.x > 211.0
		and float(car.get("condition")) == 100.0, "The car must clear the former pier line at speed")
	var pier := _ray(Vector3(203.0, 1.0, Rail.TRACK_Z + 7.4), Vector3(203.0, 1.0, Rail.TRACK_Z + 13.0))
	_expect(pier != null and pier.name == &"MLinePier_203", "The re-set curb pier must be a permanent solid")
	var signals := world.get_node("TrafficSignals")
	var mast := signals.get_node_or_null("SignalMast_4_-1_-1") as StaticBody3D
	if mast == null:
		_expect(false, "Missing East Gardens signal mast")
	else:
		var ns := mast.get_node("NS") as Node3D
		var ew := mast.get_node("EW") as Node3D
		_expect(ns.global_basis.z.dot(Vector3.BACK) > 0.99 and ew.global_basis.z.dot(Vector3.RIGHT) > 0.99,
			"East Gardens heads must face the correct orthogonal approaches")
		var base := mast.global_position
		_expect(_ray(base + Vector3(-0.8, 1.0, 0), base + Vector3(0.8, 1.0, 0)) == mast,
			"The signal mast should meet the ground with a real solid post")

func _check_horizon_camera() -> void:
	_set_driving(Vector3(203.0, 0.65, 38.0), 0.0, 0.0)
	world.set("yaw", 0.0)
	world.set("pitch", 0.88)
	await _wait_ticks(5)
	world.call("_snap_camera")
	var camera: Camera3D = world.get("camera")
	var garden := city.find_child("HorizonCommonsGarden",true,false) as Node3D
	_expect(garden != null,"Horizon Commons garden must exist at its real streamed address")
	if garden != null:
		_expect(garden.find_children("RaisedBed_*","Node3D",false,false).size()==4 and garden.find_children("GardenBench_*","Node3D",false,false).size()==4 and garden.find_children("GardenWayfinding_*","Node3D",false,false).size()==2,"Four physical beds, four benches and two mounted signs")
		for child in garden.get_children():
			if str(child.name).begins_with("RaisedBed_"):
				var at:Vector3=child.global_position
				var wall:Node3D=_ray(at+Vector3(0,.4,-2),at+Vector3(0,.4,0))
				_expect(wall!=null and garden.is_ancestor_of(wall),"Raised planter wall must stop physical contact")
		_expect(_ray(garden.global_position+Vector3(0,1,-14),garden.global_position+Vector3(0,1,5))==null,"Central garden path remains clear")
	var roof := _ray(Vector3(203, 3.0, 42), Vector3(203, 6.0, 42))
	_expect(roof is StaticBody3D, "The Horizon Commons roof must have its visible collision")
	var focus := Vector3(214.12, 2.60, 38.0)
	var goal := Vector3(214.12, 8.0, 47.5)
	var swept: Vector3 = world.call("_camera_clearance", focus, goal)
	measurements["canopy"] = {"vehicle_camera_y": camera.global_position.y, "edge_sweep_y": swept.y}
	_expect(_ray(focus, goal) == null and swept.y < 5.0 and camera.global_position.y < 5.0,
		"The actual chase camera and an off-edge sweep must stay below the visible canopy")
	await _capture("horizon-chase-camera")
	_check_canopy_orbit(camera)
	_exit_car()
	player.global_position = Vector3(200.0, 1.12, 46.0)
	world.set("yaw", 0.0)
	player.set("camera_yaw", 0.0)
	Input.action_press("move_forward")
	await _wait_ticks(95)
	Input.action_release("move_forward")
	_expect(player.global_position.z < 36.0 and player.global_position.y > 0.7,
		"The pavilion must stay walkable beneath the new roof collision")
	if is_instance_valid(garden):
		var ledger:RefCounted=world.get("progression")
		var before_cash:int=ledger.get("balance")
		var before_cred:int=ledger.call("street_cred")
		_expect(garden.find_children("GardenTrailPanel_*","Node3D",false,false).size()==4,"Four authored interpretive panels")
		player.global_position=garden.global_position+Vector3(0,1.12,0)
		_expect(not bool(world.call("_garden_trail_interact")),"No trail interaction from across the park")
		for i in range(4):
			var stop:Vector3=garden.STOPS[i]["point"]
			player.global_position=garden.global_position+Vector3(stop.x,1.12,stop.z)
			_expect(int(city.call("horizon_trail_stop",player.global_position))==i,"Physical trail stop is reachable on foot")
			_expect(bool(world.call("_garden_trail_interact")),"Read trail panel")
			_expect(bool(world.call("_garden_trail_interact")),"Repeated reading is safe")
			if i<3:
				_expect(int(ledger.get("balance"))==before_cash,"No payout before all four unique stops")
		_expect(int(ledger.get("balance"))==before_cash+25 and int(ledger.call("street_cred"))==before_cred+10 and ledger.call("has_receipt","civic:horizon_garden_trail"),"Trail reward and cred settle exactly once")
		var snapshot:Dictionary=ledger.call("snapshot")
		var restored:=preload("res://scripts/progression_ledger.gd").new()
		_expect(restored.restore(ledger.get("balance"),snapshot) and restored.has_receipt("civic:horizon_garden_trail"),"Trail completion survives save/load")

func _check_canopy_orbit(camera: Camera3D) -> void:
	# Keep the actor stationary. A continuous 90 degree/s turn grazes a corner
	# where a camera cut can be clear at both ends but skip almost nine metres.
	var focus: Vector3 = world.call("_camera_focus")
	world.set("pitch", .66)
	world.call("_snap_camera")
	var sphere := SphereShape3D.new()
	sphere.radius = .22
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = sphere
	probe.collision_mask = 1
	probe.exclude = [car.get_rid(), player.get_rid()]
	var space := world.get_world_3d().direct_space_state
	var peak_in := 0.0
	var shortest := INF
	var longest := 0.0
	var peak_step := 0.0
	for i in range(1, 241):
		var previous := camera.global_position
		world.set("yaw", TAU * i / 240.0)
		world.call("_update_camera", 1.0 / 60.0, false)
		var current := camera.global_position
		var arm := current.distance_to(focus)
		shortest = minf(shortest, arm)
		longest = maxf(longest, arm)
		peak_in = maxf(peak_in, previous.distance_to(focus) - arm)
		peak_step = maxf(peak_step, previous.distance_to(current))
		probe.transform = Transform3D(Basis.IDENTITY, current)
		if not space.intersect_shape(probe, 1).is_empty():
			_expect(false, "Horizon Commons orbit contact at step %d, camera %s" % [i, current])
			break
	measurements["orbit"] = {"peak_in": peak_in, "peak_step": peak_step, "min": shortest, "max": longest}
	_expect(peak_in < .51 and peak_step < 1.2 and shortest < 5.0 and longest > 11.0,
		"The canopy must retract and release the camera smoothly: %s" % measurements["orbit"])
	world.set("yaw", 0.0)
	world.set("pitch", .88)
	world.call("_snap_camera")

func _check_market() -> void:
	_set_driving(Vector3(-35.0, 0.65, -228.0), PI, 9.0)
	# Explicit destination entry must prime the same collision as normal streaming.
	await _wait_ticks(2)
	var carton := _ray(Vector3(-35, 0.42, -216), Vector3(-35, 0.42, -213))
	_expect(carton != null and carton.has_method("knock_loose"), "The North Quay delivery carton must match its source bounds")
	Input.action_press("drive_accelerate")
	var retained_speed := 0.0
	for i in range(92):
		await physics_frame
		if is_instance_valid(carton) and carton.has_node("CartonDebris") and retained_speed == 0.0:
			retained_speed = absf(float(car.get("speed")))
			_expect(float(car.get("condition")) == 100.0, "A cardboard impact must not inflict structural vehicle damage")
	Input.action_release("drive_accelerate")
	var counter := _ray(Vector3(-32, 3.5, -209.0), Vector3(-32, 0.5, -209.0))
	_expect(counter is StaticBody3D, "The actual North Quay counter must be solid")
	var counters := city.find_children("MarketCounter_*","StaticBody3D",true,false)
	var spills := 0
	var pieces := 0
	for fixture in counters:
		if fixture.get("spilled"):
			spills += 1
		pieces += fixture.find_children("MarketStockDebris_*","RigidBody3D",true,false).size()
	_expect(counters.size()==8 and spills>=1 and pieces==spills*3 and pieces<=24,
		"Real hard vehicle contact must scatter bounded merchandise while preserving solid counters")
	if counter!=null and counter.has_method("receive_fixture_impact") and not counter.get("spilled"):
		counter.call("receive_fixture_impact",2.0,Vector3.FORWARD,counter.global_position)
		_expect(not counter.get("spilled"),"Low-speed counter bump must leave stock intact")
		counter.call("receive_fixture_impact",NAN,Vector3.FORWARD,counter.global_position)
		_expect(not counter.get("spilled"),"Nonfinite impact cannot trigger debris")

	measurements["north_quay_impacts"] = {"after_carton_mps": retained_speed, "final_z": car.global_position.z,
		"condition": car.get("condition"), "final_kph": car.call("speed_kph")}
	_expect(retained_speed > 7.0 and float(car.get("condition")) < 100.0 and int(car.call("speed_kph")) < 4
		and car.global_position.z < -210.0, "Loose carton and structural counter must impart distinct momentum changes")
	world.set("yaw", PI)
	world.set("pitch", 0.44)
	world.call("_snap_camera")
	await _capture("north-quay-after-impact")
	_exit_car()

func _check_station() -> void:
	var lift := rail.get_node_or_null("MLineStation_04/AccessibleLift")
	if lift == null:
		_expect(false, "East Gardens lift is missing")
		return
	var lower: Vector3 = lift.call("landing_position", false)
	var upper: Vector3 = lift.call("landing_position", true)
	player.global_position = Vector3(lower.x, 0.90, lower.z - 3.54)
	player.velocity = Vector3.ZERO
	city.call("set_focus", lower)
	world.set("yaw", PI)
	player.set("camera_yaw", PI)
	Input.action_press("move_forward")
	await _wait_ticks(36)
	Input.action_release("move_forward")
	await _wait_ticks(3)
	_expect(player.is_on_floor() and player.global_position.distance_to(lower) < 1.2
		and player.global_position.y > 1.02, "Walk from the curb up the accessible East Gardens approach")
	var door_test := lower + Vector3.RIGHT * 0.2
	_expect(_ray(door_test, door_test + Vector3.BACK * 1.4) is StaticBody3D,
		"The East Gardens door must block walking into the lift shaft")
	world.call("_toggle_transit")
	var in_lift: Dictionary = world.call("_capture_snapshot")
	var saved_at: Array = in_lift.get("player_position", [])
	_expect(world.get("transit_kind") == "LIFT" and in_lift.get("transit_kind") == ""
		and saved_at.size() == 3 and absf(float(saved_at[1]) - upper.y) < 0.05,
		"Calling the lift should ride it and save a safe landing for v1")
	await _wait_ticks(205)
	_expect(world.get("current_transit") == null and player.global_position.distance_to(upper) < 0.16
		and player.is_on_floor(), "The lift must deliver the player to a solid upper landing")
	world.set("yaw", 0.0)
	player.set("camera_yaw", 0.0)
	Input.action_press("move_forward")
	await _wait_ticks(53)
	Input.action_release("move_forward")
	_expect(rail.call("on_platform", player.global_position, 4),
		"Walk continuously from the actual East Gardens lift to the boardable platform")
	rail.call("restore", {"x": 232.0, "current_station": 4, "next_station": 3, "direction": -1, "dwell": 7.0})
	_expect(not rail.call("boardable_from", player.global_position), "Platform boarding must be aligned with real train doors")
	Input.action_press("move_left")
	await _wait_ticks(56)
	Input.action_release("move_left")
	_expect(rail.call("boardable_from", player.global_position), "Walk to the marked door of the stopped train")
	await _capture("east-gardens-platform")
	world.call("_toggle_transit")
	var aboard: Dictionary = world.call("_capture_snapshot")
	_expect(world.get("transit_kind") == "TRAIN" and aboard.get("rail_platform_rider") == true,
		"Board the dwell train from the walked-to platform and preserve the alight type")
	var session := root.get_node("GameSession")
	var save := "user://morrow-bay-physical-coherence-%d.json" % OS.get_process_id()
	var wrote: bool = session.call("save_snapshot_to", aboard, save)
	if wrote:
		var decoded: Dictionary = session.call("read_snapshot_from", save)
		_expect(decoded.get("version") == 2 and decoded.get("rail_platform_rider") == true and
			decoded.get("layout_id") == "morrow-bay" and not decoded.has("seed"), "The platform state should round-trip in the canonical save")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	else:
		_expect(false, "Could not write the isolated platform-rider save test")
	rail.call("restore", {"x": 120.0, "current_station": 4, "next_station": 3, "direction": -1, "speed": 6.0})
	world.call("_toggle_transit")
	_expect(world.get("transit_kind") == "TRAIN", "Do not alight while the train is moving")
	await _wait_ticks(120)
	world.call("_toggle_transit")
	await _wait_ticks(4)
	_expect(world.get("current_transit") == null and rail.call("on_platform", player.global_position, 3)
		and player.is_on_floor(), "Alight on the actual Helix platform once the train stops")
	measurements["rail_visit"] = {"east_gardens_landing_y": upper.y, "exit": str(player.global_position)}
	var destination_lift := rail.get_node("MLineStation_03/AccessibleLift")
	player.global_position = destination_lift.call("landing_position", true)
	world.call("_toggle_transit")
	await _wait_ticks(410)
	var street: Vector3 = destination_lift.call("landing_position", false)
	measurements["rail_visit"]["helix_street"] = str(player.global_position)
	_expect(player.global_position.distance_to(street) < 0.2 and world.get("current_transit") == null,
		"An upstairs call must dispatch the empty lift and return the rider to the street")
	_expect(not is_instance_valid(carton_at_market()), "Streamed market debris should disappear away from the market")

func carton_at_market() -> Node:
	return city.find_child("CartonDebris", true, false)

func _check_envelope() -> void:
	player.global_position = Vector3(-193.5, 1.12, -48.0)
	player.velocity = Vector3.ZERO
	city.call("set_focus", player.global_position)
	await _wait_ticks(4)
	var facade := city.find_child("WestDocksServiceFrontage", true, false)
	_expect(facade != null, "The actual Pier Storage warehouse must stream in")
	if facade == null:
		return
	var roof := facade.get_node("MeasuredArchitecture_ROOF") as MeshInstance3D
	var brick := facade.get_node("MeasuredArchitecture_BRICK") as MeshInstance3D
	var normals: PackedVector3Array = roof.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var walls: PackedVector3Array = brick.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	measurements["warehouse_normals"] = [str(normals[0]), str(walls[0])]
	_expect(normals[0].dot(Vector3.UP) > 0.999 and walls[0].dot(Vector3.FORWARD) > 0.999,
		"Pier Storage's roof and front must be outward-facing")
	var cladding := facade.get_node("MeasuredArchitecture_METAL") as MeshInstance3D
	var sides: PackedVector3Array = cladding.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var vertices: PackedVector3Array = cladding.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for normal in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK]:
		var extent := float(facade.get("building_depth" if normal == Vector3.BACK else "building_width"))*.5
		var found := false
		for index in vertices.size():
			if vertices[index].y<.1 and absf(vertices[index].dot(normal)-extent)<.001 and sides[index].dot(normal)>.999:
				found = true
				break
		_expect(found,"Warehouse wall must face outside "+str(normal))
	var sign := facade.get_node("DockNineServiceIdentity") as Label3D
	var distance := -sign.position.z - float(facade.get("building_depth"))*.5
	_expect(not sign.double_sided and sign.basis.z.dot(Vector3.FORWARD)>.999 and distance>0 and distance<.01,
		"Service lettering must meet the exterior brick plane")
	var dumpster := facade.get_parent().get_node_or_null("StreetPropCollision/AlleyDumpster") as StaticBody3D
	if dumpster == null:
		_expect(false, "Missing the West Docks alley dumpster")
		return
	var center := dumpster.global_position + Vector3.UP * 0.50
	_expect(_ray(center - Vector3.BACK * 2.0, center + Vector3.BACK * 2.0) == dumpster,
		"The West Docks alley dumpster must be solid")
	var passage := center + Vector3.RIGHT * 1.95
	_expect(_ray(passage - Vector3.BACK * 2.0, passage + Vector3.BACK * 2.0) == null,
		"The solid dumpster must leave a clear passage next to the building")
