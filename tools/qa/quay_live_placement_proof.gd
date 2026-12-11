extends "res://tools/qa/quay_live_placement_audit.gd"
## Opt-in, read-only placement proof against Main, with real player inputs.
## Does not install an alignment, pavement, collision or new route edges.

const StreetRoute = preload("res://scripts/street_route.gd")
const WALK_ACTIONS := ["move_left","move_right","move_forward","move_backward"]

func _initialize() -> void:
	call_deferred("_prove")

func _sweep(from: Vector3, into: Vector3, size: Vector3, yaw: float) -> Dictionary:
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1
	query.transform = Transform3D(Basis(Vector3.UP,yaw),from)
	query.motion = into-from
	var start := _space.intersect_shape(query,12)
	for hit: Dictionary in start:
		if hit.get("collider") is StaticBody3D:
			return {"safe_fraction":0.0,"starts_inside":str(hit["collider"].get_path())}
	var fractions := _space.cast_motion(query)
	return {"safe_fraction":snappedf(fractions[0],0.0001)}

func _release_walk() -> void:
	for action: String in WALK_ACTIONS:
		Input.action_release(action)

func _navigate(actor: CharacterBody3D, target: Vector2) -> Dictionary:
	var grounded := 0
	var ground_rise := 0.0
	var start_y := actor.global_position.y
	for i in range(900):
		var position := Vector2(actor.global_position.x,actor.global_position.z)
		var remaining := target-position
		if remaining.length() <= 0.32:
			_release_walk()
			return {"reached":true,"frames":i,"floor_frames":grounded,"rise_m":snappedf(ground_rise,0.001)}
		var direction := remaining.normalized()
		var strengths: Array[float] = [-direction.x,direction.x,-direction.y,direction.y]
		for a in range(WALK_ACTIONS.size()):
			if strengths[a] > 0.08:
				Input.action_press(WALK_ACTIONS[a],strengths[a])
			else:
				Input.action_release(WALK_ACTIONS[a])
		await physics_frame
		if actor.is_on_floor():
			grounded += 1
			ground_rise = maxf(ground_rise,absf(actor.global_position.y-start_y))
	_release_walk()
	return {"reached":false,"position":[actor.global_position.x,actor.global_position.z],"floor_frames":grounded}

func _prove() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().replace("\\","/").contains("quay-placement-audit"):
		_fail("Requires an isolated quay-placement-audit user profile and headless engine")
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
	for z in [-4,-3]:
		for x in [-2,-1,0]:
			_city.call("_load_block",Vector2i(x,z))
	var market := (_city.get("_loaded") as Dictionary).get(Vector2i(-1,-4)) as Node3D
	if market == null or market.get_node_or_null("MarketCounter_-9_-6") == null:
		_fail("Actual covered market is not present")
		return
	await physics_frame
	await physics_frame
	_space = _world.get_world_3d().direct_space_state
	# Body casts along physical ties; lane references follow the shipped
	# traffic's ±3.25 m offset. These do not install an AI road graph edge.
	var proofs: Dictionary = {}
	for vehicle: String in ["car","bus"]:
		var size := Vector3(2.2,1.6,4.6) if vehicle == "car" else Vector3(2.5,3.15,10.5)
		for lane: Vector2 in [Vector2(3.25,-3.375),Vector2(-3.25,-6.625)]:
			for end: Vector2 in [Vector2(-180,-192),Vector2(-232,-220),Vector2(-192,-220)]:
				var worst := 1.0
				var failure: Dictionary = {}
				var steps := int(absf(end.y-end.x))
				for i in range(steps):
					var p := smoothstep(0.0,1.0,float(i)/float(steps))
					var q := smoothstep(0.0,1.0,float(i+1)/float(steps))
					var x0 := lane.y if steps == 28 else lerpf(lane.x,lane.y,p)
					var x1 := lane.y if steps == 28 else lerpf(lane.x,lane.y,q)
					var a := Vector3(x0,ROAD_Y+size.y/2.0+0.08,lerpf(end.x,end.y,float(i)/float(steps)))
					var b := Vector3(x1,a.y,lerpf(end.x,end.y,float(i+1)/float(steps)))
					var heading := atan2((b-a).x,(b-a).z)
					var hit := _sweep(a,b,size,heading)
					if float(hit["safe_fraction"]) < worst:
						worst = float(hit["safe_fraction"])
						failure = {"at":[a.x,a.z],"hit":hit}
				proofs["%s_%s_%d_%d" % [vehicle,"east" if lane.x > 0 else "west",int(end.x),int(end.y)]] = {
					"safe_fraction":worst,"first_minimum":failure}
	# Cross and enter the open-sided market using real player controller input.
	var actor := _world.get("player") as CharacterBody3D
	if actor == null:
		_fail("Real player is missing")
		return
	actor.set("input_blocked",false)
	actor.set("camera_yaw",0.0)
	actor.global_position = Vector3(8.2,1.15,-193.0)
	actor.velocity = Vector3.ZERO
	for i in range(24):
		await physics_frame
	var walks: Dictionary = {}
	for mark: Array in [["cross_west",Vector2(-14.4,-193)],["market_approach",Vector2(-14.4,-203)],
		["market_interior",Vector2(-29,-203)],["market_egress",Vector2(-14.4,-203)],
		["cross_return",Vector2(-14.4,-193)],["cross_east",Vector2(8.2,-193)]]:
		var outcome := await _navigate(actor,mark[1])
		walks[mark[0]] = outcome
		if not outcome.get("reached"):
			break
	var endpoints := {}
	for z: float in [-192,-220]:
		var inherited := StreetRoute.road_anchor(Vector2(-5,z))
		endpoints[str(int(z))] = {"inherited_route_anchor":[inherited.x,inherited.y],
			"samples":[_surface(-5,z), _surface(0,z)]}
	var grade: Dictionary = {"samples":0,"missing":0,"min":INF,"max":-INF}
	for i in range(53):
		for x: float in [-6.625,-3.375,0.0]:
			var sample := _surface(x,-180.0-float(i))
			grade["samples"] += 1
			if not sample["hit"]:
				grade["missing"] += 1
				continue
			grade["min"] = minf(grade["min"],float(sample["y"]))
			grade["max"] = maxf(grade["max"],float(sample["y"]))
	print("QUAY_LINK_PROOF " + JSON.stringify({"vehicle":proofs,"walk":walks,"endpoints":endpoints,"grade":grade}))
	var ok: bool = walks.size() == 6 and grade["missing"] == 0 and grade["max"]-grade["min"] <= 0.02
	for key: String in walks:
		var journey: Dictionary = walks[key]
		ok = ok and journey.get("reached",false) and journey.get("floor_frames",-1) == journey.get("frames",-2)
	for key: String in proofs:
		ok = ok and is_equal_approx(float(proofs[key]["safe_fraction"]),1.0)
	if not ok:
		_fail("Quay tie-in survey did not meet clearance, support or market movement gates")
		return
	print("QUAY_LINK_PROOF_OK ground_rays=%d sweep_cases=%d real_player_legs=%d" % [grade["samples"],proofs.size(),walks.size()])
	quit()
