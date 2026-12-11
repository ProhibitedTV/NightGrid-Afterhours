extends SceneTree
## Opt-in, standalone, plan-derived 3D fixture. No game session or save service.

# X east, Z south; from the offline morrow_quay_corridor study.
const HeroApproach = preload("res://tools/qa/quay_collector_hero.gd")

const ROAD_CENTER: float = -5.0
const ROAD_WIDTH: float = 14.0
const SOUTH: float = -68.0
const NORTH: float = -232.0
const WATER: float = -246.0
const CROSS: float = -193.0
const ROAD_Y: float = 0.008
const WALK_Y: float = 0.128
const MARKET_CENTER: Vector2 = Vector2(-29.0, -203.0)
const LIFT_CENTER: Vector2 = Vector2(11.25, -45.98)
const EXISTING_RAIL_Z: float = -58.0
const PIER_CENTER: Vector2 = Vector2(-29.0, -46.9)
const BUS_WIDTH: float = 2.5
const BUS_LENGTH: float = 10.5
const BUS_X: float = -3.375

var _stage: Node3D
var _view: Camera3D
var _actor: CharacterBody3D

class Walker:
	extends CharacterBody3D
	var yaw := 0.0
	func _physics_process(delta: float) -> void:
		var axis := Input.get_vector("fixture_left", "fixture_right", "fixture_forward", "fixture_back")
		var wish := Vector3(axis.x, 0.0, axis.y).rotated(Vector3.UP, yaw)
		velocity.x = wish.x * 4.4
		velocity.z = wish.z * 4.4
		if not is_on_floor():
			velocity.y -= 9.8 * delta
		move_and_slide()
	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			yaw -= event.relative.x * 0.003
			var camera := get_node("Camera") as Camera3D
			camera.rotation.y = yaw
			camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.003, -1.3, 1.3)
		if event.is_action_pressed("ui_cancel"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _initialize() -> void:
	call_deferred("_run")

func _solid(name_value: String, position: Vector3, size: Vector3, color: Color, solid: bool = true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name_value
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	node.material_override = material
	_stage.add_child(node)
	node.position = position
	if solid:
		var body := StaticBody3D.new()
		body.name = "Collision"
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		body.add_child(shape_node)
		node.add_child(body)
	return node

func _slab(name_value: String, x0: float, x1: float, z0: float, z1: float, top: float,
		color: Color, solid: bool = true) -> void:
	_solid(name_value, Vector3((x0+x1)*0.5, top-0.065, (z0+z1)*0.5),
		Vector3(x1-x0, 0.13, z1-z0), color, solid)

func _ramp(name_value: String, x0: float, y0: float, x1: float, y1: float, z: float) -> void:
	var width := Vector2(x1-x0, y1-y0).length()
	var node := _solid(name_value, Vector3((x0+x1)*0.5,(y0+y1)*0.5-0.05,z),
		Vector3(width, 0.1, 4.0), Color("a49a85"))
	node.rotation.z = atan2(y1-y0, x1-x0)

func _label(name_value: String, at: Vector3, top: bool = false) -> void:
	var label := Label3D.new()
	label.name = "Wayfinding"
	label.text = name_value
	label.font_size = 56
	label.outline_size = 8
	label.modulate = Color("fff5d4")
	label.pixel_size = 0.035
	if top:
		label.rotation.x = -PI/2.0
	_stage.add_child(label)
	label.position = at

func _room(name_value: String, x0: float, x1: float, z0: float, z1: float,
		door_z: float, door_west: bool, tall: float) -> void:
	var tint := Color("5a7985")
	_slab(name_value + "Floor", x0,x1,z0,z1,WALK_Y,tint)
	var door_x: float = x0 if door_west else x1
	var back_x: float = x1 if door_west else x0
	_solid(name_value + "BlankWall",Vector3(back_x,tall/2.0,z0+(z1-z0)/2.0),
		Vector3(0.24,tall,z1-z0),tint)
	for edge_z in [z0,z1]:
		_solid(name_value + "EndWall",Vector3((x0+x1)/2.0,tall/2.0,float(edge_z)),
			Vector3(x1-x0,tall,0.24),tint)
	for flank: Vector2 in [Vector2(z0,door_z-1.55), Vector2(door_z+1.55,z1)]:
		_solid(name_value + "DoorFlank",Vector3(door_x,tall/2.0,(flank.x+flank.y)/2.0),
			Vector3(0.24,tall,flank.y-flank.x),tint)
	_solid(name_value + "DoorHeader",Vector3(door_x,3.2,door_z),
		Vector3(0.24,0.35,3.1),tint)
	for side in [-1.0,1.0]:
		_solid(name_value + "Canopy",Vector3((x0+x1)/2.0,tall,(z0+z1)/2.0+float(side)*(z1-z0)*0.28),
			Vector3(x1-x0,0.21,(z1-z0)*0.40),Color("43768a"),false)
	_solid(name_value + "ServiceCounter",Vector3(back_x+(-1.0 if door_west else 1.0)*2.5,WALK_Y+0.5,door_z-2.4),
		Vector3(1.2,1.0,2.0),Color("c58f53"))

func _street() -> void:
	_stage = Node3D.new()
	_stage.name = "QuayCollectorGraybox"
	root.add_child(_stage)
	_slab("GroundOutsidePilot",-75,38,-245.5,-43,-0.03,Color("586457"))
	_slab("Collector",-12,2,NORTH,SOUTH,ROAD_Y,Color("38454e"))
	_slab("QuayTieOnly",-74,37,-238.5,-225.5,ROAD_Y,Color("4e7776"))
	_slab("WestServiceStreet",-70,-12,-189.5,-182.5,ROAD_Y,Color("535e61"))
	_slab("MarketLoadingBay",-55,-40,-181.0,-177.8,ROAD_Y,Color("cc8264"))
	for z: float in [-91.0,-208.0]:
		_slab("FeederBay",2.0,5.2,z-11.0,z+11.0,ROAD_Y,Color("6ba3a5"))
		_solid("StopShelter_%d" % int(-z),Vector3(6.4,WALK_Y+1.4,z),Vector3(1.15,2.8,5.2),Color("659ab0"),false)
	for bounds: Vector2 in [Vector2(NORTH,CROSS-2.0), Vector2(CROSS+2.0,SOUTH)]:
		_slab("EastWalk",7.0,9.4,bounds.x,bounds.y,WALK_Y,Color("abaaa0"))
		_slab("WestWalk",-15.6,-12.0,bounds.x,bounds.y,WALK_Y,Color("abaaa0"))
	_slab("LiftWalkVerge",9.4,14,-77,-45.0,WALK_Y,Color("abaaa0"))
	_slab("TransferWalkLink",9.4,11.01,-79,-73,WALK_Y,Color("abaaa0"))
	_slab("MarketWalkLink",-15.6,-13.49,-206,-201,WALK_Y,Color("abaaa0"))
	_ramp("WestCurbRamp",-15.59,WALK_Y,-12.0,ROAD_Y,CROSS)
	_ramp("EastCurbRamp",2.0,ROAD_Y,7.01,WALK_Y,CROSS)
	_slab("EastCrossingLanding",7.0,9.4,CROSS-2.0,CROSS+2.0,WALK_Y,Color("abaaa0"))
	for i in range(12):
		var x := -11.6 + i*1.1
		_slab("CrossingStripe",x,x+0.48,CROSS-1.55,CROSS+1.55,ROAD_Y+0.015,Color("e5e6cc"),false)
	for i in range(33):
		var z := SOUTH-2.0-i*4.9
		if absf(z-CROSS) > 2.6:
			_slab("LaneStripe",-5.09,-4.91,z-1,z+1,ROAD_Y+0.012,Color("e7bc72"),false)
	_solid("SouthNoBuildBarrier",Vector3(ROAD_CENTER,0.64,SOUTH),Vector3(14.0,1.12,0.42),Color("d38a60"))
	_solid("QuayTerminus",Vector3(ROAD_CENTER,0.64,-239.3),Vector3(43.0,1.12,0.42),Color("75abc0"))
	_slab("SimulatedHarbor",-100,75,-288,WATER,-0.56,Color("2d708b"),false)
	# Existing rail context is a measured proxy in this fixture, not the full runtime rail.
	_solid("ExistingMLineDeckReference",Vector3(-7,10.72,EXISTING_RAIL_Z),Vector3(118,1.08,6.0),Color("727685"))
	_solid("ExistingMLinePierReference",Vector3(PIER_CENTER.x,5.2,PIER_CENTER.y),Vector3(1.48,10.4,1.58),Color("9c6c63"))
	_solid("ExistingMLineFootingReference",Vector3(PIER_CENTER.x,0.22,PIER_CENTER.y),Vector3(1.74,0.44,1.94),Color("9c6c63"))
	_solid("ExistingLiftLocationReference",Vector3(LIFT_CENTER.x,4.5,LIFT_CENTER.y),Vector3(2.5,9.0,2.5),Color("a58668"))
	# Market stays permeable, with street access plus a second open side.
	_slab("MarketFloor",-44.5,-13.5,-215.0,-191.0,WALK_Y,Color("659381"))
	for x in [-42.0,-16.0]:
		for z in [-213.0,-193.0]:
			_solid("MarketColumn",Vector3(float(x),2.25,float(z)),Vector3(0.48,4.5,0.48),Color("517f76"))
	for x: float in [-38.0,-31.0,-24.0]:
		for z: float in [-211.0,-196.0]:
			_solid("MarketStall",Vector3(x,0.78,z),Vector3(3.5,1.3,2.1),Color("cc9f70"))
	for z: float in [-211.0,-195.0]:
		_solid("MarketCanopy",Vector3(MARKET_CENTER.x,4.6,z),Vector3(31.0,0.20,7.0),Color("527d82"),false)
	_room("TransferConcourse",11.0,27.0,-88.0,-70.0,-76.0,true,4.4)
	_label("NORTH QUAY EXCHANGE",Vector3(-34,6.1,-203),true)
	_label("TRANSFER CONCOURSE",Vector3(31,5.8,-81),true)
	_label("LOADING ONLY",Vector3(-48,1.0,-175),true)
	_label("DIAGONAL ON HOLD",Vector3(-9,2.6,-57),true)
	_label("CENTRAL EXCHANGE M-LINE",Vector3(-4,12.7,EXISTING_RAIL_Z),true)
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("748f9d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e7f5ff")
	env.ambient_light_energy = 0.60
	world_env.environment = env
	_stage.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56,-40,0)
	sun.light_energy = 1.22
	sun.shadow_enabled = true
	_stage.add_child(sun)

func _character(at: Vector3, active: bool = false) -> CharacterBody3D:
	var body := Walker.new() if active else CharacterBody3D.new()
	body.floor_snap_length = 0.38
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.66
	shape.radius = 0.33
	collider.shape = shape
	collider.position.y = 0.83
	body.add_child(collider)
	_stage.add_child(body)
	body.position = at
	return body

func _walk_path(actor: CharacterBody3D, path: Array[Vector2]) -> bool:
	for p in path:
		var target := Vector3(p.x,0.0,p.y)
		var count := 0
		var cap := maxi(270, ceili(Vector2(actor.position.x-p.x,actor.position.z-p.y).length() / 4.5 * 60.0) + 180)
		while Vector2(actor.position.x-p.x,actor.position.z-p.y).length() > 0.12:
			await physics_frame
			var wish := target-actor.position
			wish.y=0.0
			wish=wish.normalized()
			actor.velocity=Vector3(4.5*wish.x, -1.8, 4.5*wish.z)
			actor.move_and_slide()
			count+=1
			if count > cap or actor.position.y < -0.09:
				push_error("Blocked or unsupported walking path at %s toward %s" % [actor.position, p])
				return false
	return true

func _validate_routes() -> bool:
	if NORTH-SOUTH != -164.0 or not is_equal_approx((NORTH-WATER)-10.6,3.4):
		return false
	if not is_equal_approx(ROAD_CENTER+ROAD_WIDTH/2.0,2.0) or not is_equal_approx(ROAD_CENTER-ROAD_WIDTH/2.0,-12.0):
		return false
	var ped := _character(Vector3(8.1, 0.4,-74.0))
	await physics_frame
	var enter_exit: Array[Vector2] = [Vector2(8.1,-76.0),Vector2(19.0,-76.0),Vector2(20.5,-76.0),Vector2(8.1,-76.0),
		Vector2(8.1,-100.0),Vector2(8.1,-145.0),Vector2(8.1,CROSS),Vector2(-14.4,CROSS),
		Vector2(-14.4,-203.0),Vector2(-34.0,-203.0),Vector2(-40.0,-203.0),
		Vector2(-14.4,-203.0),Vector2(-14.4,CROSS),Vector2(8.1,CROSS)]
	if not await _walk_path(ped,enter_exit):
		return false
	ped.queue_free()
	var bus := CharacterBody3D.new()
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(BUS_WIDTH,3.15,BUS_LENGTH)
	shape_node.shape = shape
	bus.add_child(shape_node)
	_stage.add_child(bus)
	bus.position = Vector3(BUS_X,ROAD_Y+3.15/2.0+0.025,-75.0)
	await physics_frame
	var steps := 0
	while bus.position.z > -224.0:
		await physics_frame
		if bus.move_and_collide(Vector3(0,0,-0.5)) != null:
			push_error("Transit vehicle envelope blocked at %s" % bus.position)
			return false
		steps+=1
		if steps > 340:
			return false
	var boundary_hit := bus.move_and_collide(Vector3(0,0,-19.0))
	if boundary_hit == null or boundary_hit.get_collider().get_parent().name != "QuayTerminus":
		push_error("Harbor must remain separated by actual solid boundary")
		return false
	print("QUAY_GRAYBOX_OK walking=concourse-entry-interior-exit+crossing+market-entry-interior-exit bus_m=149 bus_steps=%d water_guard=QuayTerminus inherited_pier=held" % steps)
	return true

func _interactive() -> void:
	for pair in [["fixture_forward",KEY_W],["fixture_back",KEY_S],["fixture_left",KEY_A],["fixture_right",KEY_D]]:
		var event := InputEventKey.new()
		event.physical_keycode = int(pair[1])
		InputMap.add_action(pair[0])
		InputMap.action_add_event(pair[0],event)
	_actor = _character(Vector3(8.2,0.4,-74.0),true)
	_view = Camera3D.new()
	_view.name = "Camera"
	_view.position.y = 1.58
	_actor.add_child(_view)
	_view.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _run() -> void:
	_street()
	var args := OS.get_cmdline_user_args()
	if "--walkway-reference" in args and "--continuous-approach" not in args:
		push_error("Walkway reference requires the same continuous road treatment.")
		quit(3)
		return
	if "--continuous-approach" in args and "--hero-approach" not in args:
		push_error("Continuous surfacing is an opt-in extension of the hero fixture.")
		quit(3)
		return
	if "--hero-approach" in args:
		var hero := HeroApproach.new()
		if not hero.install(_stage,"--hero-wayfinding" in args,"--continuous-approach" in args,"--walkway-reference" in args):
			push_error("Optional photo-PBR quay approach failed its material or topology checks.")
			quit(3)
			return
	if "--walk-test" in args:
		quit(0 if await _validate_routes() else 1)
	elif "--capture" in args:
		var path := args[args.find("--capture")+1] if args.size() > args.find("--capture")+1 else ""
		if path.is_empty() or DisplayServer.get_name() == "headless":
			quit(2)
			return
		var cam := Camera3D.new()
		_stage.add_child(cam)
		cam.position = Vector3(44,185,-108)
		cam.look_at(Vector3(-11,0.0,-153))
		cam.fov = 58.0
		if "--capture-walk" in args:
			cam.position = Vector3(8.0,2.4,-194.2)
			cam.look_at(Vector3(-34,1.6,-203))
			cam.fov = 70.0
		if "--capture-hero" in args:
			cam.position = Vector3(9.0,2.35,-195.0)
			cam.look_at(Vector3(0.5,1.25,-210.0))
			cam.fov = 67.0
		if "--capture-driver-eye" in args:
			cam.position = Vector3(-3.375,1.30,-191.0)
			cam.look_at(Vector3(-3.375,1.30,-220.0))
			cam.fov = 67.0
		if "--capture-stop-close" in args:
			cam.position = Vector3(9.2,1.69,-205.5)
			cam.look_at(Vector3(6.52,2.1,-206.0))
			cam.fov = 67.0
		if "--capture-transition" in args:
			cam.position = Vector3(-3.375,1.30,-145.0)
			cam.look_at(Vector3(-3.375,1.30,-177.0))
			cam.fov = 67.0
		if "--capture-approach" in args:
			cam.position = Vector3(8.4,1.70,-105.0)
			cam.look_at(Vector3(-3.375,0.12,-165.0))
			cam.fov = 67.0
		cam.current = true
		for _i in range(8):
			await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		quit(0 if frame != null and frame.save_png(path) == OK else 1)
	else:
		_interactive()
