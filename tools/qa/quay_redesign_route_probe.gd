extends SceneTree
## Isolated graph/swept path comparison of 12 m vs 19 m tie-ins.
const Graph = preload("res://scripts/morrow_street_graph.gd")
const EDGE = "0,-4:0,-3"
const LEGACY_Y = -0.080

func _initialize() -> void:
	call_deferred("_run")

func _x(z: float, south: float, north: float, inherited: float, candidate: float) -> float:
	if z > south:
		return lerpf(inherited,candidate,smoothstep(-174.0,south,z))
	if z < north:
		return lerpf(inherited,candidate,smoothstep(-232.0,north,z))
	return candidate

func _test(space: PhysicsDirectSpaceState3D, south: float, north: float) -> Dictionary:
	var out: Dictionary = {}
	for side: float in [-1.0,1.0]:
		var entrance := side*3.25
		var core := -5.0+side*1.625
		# Exact analytical center/individual lane min radius for cubic easing.
		var radius := pow(minf(-174.0-south,north+232.0),2.0)/(6.0*absf(core-entrance))
		var hits: Array[Dictionary] = []
		var out_of_ground := 0
		for i in range(116):
			var z := -174.0-float(i)/2.0
			var start := Vector3(_x(z,south,north,entrance,core),1.575, z)
			var target := Vector3(_x(z-.5,south,north,entrance,core),1.575,z-.5)
			var box := BoxShape3D.new()
			box.size = Vector3(2.5,3.15,10.5)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.transform = Transform3D(Basis(Vector3.UP,atan2((target-start).x,-.5)),start)
			q.collision_mask = 1
			q.motion = target-start
			var blocked := false
			for hit: Dictionary in space.intersect_shape(q,32):
				var body := hit.get("collider") as CollisionObject3D
				if body != null:
					# cast_motion does not report a shape already intersecting.
					# Preserve both static and dynamic overlaps as safety hits.
					hits.append({"x":start.x,"z":z,"collider":str(body.get_path()),
						"category":"static" if body is StaticBody3D else "dynamic"})
					blocked = true
			var fractions := space.cast_motion(q)
			if not blocked and float(fractions[0]) < 0.9999:
				var observed: Array[Dictionary] = []
				for along: float in [float(fractions[0]),float(fractions[1]),float(fractions[1])+.03,1.0,1.03]:
					q.transform.origin = start.lerp(target,along)
					q.motion = Vector3.ZERO
					q.margin = 0.01
					for hit: Dictionary in space.intersect_shape(q,64):
						var body := hit.get("collider") as CollisionObject3D
						if body != null:
							var item := {"path":str(body.get_path()),"type":body.get_class(),"coord":str(body.global_position),"shape_idx":hit["shape"]}
							if not observed.has(item):
								observed.append(item)
					var info := space.get_rest_info(q)
					if not info.is_empty():
						var found := instance_from_id(int(info.get("collider_id",0))) as CollisionObject3D
						if found != null:
							var item := {"rest":str(found.get_path()),"type":found.get_class(),"point":str(info["point"])}
							if not observed.has(item):
								observed.append(item)
				hits.append({"x":start.x,"z":z,"collider":"continuous cast","safe":fractions[0],"unsafe":fractions[1],"observed":observed})
			var ray := PhysicsRayQueryParameters3D.create(Vector3(start.x,.08,z),Vector3(start.x,-.23,z),1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y-LEGACY_Y) > 0.012:
				out_of_ground += 1
		out["west" if side < 0 else "east"] = {"min_radius_m":snappedf(radius,.001),"hits":hits,"ground_misses":out_of_ground}
	return out

