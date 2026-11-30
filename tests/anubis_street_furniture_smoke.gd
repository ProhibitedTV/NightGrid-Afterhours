extends SceneTree
const Plan = preload("res://scripts/world_plan.gd")
const Street = preload("res://scripts/anubis_street_furniture.gd")
func _initialize() -> void:
	call_deferred("_verify")
func _fail(reason: String) -> void:
	push_error("ANUBIS_STREET_FURNITURE: "+reason)
	quit(1)
func _verify() -> void:
	# Exercise both deterministic variant slots even if the sampled blocks do not.
	var probe := Node3D.new()
	root.add_child(probe)
	for variant in [0,1]:
		if Street.place(probe,"bench",Vector3.ZERO,Vector3(3.1,1.6,.8),variant) or Street.place(probe,"grate",Vector3.ZERO,Vector3(.54,.035,1.22),variant):
			_fail("Rejected or unresolved bench/grate bypassed quarantine")
			return
		if not Street.place(probe,"bin",Vector3.ZERO,Vector3(.92,.99,.92),variant) or not Street.place(probe,"planter",Vector3.ZERO,Vector3(1.9,1.78,1.1),variant):
			_fail("Usable alternate did not fill variant slot")
			return
	for view in probe.get_node("AnubisStreetFurniture").get_children():
		if str(view.get_meta("anubis_dressing_asset")) not in ["bin-1","planter-2"]:
			_fail("Rejected or unresolved alternate selected")
			return
	probe.free()
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	var city: Node3D = world.get("city_details")
	var cases := {Vector2i(-3,-4):5,Vector2i(3,1):4,Vector2i(1,-1):2,Vector2i(2,2):2,Vector2i(-3,1):2,Vector2i(1,3):0}
	var meshes: Dictionary = {}
	for block in cases:
		var center := Vector3((float(block.x)+.5)*Plan.BLOCK_SIZE,0,(float(block.y)+.5)*Plan.BLOCK_SIZE)
		city.call("set_focus",center)
		var chunk := (city.get("_loaded") as Dictionary).get(block) as Node3D
		if chunk == null:
			_fail("missing streamed parcel")
			return
		var group := chunk.get_node_or_null("AnubisStreetFurniture")
		if cases[block] == 0:
			if group != null:
				_fail("Southworks physical cargo regression area changed")
				return
			continue
		if group == null or group.get_child_count() != cases[block]:
			_fail("incorrect replacement count at "+str(block))
			return
		if block == Vector2i(1,-1):
			# The dedicated forecourt replaces the generic pair of planters.
			# Validate its six imported props separately from the two street bins.
			var court := chunk.get_node_or_null("SynaxisForecourt") as Node3D
			if court == null:
				_fail("Missing parcel-owned Synaxis forecourt")
				return
			var fitted := 0
			for child in court.get_children():
				if child is MeshInstance3D and child.has_meta("anubis_dressing_asset"):
					var asset := str(child.get_meta("anubis_dressing_asset"))
					if asset not in ["planter-2","bollard-1"] or child.mesh == null:
						_fail("Unexpected forecourt asset")
						return
					if meshes.has(asset) and meshes[asset] != child.mesh:
						_fail("Forecourt must share imported street resources")
						return
					meshes[asset] = child.mesh
					fitted += 1
			if fitted != 6:
				_fail("Dedicated forecourt must retain two planters and four bollards")
				return
		for node in group.get_children():
			var view := node as MeshInstance3D
			if view == null or view.mesh == null or not view.has_meta("anubis_dressing_asset"):
				_fail("missing baked mesh")
				return
			var id: String = str(view.get_meta("anubis_dressing_asset"))
			if id not in ["bin-1","planter-2","bollard-1","bollard-2"]:
				_fail("Rejected or unresolved street asset escaped quarantine")
				return
			var bounds: AABB = view.transform * view.mesh.get_aabb()
			if id.begins_with("bollard") and (bounds.size.y < 1.0 or bounds.size.y < 2.0 * maxf(bounds.size.x,bounds.size.z)):
				_fail("Bollard must stand upright at full post height")
				return
			if not bounds.position.is_finite() or not bounds.size.is_finite() or bounds.size.length() <= .001 or view.visibility_range_end != 110.0:
				_fail("invalid fitted prop or visibility range")
				return
			if meshes.has(id) and meshes[id] != view.mesh:
				_fail("mesh not shared across streamed parcels")
				return
			meshes[id] = view.mesh
		await process_frame
	print("ANUBIS_STREET_FURNITURE PASS: district counts, streamed mesh identity and Southworks isolation")
	quit(0)
