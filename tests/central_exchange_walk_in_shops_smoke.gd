extends SceneTree
## Live world-level end-to-end art + PHYSICS test for TWO original walk-in
## Central Exchange shops. No mock scenes and no screenshot substitutes.
## Confirms all other original save/civic/traffic/collision contracts survive.
const WorldPlan = preload("res://scripts/world_plan.gd")
const PORTAL_HALF = 1.42
const PORTAL_DEPTH = 3.35
const PORTAL_HEIGHT = 3.17
const STREET_FRONT = 29.0 - WorldPlan.PUBLIC_FACADE_SETBACK

func _initialize() -> void:
	create_timer(65.0, true, false, true).timeout.connect(func() -> void: _fail("Physical walkthrough timed out"))
	call_deferred("_check")

func _fail(why: String) -> void:
	push_error("CENTRAL_EXCHANGE_WALK_IN_SHOPS_SMOKE: " + why)
	quit(1)

func _walk(node: Node, found: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		found.append(node as MeshInstance3D)
	for child in node.get_children():
		_walk(child, found)

func _validate_shapes(body: StaticBody3D, width: float, height: float, depth: float, front: float) -> bool:
	if body.get_child_count() != 4:
		_fail("Retail building still has a full-volume collider instead of a four-part open doorway")
		return false
	var side_count := 0
	var rear_count := 0
	var header_count := 0
	for child in body.get_children():
		var collision := child as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D:
			_fail("Retail shell lost static BoxShape3D wall collision")
			return false
		var bounds := collision.shape as BoxShape3D
		if collision.name.begins_with("BuildingColliderFlank_"):
			side_count += 1
			if absf(bounds.size.x - (width * 0.5 - PORTAL_HALF)) > 0.005:
				_fail("Left/right collision flanks do not match original saved lot width")
				return false
			if absf(collision.position.x) < PORTAL_HALF:
				_fail("A flank blocks the center walk-in door")
				return false
		elif collision.name == "BuildingColliderVestibuleRear":
			rear_count += 1
			if absf(bounds.size.z - (depth - PORTAL_DEPTH)) > 0.005:
				_fail("Vestibule back wall is missing, leaving walk-through city collision")
				return false
			if absf(collision.position.z - PORTAL_DEPTH*0.5) > 0.005:
				_fail("Retail room depth and solid rear wall no longer align")
				return false
		elif collision.name == "BuildingColliderVestibuleHeader":
			header_count += 1
			if absf(bounds.size.y - (height - PORTAL_HEIGHT)) > 0.005:
				_fail("Over-door shell lintel removed or positioned at a non-walkable height")
				return false
		else:
			_fail("Unexpected collider inside a saved storefront building: "+str(collision.name))
			return false
	if side_count != 2 or rear_count != 1 or header_count != 1:
		_fail("Wrong four-wall partition around real walk-through portal")
		return false
	if absf(body.position.z - (front + depth*0.5)) > 0.005:
		_fail("Collision shell moved away from the previously saved street-front datum")
		return false
	return true

func _validate_store(chunk: Node3D, ix: int, which: int, profile: Dictionary) -> bool:
	var facade_name := "PhotorealFrontage_%d_0_%d" % [ix, which]
	var facade := chunk.get_node_or_null(facade_name) as Node3D
	if facade == null:
		_fail("Playable city is missing source-authored retail facade "+facade_name)
		return false
	var center_x: float = (float(ix) + 0.5)*58.0 + (-10.5 if which == 0 else 10.5)
	var front: float = 29.0 - 14.88
	if not facade.position.is_equal_approx(Vector3(center_x, 0.15, front)):
		_fail("Shopfront relocated an established city-parcel or sidewalk address")
		return false
	var stats: Dictionary = facade.call("get_facade_stats")
	if int(stats.get("walk_in_portals",0)) != 1 or int(stats.get("original_3d_shopfronts",0)) != 1:
		_fail("Generic window stickers are still covering the real entrance: "+str(stats))
		return false
	if int(stats.get("photographic_retail_surfaces",0)) != 4 or (
			float(stats.get("measured_interior_depth_m",0.0)) != PORTAL_DEPTH):
		_fail("Missing real photo-PBR material groups or 3.35m interior depth")
		return false
	if int(stats["collision_bodies"]) != 0 or int(stats["local_lights"]) != 0:
		_fail("Shopfront art unexpectedly duplicated gameplay collision or dynamic lamps")
		return false
	var portal := facade.get_node_or_null("Original3DWalkInRetailVestibule") as Node3D
	if portal == null:
		_fail("No actual source-imported 3D retail opening")
		return false
	var source: Node3D = portal.get_node_or_null("SourceAuthoredPhotoGLTF") as Node3D
	if source == null:
		_fail("Original glTF source storefront was not shipped in game")
		return false
	var pstats: Dictionary = portal.call("get_retail_stats")
	if int(pstats["source_models"]) != 1 or int(pstats["source_vertices"]) < 3500 or (
			int(pstats["source_triangles"]) < 1750):
		_fail("Retail source geometry replaced by simple box/sticker props: "+str(pstats))
		return false
	if int(pstats["original_photo_material_groups"]) != 4 or (
			int(pstats["display_windows"]) != 2 or int(pstats["source_uv_surfaces"]) != 6):
		_fail("Actual photographed metal/brick/concrete retail windows are absent")
		return false
	if absf(float(pstats["portal_opening_width_m"]) - 2.84) > 0.001 or (
			absf(float(pstats["portal_clear_height_m"]) - PORTAL_HEIGHT) > 0.001):
		_fail("Actual door no longer matches the four-part gameplay collision aperture")
		return false
	var models: Array[MeshInstance3D] = []
	_walk(source, models)
	if models.size() != 1 or models[0].mesh == null or models[0].mesh.get_surface_count() != 6:
		_fail("Source 3D doorway, separate transparent glass or practical light lens missing")
		return false
	var mesh := models[0].mesh
	for layer in range(6):
		var mat := mesh.surface_get_material(layer) as StandardMaterial3D
		if mat == null:
			_fail("Original glTF surface lost its imported PBR material")
			return false
		if layer < 4 and (mat.albedo_texture == null or not mat.normal_enabled or (
				mat.normal_texture == null or mat.roughness_texture == null)):
			_fail("Visible 3D retail source lost its original CC0 photo texture layers")
			return false
	var display := portal.get_node_or_null("CentralExchangeRetailDisplays") as MeshInstance3D
	var review := OS.get_cmdline_user_args().has("--central-display-density")
	if (display != null) != review:
		_fail("Central Exchange displays did not follow isolated reviewer flag")
		return false
	if display != null:
		if display.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or (
				display.gi_mode != GeometryInstance3D.GI_MODE_DISABLED):
			_fail("Display art introduced shadow or GI work")
			return false
		if display.get_child_count() != 0 or display.mesh == null or display.mesh.get_surface_count() != 1:
			_fail("Display art lost its one opaque surface per frontage budget")
			return false
		var display_arrays: Array = display.mesh.surface_get_arrays(0)
		var display_points := display_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		if display_points.size() != 12:
			_fail("Expected two authored print panels behind each store's glazing")
			return false
		for pos in display_points:
			if absf(pos.x) < 1.71 or absf(pos.x) >= 3.0 or pos.y < 0.67 or pos.y > 3.18 or (
					pos.z <= 0.12 or pos.z >= 1.16):
				_fail("A display panel overlaps the portal, glass, or back wall")
				return false

	var shell: StaticBody3D
	for child in chunk.get_children():
		if child is StaticBody3D and absf(child.position.x - center_x) < 0.005:
			shell = child as StaticBody3D
			break
	if shell == null or not _validate_shapes(shell,
			float(profile["width"]),float(profile["height"]),float(profile["depth"]),front):
		return false
	return true

func _walk_until(player: CharacterBody3D, action: StringName, target_z: float, into_room: bool) -> bool:
	Input.action_press(action, 0.70)
	var reached := false
	for _tick in range(150):
		await physics_frame
		var z := player.global_position.z
		if (into_room and z >= target_z) or (not into_room and z <= target_z):
			reached = true
			break
	Input.action_release(action)
	for _settle in range(8):
		await physics_frame
	return reached

func _walk_and_restore(game: Node3D, street_x: float) -> bool:
	var actor: CharacterBody3D = game.get("player")
	if actor == null:
		_fail("Production character controller is absent")
		return false
	# Place only the test's initial street start. Movement on both sides of
	# the threshold then comes from the actual controller and collision mask.
	actor.global_position = Vector3(street_x, 1.05, STREET_FRONT - 1.55)
	actor.velocity = Vector3.ZERO
	game.set("yaw", PI)
	actor.set("camera_yaw", PI)
	for _settle in range(14):
		await physics_frame
	var street_y := actor.global_position.y
	if not actor.is_on_floor() or not await _walk_until(actor, "move_forward", STREET_FRONT + 2.25, true):
		_fail("Normal walk input failed to enter the furnished room from the sidewalk at %.1f" % street_x)
		return false
	if not actor.is_on_floor() or absf(actor.global_position.y - street_y) > 0.37 or (
			absf(actor.global_position.x - street_x) > 0.15):
		_fail("Indoor threshold lost continuous walkable ground or moved the player sideways")
		return false
	# Intentionally keep walking into the back wall. A capsule must stop, not
	# leak through the visible room boundary even if the art looks enclosed.
	Input.action_press("move_forward", 0.70)
	var wall_contact := false
	for _tick in range(35):
		await physics_frame
		for slide in range(actor.get_slide_collision_count()):
			var hit := actor.get_slide_collision(slide)
			if hit.get_normal().z < -0.8 and str(hit.get_collider().name).begins_with("PreservedBuildingCollision"):
				wall_contact = true
	Input.action_release("move_forward")
	var indoor_position := actor.global_position
	if not wall_contact or indoor_position.z >= STREET_FRONT + PORTAL_DEPTH:
		_fail("The player capsule did not stop at the authored rear wall")
		return false
	var session := root.get_node_or_null("GameSession")
	if session == null:
		_fail("Production save session is missing")
		return false
	var indoor_snapshot: Dictionary = session.call("make_snapshot", game.call("_capture_snapshot"))
	if not bool(session.call("is_valid_snapshot", indoor_snapshot)):
		_fail("Indoor world position could not be persisted as a valid save")
		return false
	if not await _walk_until(actor, "move_backward", STREET_FRONT - 0.82, false):
		_fail("The character could not walk back through the same doorway")
		return false
	game.call("_apply_snapshot", indoor_snapshot)
	if actor.global_position.distance_to(indoor_position) > 0.08:
		_fail("The saved player failed to restore at the same physical indoor position")
		return false
	if not await _walk_until(actor, "move_backward", STREET_FRONT - 0.82, false) or not actor.is_on_floor():
		_fail("The restored indoor save does not permit a normal exit to the sidewalk")
		return false
	print("CENTRAL_WALK_IN: x=%.1f walked %.2fm inside, rear-wall contact, street exit, indoor restore and repeat exit" % [
		street_x, indoor_position.z - STREET_FRONT])
	return true

func _check() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		_fail("Playable main scene missing")
		return
	var game := packed.instantiate() as Node3D
	root.add_child(game)
	await process_frame
	var session := root.get_node_or_null("GameSession")
	var city: Node3D = game.get_node_or_null("CityDetails") as Node3D
	var controller := game.get_node_or_null("TrafficSignals") as Node
	if session == null or city == null or controller == null:
		_fail("Actual city/session/signal gameplay not available")
		return
	var seed: int = int(session.get("world_seed"))
	var original_manifest := WorldPlan.manifest_signature(session.call("get_world_manifest"))
	city.call("set_focus",Vector3(0.0,0.0,29.0))
	var loaded: Dictionary = city.get("_loaded")
	for pilot in [
		{"block":Vector2i(-1,0),"ix":-1,"which":1},
		{"block":Vector2i(0,0),"ix":0,"which":0}
	]:
		var block: Vector2i = pilot["block"]
		if not loaded.has(block):
			_fail("Original pilot block was not streamed from real playable world: "+str(block))
			return
		var profile := WorldPlan.lot_profile(int(pilot["ix"]),0,int(pilot["which"]),seed)
		var saved_blocks: Dictionary = (session.call("get_world_manifest") as Dictionary).get("blocks",{})
		var saved: Variant = saved_blocks.get("%d,0" % int(pilot["ix"]),[])
		if saved is Array and saved.size()==2:
			profile = (saved[int(pilot["which"])] as Dictionary)
		if not _validate_store(loaded[block],int(pilot["ix"]),int(pilot["which"]),profile):
			return
	if int(controller.call("safe_intersection_count")) != 81:
		_fail("Retail pilots changed existing signal controller geography")
		return
	# Physically walkable test: the gap between the footpath and the
	# 3.35m vestibule MUST NOT be blocked by a whole-volume building collider.
	await physics_frame
	await physics_frame
	for x in [-18.5, 18.5]:
		var from_point := Vector3(x,1.8,13.38)
		var open_end := Vector3(x,1.8,17.20)
		var query := PhysicsRayQueryParameters3D.create(from_point,open_end)
		var path_hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
		if not path_hit.is_empty():
			_fail("Player walk-in doorway still blocked by solid collision: "+str(path_hit))
			return
		var back_test := PhysicsRayQueryParameters3D.create(Vector3(x,1.8,16.98),Vector3(x,1.8,18.65))
		var back_hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(back_test)
		if back_hit.is_empty():
			_fail("Retail inner room has no collision back wall")
			return
	game.get_node("GameMenus").call("hide_for_game")
	for street_x in [-18.5, 18.5]:
		if not await _walk_and_restore(game, street_x):
			return
	var snapshot: Dictionary = game.call("_capture_snapshot")
	game.call("_apply_snapshot",snapshot)
	if int(session.get("world_seed")) != seed or (
		WorldPlan.manifest_signature(session.call("get_world_manifest")) != original_manifest):
		_fail("Shopfront portal changed persistent city seed/parcel address")
		return
	city.call("set_focus",Vector3(203.0,0.0,-203.0))
	await process_frame
	if (city.get("_loaded") as Dictionary).has(Vector2i(0,0)):
		_fail("Central retail geometry was not unloaded with its original chunk")
		return
	city.call("set_focus",Vector3(0.0,0.0,29.0))
	for pilot in [
		{"block":Vector2i(-1,0),"ix":-1,"which":1},
		{"block":Vector2i(0,0),"ix":0,"which":0}
	]:
		var chunks: Dictionary = city.get("_loaded")
		var block: Vector2i = pilot["block"]
		if not chunks.has(block):
			_fail("Retail source lost on cold city streaming reload")
			return
		var profile := WorldPlan.lot_profile(int(pilot["ix"]),0,int(pilot["which"]),seed)
		var manifest: Dictionary = session.call("get_world_manifest")
		var records: Dictionary = manifest.get("blocks",{})
		var lots: Variant = records.get("%d,0" % int(pilot["ix"]),[])
		if lots is Array and lots.size()==2:
			profile = (lots[int(pilot["which"])] as Dictionary)
		if not _validate_store(chunks[block],int(pilot["ix"]),int(pilot["which"]),profile):
			return
	print("CENTRAL_EXCHANGE_WALK_IN_SHOPS_SMOKE PASS: two genuine 3D walkable 2.84m x 3.35m retail bays,",
		" photographed walls+steel and transparent glazing,",
		" actual character entry/rear wall/exit and indoor save, 81 signals, deterministic stream reload")
	await preload("res://tests/retire_fixture.gd").finish(self, game)