func _walkways(space: PhysicsDirectSpaceState3D, south: float, north: float, detour: bool = false) -> Dictionary:
	var results: Dictionary = {}
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4,2.10,0.50)
	for side: float in [-1.0,1.0]:
		var points: Array[Dictionary] = []
		var names: Dictionary = {}
		var grade_misses := 0
		var max_delta_x := 0.0
		var legacy := side*8.2
		var candidate := -14.4 if side < 0 else 8.2
		for i in range(117):
			var z := -174.0-float(i)*.5
			var x := _x(z,south,north,legacy,candidate)
			var shift := 0.0
			if detour:
				for station: float in [-183.5] if side < 0 else [-190.5,-222.5]:
					shift += side*(2.6 if side < 0 else 3.4)*(1.0-smoothstep(.75,3.0,absf(z-station)))
				x += shift
			max_delta_x = maxf(max_delta_x,absf(shift))
			for e: float in [-1.2,0.0,1.2]:
				var ray := PhysicsRayQueryParameters3D.create(Vector3(x+e,0.45,z),Vector3(x+e,-0.3,z),1)
				if space.intersect_ray(ray).is_empty():
					grade_misses += 1
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.collision_mask = 1
			q.transform.origin = Vector3(x,1.185,z)
			var here: Array[String] = []
			for hit: Dictionary in space.intersect_shape(q,32):
				if hit.get("collider") is StaticBody3D:
					var name := str(hit["collider"].get_path())
					if not here.has(name):
						here.append(name)
					names[name] = true
			if not here.is_empty():
				points.append({"z":z,"x":x,"hits":here})
		results["west" if side < 0 else "east"] = {"samples_hit":points.size(),"colliders":names.keys(),"hits":points,
			"ground_misses":grade_misses,"max_detour_m":max_delta_x}
	return results

func _branch_route(space: PhysicsDirectSpaceState3D, graph_line: PackedVector2Array, market: Node3D) -> Dictionary:
	var centerline := PackedVector2Array()
	var west_lane := PackedVector2Array()
	var east_lane := PackedVector2Array()
	var floor_failures := 0
	var meters := 0.0
	# North to south matches the existing stable edge's orientation.
	for i in range(117):
		var z := graph_line[0].y+float(i)*.5
		var core_x := _x(z,-198.0,-208.0,0.0,-5.0)
		var point := Vector2(core_x,z)
		if not centerline.is_empty():
			meters += centerline[-1].distance_to(point)
		centerline.append(point)
		west_lane.append(Vector2(_x(z,-198.0,-208.0,-3.25,-6.625),z))
		east_lane.append(Vector2(_x(z,-198.0,-208.0,3.25,-3.375),z))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(core_x,.08,z),Vector3(core_x,-.23,z),1))
		if hit.is_empty() or absf(hit.position.y-LEGACY_Y) > .012:
			floor_failures += 1
	if centerline[0] != graph_line[0] or centerline[-1] != graph_line[-1] or floor_failures > 0:
		return {}
	# Market is not a graph vertex: record the connection between the existing
	# center aisle, real stock witness and the nearest station on the new edge.
	var counter := market.get_node_or_null("MarketCounter_-9_-6") as Node3D
	if counter == null:
		return {}
	# Counter -9,-6 is offset by (-9,-6) from the actual center aisle.
	var market_aisle := Vector2(counter.global_position.x+9.0,counter.global_position.z+6.0)
	var near := Vector2.INF
	var best := INF
	for position: Vector2 in centerline:
		if position.distance_squared_to(market_aisle) < best:
			near = position
			best = position.distance_squared_to(market_aisle)
	return {"layout":"morrow-bay-quay24-qa-v1","edge_id":EDGE,"operational":false,
		"length_m":snappedf(meters,.001),"points":[centerline[0],near,centerline[-1]],"sample_count":centerline.size(),
		"legacy_m":graph_line[0].distance_to(graph_line[-1]),"market_aisle":market_aisle,
		"market_counter_world":counter.global_position,"west_track_points":west_lane.size(),"east_track_points":east_lane.size(),
		"held_for":["live traffic convergence","curb grades and continuous pedestrian route","actual steering and controlled crossing"]}

func _live_admission(space: PhysicsDirectSpaceState3D, signals: Node, section: Dictionary) -> Dictionary:
	var zone := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(16.0,3.55,20.0)
	zone.shape = shape
	zone.collision_mask = 1
	zone.transform.origin = Vector3(0.0,1.70,float(section["z"]))
	var occupied: Array[String] = []
	for witness: Dictionary in space.intersect_shape(zone,96):
		var body := witness.get("collider") as CollisionObject3D
		if body != null and not body is StaticBody3D:
			var id := str(body.get_path())
			if not occupied.has(id):
				occupied.append(id)
	occupied.sort()
	var phase := str(signals.call("phase_at",0,int(section["junction"]),"NS"))
	return {"phase":phase,"occupied":occupied,"eligible":phase == "GREEN" and occupied.is_empty()}

