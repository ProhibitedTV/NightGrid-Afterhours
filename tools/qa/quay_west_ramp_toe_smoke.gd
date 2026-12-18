extends SceneTree
## Headless engineering proof: real world floor and fixture triangle collision.
const Ramp = preload("res://tools/qa/quay_west_ramp_toe_fixture.gd")
var _world: Node3D
var _actor: CharacterBody3D
var _space: PhysicsDirectSpaceState3D
var _wheel: CharacterBody3D

func _initialize() -> void:
	call_deferred("_run")

func _fail(why: String) -> void:
	Input.action_release("move_forward")
	push_error("QUAY_WEST_RAMP_TOE: " + why)
	quit(1)

func _ground(x: float, z: float) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,0.45,z),
		Vector3(x,-0.45,z),1,[_actor.get_rid(),_wheel.get_rid()]))

func _walk(from: Vector3, into: Vector3) -> bool:
	_actor.global_position = from + Vector3(0, 1.0, 0)
	_actor.velocity = Vector3.ZERO
	for i in range(20):
		await physics_frame
	var reached := false
	Input.action_press("move_forward", 0.67)
	for i in range(530):
		var delta := into - _actor.global_position
		delta.y = 0.0
		if delta.length() < 0.24:
			reached = true
			break
		var yaw := atan2(-delta.x, -delta.z)
		_world.set("yaw", yaw)
		_actor.set("camera_yaw", yaw)
		await physics_frame
		if not _actor.is_on_floor():
			break
	Input.action_release("move_forward")
	return reached

func _section(from: Vector3, into: Vector3, max_allowed: float) -> Dictionary:
	var count := ceili(from.distance_to(into) / 0.040)
	var prev := Vector3.INF
	var worst_slope := 0.0
	var worst_wheel_n := 1.0
	var measured_support_hits := 0
	for i in range(count+1):
		var site := from.lerp(into, float(i)/float(count))
		var hit := _ground(site.x, site.z)
		if hit.is_empty():
			return {"error":"No triangle or street support near %s" % site}
		var pos: Vector3 = hit["position"]
		if absf(pos.y - Ramp.height(site.x,site.z)) > 0.003:
			return {"error":"Authored geometry and actual support diverge at %s" % site}
		if str(hit["collider"].get_path()).contains("RampToeRealSurface"):
			measured_support_hits += 1
		if prev.is_finite():
			var horizontal := Vector2(prev.x-pos.x,prev.z-pos.z).length()
			worst_slope = maxf(worst_slope, absf(prev.y-pos.y)/horizontal)
			var wheel_trace := KinematicCollision3D.new()
			var roller := Transform3D(Basis.IDENTITY, prev + Vector3.UP * 0.062)
			if _wheel.test_move(roller, pos - prev, wheel_trace, 0.001, false):
				var up: float = wheel_trace.get_normal().dot(Vector3.UP)
				worst_wheel_n = minf(worst_wheel_n, up)
				if up < 0.92:
					return {"error":"Small wheel probe caught a non-floor face at %s (normal dot %.3f)" % [pos, up]}
		prev = pos
	if worst_slope > max_allowed or measured_support_hits < 12:
		return {"error":"grade or coverage outside expected bounds: %.4f / %d" % [worst_slope,measured_support_hits]}
	return {"grade":worst_slope,"stations":count+1,"fixture_hits":measured_support_hits,"wheel_up":worst_wheel_n}

