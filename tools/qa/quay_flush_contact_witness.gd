extends "res://tools/qa/quay_live_placement_proof.gd"
## Actual Cinder chassis and production four-wheel ground probes, plus an
## actual player walk crossing both visual ramp positions on original floor.
const CINDER_GROUND = preload("res://scripts/road_car_visual.gd").GROUND
const FLUSH_CROSS = -195.30
const EXPECTED_FLOOR = -.080

func _initialize() -> void:
	call_deferred("_seam")

func _cinder_run() -> Dictionary:
	var car := _world.call("_create_car",Vector3(-3.375,.40,-184.0),Color("27374d"),false,"cinder_r9") as CharacterBody3D
	if car == null:
		return {}
	var visual := car.get_node_or_null("RoadCarVisual") as Node3D
	if visual == null:
		return {}
	var wheels: Array = visual.get("_knuckles")
	if wheels.size()!=4:
		return {}
	for settle in range(32):
		await physics_frame
	car.set("occupied",true)
	var floor_samples := 0
	var wheels_samples := 0
	var wheel_misses := 0
	var max_height_error := 0.0
	var radius_y := car.global_position.y
	var max_body_travel := 0.0
	var contact_owners: Array[String] = []
	var reached := false
	for i in range(520):
		if float(car.get("speed")) < 3.0:
			Input.action_press("drive_accelerate",.32)
		else:
			Input.action_release("drive_accelerate")
		await physics_frame
		var z := car.global_position.z
		if z <= -190.9:
			floor_samples += int(car.is_on_floor())
			max_body_travel = maxf(max_body_travel,absf(car.global_position.y-radius_y))
			for knuckle: Node3D in wheels:
				var foot := visual.to_global(Vector3(knuckle.position.x,CINDER_GROUND,knuckle.position.z))
				var query := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.16,foot-Vector3.UP*.12,1,[car.get_rid()])
				var hit := _space.intersect_ray(query)
				wheels_samples += 1
				if hit.is_empty() or not hit["collider"] is StaticBody3D:
					wheel_misses += 1
					continue
				max_height_error = maxf(max_height_error,absf(float(hit.position.y)-EXPECTED_FLOOR))
				var owner := str(hit["collider"].get_path())
				if not contact_owners.has(owner):
					contact_owners.append(owner)
		if z < -199.4:
			reached = true
			break
	Input.action_release("drive_accelerate")
	car.set("occupied",false)
	car.queue_free()
	await physics_frame
	return {"reached":reached,"grounded_frames":floor_samples,"wheel_floor_probes":wheels_samples,
		"wheel_floor_misses":wheel_misses,"floor_height_error_m":max_height_error,"chassis_height_change_m":max_body_travel,
		"contact_owners":contact_owners,"original_through_lane":true}

func _seam() -> void:
	if DisplayServer.get_name()!="headless" or not OS.get_user_data_dir().contains("quay-placement-audit"):
		_fail("Requires an isolated quay-placement-audit headless profile")
		return
	var session := root.get_node_or_null("GameSession")
	if session == null:
		_fail("GameSession missing")
		return
	session.set("boot_menu_shown",true)
	var packed := load("res://scenes/main.tscn") as PackedScene
	_world = packed.instantiate()
	root.add_child(_world)
	_world.set_process(false)
	_world.set_physics_process(false)
	_city = _world.get_node("CityDetails")
	_city.set_process(false)
	for z in [-4,-3]:
		for x in [-2,-1,0]:
			_city.call("_load_block",Vector2i(x,z))
	var market := (_city.get("_loaded") as Dictionary).get(Vector2i(-1,-4)) as Node3D
	if market == null or market.get_node_or_null("MarketCounter_-9_-6") == null:
		_fail("Original market witness missing")
		return
	await physics_frame
	await physics_frame
	_space = _world.get_world_3d().direct_space_state
	var wheel := await _cinder_run()
	if wheel.is_empty() or not wheel["reached"] or wheel["wheel_floor_probes"]<100 or wheel["wheel_floor_misses"]!=0 or wheel["contact_owners"].size()!=1 or wheel["floor_height_error_m"]>.004 or wheel["chassis_height_change_m"]>.012 or int(wheel["grounded_frames"])*4 != int(wheel["wheel_floor_probes"]):
		print("QUAY_FLUSH_WHEEL ",JSON.stringify(wheel))
		_fail("Original production Cinder did not preserve flat supported travel.")
		return
	var actor := _world.get("player") as CharacterBody3D
	actor.set("input_blocked",false)
	actor.set("camera_yaw",0.0)
	actor.global_position = Vector3(9.4,1.15,FLUSH_CROSS)
	actor.velocity = Vector3.ZERO
	for i in range(48):
		await physics_frame
	# Establish a continuous approach after the QA teleport; starting a
	# previously idle capsule can snap its pose on the first moving frame.
	var approach := await _navigate(actor,Vector2(8.2,FLUSH_CROSS))
	if not approach.get("reached",false):
		_fail("Player could not establish the normal east approach")
		return
	var walks: Dictionary = {}
	for mark: Array in [["west",Vector2(-14.4,FLUSH_CROSS)],["market_approach",Vector2(-14.4,-203)],
		["market_in",Vector2(-29,-203)],["market_out",Vector2(-14.4,-203)],["crossing_return",Vector2(-14.4,FLUSH_CROSS)],
		["east",Vector2(8.2,FLUSH_CROSS)]]:
		var outcome := await _navigate(actor,mark[1])
		walks[mark[0]]=outcome
		if not outcome.get("reached",false) or outcome.get("floor_frames",-1)!=outcome.get("frames",-2) or float(outcome.get("rise_m",INF))>.012:
			print("QUAY_FLUSH_WALK ",JSON.stringify(walks))
			_fail("Original player did not preserve grounded crossing/market access")
			return
	print("QUAY_FLUSH_CONTACT_OK visual_treatment=absent supports=original_only approach_preroll=%s wheels=%s walks=%s" %
		[JSON.stringify(approach),JSON.stringify(wheel),JSON.stringify(walks)])
	quit()
