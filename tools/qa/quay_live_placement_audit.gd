extends SceneTree
## Read-only placement survey against the shipped Main scene and streamed parcels.
## This never instantiates the graybox (or any proposed road, art or collision).

const SAMPLES: int = 83
const ROAD_X: float = -5.0
const ROAD_Y: float = 0.008
const SPAN: float = 164.0
const FROM_Z: float = -68.0
const HALF_PAVED: float = 7.0
const WEST_WALK_X: float = -14.4
const EAST_WALK_X: float = 8.2

var _world: Node3D
var _city: Node3D
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("QUAY_AUDIT_INVALID: " + message)
	quit(1)

func _solid_hits(at: Vector3, size: Vector3) -> Array[String]:
	var shape := BoxShape3D.new()
	shape.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = at
	query.collision_mask = 1
	var names: Array[String] = []
	for hit: Dictionary in _space.intersect_shape(query, 128):
		var body := hit.get("collider") as StaticBody3D
		if body != null and not names.has(str(body.get_path())):
			names.append(str(body.get_path()))
	names.sort()
	return names

func _scan(id: String, x: float, width: float, height: float, length: float) -> Dictionary:
	var blocked: Array[Dictionary] = []
	var seen: Dictionary = {}
	for i in range(SAMPLES):
		var z := FROM_Z - SPAN * float(i) / float(SAMPLES - 1)
		var names := _solid_hits(Vector3(x, ROAD_Y + height/2.0+0.20, z), Vector3(width,height,length))
		if not names.is_empty():
			blocked.append({"z":z, "colliders":names})
			for key: String in names:
				seen[key] = true
	var colliders := seen.keys()
	colliders.sort()
	return {"test":id, "x":x, "blocked":blocked, "colliders":colliders, "sample_count":SAMPLES}

func _surface(x: float, z: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x,0.50,z),Vector3(x,-4.0,z),1)
	var hit := _space.intersect_ray(query)
	if hit.is_empty():
		return {"x":x, "z":z, "hit":false}
	var at: Vector3 = hit["position"]
	return {"x":x, "z":z, "hit":true, "y": snappedf(at.y,0.001), "collider":str(hit["collider"].get_path())}

func _run() -> void:
	# On all supported desktop platforms this exact guard is checked before Main
	# can load or persist session data.
	var user_root := OS.get_user_data_dir().replace("\\","/")
	if DisplayServer.get_name() != "headless" or not user_root.contains("quay-placement-audit"):
		_fail("Requires headless mode and an isolated profile containing quay-placement-audit: " + user_root)
		return
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_fail("Playable Main scene unavailable")
		return
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	_world.set_process(false)
	_world.set_physics_process(false)
	_city = _world.get_node_or_null("CityDetails") as Node3D
	if _city == null:
		_fail("Live CityDetails unavailable")
		return
	_city.set_process(false)
	# Stage actual shipped neighboring parcels out to both walks and the market
	# tie-in, rather than ignore distant collision beyond default stream focus.
	for z in range(-4,0):
		for x in range(-2,1):
			_city.call("_load_block",Vector2i(x,z))
			if not (_city.get("_loaded") as Dictionary).has(Vector2i(x,z)):
				_fail("Expected production parcel did not load")
				return
	await physics_frame
	await physics_frame
	_space = _world.get_world_3d().direct_space_state
	# Positive control at the exact M-Line footing center that holds the old diagonal.
	var pier := _solid_hits(Vector3(-29.0,0.82,-46.9),Vector3(0.14,1.1,0.14))
	if not str(pier).contains("MLinePier"):
		_fail("M-Line anchor was not visible to physics: " + str(pier))
		return
	var scans := [
		_scan("road_full",ROAD_X,HALF_PAVED*2.0,3.15,1.98),
		_scan("carriageway_west",ROAD_X-1.625,2.2,1.6,4.6),
		_scan("bus_fixture_track",-3.375,2.5,3.15,10.5),
		_scan("west_footway",WEST_WALK_X,2.4,2.0,1.98),
		_scan("east_footway",EAST_WALK_X,2.4,2.0,1.98),
	]
	var surfaces: Array[Dictionary] = []
	for z: float in [-68.0,-91.0,-120.0,-148.0,-177.0,-193.0,-208.0,-228.0,-232.0,-245.5,-246.0,-250.0]:
		for x: float in [ROAD_X-8.5,ROAD_X,ROAD_X+8.5]:
			surfaces.append(_surface(x,z))
	# Test the actual market doorway/threshold approach, not just parallel strips.
	var market_link: Array[Dictionary] = []
	for i in range(17):
		var x := -14.5 - float(i)
		var names := _solid_hits(Vector3(x,1.2,-203.0),Vector3(0.98,1.85,1.1))
		market_link.append({"x":x,"z":-203.0,"colliders":names})
	var market_crossing: Array[Dictionary] = []
	for i in range(24):
		var x := -15.0 + float(i)
		var names := _solid_hits(Vector3(x,1.2,-193.0),Vector3(0.98,1.85,1.1))
		market_crossing.append({"x":x,"z":-193.0,"colliders":names})
	var summary: Dictionary = {}
	for scan: Dictionary in scans:
		summary[scan["test"]] = (scan["blocked"] as Array).size()
	print("QUAY_AUDIT_OK sampled_m=164 step_m=2 blocked=%s" % JSON.stringify(summary))
	print("QUAY_AUDIT_DATA " + JSON.stringify({"scans":scans, "surfaces":surfaces, "pier_control":pier, "market_link":market_link, "market_crossing":market_crossing}))
	quit()
