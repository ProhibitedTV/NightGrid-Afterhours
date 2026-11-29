extends SceneTree
const Bank = preload("res://scripts/botanical_bank.gd")
const Flora = preload("res://scripts/flora.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("BOTANICAL FAIL: " + reason)
	quit(1)

func _run() -> void:
	for species in Bank.SPECIES:
		for lod in [0, 1]:
			var mesh := Bank.mesh_for(species, lod)
			if mesh == null or mesh.get_surface_count() < 1 or mesh.get_aabb().size.y <= 0.0 or absf(mesh.get_aabb().position.y) > 0.03:
				_fail("Missing or ungrounded mesh " + species)
				return
	var baseline := Flora.new()
	root.add_child(baseline)
	baseline.generate()
	var flora := Flora.new()
	flora.imported_botanicals = true
	root.add_child(flora)
	flora.generate()
	var stats := flora.get_stats()
	for key in ["street_trees", "landmark_trees", "shrubs", "flowers", "planter_pots", "scanned_hero_ferns"]:
		if stats[key] != baseline.get_stats()[key]:
			_fail("Placement count changed: " + key)
			return
	if stats["imported_trees"] != stats["street_trees"] + stats["landmark_trees"] or stats["imported_shrubs"] != stats["shrubs"]:
		_fail("Incomplete coverage " + str(stats))
		return
	var old_bodies := baseline.find_children("*", "StaticBody3D", false, false)
	var new_bodies := flora.find_children("*", "StaticBody3D", false, false)
	if old_bodies.size() != 128 or old_bodies.size() != new_bodies.size():
		_fail("Street collision count")
		return
	for i in old_bodies.size():
		var old_body := old_bodies[i] as StaticBody3D
		var new_body := new_bodies[i] as StaticBody3D
		var old_shape := (old_body.get_child(0) as CollisionShape3D).shape as CylinderShape3D
		var new_shape := (new_body.get_child(0) as CollisionShape3D).shape as CylinderShape3D
		if old_shape == null or new_shape == null or not old_body.transform.is_equal_approx(new_body.transform) or old_shape.height != new_shape.height or old_shape.radius != new_shape.radius:
			_fail("Street collision changed")
			return
	var near_count := 0
	var far_count := 0
	for child in flora.get_children():
		if not str(child.name).begins_with("Botanical_"):
			continue
		var view := child as MultiMeshInstance3D
		if str(view.name).ends_with("_L0"):
			var partner := flora.get_node_or_null(str(view.name).trim_suffix("_L0") + "_L1") as MultiMeshInstance3D
			if partner == null or partner.multimesh.instance_count != view.multimesh.instance_count or partner.multimesh.custom_aabb != view.multimesh.custom_aabb or view.visibility_range_end != partner.visibility_range_begin:
				_fail("LOD mismatch")
				return
			near_count += view.multimesh.instance_count
		else:
			far_count += view.multimesh.instance_count
	if near_count != stats["imported_trees"] + stats["imported_shrubs"] or near_count != far_count:
		_fail("LOD coverage")
		return
	baseline.queue_free()
	flora.queue_free()
	await process_frame
	print("BOTANICAL PASS: ", stats)
	quit()
