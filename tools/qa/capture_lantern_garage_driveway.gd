extends SceneTree
const GARAGE = preload("res://scripts/starter_garage.gd")
const Driveway = preload("res://tools/qa/lantern_garage_driveway_fixture.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(why: String) -> void:
	push_error("LANTERN_DRIVEWAY_CAPTURE: "+why)
	quit(1)

func _release_visual_slab(world: Node3D, garage: StaticBody3D) -> bool:
	# Original swept walkway is a separate visual box, not collision.
	# Preserve every bit outside the exact driveway rectangle. The stock
	# curb remains unchanged; visually completing its cut is another gate.
	var base := world.get_node_or_null("PhotographicSidewalk_-1_-3") as MeshInstance3D
	if base == null or not base.mesh is BoxMesh or not base.position.is_equal_approx(Vector3(-29,.07,-145)):
		return false
	var original := base.mesh as BoxMesh
	if not original.size.is_equal_approx(Vector3(42,.14,42)):
		return false
	var x0 := garage.global_position.x - 4.80
	var x1 := garage.global_position.x + 4.80
	var z0 := garage.global_position.z - Driveway.SPAN
	var z1 := garage.global_position.z
	var rects := [Rect2(-50,-166,42,z0+166),Rect2(-50,z1,42,-124-z1),
		Rect2(-50,z0,x0+50,z1-z0),Rect2(x1,z0,-8-x1,z1-z0)]
	for r: Rect2 in rects:
		var box := BoxMesh.new()
		box.size = Vector3(r.size.x,original.size.y,r.size.y)
		var section := MeshInstance3D.new()
		section.name = "RetainedGarageParcelVisualSlab"
		section.mesh = box
		section.position = Vector3(r.get_center().x,base.position.y,r.get_center().y)
		section.material_override=base.material_override
		world.add_child(section)
	base.hide()
	return true

func _run() -> void:
	var out := OS.get_environment("LANTERN_DRIVEWAY_OUT")
	if not OS.get_user_data_dir().contains("lantern-garage-driveway") or DisplayServer.get_name()=="headless" or (
			not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out)!=OK):
		_fail("Use graphical mode, an isolated lantern-garage-driveway profile, and absolute output")
		return
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	(world.get_node("HUD") as CanvasLayer).visible = false
	world.set_process(false)
	world.set_physics_process(false)
	(world.get("player") as CharacterBody3D).set_physics_process(false)
	var city: Node3D = world.get("city_details")
	city.call("set_focus",GARAGE.entry())
	var garage := city.call("starter_garage",GARAGE.entry()) as StaticBody3D
	if garage == null:
		_fail("Actual garage not streamed")
		return
	var fixture := OS.get_cmdline_user_args().has("--garage-driveway-fixture")
	if fixture:
		if not _release_visual_slab(world,garage):
			_fail("Could not identify exact stock visual parcel slab")
			return
		Driveway.stage(world,garage)
	var clock: Node = world.get("day_night")
	clock.call("set_hour",12.0)
	var car: CharacterBody3D = world.call("_garage_vehicle","street:kestrel_01")
	car.global_position = Vector3(-41.85,.745,-165.17)
	car.rotation.y = PI
	car.set_physics_process(false)
	var camera: Camera3D = world.get("camera")
	camera.fov = 62.0
	for view in [
		["approach",Vector3(-43.93,1.76,-168.40),Vector3(-42,0.72,-158.95)],
		["throat",Vector3(-44.10,1.51,-164.0),Vector3(-39.60,0.20,-159.69)]]:
		camera.global_position = view[1]
		camera.look_at(view[2])
		for i in range(4):
			await process_frame
			await RenderingServer.frame_post_draw
		var file := out.path_join("%s-%s.png" % ["fixture" if fixture else "stock",view[0]])
		if root.get_texture().get_image().save_png(file)!=OK:
			_fail("Framebuffer save failed")
			return
		print("LANTERN_DRIVEWAY_FRAME ",file," ",FileAccess.get_sha256(file))
	quit(0)
