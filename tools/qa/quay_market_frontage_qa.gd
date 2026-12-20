extends "res://tools/qa/quay_live_placement_proof.gd"
## Actual Main, actual controls, actual market. No alternate road or ramp.
const FRONTAGE_WIDTH = 2.40
const FRONTAGE_Z = -203.0
const CROSSING_Z = -195.30
const EGRESS_X = -45.4
# At the eastern support line of the real pavilion, behind the roof edge.
const PAVILION_POST_X = -16.0
const LANDING_INNER_X = -18.5

var _qa_camera: Camera3D
var _info: Label
var _current_goal := 0
var _goals: Array = []
var _walk_actor: CharacterBody3D

func _initialize() -> void:
	call_deferred("_frontage")

func _check_leg(from: Vector2, to: Vector2) -> Dictionary:
	var delta := to-from
	var steps := ceili(delta.length()/.40)
	var shape := BoxShape3D.new()
	shape.size = Vector3(FRONTAGE_WIDTH,1.80,.41)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var basis := Basis(Vector3.UP,atan2(delta.x,delta.y))
	var hits: Dictionary = {}
	var surface_misses := 0
	for i in range(steps+1):
		var p := from.lerp(to,float(i)/maxi(steps,1))
		query.transform = Transform3D(basis,Vector3(p.x,1.04,p.y))
		for item: Dictionary in _space.intersect_shape(query,64):
			var body := item.get("collider") as StaticBody3D
			if body != null:
				hits[str(body.get_path())] = [p.x,p.y]
		for offset: float in [-1.18,0.0,1.18]:
			var ground := p + delta.normalized().orthogonal()*offset
			var sample := _surface(ground.x,ground.y)
			if not sample.get("hit",false):
				surface_misses += 1
	return {"stations":steps+1,"floor_rays":3*(steps+1),"static_blocks":hits,"floor_misses":surface_misses}

func _skin(owner: Node3D, name_value: String, rect: Rect2, y: float, mat: Material) -> void:
	var a := Vector3(rect.position.x,y,rect.position.y)
	var b := Vector3(rect.end.x,y,rect.position.y)
	var c := Vector3(rect.end.x,y,rect.end.y)
	var d := Vector3(rect.position.x,y,rect.end.y)
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(mat)
	for p: Vector3 in [a,b,c,a,c,d]:
		builder.set_normal(Vector3.UP)
		builder.set_uv(Vector2(p.x,p.z)/3.5)
		builder.add_vertex(p)
	var skin := MeshInstance3D.new()
	skin.name = name_value
	skin.mesh = builder.commit()
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	owner.add_child(skin)