func _test_original_control_admission(world: Node3D, space: PhysicsDirectSpaceState3D) -> Dictionary:
	var signals := world.get_node_or_null("TrafficSignals")
	if signals == null:
		return {}
	var ends := {
		"north":{"junction":-4,"z":-225.5,"expected":"AmbientCar_perimeter_1"},
		"south":{"junction":-3,"z":-177.0,"expected":"AmbientCar_outer_1"},
	}
	var witnesses: Dictionary = {}
	for key: String in ends:
		var first := _live_admission(space,signals,ends[key])
		var expected_actor: String = ends[key]["expected"]
		var seen_at_start := false
		for id: String in first["occupied"]:
			seen_at_start = seen_at_start or id.ends_with("/"+expected_actor)
		witnesses[key] = {"initial":first,"expected_actor":expected_actor,"retained_actor_at_start":seen_at_start,
			"released_after_frames":-1,"clear_streak":0,"red_or_yellow_frames":0,"occupied_frames":0}
	for i in range(1800):
		var done := true
		for key: String in ends:
			var w: Dictionary = witnesses[key]
			if int(w["released_after_frames"]) >= 0:
				continue
			var now := _live_admission(space,signals,ends[key])
			var free: bool = bool(now["eligible"])
			w["clear_streak"] = int(w["clear_streak"])+1 if free else 0
			if now["phase"] != "GREEN":
				w["red_or_yellow_frames"] += 1
			if not now["occupied"].is_empty():
				w["occupied_frames"] += 1
			if int(w["clear_streak"]) >= 30:
				w["released_after_frames"] = i
				w["release"] = now
			else:
				done = false
		if done:
			break
		await physics_frame
	for key: String in ends:
		var w: Dictionary = witnesses[key]
		var actor := world.get_node_or_null("SurfaceTraffic/"+str(w["expected_actor"]))
		w["actor_still_exists"] = actor != null
	return witnesses

func _run() -> void:
	if DisplayServer.get_name()!="headless" or not OS.get_user_data_dir().contains("quay-placement-audit"):
		quit(1)
		return
	var base := Graph.segment(EDGE)
	if base.size()!=2 or base[0]!=Vector2(0,-232) or base[1]!=Vector2(0,-174):
		push_error("Legacy edge or anchors changed")
		quit(1)
		return
	var base_scene := load("res://scenes/main.tscn") as PackedScene
	var world := base_scene.instantiate() as Node3D
	root.add_child(world)
	world.set_process(false)
	world.set_physics_process(false)
	var city := world.get_node("CityDetails")
	city.set_process(false)
	for z in [-4,-3]:
		for x in [-2,-1,0]:
			city.call("_load_block",Vector2i(x,z))
	await physics_frame
	await physics_frame
	var space := world.get_world_3d().direct_space_state
	var market := (city.get("_loaded") as Dictionary).get(Vector2i(-1,-4)) as Node3D
	if market == null:
		push_error("Real North Quay market failed to load.")
		quit(1)
		return
	var route := _branch_route(space,base,market)
	if route.is_empty():
		push_error("Alternate route missing inherited endpoints, ground or live market witness.")
		quit(1)
		return
	print("QUAY_R1_QA_ROUTE " + JSON.stringify(route))
	print("QUAY_R1_REDESIGN " + JSON.stringify({
		"preserve_legacy_id":EDGE,
		"core_19m_ties":_test(space,-193,-213),
		"core_22m_ties":_test(space,-196,-210),
		"core_24m_ties":_test(space,-198,-208),
		"walk_24m_ties":_walkways(space,-198,-208),
		"walk_24m_detour":_walkways(space,-198,-208,true)}))
	var admission := await _test_original_control_admission(world,space)
	print("QUAY_R1_ADMISSION " + JSON.stringify(admission))
	if admission.size() != 2:
		push_error("Missing original intersection signals")
		quit(1)
		return
	for key: String in admission:
		var gate: Dictionary = admission[key]
		if not gate["retained_actor_at_start"] or gate["initial"]["eligible"] or not gate["actor_still_exists"] or int(gate["released_after_frames"]) < 0:
			push_error("Admission did not witness a held original actor and later clear authorized phase at " + key)
			quit(1)
			return
	print("QUAY_R1_ADMISSION_OK scope=qa_release_witness_only retained_actors=2 observed_junctions=2")
	quit()
