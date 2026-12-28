extends SceneTree
## Verifies authored anchors, useful botanicals, and day/night continuity.
const Flora = preload("res://scripts/flora.gd")
const RenderBatchOwner = preload("res://scripts/render_batch_owner.gd")

func _check_flora_upload(spatial: bool) -> bool:
	var fixture := Flora.new()
	root.add_child(fixture)
	fixture.spatial_batches = spatial
	fixture._prepare_resources()
	fixture._push("CANOPY", "SHRUB", Vector3(-12, 1, 3), Vector3(2, 3, 4), 0.37)
	fixture._push("CANOPY", "SHRUB", Vector3(-18, 2, 6), Vector3(4, 2, 1), -0.21)
	fixture._push("CANOPY", "SHRUB", Vector3(125, 3, -9), Vector3(1, 2, 3), 0.8)
	fixture._push("BOX", "SOIL", Vector3(-12, 0, 3), Vector3.ONE)
	var expected: Dictionary = fixture._batches.duplicate(true)
	var ok := expected.size() == (3 if spatial else 2)
	fixture._flush()
	ok = ok and fixture._batches.is_empty() and fixture.get_child_count() == expected.size()
	var instances := 0
	# Godot sanitizes colons in Node names; match deterministic insertion
	# order instead of treating the internal batch key as a NodePath.
	var children := fixture.get_children()
	var child_index := 0
	for key in expected:
		if child_index >= children.size():
			ok = false
			break
		var visual := children[child_index] as MultiMeshInstance3D
		child_index += 1
		if visual == null or visual.multimesh == null:
			ok = false
			break
		var parts: PackedStringArray = key.split(":")
		var poses: Array = expected[key]
		var batch := visual.multimesh
		ok = ok and batch.instance_count == poses.size() and batch.mesh == fixture._meshes[parts[0]]
		ok = ok and visual.material_override == fixture._materials[parts[1]]
		ok = ok and RenderBatchOwner.pack_transforms(poses).size() == 12 * poses.size()
		instances += batch.instance_count
		# The dummy rendering backend does not guarantee buffer readback.
		# Native execution compares actual transforms and bounds with the old API.
		if DisplayServer.get_name() != "headless":
			var reference := MultiMesh.new()
			reference.transform_format = MultiMesh.TRANSFORM_3D
			reference.mesh = batch.mesh
			reference.instance_count = poses.size()
			for i in range(poses.size()):
				reference.set_instance_transform(i, poses[i])
			ok = ok and reference.buffer == batch.buffer and reference.get_aabb() == batch.get_aabb()
	ok = ok and instances == 4 and fixture.get_stats()["vegetation_instances"] == 4
	fixture.free()
	return ok

func _initialize() -> void:
	call_deferred("_check")

func _fail(message: String) -> void:
	push_error(message)
	quit(1)

func _check() -> void:
	if not _check_flora_upload(false) or not _check_flora_upload(true):
		_fail("Flora bulk upload changed grouping, resources, instance counts or native bounds")
		return
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		_fail("World scene is missing")
		return
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	await process_frame
	var city := world.get_node_or_null("CityDetails")
	var foliage := world.get_node_or_null("CityFlora")
	var clock := world.get_node_or_null("DayNight")
	if city == null or foliage == null or clock == null:
		_fail("One of the city/flora/clock world subsystems is missing")
		return
	var stats: Dictionary = foliage.call("get_stats")
	if int(stats.get("street_trees", 0)) != 128:
		_fail("Expected 128 district-assigned street trees: %s" % stats)
		return
	if int(stats.get("landmark_trees", 0)) < 20:
		_fail("Landmarks lack authored tree planting: %s" % stats)
		return
	if int(stats.get("flowers", 0)) < 30 or int(stats.get("shrubs", 0)) < 20:
		_fail("District flora is missing: %s" % stats)
		return
	var plan = load("res://scripts/world_plan.gd")
	var anchors := {
		Vector2i(-2, -2): "LANTERN COURT",
		Vector2i(0, -2): "HELIX TERMINAL",
		Vector2i(-2, 0): "FOUNDRY COMMONS",
		Vector2i(1, 1): "SABLE SQUARE",
		Vector2i(-1, -4): "NORTH QUAY EXCHANGE",
		Vector2i(-4, 0): "PIER NINE DEPOT",
		Vector2i(3, 0): "HORIZON COMMONS",
		Vector2i(0, 3): "SOUTHWORKS HALL"
	}
	for block in anchors:
		if plan.landmark_for_block(block.x, block.y) != anchors[block]:
			_fail("Landmark map was changed at %s" % block)
			return
	clock.call("set_hour", 0.0)
	var midnight: float = clock.call("daylight_amount")
	if midnight > 0.01 or clock.call("clock_string") != "00:00":
		_fail("Midnight lighting or clock format incorrect")
		return
	clock.call("set_hour", 12.0)
	var noon: float = clock.call("daylight_amount")
	if noon < 0.95:
		_fail("Daylight did not reach noon brightness")
		return
	clock.call("set_hour", 19.0)
	var twilight: float = clock.call("daylight_amount")
	if twilight <= midnight or twilight >= noon:
		_fail("Dusk should transition between night and noon")
		return
	# Exercise the real world update with a driving actor, not just the rider model.
	var taxi = preload("res://scripts/taxi_job.gd")
	var point: Vector3 = taxi.waiting_point(taxi.offer(0))
	var driver_car := CharacterBody3D.new()
	world.add_child(driver_car)
	driver_car.global_position = point + Vector3(0,0,-8)
	world.set("current_car",driver_car)
	world.call("_update_taxi_waiting_rider",.25)
	var rider: Node3D = world.get("_taxi_rider")
	if world.call("phone_available") or not is_instance_valid(rider) or not rider.visible or rider.global_position.distance_to(point)>.01:
		_fail("Taxi rider must remain visible to a nearby driver with phone unavailable")
		return
	driver_car.global_position = point + Vector3(0,0,-60)
	world.call("_update_taxi_waiting_rider",.25)
	if rider.visible:
		_fail("Taxi waiting rider must respect the distance budget")
		return
	world.set("current_car",null)
	driver_car.queue_free()
	print("FLORA_BULK_UPLOAD PASS: global/spatial grouping, resources and counts; native readback only on graphical backend")
	print("WORLD_SYSTEMS PASS: ", stats, " / landmarks: ", anchors.size())
	await preload("res://tests/retire_fixture.gd").finish(self, world)