func _add_frontage() -> bool:
	var slab := _world.get_node_or_null("PhotographicSidewalk_-1_-4") as MeshInstance3D
	var box := slab.mesh as BoxMesh if slab != null else null
	if box == null or not slab.material_override is StandardMaterial3D or slab.get_child_count()!=0:
		return false
	var original := slab.material_override as StandardMaterial3D
	if not original.uv1_triplanar or not original.uv1_world_triplanar:
		return false
	var path := Node3D.new()
	path.name = "DisposableMarketFrontageFinish"
	_world.add_child(path)
	var warm := original.duplicate() as StandardMaterial3D
	warm.albedo_color = original.albedo_color.lerp(Color("c1b4a1"),.22)
	var edge := original.duplicate() as StandardMaterial3D
	edge.albedo_color = original.albedo_color.lerp(Color("717774"),.33)
	var height := slab.global_position.y+box.size.y*.5
	if absf(height-.14)>.001:
		return false
	# Only skin the existing sidewalk / actual pavilion aisle. The publicly
	# usable route is left physically unchanged. No paint on the actual road.
	var aisle := Rect2(-44.4,FRONTAGE_Z-1.12,28.88,2.24)
	var street_link := Rect2(-15.52,FRONTAGE_Z-1.12,2.24,8.72)
	var world_slab := Rect2(slab.global_position.x-box.size.x*.5,slab.global_position.z-box.size.z*.5,box.size.x,box.size.z)
	if not world_slab.encloses(aisle) or not world_slab.encloses(street_link):
		return false
	# A single concrete pour runs in from the sidewalk. Its contraction seam
	# follows the existing post line, not an applied band across the entry.
	var landing := Rect2(LANDING_INNER_X,aisle.position.y,aisle.end.x-LANDING_INNER_X,aisle.size.y)
	if LANDING_INNER_X <= aisle.position.x or PAVILION_POST_X <= LANDING_INNER_X or PAVILION_POST_X >= aisle.end.x:
		return false
	var landing_concrete := original.duplicate() as StandardMaterial3D
	landing_concrete.albedo_color = original.albedo_color.lerp(Color("a8a6a1"),.29)
	var landing_joint := landing_concrete.duplicate() as StandardMaterial3D
	landing_joint.albedo_color = landing_concrete.albedo_color.darkened(.20)
	var finish_y := height+.0015
	_skin(path,"InheritedAisleConcrete",Rect2(aisle.position,Vector2(landing.position.x-aisle.position.x,aisle.size.y)),finish_y,warm)
	_skin(path,"CastConcreteMarketLanding",landing,finish_y,landing_concrete)
	# Millimetre render bias only; the visible joints carry no collision.
	_skin(path,"PavilionPostContractionJoint",Rect2(PAVILION_POST_X-.009,aisle.position.y,.018,aisle.size.y),finish_y+.001,landing_joint)
	for z: float in [aisle.position.y+.08,aisle.end.y-.08]:
		_skin(path,"LandingEdgeContractionJoint",Rect2(landing.position.x,z-.0075,landing.size.x,.015),finish_y+.001,landing_joint)
	_skin(path,"InheritedApproachConcrete",street_link,height+.0015,warm)
	# Quiet saw-cut texture, not a luminous runway or public route changes.
	for x: float in [-40.0,-35.2,-30.5,-25.8,-21.2]:
		_skin(path,"AisleControlJoint",Rect2(x-.012,FRONTAGE_Z-1.00,.024,2.0),height+.0025,edge)
	for z: float in [-200.7,-197.4]:
		_skin(path,"ApproachControlJoint",Rect2(-15.39,z-.012,1.98,.024),height+.0025,edge)
	return path.find_children("*","CollisionObject3D",true,false).is_empty()

func _set_review_camera(mesh_mode: bool, threshold_close: bool) -> void:
	_qa_camera = Camera3D.new()
	_qa_camera.name = "MarketFrontageQACamera"
	_world.add_child(_qa_camera)
	_qa_camera.fov = 67.0
	_qa_camera.current = true
	if mesh_mode:
		_qa_camera.global_position = Vector3(-12.9,2.05,FRONTAGE_Z+3.1)
		_qa_camera.look_at(Vector3(-33.0,1.10,FRONTAGE_Z))
		if threshold_close:
			_qa_camera.global_position = Vector3(-12.65,1.68,FRONTAGE_Z+1.12)
			_qa_camera.look_at(Vector3(-18.7,.10,FRONTAGE_Z))

func _update_walk_camera() -> void:
	if Input.is_physical_key_pressed(KEY_ESCAPE):
		quit()
		return
	var at := _walk_actor.global_position
	_qa_camera.global_position = at+Vector3(0.0,2.15,5.3)
	_qa_camera.look_at(at+Vector3(0,.8,-1.3))
	if _current_goal<_goals.size() and Vector2(at.x,at.z).distance_to(_goals[_current_goal][1])<1.20:
		_current_goal+=1
	var status := "Walk complete, both market entrances reached."
	if _current_goal<_goals.size():
		var target: Vector2 = _goals[_current_goal][1]
		status = "%s · %dm  (X %.1f, Z %.1f)" % [_goals[_current_goal][0],
			roundi(Vector2(at.x,at.z).distance_to(target)),target.x,target.y]
	_info.text = "NORTH QUAY • local frontage walk   |   WASD move  •  ESC closes\n"+status

