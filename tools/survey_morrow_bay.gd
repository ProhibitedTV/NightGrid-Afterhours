extends SceneTree
## Headless QA only. Run from the project root with --script tools/survey_morrow_bay.gd.
const Plan = preload("res://scripts/world_plan.gd")
const Garage = preload("res://scripts/starter_garage.gd")
const Home = preload("res://scripts/starter_home.gd")
const HQ = preload("res://scripts/synaxis_office.gd")
const Rail = preload("res://scripts/rail_system.gd")
const Courier = preload("res://scripts/courier_mission.gd")

var anchors: Dictionary = {}
var errors: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _record(id: String, point: Vector3) -> void:
	var limit: float = Plan.GRID_RADIUS * Plan.BLOCK_SIZE
	if id.is_empty() or anchors.has(id) or not point.is_finite() or absf(point.x) > limit + 16 or absf(point.z) > limit + 16:
		errors.append("Invalid or duplicate anchor: " + id)
		return
	anchors[id] = _xyz(point)

func _xyz(point: Vector3) -> Array:
	return [snappedf(point.x, 0.001), snappedf(point.y, 0.001), snappedf(point.z, 0.001)]

func _sites(system: Node, prefix: String, position_method: String) -> void:
	var pins: Array = system.call("get_map_pins")
	if pins.is_empty():
		errors.append("No map pins for " + prefix)
	for pin: Dictionary in pins:
		var id: String = str(pin.get("id", ""))
		var point: Vector3 = system.call(position_method, id)
		if id.is_empty() or point == Vector3.ZERO or Vector2(point.x, point.z).distance_to(pin["point"]) > 0.01:
			errors.append("Map pin and interaction point disagree: " + prefix + id)
			continue
		_record(prefix + id, point)

func _bodies(node: Node, block: Node, boxes: Dictionary, others: Dictionary) -> void:
	if node is CollisionShape3D and not node.disabled and node.get_parent() is StaticBody3D:
		var shape: Shape3D = node.shape
		if shape == null:
			errors.append("Empty collision shape: " + str(block.get_path_to(node)))
		elif shape is BoxShape3D:
			var half: Vector3 = shape.size * 0.5
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for x in [-1, 1]:
				for y in [-1, 1]:
					for z in [-1, 1]:
						var p: Vector3 = node.global_transform * (Vector3(x, y, z) * half)
						lo = lo.min(p)
						hi = hi.max(p)
			if not lo.is_finite() or not hi.is_finite() or not (hi - lo).is_finite():
				errors.append("Non-finite collision bound")
			else:
				boxes[str(block.get_path_to(node))] = {"min_m": _xyz(lo), "max_m": _xyz(hi)}
		else:
			var kind := shape.get_class()
			others[kind] = int(others.get(kind, 0)) + 1
	for child in node.get_children():
		_bodies(child, block, boxes, others)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].ends_with(".json") or not args[0].begins_with("user://") or "/" in args[0].substr(7) or ".." in args[0]:
		push_error("Use -- user://morrow-bay-survey.json (disposable QA project data only)")
		quit(2)
		return
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	await process_frame
	var player: Node3D = world.get("player")
	var city: Node = world.get("city_details")
	var rail: Node = world.get("rail")
	var traffic: Node = world.get("traffic")
	_sites(world.get("venue_system"), "venue:", "venue_position")
	_sites(world.get("civic_services"), "service:", "position_for")
	_record("spawn:street", player.global_position)
	_record("story:synaxis_entry", HQ.ENTRY)
	_record("property:" + Home.ID, Home.entry())
	_record("garage:lantern_entry", Garage.entry())
	var rail_pins: Array = rail.call("get_map_stations")
	if rail_pins.size() != Rail.STATION_NAMES.size():
		errors.append("Rail directory count mismatch")
	for i in rail_pins.size():
		var at: Vector3 = rail.call("station_entrance", i)
		if rail_pins[i] != Vector2(at.x, at.z):
			errors.append("Rail map pin and street entrance disagree")
		_record("rail:" + Rail.STATION_NAMES[i].to_lower().replace(" ", "_"), at)
	var bus_stops: Array = traffic.get("_stops")
	var bus_pins: Array = traffic.call("get_map_stops")
	if bus_stops.is_empty() or bus_stops.size() != bus_pins.size():
		errors.append("Bus directory count mismatch")
	for i in mini(bus_stops.size(), bus_pins.size()):
		var at: Vector3 = bus_stops[i]
		if bus_pins[i] != Vector2(at.x, at.z):
			errors.append("Bus map pin and stop disagree")
		# The current transit system exposes no persistent bus stop IDs.
		_record("bus:%d" % i, at)
	for route: Dictionary in Courier.ROUTES:
		_record("pickup:" + route["id"], route["pickup"])
		_record("dropoff:" + route["id"], route["dropoff"])
	for route: Dictionary in world.get("courier_mission").get("_gig_routes"):
		_record("pickup:" + str(route.get("id", "")), route["pickup"])
		_record("dropoff:" + str(route.get("id", "")), route["dropoff"])

	var blocks: Dictionary = {}
	var shape_count := 0
	var peak_resident := 0
	for z in range(-Plan.GRID_RADIUS, Plan.GRID_RADIUS):
		for x in range(-Plan.GRID_RADIUS, Plan.GRID_RADIUS):
			var cell := Vector2i(x, z)
			var center := Vector3((x + 0.5) * Plan.BLOCK_SIZE, 0, (z + 0.5) * Plan.BLOCK_SIZE)
			city.call("set_focus", center)
			# Let the real stream dispose of evictions before looking at ownership.
			await process_frame
			var loaded: Dictionary = city.get("_loaded")
			peak_resident = maxi(peak_resident, loaded.size())
			var chunk: Node = loaded.get(cell)
			if not is_instance_valid(chunk):
				errors.append("Streaming did not load block %d,%d" % [x,z])
				continue
			var boxes: Dictionary = {}
			var others: Dictionary = {}
			_bodies(chunk, chunk, boxes, others)
			if boxes.is_empty():
				errors.append("No surveyed box colliders at %d,%d" % [x,z])
			shape_count += boxes.size()
			blocks["%d,%d" % [x,z]] = {"district": Plan.district_at(center),
				"landmark": Plan.landmark_for_block(x,z), "boxes": boxes, "unprojected_shapes": others}
	if peak_resident >= blocks.size():
		errors.append("Survey unexpectedly made the whole city resident")
	if not errors.is_empty():
		for error in errors:
			push_error(error)
		world.queue_free()
		await process_frame
		quit(1)
		return
	var output := FileAccess.open(args[0], FileAccess.WRITE)
	if output == null:
		push_error("Could not write survey: " + str(FileAccess.get_open_error()))
		world.queue_free()
		await process_frame
		quit(1)
		return
	output.store_string(JSON.stringify({"schema": 1, "layout_version": Plan.WORLD_LAYOUT_VERSION,
		"anchors_world_m": anchors, "streamed_block_collision": blocks, "peak_resident_blocks": peak_resident}, "\t") + "\n")
	output.close()
	print("MORROW BAY SURVEY PASS: %d anchors, %d blocks, %d box colliders, %d blocks peak" % [anchors.size(), blocks.size(), shape_count, peak_resident])
	world.queue_free()
	await process_frame
	quit()
