extends SceneTree
## RTX viewport-backed witness: the renderer stores batched North Quay vegetation.
## The comparator leaves all terrain, traffic, flora and save state as loaded by Main.

const TARGET_Z: float = -221.4
const REFERENCE_Z: float = -163.4
const TARGET_X = [-16.7, -14.7, -12.7]

func _initialize() -> void:
	call_deferred("_run")

func _batch_transforms(flora: Node3D, name_value: String) -> Array[Transform3D]:
	for n in flora.get_children():
		# Godot sanitizes the colon in the node name, so identify the true material batch.
		if n is MultiMeshInstance3D and n.material_override == flora.get("_materials").get(name_value):
			var poses: Array[Transform3D] = []
			for i in n.multimesh.instance_count:
				poses.append(n.multimesh.get_instance_transform(i))
			return poses
	return []

func _find(poses: Array[Transform3D], x: float, z: float) -> Array[Transform3D]:
	var group: Array[Transform3D] = []
	for at in poses:
		if absf(at.origin.x-x)<0.012 and absf(at.origin.z-z)<0.37:
			group.append(at)
	return group

func _run() -> void:
	var output := OS.get_environment("QUAY_REVIEW_OUT")
	if not output.is_absolute_path() or not OS.get_user_data_dir().contains("quay-street-review") or DisplayServer.get_name()=="headless":
		push_error("Use graphical mode and disposable quay-street-review profile and output.")
		quit(2)
		return
	var baseline := OS.get_cmdline_user_args().has("--baseline")
	root.get_node("GameSession").set("boot_menu_shown",true)
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	world.set_process(false)
	world.set_physics_process(false)
	var city := world.get_node("CityDetails")
	city.set_process(false)
	for z in [-4,-3]:
		for x in [-2,-1,0]:
			city.call("_load_block",Vector2i(x,z))
	var market: Node3D = city.get("_loaded").get(Vector2i(-1,-4))
	if market == null or market.get_node_or_null("MarketCounter_-9_-6") == null:
		quit(3)
		return
	for layer in ["HUD","GameMenus"]:
		world.get_node(layer).hide()
	world.get("day_night").set("paused",true)
	world.get("day_night").call("set_hour",12.5)
	var camera: Camera3D = world.get("camera")
	camera.current = true
	var player: CharacterBody3D = world.get("player")
	player.set_physics_process(false)
	var flora: Node3D = world.get("flora")
	var dirt := _batch_transforms(flora,"SOIL")
	var crowns := _batch_transforms(flora,"SHRUB")
	var pots := _batch_transforms(flora,"POT")
	var flowers := _batch_transforms(flora,"FLOWER_GOLD")
	if dirt.is_empty() or crowns.is_empty() or pots.is_empty() or flowers.is_empty():
		push_error("Could not read actual procedural flora batches.")
		quit(4)
		return
	for z: float in [TARGET_Z,REFERENCE_Z]:
		for x: float in TARGET_X:
			var s := _find(dirt,x,z)
			var c := _find(crowns,x,z)
			var k := _find(pots,x,z)
			var f := _find(flowers,x,z)
			if s.size()!=1 or c.size()!=1 or k.size()!=1 or f.size()!=1:
				push_error("Expected exactly one pot, soil, crown and flower at %s:%s." % [x,z])
				quit(5)
				return
			var soil_top := s[0].origin.y+s[0].basis.y.y*0.5
			var pot_top := k[0].origin.y+k[0].basis.y.y*0.5
			var root_bottom := c[0].origin.y-c[0].basis.y.y*0.5
			var clearance := root_bottom-soil_top
			var want := .0684 if baseline or z==REFERENCE_Z else -.0266
			if absf(clearance-want)>0.001 or absf(soil_top-pot_top-.05)>0.001 or (
					not c[0].origin.is_equal_approx(Vector3(s[0].origin.x,c[0].origin.y,s[0].origin.z))) or (
					absf(f[0].origin.y-c[0].origin.y-.3416)>0.001):
				push_error("Unexpected pot morphology %s:%s gap=%s" % [x,z,clearance])
				quit(6)
				return
			print("QUAY_PLANTER_CONTACT x=", x, " z=", c[0].origin.z, " gap_mm=", clearance*1000.0)
	print("QUAY_PLANTER_OK market=",TARGET_Z," untouched_reference=",REFERENCE_Z," counts=",pots.size(),"/",dirt.size(),"/",crowns.size(),"/",flowers.size())
	var phase := "base" if baseline else "fixed"
	for shot: Array in [
		["close",Vector3(-11.2,1.32,-224.9),Vector3(-14.7,.87,-221.42),62.0],
		["approach",Vector3(-7.3,1.62,-225.0),Vector3(-29,4.7,-215.2),57.0],
	]:
		camera.global_position = shot[1]
		camera.look_at(shot[2])
		camera.fov = shot[3]
		for i in range(4):
			await process_frame
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_png(output.path_join(phase+"-"+shot[0]+".png")) != OK:
			quit(7)
			return
		print("QUAY_PLANTER_FRAME ",phase,"-",shot[0]," size=",image.get_size())
	quit()
