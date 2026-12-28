extends SceneTree
const Driveway = preload("res://scripts/lantern_driveway.gd")
const GARAGE = preload("res://scripts/starter_garage.gd")
var world: Node3D
var actor: CharacterBody3D
var car: CharacterBody3D

var rendered_frame_ms: Array[float] = []
var previous_tick := 0

func _sample_frame() -> void:
	var now := Time.get_ticks_usec()
	if previous_tick > 0:
		rendered_frame_ms.append((now-previous_tick)/1000.0)
	previous_tick = now

func _initialize() -> void:
	call_deferred("_run")

func _fail(why: String) -> void:
	for action: StringName in ["move_left","move_right","move_forward","drive_accelerate","drive_brake"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	push_error("QUAY_STOCK_GARAGE: "+why)
	quit(1)

func _horizontal(v: Vector3) -> Vector3:
	return Vector3(v.x,0,v.z)

func _steer(goal: Vector3) -> void:
	var delta := _horizontal(goal-car.global_position)
	var target := atan2(-delta.x,-delta.z)
	var error := wrapf(target - car.rotation.y,-PI,PI)
	Input.action_release("move_left")
	Input.action_release("move_right")
	var boost := clampf(absf(error)*4.8,0.0,1.0)
	if boost>.014:
		Input.action_press("move_left" if error>0 else "move_right",boost)

func _drive(path: Array[Vector3]) -> bool:
	var reached := false
	var next := 0
	for i in range(3900):
		var at := _horizontal(car.global_position)
		if at.distance_to(_horizontal(path[-1])) < .28:
			reached = true
			break
		while next+1<path.size() and at.distance_to(_horizontal(path[next+1])) < at.distance_to(_horizontal(path[next])):
			next+=1
		var goal_index := next
		var distance := 0.0
		while goal_index+1 < path.size() and distance < 1.60:
			distance += _horizontal(path[goal_index+1]-path[goal_index]).length()
			goal_index += 1
		_steer(path[goal_index])
		Input.action_release("drive_accelerate")
		var speed: float = car.get("speed")
		if speed < 1.12:
			Input.action_press("drive_accelerate",0.20)
		await physics_frame
		for hit in range(car.get_slide_collision_count()):
			if absf(car.get_slide_collision(hit).get_normal().y) < 0.58:
				print("QUAY_STOCK_CONTACT ",car.global_position," ",car.get_slide_collision(hit).get_collider().get_path(), " shape=",car.get_slide_collision(hit).get_collider_shape()," normal=",car.get_slide_collision(hit).get_normal())
				return false
	Input.action_release("drive_accelerate")
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_press("drive_brake")
	for i in range(30):
		await physics_frame
	Input.action_release("drive_brake")
	return reached and car.is_on_floor() and _horizontal(car.global_position-path[-1]).length()<0.75

func _walk(path: Array[Vector3]) -> bool:
	var next := 0
	Input.action_press("move_forward",0.72)
	for i in range(3100):
		var delta := _horizontal(path[next]-actor.global_position)
		if delta.length()<0.21:
			next+=1
			if next==path.size():
				break
			delta=_horizontal(path[next]-actor.global_position)
		var yaw := atan2(-delta.x,-delta.z)
		world.set("yaw",yaw)
		actor.set("camera_yaw",yaw)
		await physics_frame
		for hit in range(actor.get_slide_collision_count()):
			var normal:=actor.get_slide_collision(hit).get_normal()
			if absf(normal.y)<0.55 and normal.dot(delta.normalized())<-.55:
				print("QUAY_STOCK_FOOT_CONTACT next=",next," at=",actor.global_position," body=",actor.get_slide_collision(hit).get_collider().get_path())
				return false
	Input.action_release("move_forward")
	return next==path.size() and actor.is_on_floor()

func _test_public_band(garage: StaticBody3D) -> bool:
	var x := garage.global_position.x
	var outside := garage.global_position.z - Driveway.SPAN
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.18,1.65,2.40)
	var space := world.get_world_3d().direct_space_state
	for i in range(49):
		var xx := x - 4.80 + i * 0.20
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.collision_mask = 1
		q.exclude = [actor.get_rid(),car.get_rid()]
		q.transform.origin = Vector3(xx,0.83,outside-1.22)
		if not space.intersect_shape(q,1).is_empty():
			return false
		for z: float in [outside-.04,outside-1.22,outside-2.40]:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(xx,.25,z),Vector3(xx,-.4,z),1,[actor.get_rid(),car.get_rid()])
			var found := space.intersect_ray(ray)
			if found.is_empty() or absf((found["position"] as Vector3).y+.08)>.001:
				return false
	print("LANTERN_WALK_BAND 2.40 m preserved, 147 ground rays and 49 static clearance probes")
	return true

func _back_to_road() -> bool:
	for i in range(1450):
		Input.action_release("drive_reverse")
		if float(car.get("speed")) > -1.35:
			Input.action_press("drive_reverse",0.23)
		await physics_frame
		if car.global_position.z < -167.6:
			break
		for hit in range(car.get_slide_collision_count()):
			if absf(car.get_slide_collision(hit).get_normal().y) < .58:
				Input.action_release("drive_reverse")
				return false
	Input.action_release("drive_reverse")
	Input.action_press("drive_brake")
	for i in range(18):
		await physics_frame
	Input.action_release("drive_brake")
	return car.global_position.z < -167.6 and car.is_on_floor() and float(car.get("condition")) == 100.0

