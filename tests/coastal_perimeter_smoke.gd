extends SceneTree
## Regression for issue #34: visible physical city borders, real coastal
## scenery and no rerolling existing saved city geography.
const WorldPlan = preload("res://scripts/world_plan.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("COASTAL_PERIMETER_SMOKE: " + message)
	quit(1)

func _verify() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		_fail("The playable scene is missing")
		return
	var world := scene.instantiate() as Node3D
	root.add_child(world)
	await process_frame
	var edge := world.get_node_or_null("MorrowBayPerimeter") as Node3D
	var city := world.get_node_or_null("CityDetails") as Node3D
	var session := root.get_node_or_null("GameSession")
	if edge == null or city == null or session == null:
		_fail("Physical city perimeter, streamed city or save session is missing")
		return
	var stats: Dictionary = edge.call("get_perimeter_stats")
	if int(stats["barriers"]) != 4 or int(stats["road_gates"]) != 36:
		_fail("Four continuous solid limits and 36 marked road endings are required: " + str(stats))
		return
	if int(stats["sea_surfaces"]) != 2 or int(stats["landscapes"]) != 2:
		_fail("North/west harbor and east/south terrestrial horizon are incomplete: " + str(stats))
		return
	if int(stats["port_piers"]) != 7 or int(stats["industrial_landmarks"]) != 13:
		_fail("Working harbor piers and grounded industrial yard are missing: " + str(stats))
		return
	var north: MeshInstance3D = edge.get_node_or_null("NorthQuay_OpenHarbor")
	var west: MeshInstance3D = edge.get_node_or_null("WestDocks_OpenHarbor")
	var east: MeshInstance3D = edge.get_node_or_null("HorizonGardens_DistantRidgeland")
	if north == null or west == null or east == null:
		_fail("The coast and ridge must exist as real render geometry")
		return
	if north.position.z + (north.mesh as PlaneMesh).size.y * 0.5 > -WorldPlan.city_bounds() - 12.0:
		_fail("Northern water is covering a playable street")
		return
	if west.position.x + (west.mesh as PlaneMesh).size.x * 0.5 > -WorldPlan.city_bounds() - 12.0:
		_fail("Western water is covering a playable street")
		return
	var north_size: Vector2 = (north.mesh as PlaneMesh).size
	var west_size: Vector2 = (west.mesh as PlaneMesh).size
	if not is_equal_approx(north.position.z+north_size.y*0.5,west.position.z-west_size.y*0.5):
		_fail("Harbor planes overlap or leave a northwest seam")
		return
	if north.position.x-north_size.x*0.5>west.position.x-west_size.x*0.5:
		_fail("Harbor northwest corner has an uncovered strip")
		return
	var water := north.material_override as ShaderMaterial
	if water==null or water!=west.material_override or water.shader==null or water.shader.resource_path!="res://shaders/harbor_water.gdshader":
		_fail("Both harbor planes must share the continuous world-space water shader")
		return
	if north.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or west.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Harbor should not consume shadow passes")
		return
	for prefix in ["NorthQuay_Crane_","WestDocks_Crane_"]:
		var amount := 4 if prefix.begins_with("North") else 3
		for i in range(amount):
			var crane := edge.get_node_or_null(prefix+"%02d" % i) as Node3D
			if crane==null:
				_fail("Missing authored harbor crane: "+prefix)
				return
			var meshes := crane.find_children("*","MeshInstance3D",true,false)
			if meshes.size()!=1 or not (meshes[0] as MeshInstance3D).mesh is ArrayMesh:
				_fail("Harbor crane must be imported mesh geometry")
				return
			var mesh := (meshes[0] as MeshInstance3D).mesh
			if mesh.get_surface_count()!=3 or mesh.get_aabb().size.y<30.0:
				_fail("Harbor crane silhouette or material groups incomplete")
				return
	await physics_frame
	var space := world.get_world_3d().direct_space_state
	var limit := WorldPlan.city_bounds() + 13.5
	var rays := [
		{"name": "NorthQuay_QuaySafetyWall",
			"a": Vector3(0.0, 1.0, -limit + 5.0), "b": Vector3(0.0, 1.0, -limit - 5.0)},
		{"name": "WestDocks_QuaySafetyWall",
			"a": Vector3(-limit + 5.0, 1.0, 0.0), "b": Vector3(-limit - 5.0, 1.0, 0.0)},
		{"name": "HorizonGardens_HillsideSoundwall",
			"a": Vector3(limit - 5.0, 1.0, 0.0), "b": Vector3(limit + 5.0, 1.0, 0.0)},
		{"name": "Southworks_SecurityWall",
			"a": Vector3(0.0, 1.0, limit - 5.0), "b": Vector3(0.0, 1.0, limit + 5.0)}
	]
	for entry in rays:
		var query := PhysicsRayQueryParameters3D.create(entry["a"], entry["b"])
		query.collision_mask = 1
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not (hit["collider"] is StaticBody3D):
			_fail("Player/vehicle can move into the unsupported void: " + entry["name"])
			return
		var body := hit["collider"] as StaticBody3D
		if body.name != entry["name"] or body.get_node_or_null("CollisionMatchedBulkhead") == null:
			_fail("Physical road end is invisible or mismatched: " + entry["name"] + " / " + body.name)
			return
	if WorldPlan.GRID_RADIUS != 4 or WorldPlan.WORLD_LAYOUT_VERSION != 2:
		_fail("Outskirts changed the canonical district/save layout")
		return
	var saved_manifest: Dictionary = session.call("get_world_manifest")
	if not WorldPlan.valid_manifest(saved_manifest) or saved_manifest != city.get("world_manifest"):
		_fail("Coastal perimeter altered the player's stored city blocks")
		return
	if int((city.call("get_city_stats") as Dictionary)["buildings"]) != 112:
		_fail("Coastal redesign changed authored building inventory")
		return
	# Verify the actual streamed market and its existing destructible props.
	var market_block := Vector2i(-1, -4)
	city.call("set_focus", Vector3(-29, 0, -203))
	await process_frame
	var market: Node3D = (city.get("_loaded") as Dictionary).get(market_block)
	if market == null:
		_fail("North Quay market did not stream")
		return
	var shared_wood: Material
	var wood_count := 0
	var stock_count := 0
	var delivery_count := 0
	var stock_ids: Dictionary = {}
	var fallback_stock := 0
	var fallback_delivery := 0
	var delivery_ids: Dictionary = {}
	var witness: StaticBody3D
	for node in market.get_children():
		if str(node.name).begins_with("MarketCounter_"):
			witness = node as StaticBody3D
			var top := node.get_node_or_null("WeatheredCountertop") as MeshInstance3D
			var material := top.material_override as StandardMaterial3D if top != null else null
			if material == null or material.albedo_texture == null or not material.normal_enabled or material.normal_texture == null or material.roughness_texture == null or material.roughness_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_GREEN or (shared_wood != null and shared_wood != material):
				_fail("Market countertop PBR maps or shared material missing")
				return
			shared_wood = material
			wood_count += 1
			var items: Array = node.get("_stock")
			if items.size() != 3:
				_fail("Market stock count changed")
				return
			for item in items:
				var id: String = str(item.get_meta("anubis_market_asset", ""))
				var bounds: AABB = item.transform * item.mesh.get_aabb()
				var fallback: String = str(item.get_meta("anubis_market_fallback", ""))
				if fallback == "fish-tote" and id.is_empty() and item.mesh is BoxMesh:
					fallback_stock += 1
				elif id in ["produce-crate", "display-tray"] and fallback.is_empty():
					stock_ids[id] = true
				else:
					_fail("Rejected fish tote escaped quarantine or valid stock missing")
					return
				if absf(bounds.position.y - 1.23) > 0.002 or bounds.size.x > 0.551 or bounds.size.y > 0.321 or bounds.size.z > 0.451:
					_fail("Imported stock is missing, floating or outside original envelope")
					return
				if id == "display-tray" and bounds.size.y >= minf(bounds.size.x,bounds.size.z):
					_fail("Display tray must lie horizontally on the counter")
					return
				stock_count += 1
		elif str(node.name).begins_with("DeliveryCarton_"):
			var item: MeshInstance3D = node.get("_view")
			var collider: CollisionShape3D = node.get("_collider")
			var bounds: AABB = item.transform * item.mesh.get_aabb()
			var id: String = str(item.get_meta("anubis_market_asset", ""))
			var fallback: String = str(item.get_meta("anubis_market_fallback", ""))
			if fallback == "delivery-b" and id.is_empty():
				fallback_delivery += 1
			elif id == "delivery-a" and fallback.is_empty():
				delivery_ids[id] = true
			else:
				_fail("Rejected delivery carton escaped quarantine or valid carton missing")
				return
			if absf(bounds.position.y) > 0.002 or not bounds.size.is_equal_approx((collider.shape as BoxShape3D).size):
				_fail("Imported delivery crate is missing or its collider is mismatched")
				return
			delivery_count += 1
	if wood_count != 8 or stock_count != 24 or delivery_count != 4 or stock_ids.size() != 2 or delivery_ids.size() != 1 or fallback_stock != 8 or fallback_delivery != 2 or witness == null:
		_fail("Expected 18 imported placements and ten original fallback placements across 28 sites")
		return
	witness.call("receive_fixture_impact", 8.0, Vector3.RIGHT, witness.global_position)
	await process_frame
	var debris_count := 0
	for node in witness.get_children():
		if node is RigidBody3D:
			var views := node.find_children("*", "MeshInstance3D", true, false)
			if views.size() != 1:
				_fail("Spill lost its imported stock")
				return
			var view := views[0] as MeshInstance3D
			var bounds: AABB = view.transform * view.mesh.get_aabb()
			if not bounds.get_center().is_equal_approx(Vector3.ZERO):
				_fail("Spill moved the imported mesh off its collision center")
				return
			debris_count += 1
	if debris_count != 3:
		_fail("Impact no longer generates exactly three bounded debris bodies")
		return
	print("ANUBIS_MARKET PASS: 24 counter props, 4 delivery boxes, 3 centered spill bodies")
	print("COASTAL_PERIMETER_SMOKE PASS: 4 visible solid boundaries, 36 terminal roads, 2 harbor seas, 2 horizons, 7 piers, immutable save layout")
	await preload("res://tests/retire_fixture.gd").finish(self, world)
