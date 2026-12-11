extends SceneTree
## Actual Main + one isolated, versioned market route preview. Never changes the
## production road graph, AI, radar, engine launch defaults or save schema.
const ROUTE_ID = "morrow-north-quay-market-r1"
const ROAD_Z = Vector4(-180.0,-192.0,-220.0,-232.0)
const ROAD_TOP = 0.024
const FOUNDATION = -0.080
var _world: Node3D
var _placement: Node3D
var _camera: Camera3D
var _capture_path := ""

func _initialize() -> void:
	call_deferred("_run")

func _end(reason: String) -> void:
	push_error("QUAY_ROUTE_PREVIEW_INVALID: " + reason)
	quit(1)

func _x(z: float) -> float:
	if z > ROAD_Z.y:
		return -5.0*smoothstep(ROAD_Z.x,ROAD_Z.y,z)
	if z < ROAD_Z.z:
		return -5.0*smoothstep(ROAD_Z.w,ROAD_Z.z,z)
	return -5.0

func _surface_y(z: float) -> float:
	var edge := minf(absf(z-ROAD_Z.x),absf(z-ROAD_Z.w))
	return lerpf(0.010,ROAD_TOP,clampf(edge/4.0,0.0,1.0))

func _paint(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.93
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _strip(id: String, from: float, stop: float, offset: float, width: float, material: Material, lift: float = 0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var count := ceili(absf(from-stop))
	for i in range(count):
		var z0 := lerpf(from,stop,float(i)/count)
		var z1 := lerpf(from,stop,float(i+1)/count)
		var x0 := _x(z0)+offset
		var x1 := _x(z1)+offset
		var a := Vector3(x0-width/2.0,_surface_y(z0)+lift,z0)
		var b := Vector3(x0+width/2.0,a.y,z0)
		var c := Vector3(x1-width/2.0,_surface_y(z1)+lift,z1)
		var e := Vector3(x1+width/2.0,c.y,z1)
		for v: Vector3 in [a,b,c,b,e,c]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x,v.z)/5.0)
			st.add_vertex(v)
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_placement.add_child(node)

func _pavement() -> StandardMaterial3D:
	var mat := _paint(Color("6f777b"))
	var image := Image.load_from_file(ProjectSettings.globalize_path("res://assets/pbr/polyhaven/bitumen_diffuse_2k.jpg"))
	if image != null and not image.is_empty():
		image.generate_mipmaps()
		mat.albedo_texture = ImageTexture.create_from_image(image)
	return mat

func _dressing() -> void:
	# The whole 14 m fixture cannot extend into the ties: its old masts would
	# collide. Mask/route only the two proven lanes in this bounded QA witness.
	_strip("WearingCourse",ROAD_Z.x,ROAD_Z.w,0.0,6.5,_pavement())
	var edge := _paint(Color("333e43"))
	var warm := _paint(Color("e9d3a8"))
	var white := _paint(Color("e3e0d1"))
	# Flush pavement edges, not raised or collidable unfinished curb ramps.
	for side: float in [-1.0,1.0]:
		_strip("FlushRibbon",ROAD_Z.y-3.5,ROAD_Z.z,side*3.34,0.18,edge,0.003)
	for z: float in [-185,-201,-208,-218,-225]:
		_strip("CenterlineDash",z,z-2.0,0.0,0.12,warm,0.004)
	# Existing crossing runs east/west, so real crossing bars lie in near
	# travel direction rather than painting across the market threshold.
	for offset: float in [-2.75,-2.20,-1.65,-1.10,-0.55,0.0,0.55,1.10,1.65,2.20,2.75]:
		_strip("MarketZebra", -192.1,-194.1,offset,0.26,white,0.005)

func _configure_reference(clock: Node, args: PackedStringArray) -> bool:
	clock.set("paused",true)
	clock.call("set_hour",12.5)
	if "--dusk-wet" not in args:
		return true
	if _capture_path.is_empty() and DisplayServer.get_name() != "headless":
		return false
	# Advance the original weather integrator in fixed steps under a locked
	# sky clock. No time-dependent rain settling or renderer-rate drift
	# between the two photos; production never enters this branch.
	clock.set_process(false)
	var road := _world.get_node_or_null("PhotoRoadNetwork/DryPhotographicAsphalt") as MeshInstance3D
	var material := road.material_override as StandardMaterial3D if road != null else null
	if material == null:
		return false
	var rough_before := material.roughness
	clock.call("set_hour",19.25)
	if not bool(clock.call("set_weather","rain")):
		return false
	for i in range(8):
		clock.call("_process",0.25)
	var film: float = clock.call("surface_film")
	var rough_after := material.roughness
	if not is_equal_approx(film,.74) or rough_after >= rough_before-.02:
		return false
	print("QUAY_DUSK_WET_OK hour=19.25 weather=rain water_film=%.3f road_roughness_before=%.4f road_roughness_after=%.4f baseline=%s" % [
		film,rough_before,rough_after,str("--baseline" in args)])
	return true

