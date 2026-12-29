extends Node3D
## A small, bounded, lane-following fleet; no free-roaming physics pathfinding.
## Road geometry and bus stops are fixed; traffic coloration/spacing is seeded.
const TrafficVehicle = preload("res://scripts/traffic_vehicle.gd")
const AmbientPool = preload("res://scripts/ambient_traffic_pool.gd")
const CELL = 58.0
const ClosureEligibility = preload("res://scripts/closure_eligibility.gd")
var signals: Node
var fleet: Array[CharacterBody3D] = []
var buses: Array[CharacterBody3D] = []
var _rng := RandomNumberGenerator.new()
var _stops: Array[Vector3] = []
var _ambient_pool: AmbientPool
var _headway_frame := -1
var _headway_fleet: Array[CharacterBody3D] = []
var _headway_positions := PackedVector3Array()

func initialize(world_seed: int, controller: Node, pooled := false) -> void:
	signals = controller
	_rng.seed = int(world_seed) ^ 928377
	var perimeter := loop_route(-232.0, 232.0, -232.0, 232.0, 1.0)
	var outer := loop_route(-174.0, 174.0, -174.0, 174.0, 1.0)
	var inner := loop_route(-116.0, 116.0, -116.0, 116.0, 1.0)
	var core := loop_route(-58.0, 58.0, -58.0, 58.0, 1.0)
	var routes: Array[Dictionary] = [
		{"id":"perimeter", "path":perimeter, "count":8},
		{"id":"outer", "path":outer, "count":7},
		{"id":"inner", "path":inner, "count":6},
		{"id":"core", "path":core, "count":4},
	]
	if pooled:
		_ambient_pool = AmbientPool.new()
		_ambient_pool.name = "AmbientTrafficPool"
		add_child(_ambient_pool)
		_ambient_pool.configure(self, signals, world_seed, routes)
	else:
		for spec in routes:
			_spawn_loop(spec["id"], spec["path"], spec["count"])
	_stops = [
		Vector3(-41.0, 1.75, -112.75), Vector3(75.0, 1.75, -112.75),
		Vector3(112.75, 1.75, -41.0), Vector3(112.75, 1.75, 75.0),
		Vector3(41.0, 1.75, 112.75), Vector3(-75.0, 1.75, 112.75),
		Vector3(-112.75, 1.75, 41.0), Vector3(-112.75, 1.75, -75.0),
		# Outer connector, stopping after controlled junctions and near edge services.
		Vector3(-157.0, 1.75, -170.75), Vector3(75.0, 1.75, -170.75),
		Vector3(170.75, 1.75, -157.0), Vector3(170.75, 1.75, 75.0),
		Vector3(157.0, 1.75, 170.75), Vector3(-75.0, 1.75, 170.75),
		Vector3(-170.75, 1.75, 157.0), Vector3(-170.75, 1.75, -75.0)
	]
	var center_route := loop_route(-116.0, 116.0, -116.0, 116.0, 1.75)
	var connector_route := loop_route(-174.0, 174.0, -174.0, 174.0, 1.75)
	for bus_index in range(4):
		var bus := TrafficVehicle.new()
		bus.name = "CityBus_%d" % bus_index
		add_child(bus)
		var outside := bus_index >= 2
		var start_index := 0 if bus_index % 2 == 0 else 4
		var stop_offset := 8 if outside else 0
		var initial: Vector3 = _stops[stop_offset + start_index]
		bus.setup(connector_route if outside else center_route, 1 if bus_index % 2 == 0 else 3,
			initial, true, "bus-%d" % bus_index,
			Color("d6a276") if outside else Color("5aaebd"), signals, self)
		bus.stop_points = _stops.slice(8, 16) if outside else _stops.slice(0, 8)
		bus.dwell_remaining = 7.0
		bus.last_served = start_index
		fleet.append(bus)
		buses.append(bus)
	_build_bus_stops()

func tick_pooled(delta: float, at: Vector3, speed: float, camera: Camera3D, city: Node3D,
		indoors: bool, other_actors: Array[CharacterBody3D], road_rules: RefCounted) -> void:
	if _ambient_pool == null:
		return
	var occupied: Array[Vector3] = [at]
	for vehicle in buses + other_actors:
		if is_instance_valid(vehicle) and vehicle.global_position.distance_squared_to(at) < 200.0 * 200.0:
			occupied.append(vehicle.global_position)
	# A bus may already have queried headway in this physics step. Even
	# an equal-sized swap invalidates the cached slot positions.
	if _ambient_pool.tick(delta, at, speed, camera, city, indoors, occupied, road_rules):
		_headway_frame = -1