func _frontage() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("quay-placement-audit"):
		_fail("Requires disposable quay-placement-audit user profile")
		return
	var args := OS.get_cmdline_user_args()
	if not "--verify" in args and not "--walk" in args and not "--capture" in args:
		_fail("Select --verify, --walk, or --capture PATH")
		return
	var session := root.get_node_or_null("GameSession")
	if session == null:
		_fail("GameSession missing")
		return
	session.set("boot_menu_shown",true)
	var main := load("res://scenes/main.tscn") as PackedScene
	_world = main.instantiate()
	root.add_child(_world)
	_world.set_process(false)
	_world.set_physics_process(false)
	_world.set_process_input(false)
	_world.set_process_unhandled_input(false)
	_city = _world.get_node("CityDetails")
	_city.set_process(false)
	for z in [-4,-3]:
		for x in [-2,-1,0]:
			_city.call("_load_block",Vector2i(x,z))
	var market := (_city.get("_loaded") as Dictionary).get(Vector2i(-1,-4)) as Node3D
	if market == null or market.get_node_or_null("MarketCounter_-9_-6") == null:
		_fail("The original North Quay market stock witness is missing")
		return
	await physics_frame
	await physics_frame
	_space = _world.get_world_3d().direct_space_state
	var sections := [
		[Vector2(8.2,CROSSING_Z),Vector2(-14.4,CROSSING_Z), "east-west crossing"],
		[Vector2(-14.4,CROSSING_Z),Vector2(-14.4,FRONTAGE_Z), "west walk"],
		[Vector2(-14.4,FRONTAGE_Z),Vector2(EGRESS_X,FRONTAGE_Z), "real open market and opposite side"],
	]
	var clearance := {}
	for section: Array in sections:
		var probe := _check_leg(section[0],section[1])
		clearance[section[2]] = probe
		if not probe["static_blocks"].is_empty() or int(probe["floor_misses"])!=0:
			print("QUAY_FRONTAGE_CLEARANCE ",JSON.stringify(clearance))
			_fail("Retained city geometry obstructed the sampled 2.4m route")
			return
	if "--baseline" not in args and not _add_frontage():
		_fail("Approved original concrete owner or frontage skin extent changed")
		return
	_walk_actor = _world.get("player") as CharacterBody3D
	_walk_actor.set("input_blocked",false)
	_walk_actor.set("camera_yaw",0.0)
	_walk_actor.global_position = Vector3(9.4,1.15,CROSSING_Z)
	_walk_actor.velocity = Vector3.ZERO
	_goals = [["cross to the west walk",Vector2(-14.4,CROSSING_Z)],["go to the market frontage",Vector2(-14.4,FRONTAGE_Z)],
		["enter the original market aisle",Vector2(-29,FRONTAGE_Z)],["walk out the opposite opening",Vector2(EGRESS_X,FRONTAGE_Z)],
		["return through the original aisle",Vector2(-29,FRONTAGE_Z)],["leave by the street side",Vector2(-14.4,FRONTAGE_Z)],
		["return to the surveyed crossing",Vector2(-14.4,CROSSING_Z)],["cross to the east walk",Vector2(8.2,CROSSING_Z)]]
	for layer: String in ["HUD","GameMenus"]:
		var ui := _world.get_node_or_null(layer) as CanvasLayer
		if ui!=null:
			ui.hide()
			ui.process_mode=Node.PROCESS_MODE_DISABLED
	if "--verify" in args:
		for settle in range(48):
			await physics_frame
		var approach := await _navigate(_walk_actor,Vector2(8.2,CROSSING_Z))
		if not approach.get("reached",false):
			_fail("Real player could not establish normal walking approach")
			return
		var result := {}
		for goal: Array in _goals:
			var walked := await _navigate(_walk_actor,goal[1])
			result[goal[0]] = walked
			if not walked.get("reached",false) or walked["floor_frames"]!=walked["frames"]:
				print("QUAY_FRONTAGE_WALK ",JSON.stringify(result))
				_fail("Actual player did not complete the frontage walk")
				return
		print("QUAY_FRONTAGE_OK collision=original width_m=2.4 walk_legs=8 clearance=%s witness=%s" %
			[JSON.stringify(clearance),JSON.stringify(result)])
		quit()
		return
	if DisplayServer.get_name()=="headless":
		_fail("Native display is required for frontage walk/capture")
		return
	var clock: Node = _world.get("day_night")
	clock.set("paused",true)
	clock.call("set_hour",12.5)
	_set_review_camera("--capture" in args,"--threshold-close" in args)
	if "--capture" in args:
		var index := args.find("--capture")+1
		if index>=args.size() or args[index].is_empty():
			_fail("Missing output path")
			return
		for i in range(2):
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		if shot==null or shot.is_empty() or shot.save_png(args[index])!=OK:
			_fail("Native viewport could not write the frontage capture")
			return
		print("QUAY_FRONTAGE_CAPTURE_OK original_road=true baseline=%s threshold_close=%s" % [str("--baseline" in args),str("--threshold-close" in args)])
		quit()
	else:
		var banner := CanvasLayer.new()
		root.add_child(banner)
		_info=Label.new()
		_info.position=Vector2(24,24)
		_info.add_theme_font_size_override("font_size",22)
		banner.add_child(_info)
		process_frame.connect(_update_walk_camera)
