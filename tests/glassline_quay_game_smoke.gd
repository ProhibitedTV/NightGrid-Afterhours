extends SceneTree
## Exercises the real streamed city, unchanged storefront controller and actual collision.
const VenueCatalog = preload("res://scripts/venue_system.gd")
const ClothingCatalog = preload("res://scripts/clothing_store.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _expect(value: bool, note: String) -> void:
	if not value:
		failures.append(note)
		push_error(note)

func _run() -> void:
	create_timer(45.0).timeout.connect(func():
		push_error("Quay smoke timeout")
		quit(2))
	var scene := load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		quit(1)
		return
	var world := scene.instantiate() as Node3D
	root.add_child(world)
	await process_frame
	if not world.has_node("GameMenus"):
		push_error("Game world did not initialize")
		quit(1)
		return
	world.get_node("GameMenus").call("hide_for_game")
	world.get_node("HUD").hide()
	world.get_node("SurfaceTraffic").process_mode = Node.PROCESS_MODE_DISABLED
	var city: Node3D = world.get("city_details")
	var player: CharacterBody3D = world.get("player")
	var front := Vector3(134.5, 0.15, -101.88)
	for venue in VenueCatalog.VENUES:
		_expect(not (int(venue["ix"]) == 2 and int(venue["iz"]) == -2 and int(venue["side"]) == 0),
			"Quay cannot overlay a story or interactive venue")
	_expect(ClothingCatalog.for_lot(Vector2i(2, -2), 0).is_empty(), "Quay cannot shadow an existing clothing shop")
	var live_venues: Node3D = world.get("venue_system")
	var afterimage: Vector3 = live_venues.call("venue_position", "afterimage")
	_expect(absf(afterimage.x - 76.5) < .025, "Afterimage Lounge retains its original independent address")
	var approach := front + Vector3(0, .65, -2.2)
	player.global_position = approach
	city.call("set_focus", approach)
	for frame in range(18):
		await physics_frame
	var model := city.find_child("GlasslineQuayCoffee", true, false) as Node3D
	var enabled := "--glassline-quay-pilot" in OS.get_cmdline_user_args()
	_expect((model != null) == enabled, "Exactly one pilot must mount when enabled")
	var lot: Node3D = null
	for node in city.find_children("WalkInLot_0", "StaticBody3D", true, false):
		if node.global_position.distance_to(front) < .025:
			lot = node
			break
	_expect(lot != null, "Real city building must retain its existing entrance")
	if lot == null:
		quit(1)
		return
	_expect(city.find_children("GlasslineQuayCoffee", "Node3D", true, false).size() == int(enabled), "Pilot must not appear on any other lot")
	var door := lot.get_node("EntryDoor") as AnimatableBody3D
	var door_art := door.get_node_or_null("FittedDoorArt") as Node3D
	_expect((door_art != null) == enabled, "Only Quay installs the authored door leaf")
	_expect(door.get_node("DoorLeaf").visible != enabled, "Legacy leaf is visible only without the pilot")
	_expect(lot.call("door_handle_anchor").is_finite() and not (enabled and door.has_node("InteractionHandle") and door.get_node("InteractionHandle").visible), "Door handle reach remains valid without duplicate art")
	var fitted_bounds := AABB()
	var door_meshes := 0
	if door_art != null:
		for child in door_art.find_children("*", "MeshInstance3D", true, false):
			var mesh := child as MeshInstance3D
			var aabb := door_art.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			fitted_bounds = aabb if door_meshes == 0 else fitted_bounds.merge(aabb)
			door_meshes += 1
		_expect(door_meshes >= 1 and door_meshes <= 4, "Door art must have bounded draw ownership")
		_expect(fitted_bounds.position.x >= -2.72 and fitted_bounds.end.x <= 0.0
			and fitted_bounds.position.y >= 0.0 and fitted_bounds.end.y <= 2.95
			and fitted_bounds.position.z >= -.11 and fitted_bounds.end.z <= .11,
			"Door art must fit the original hinge envelope with handle allowance")
		print("QUAY_DOOR_MESHES ", door_meshes, " BOUNDS ", fitted_bounds)
	var space := world.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(front + Vector3(0, 1.2, -1.8), front + Vector3(0, 1.2, 1.8), 1, [player.get_rid()])
	_expect(space.intersect_ray(ray).get("collider") == door, "Original closed door must remain solid")
	_expect(door.call("request_toggle"), "Door interaction must work")
	for frame in range(43):
		await physics_frame
	_expect(float(door.call("openness")) > .97, "Door must swing open")
	_expect(space.intersect_ray(ray).is_empty(), "Door approach and threshold must stay physically clear")
	if door_art != null:
		_expect(door_art.global_basis.is_equal_approx(door.global_basis), "Authored door must swing with the gameplay hinge")
	door.call("restore_open", false)
	if model != null:
		_expect(model.global_position.distance_to(front) < .025, "Studio mount must agree with actual wall plane")
		var bounds := AABB()
		var count := 0
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = node.transform * node.get_aabb()
			bounds = box if count == 0 else bounds.merge(box)
			count += 1
		_expect(count >= 6 and count <= 14, "Pilot must use bounded batched art")
		_expect(bounds.position.z >= -.85 and bounds.end.z < .02, "No whole-block geometry or lobby intrusion")
		_expect(bounds.position.x > -1.9 and bounds.end.x < 4.10, "Artwork must not overlap adjacent storefronts")
		var triangles := 0
		var opening_hits := 0
		# Per-triangle, not per-material bounds: the same canvas/ivory
		# groups span both an exterior awning and props in the side display.
		var opening := AABB(Vector3(-1.39, .03, -.85), Vector3(2.78, 3.01, .85))
		for child in model.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := child as MeshInstance3D
			for surface in range(mesh_node.mesh.get_surface_count()):
				var arrays := mesh_node.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var entries := indices.size() if not indices.is_empty() else vertices.size()
				for j in range(0, entries, 3):
					var a := mesh_node.transform * vertices[j if indices.is_empty() else indices[j]]
					var b := mesh_node.transform * vertices[j+1 if indices.is_empty() else indices[j+1]]
					var c := mesh_node.transform * vertices[j+2 if indices.is_empty() else indices[j+2]]
					var lo := a.min(b).min(c)
					var hi := a.max(b).max(c)
					if AABB(lo - Vector3.ONE * .0001, hi - lo + Vector3.ONE * .0002).intersects(opening):
						opening_hits += 1
					triangles += 1
		_expect(triangles <= 7000 and triangles > 0, "One storefront must remain under its mesh budget")
		_expect(opening_hits == 0, "Authored artwork must not crowd the clear doorway")
		print("QUAY_BUDGET ", triangles, " opening_triangles=", opening_hits)
		print("QUAY_MOUNT ", model.global_position, " BOUNDS ", bounds, " MATERIAL_BATCHES ", count)
	var street_wall := city.find_child("GlasslineQuayStreetWall", true, false) as Node3D
	_expect((street_wall != null) == enabled, "Only the Quay pilot mounts the authored street wall")
	if street_wall != null:
		var masonry := street_wall.get_node("Masonry") as MeshInstance3D
		var material := masonry.material_override as StandardMaterial3D
		_expect(material != null and material.albedo_texture != null and material.normal_texture != null
			and material.roughness_texture != null, "Street wall must have real masonry maps")
		_expect(street_wall.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"Street wall cannot introduce physics into the visual stage")
		var window_clearance := AABB(Vector3(1.52, .04, -.23), Vector3(2.34, 2.96, .26))
		var door_clearance := AABB(Vector3(-1.40, .02, -.23), Vector3(2.80, 3.01, .26))
		var budget := Vector2i.ZERO
		for child in street_wall.find_children("*", "MeshInstance3D", true, false):
			var art := child as MeshInstance3D
			var bounds := art.transform * art.get_aabb()
			_expect(bounds.position.x >= -7.77 and bounds.end.x <= 7.77
				and bounds.position.z >= -.23 and bounds.end.z < .03,
				"Cladding cannot exceed this parcel or enter pedestrian space")
			for surface in range(art.mesh.get_surface_count()):
				var arrays := art.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var entries := indices.size() if not indices.is_empty() else vertices.size()
				for j in range(0, entries, 3):
					var a := art.transform * vertices[j if indices.is_empty() else indices[j]]
					var b := art.transform * vertices[j+1 if indices.is_empty() else indices[j+1]]
					var c := art.transform * vertices[j+2 if indices.is_empty() else indices[j+2]]
					var lo := a.min(b).min(c)
					var hi := a.max(b).max(c)
					var tri := AABB(lo - Vector3.ONE * .0001, hi - lo + Vector3.ONE * .0002)
					budget.x += 1
					if tri.intersects(door_clearance) or tri.intersects(window_clearance):
						budget.y += 1
		_expect(budget.x > 0 and budget.x <= 5500 and budget.y == 0,
			"Street wall must leave the display and the working door clear within the triangle budget")
		print("QUAY_STREET_WALL triangles=", budget.x, " opening_triangles=", budget.y)
	var output := OS.get_environment("NIGHTGRID_QUAY_SHOT")
	if not output.is_empty():
		await _capture(world, front, output)
	print("QUAY_GAME_SMOKE ", "PASS" if failures.is_empty() else "FAIL")
	await preload("res://tests/retire_fixture.gd").finish(self, world, 0 if failures.is_empty() else 1)

func _capture(world: Node3D, front: Vector3, output: String) -> void:
	if DisplayServer.get_name() == "headless" or not output.is_absolute_path():
		_expect(false, "Native capture requires graphical Godot and absolute destination")
		return
	world.set_process(false)
	var clock: Node = world.get("day_night")
	clock.set("paused", true)
	clock.call("set_hour", 15.0)
	var cam: Camera3D = world.get("camera")
	cam.fov = 64.0
	cam.global_position = front + Vector3(5.1, 1.62, -5.0)
	cam.look_at(front + Vector3(.8, 1.9, 0))
	for frame in range(22):
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_expect(not frame.is_empty() and frame.save_png(output) == OK, "Native city frame must save")
	print("QUAY_RENDER ", RenderingServer.get_current_rendering_method(), " ",
		RenderingServer.get_current_rendering_driver_name(), " ", RenderingServer.get_video_adapter_name())
