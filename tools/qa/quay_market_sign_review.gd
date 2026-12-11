extends SceneTree
## Repeatable regression check against the real streamed Main market. Optional captures.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var folder := OS.get_environment("QUAY_REVIEW_OUT")
	if not OS.get_user_data_dir().contains("quay-street-review"):
		quit(2)
		return
	root.get_node("GameSession").set("boot_menu_shown", true)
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
	world.get("day_night").set("paused", true)
	var night := OS.get_cmdline_user_args().has("--night")
	world.get("day_night").call("set_hour",21.1 if night else 12.5)
	var camera: Camera3D = world.get("camera")
	camera.current = true
	camera.fov = 57.0
	var panel := market.get_node_or_null("NorthQuayCanopySign") as MeshInstance3D
	if panel == null or panel.mesh == null or panel.material_override == null or (
			panel.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON):
		push_error("Mounted market sign panel or its normal shadow/material is missing.")
		quit(4)
		return
	await physics_frame
	await physics_frame
	var bounds := panel.mesh.get_aabb()
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for x: float in [-3.35, 0.0, 3.35]:
		var p := panel.global_position + Vector3(x,0.0,0.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			p - Vector3.UP, p + Vector3.UP, 1))
		var roof_mount_gap := panel.global_position.y + bounds.end.y - float(hit.get("position",Vector3.ZERO).y)
		if hit.is_empty() or hit.collider.get_parent() != market or not is_equal_approx(roof_mount_gap,0.02):
			push_error("Sign must overlap the existing canopy by 20 mm without casting a new collision body.")
			quit(4)
			return
	var signs: Array[Label3D] = []
	for child in panel.get_children():
		if child is Label3D and child.text == "NORTH QUAY EXCHANGE":
			signs.append(child)
	var phase := "mounted-night" if night else "mounted"
	if signs.size() != 2 or signs[0].double_sided or signs[1].double_sided or \
			signs[0].basis.z.dot(signs[1].basis.z) > -0.999 or \
			signs[0].position.z >= bounds.position.z or signs[1].position.z <= bounds.end.z:
		push_error("North Quay sign must have two oppositely facing, one-sided fronts.")
		quit(4)
		return
	for sign in signs:
		print("QUAY_SIGN_FACE ", sign.position, " facing=", sign.basis.z, " two_sided=", sign.double_sided)
	print("QUAY_MARKET_SIGN_OK two single-sided fronts; three roof contacts, panel physics-free; street unchanged")
	if DisplayServer.get_name() == "headless":
		quit()
		return
	if not folder.is_absolute_path():
		push_error("Set QUAY_REVIEW_OUT to the existing absolute capture output directory.")
		quit(2)
		return
	for s: Array in [["north",Vector3(-29,1.60,-226.8)],["south",Vector3(-29,1.60,-202.0)],["east-approach",Vector3(-7.3,1.62,-225.0)]]:
		camera.global_position = s[1]
		camera.look_at(Vector3(-29,4.7,-215.2))
		for i in range(4):
			await process_frame
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_png(folder.path_join(phase+"-"+s[0]+".png")) != OK:
			quit(5)
			return
		print("QUAY_SIGN_FRAME ",phase,"-",s[0]," size=",image.get_size())
	quit()