func _use() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	world.call("_unhandled_input",event)

func _run() -> void:
	var native := OS.get_cmdline_user_args().has("--render-driveway")
	if not OS.get_user_data_dir().contains("lantern-garage-driveway") or (DisplayServer.get_name() != "headless" and not native):
		_fail("Use a disposable lantern-garage-driveway user path and opt in with --render-driveway for native captures")
		return
	world=(load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	actor=world.get("player")
	var aligned := OS.get_cmdline_user_args().has("--aligned")
	var start := Vector3(-41.85,1.05,-170.75) if aligned else Vector3(-53.8,1.05,-170.75)
	var city: Node3D=world.get("city_details")
	actor.global_position=start+(Vector3(2.2,0,0) if aligned else Vector3(0,0,2.2))
	city.call("set_focus",Vector3(-39,0,-174))
	for i in range(20):
		await physics_frame
	var garage := city.call("starter_garage",GARAGE.entry()) as StaticBody3D
	car=world.call("_garage_vehicle","street:kestrel_01") as CharacterBody3D
	if garage==null or car==null:
		_fail("Real garage or original registered stock Kestrel unavailable")
		return
	var ramp := garage.get_node_or_null("DrivewaySurface") as CollisionShape3D
	if ramp == null or not ramp.shape is ConcavePolygonShape3D or ramp.shape.get_faces().size()!=42:
		_fail("Expected the 14-triangle garage approach")
		return
	var bay: Vector3=garage.call("bay_point",0)
	car.global_position=start
	car.rotation.y=PI if aligned else -PI*0.5
	for i in range(20):
		await physics_frame
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_sample_frame)
	if not _test_public_band(garage):
		_fail("Original pedestrian band obstructed or changed")
		return
	_use()
	if world.get("current_car")!=car:
		_fail("Normal entry did not acquire the original Kestrel")
		return
	var plan: Array[Vector3]=[start]
	if aligned:
		for k in range(1,80):
			plan.append(Vector3(bay.x,0,lerpf(start.z,bay.z,float(k)/79.0)))
	else:
		var radius:=5.8
		var cx:=bay.x-radius
		var cz:=start.z+radius
		for k in range(1,17):
			plan.append(Vector3(lerpf(start.x,cx,float(k)/16.0),0,start.z))
		for j in range(1,33):
			var p:=float(j)*PI/64.0
			plan.append(Vector3(cx+radius*sin(p),0,cz-radius*cos(p)))
		for j in range(1,49):
			plan.append(Vector3(bay.x,0,lerpf(cz,bay.z,float(j)/48.0)))
	if not await _drive(plan) or not garage.call("parked_at",car.global_position,0):
		_fail("Stock controls did not reach designated bay: "+str(car.global_position)+" yaw="+str(car.rotation.y))
		return
	print("QUAY_STOCK_PARK actual bay=",bay," parked=",car.global_position," yaw=",car.rotation.y," speed=",car.get("speed")," condition=",car.get("condition"))
	_use()
	if world.get("current_car")!=null:
		_fail("Normal egress couldn't clear the garage-bay sides")
		return
	var departure := actor.global_position
	var feet: Array[Vector3] = [
		Vector3(departure.x,0,-160.5), Vector3(-47.7,0,-164.4),
		Vector3(-47.7,0,-183.0), Vector3(-47.7,0,-185.8),
		Vector3(-29.0,0,-185.8),Vector3(-29.0,0,-203.0), Vector3(-16.0,0,-203.0)]
	if not await _walk(feet):
		_fail("Real walk failed from " + str(departure) + " to target; last=" + str(actor.global_position))
		return
	print("QUAY_STOCK_DRIVE_PARK_WALK_PASS exit=",departure," route=",feet," arrived=",actor.global_position)
	if OS.get_cmdline_user_args().has("--roundtrip"):
		var back: Array[Vector3] = [
			Vector3(-29.0,0,-203.0),Vector3(-29.0,0,-185.8),Vector3(-47.7,0,-185.8),
			Vector3(-47.7,0,-183.0),Vector3(-47.7,0,-164.4),Vector3(departure.x,0,-160.5),departure]
		if not await _walk(back):
			_fail("Normal return walk failed, abrupt threshold or obstacle at "+str(actor.global_position))
			return
		_use()
		if world.get("current_car") != car or not await _back_to_road():
			_fail("Normal reverse out failed")
			return
		print("QUAY_STOCK_REVERSE_PASS ", car.global_position)
	if not rendered_frame_ms.is_empty():
		RenderingServer.frame_post_draw.disconnect(_sample_frame)
		rendered_frame_ms.sort()
		print("GARAGE_RENDER_MS n=%d median=%.2f p95=%.2f worst=%.2f" % [rendered_frame_ms.size(),rendered_frame_ms[rendered_frame_ms.size()>>1],rendered_frame_ms[floori(rendered_frame_ms.size()*.95)],rendered_frame_ms[-1]])
	if not await preload("res://tests/retire_fixture.gd").release(self,world):
		quit(1)
		return
	quit(0)