func pooled_speed_cap(at: Vector3, heading: Vector3, cap: float) -> float:
	return _ambient_pool.safe_speed_cap(at, heading, cap) if _ambient_pool != null else cap

func loop_route(left: float, right: float, north: float, south: float, level: float) -> Array[Vector3]:
	# Right-side driving along a clockwise rectangular circulation route.
	return [
		Vector3(left + 3.25, level, north + 3.25),
		Vector3(right - 3.25, level, north + 3.25),
		Vector3(right - 3.25, level, south - 3.25),
		Vector3(left + 3.25, level, south - 3.25)
	]

func _spawn_loop(route_id: String, path: Array[Vector3], count: int) -> void:
	var palette := [Color("ce7777"), Color("5d8db4"), Color("9a7fbc"),
		Color("d7bd84"), Color("7cb79e"), Color("c6cdd3")]
	for i in range(count):
		var fraction := (float(i) + _rng.randf_range(-0.14, 0.14)) / float(count)
		var sample := sample_route(path, fposmod(fraction, 1.0))
		var car := TrafficVehicle.new()
		car.name = "AmbientCar_%s_%d" % [route_id, i]
		add_child(car)
		car.setup(path, int(sample["next_index"]), sample["position"], false,
			"%s-%02d" % [route_id, i], palette[_rng.randi_range(0, palette.size() - 1)], signals, self)
		car.cruise_speed = 9.4 + _rng.randf_range(0.0, 2.4)
		fleet.append(car)

func sample_route(path: Array[Vector3], fraction: float) -> Dictionary:
	var perimeter := 0.0
	for i in range(path.size()):
		perimeter += path[i].distance_to(path[(i + 1) % path.size()])
	var remaining := fposmod(fraction, 1.0) * perimeter
	for i in range(path.size()):
		var next := (i + 1) % path.size()
		var span := path[i].distance_to(path[next])
		if remaining <= span:
			return {"position": path[i].lerp(path[next], remaining / span), "next_index": next}
		remaining -= span
	return {"position": path[0], "next_index": 1}

func headway_speed_cap(candidate: CharacterBody3D, heading: Vector3, cap: float) -> float:
	# Approximate following distance using a longitudinal gap on the same lane.
	var origin := candidate.global_position
	var desired_gap := 10.0 if candidate.get("buses") else 7.0
	var tick := Engine.get_physics_frames()
	if _headway_frame != tick:
		_headway_frame = tick
		_headway_fleet.clear()
		_headway_positions.clear()
		for vehicle in fleet:
			if is_instance_valid(vehicle):
				_headway_fleet.append(vehicle)
				_headway_positions.append(vehicle.global_position)
	for index in range(_headway_positions.size()):
		var at := _headway_positions[index]
		# The two-metre margin exceeds a civilian's motion in one fixed tick.
		# Read the live body for the actual cap so iteration order is preserved.
		if absf(at.x - origin.x) > 26.0 or absf(at.z - origin.z) > 26.0:
			continue
		var other := _headway_fleet[index]
		if other == candidate or not is_instance_valid(other):
			continue
		at = other.global_position
		var dx := at.x - origin.x
		var dz := at.z - origin.z
		if absf(dx) > 26.0 or absf(dz) > 26.0:
			continue
		var forward_distance := dx * heading.x + dz * heading.z
		if forward_distance < 0.0 or forward_distance >= 23.0:
			continue
		if absf(dx * heading.z - dz * heading.x) < 2.7:
			cap = minf(cap, maxf(0.0, (forward_distance - desired_gap) * 1.25))
			if cap == 0.0:
				break
	return cap

func closure_eligibility(a: Vector2i, b: Vector2i, other_actors: Array[Vector3]) -> String:
	# Proposed restrictions only. Include actual live traffic and all bus
	# routes, plus player/other world actors supplied by the caller.
	var routes: Array = []
	var occupied := other_actors.duplicate()
	for bus in buses:
		if not is_instance_valid(bus):
			return "TRANSIT_UNKNOWN"
		routes.append(bus.get("route"))
	for car in fleet:
		if not is_instance_valid(car):
			return "OCCUPANCY_UNKNOWN"
		occupied.append(car.global_position)
	return ClosureEligibility.evaluate(a,b,routes,occupied)