func _run() -> void:
	var user_dir := OS.get_user_data_dir().replace("\\","/")
	if not user_dir.contains("quay-placement-audit"):
		_end("Use separate QA user dir containing quay-placement-audit.")
		return
	var args := OS.get_cmdline_user_args()
	if "--capture" in args and args.size() > args.find("--capture")+1:
		_capture_path = args[args.find("--capture")+1]
	var main := load("res://scenes/main.tscn") as PackedScene
	if main == null:
		_end("Original Main scene missing")
		return
	# In the disposable QA session, suppress the title menu before Main's
	# _ready changes its environmental visibility. This never writes a save.
	var session := root.get_node_or_null("GameSession")
	if session == null:
		_end("Isolated GameSession autoload missing")
		return
	session.set("boot_menu_shown", true)
	_world = main.instantiate()
	root.add_child(_world)
	_world.set_process(false)
	_world.set_physics_process(false)
	var city := _world.get_node_or_null("CityDetails")
	if city == null:
		_end("Live CityDetails missing")
		return
	city.set_process(false)
	for z in [-4,-3]:
		for x in [-2,-1,0]:
			city.call("_load_block",Vector2i(x,z))
	var market := (city.get("_loaded") as Dictionary).get(Vector2i(-1,-4)) as Node3D
	if market == null or market.get_node_or_null("MarketCounter_-9_-6") == null:
		_end("Not the original North Quay market")
		return
	await physics_frame
	await physics_frame
	var space := _world.get_world_3d().direct_space_state
	for i in range(53):
		var z := ROAD_Z.x-float(i)
		for offset: float in [-1.625,1.625]:
			var x := _x(z)+offset
			var ray := PhysicsRayQueryParameters3D.create(Vector3(x,0.10,z),Vector3(x,-0.2,z),1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or absf(float(hit.position.y)-FOUNDATION) > 0.012:
				_end("Placement lost support at X=%f Z=%f." % [x,z])
				return
	if not is_zero_approx(_x(ROAD_Z.x)) or not is_zero_approx(_x(ROAD_Z.w)):
		_end("Preview edge must rejoin the inherited center at both endpoints.")
		return
	_placement = Node3D.new()
	_placement.name = "NorthQuayRoutePreview"
	_placement.set_meta("local_preview_edge",ROUTE_ID)
	_placement.set_meta("qa_only",true)
	var reference_line := PackedVector3Array()
	for i in range(53):
		var z := ROAD_Z.x-float(i)
		reference_line.append(Vector3(_x(z),_surface_y(z),z))
	_placement.set_meta("centerline",reference_line)
	_placement.set_meta("legacy_anchors",[Vector2(0.0,ROAD_Z.x),Vector2(0.0,ROAD_Z.w)])
	_world.add_child(_placement)
	if "--visual-swap" in args and "--baseline" not in args:
		if _capture_path.is_empty():
			_end("Owned-surface QA is capture-only; no driveable visual substitute.")
			return
		var owner := preload("res://tools/qa/quay_market_visual_swap.gd").new()
		if not owner.apply(_world,_placement):
			_end("Could not identify exact legacy asphalt, landing and two edges/four dashes; no render replacements were applied.")
			return
	elif "--baseline" not in args:
		_dressing()
	var actor := _world.get("player") as CharacterBody3D
	actor.global_position = Vector3(8.2,1.15,-193)
	actor.set("input_blocked",false)
	actor.set("camera_yaw",0.0)
	for layer: String in ["HUD","GameMenus"]:
		var ui := _world.get_node_or_null(layer) as CanvasLayer
		if ui != null:
			ui.hide()
	var clock: Node = _world.get("day_night")
	if not _configure_reference(clock,args):
		_end("Requested dusk/wet reference could not establish the original rain surface film in capture-only QA.")
		return
	_camera = _world.get("camera")
	_camera.current = true
	_camera.fov = 67.0
	_camera.global_position = Vector3(6.8,11.0,-182.0)
	_camera.look_at(Vector3(-14.5,0.0,-207.0))
	if "--crossing-eye" in args:
		_camera.global_position = Vector3(-3.375,1.31,-188.0)
		_camera.look_at(Vector3(-5.0,1.15,-204.0))
	if "--crossing-foot" in args:
		_camera.global_position = Vector3(1.65,1.70,-194.65)
		_camera.look_at(Vector3(-7.2,0.36,-195.3))
	print("QUAY_ROUTE_PREVIEW_OK id=%s edge_m=28 tie_each_m=12 support_rays=106 baseline=%s" % [ROUTE_ID,str("--baseline" in args)])
	if DisplayServer.get_name() == "headless":
		quit()
		return
	if not _capture_path.is_empty():
		for i in range(2):
			await process_frame
		await RenderingServer.frame_post_draw
		var viewport_frame := root.get_texture().get_image()
		if viewport_frame == null or viewport_frame.is_empty() or viewport_frame.save_png(_capture_path) != OK:
			_end("Cannot save the rendered QA preview")
			return
		print("QUAY_ROUTE_PREVIEW_CAPTURE_OK " + _capture_path)
		quit()