func _run() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().contains("quay-ramp-toe"):
		_fail("Use headless and isolated user path containing quay-ramp-toe")
		return
	_world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	await process_frame
	var menus: Node = _world.get_node("GameMenus")
	menus.call("hide_for_game")
	_actor = _world.get("player")
	_world.get_node("CityDetails").call("set_focus", Vector3(-14,0,-195.3))
	_wheel = CharacterBody3D.new()
	_wheel.name = "PhysicalWheelProbe"
	_wheel.collision_layer = 0
	_wheel.collision_mask = 1
	var s := SphereShape3D.new()
	s.radius = 0.059
	var wheel_shape := CollisionShape3D.new()
	wheel_shape.shape = s
	_wheel.add_child(wheel_shape)
	_world.add_child(_wheel)
	await physics_frame
	_space = _world.get_world_3d().direct_space_state
	var original := _ground(-8.20,Ramp.CROSS)
	if original.is_empty() or absf((original["position"] as Vector3).y - Ramp.FLOOR) > 0.001:
		_fail("Actual toe substrate is not the surveyed Y=-0.080 m")
		return
	# A known 120 mm vertical edge proves this wheel probe catches an
	# actual riser instead of always reporting success. Remove it before
	# testing either live slope. It is not presented as shipped geometry.
	var rejection := StaticBody3D.new()
	rejection.name = "ControlOnlySquareLip"
	rejection.position = Vector3(-7.80,Ramp.FLOOR+0.055,Ramp.CROSS)
	var control_shape := CollisionShape3D.new()
	var lip_box := BoxShape3D.new()
	lip_box.size = Vector3(0.12,0.12,0.70)
	control_shape.shape = lip_box
	rejection.add_child(control_shape)
	_world.add_child(rejection)
	for i in range(3):
		await physics_frame
	var wheel_origin := Transform3D(Basis.IDENTITY,Vector3(-7.55,Ramp.FLOOR+0.062,Ramp.CROSS))
	var stop := KinematicCollision3D.new()
	var caught := _wheel.test_move(wheel_origin, Vector3(-0.55,0,0), stop, 0.001, false)
	rejection.queue_free()
	for i in range(3):
		await physics_frame
	if not caught or stop.get_normal().dot(Vector3.UP) >= 0.20:
		_fail("Sharp 120 mm edge negative control did not stop the wheel")
		return
	print("QUAY_WEST_RAMP_NEGATIVE_CONTROL blocked 120 mm square lip as expected")
	var fixture := Ramp.new()
	_world.add_child(fixture)
	for i in range(3):
		await physics_frame
	var cross := Ramp.CROSS
	var lips := 0.0
	var transverse := 0.0
	for z: float in [cross, cross-1.2, cross+1.2, cross-3.10, cross+3.10, cross-4.50, cross+4.50]:
		var left: Vector3 = _ground(-8.003,z)["position"]
		var right: Vector3 = _ground(-7.997,z)["position"]
		lips = maxf(lips, absf(left.y - right.y))
	for x: float in [-8.15,-9.0,-10.0,-11.2,-12.0]:
		var left: Vector3 = _ground(x,cross-1.15)["position"]
		var right: Vector3 = _ground(x,cross+1.15)["position"]
		transverse = maxf(transverse, absf(left.y - right.y)/2.30)
	if lips > 0.003 or transverse > 1.0/48.0:
		_fail("Toe seam lip or center crossfall exceeds design limit")
		return
	var runs := [
		["center",Vector3(-7.55,0,cross),Vector3(-11.85,0,cross),1.0/12.0],
		["north_corner",Vector3(-7.55,0,cross-4.2),Vector3(-11.85,0,cross-0.85),0.105],
		["south_corner",Vector3(-7.55,0,cross+4.2),Vector3(-11.85,0,cross+0.85),0.105],
		["wing_north",Vector3(-11.40,0,cross-4.70),Vector3(-11.40,0,cross-1.0),0.10],
		["wing_south",Vector3(-11.40,0,cross+4.70),Vector3(-11.40,0,cross+1.0),0.10]]
	for row in runs:
		var result := _section(row[1],row[2],row[3])
		if result.has("error"):
			_fail(str(row[0]) + " " + str(result["error"]))
			return
		print("QUAY_WEST_RAMP_PHYSICS ",row[0]," ",JSON.stringify(result))
	for i in range(3):
		if not await _walk(runs[i][1],runs[i][2]):
			_fail("Actual normal controller failed on " + str(runs[i][0]))
			return
	print("QUAY_WEST_RAMP_TOE PASS actual center and both diagonal avatar crossings, physical tire probes; toe_lip_mm=%.3f center_crossfall=%.4f" % [lips*1000.0,transverse])
	quit(0)