func get_boardable_bus(at: Vector3) -> CharacterBody3D:
	var nearest: CharacterBody3D
	var min_distance := 10.0
	for bus in buses:
		if not bus.call("is_boardable") or absf(bus.global_position.y - at.y) > 1.75:
			continue
		var dist := Vector2(at.x - bus.global_position.x, at.z - bus.global_position.z).length()
		if dist < min_distance:
			min_distance = dist
			nearest = bus
	return nearest

func snapshot() -> Dictionary:
	var vehicles := []
	for car in fleet:
		vehicles.append(car.call("snapshot"))
	var state := {"vehicles": vehicles}
	if _ambient_pool != null:
		_ambient_pool.append_snapshot(state)
	return state

func restore(data: Dictionary) -> void:
	_headway_frame = -1
	if _ambient_pool != null:
		_ambient_pool.restore(data)
	var by_id := {}
	var vehicles: Variant = data.get("vehicles", [])
	if not vehicles is Array:
		return
	for entry in vehicles:
		if entry is Dictionary:
			by_id[str(entry.get("id", ""))] = entry
	for car in fleet:
		var identifier: String = car.get("vehicle_id")
		if by_id.has(identifier):
			car.call("apply_snapshot", by_id[identifier])

func bus_by_id(identifier: String) -> CharacterBody3D:
	for bus in buses:
		if str(bus.get("vehicle_id")) == identifier:
			return bus
	return null

func witness_candidates(target: Vector3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for car in fleet:
		if is_instance_valid(car) and car.global_position.distance_squared_to(target) <= 30.0 * 30.0:
			result.append({"eye": car.global_position + Vector3.UP * (1.05 if bool(car.get("buses")) else 0.65), "facing": -car.global_basis.z, "police": false, "rid": car.get_rid()})
	return result

func get_map_stops() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for stop in _stops:
		result.append(Vector2(stop.x, stop.z))
	return result

func get_counts() -> Dictionary:
	var counts := {"ambient_cars": fleet.size() - buses.size(), "buses": buses.size(),
		"stops": _stops.size(), "signals": 81}
	if _ambient_pool != null:
		counts.merge(_ambient_pool.stats())
	return counts

func _build_bus_stops() -> void:
	# Immutable resources shared by all sixteen stops. The instances retain
	# the meshes/materials; no global cache or additional lifetime owner.
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.17, 2.9, 0.17)
	var pole_material := StandardMaterial3D.new()
	pole_material.albedo_color = Color("b4b8b8")
	var sign_mesh := BoxMesh.new()
	sign_mesh.size = Vector3(1.55, 0.54, 0.19)
	var sign_material := StandardMaterial3D.new()
	sign_material.albedo_color = Color("d5a959")
	sign_material.emission_enabled = true
	sign_material.emission = sign_material.albedo_color
	var directions := [Vector3.RIGHT, Vector3.RIGHT, Vector3.BACK, Vector3.BACK,
		Vector3.LEFT, Vector3.LEFT, Vector3.FORWARD, Vector3.FORWARD,
		Vector3.RIGHT, Vector3.RIGHT, Vector3.BACK, Vector3.BACK,
		Vector3.LEFT, Vector3.LEFT, Vector3.FORWARD, Vector3.FORWARD]
	for i in range(_stops.size()):
		# A bus runs clockwise: right hand door faces the nearest sidewalk.
		var right_side := Vector3(-directions[i].z, 0.0, directions[i].x)
		var base := _stops[i] + right_side * 8.0
		# The Outer Connector formerly ran a post through Moon Noodles'
		# serving counter. Only the non-colliding timetable moves to the curb.
		if i == 8:
			base = Vector3(-159.89, 0, -166.23)
		base.y = 0.24
		_stop_box(base + Vector3.UP * 1.45, pole_mesh, pole_material)
		var sign := _stop_box(base + Vector3.UP * 2.7, sign_mesh, sign_material)
		sign.rotation.y = atan2(-right_side.x, -right_side.z)
		var route := Label3D.new()
		route.text = "B / OUTER CONNECTOR" if i >= 8 else "B / CITY LOOP"
		route.font_size = 48
		route.pixel_size = .0021
		route.modulate = Color("151e2b")
		route.outline_size = 0
		route.position.z = sign_mesh.size.z * .5 + .003
		route.double_sided = false
		sign.add_child(route)

func _stop_box(at: Vector3, mesh: BoxMesh, material: StandardMaterial3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.material_override = material
	add_child(instance)
	return instance
