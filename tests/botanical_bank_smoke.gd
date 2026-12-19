extends SceneTree
const Bank = preload("res://scripts/botanical_bank.gd")
const Flora = preload("res://scripts/flora.gd")
const Plan = preload("res://scripts/world_plan.gd")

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
	baseline.legacy_flora = true
	root.add_child(baseline)
	baseline.generate()
	var flora := Flora.new()
	root.add_child(flora)
	flora.generate()
	var stats := flora.get_stats()
	if stats.imported_groundcover != stats.flowers or stats.imported_groundcover < 30:
		_fail("Default groundcover coverage " + str(stats))
		return
	for child in flora.get_children():
		if str(child.name).begins_with("Flora_") and child.multimesh.mesh is not BoxMesh:
			_fail("Default vegetation still contains a primitive " + str(child.name))
			return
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
	var plaza_count := 0
	for child in flora.get_children():
		if not str(child.name).begins_with("Botanical_"):
			continue
		var view := child as MultiMeshInstance3D
		if str(view.name).begins_with("Botanical_plaza_tree_"):
			if view.visibility_range_end<400. or view.multimesh.mesh.get_surface_count()!=3:
				_fail("Foundry canopy material or range")
				return
			plaza_count+=view.multimesh.instance_count
			continue
		if str(view.name).ends_with("_L0"):
			var partner := flora.get_node_or_null(str(view.name).trim_suffix("_L0") + "_L1") as MultiMeshInstance3D
			if partner == null or partner.multimesh.instance_count != view.multimesh.instance_count or partner.multimesh.custom_aabb != view.multimesh.custom_aabb or view.visibility_range_end != partner.visibility_range_begin:
				_fail("LOD mismatch")
				return
			near_count += view.multimesh.instance_count
		else:
			far_count += view.multimesh.instance_count
	if plaza_count<8 or near_count+plaza_count != stats["imported_trees"] + stats["imported_shrubs"] + stats.imported_groundcover or near_count != far_count:
		_fail("LOD coverage")
		return
	var district_trial := Flora.new()
	district_trial.glassline_landscape = true
	root.add_child(district_trial)
	district_trial.generate()
	var district_stats := district_trial.get_stats()
	if district_stats["imported_trees"] != 22 or district_stats["imported_shrubs"] != 60:
		_fail("Glassline-only expected 18 street palms, 4 terminal trees and 60 planter plants: "+str(district_stats))
		return
	for key in ["street_trees", "landmark_trees", "shrubs", "flowers", "planter_pots"]:
		if district_stats[key] != baseline.get_stats()[key]:
			_fail("District trial changed citywide population "+key)
			return
	var trial_bodies := district_trial.find_children("*","StaticBody3D",false,false)
	if trial_bodies.size() != old_bodies.size():
		_fail("District trial changed street collision count")
		return
	for i in old_bodies.size():
		if not (old_bodies[i] as StaticBody3D).transform.is_equal_approx((trial_bodies[i] as StaticBody3D).transform):
			_fail("District trial displaced collision")
			return
	for child in district_trial.get_children():
		if not str(child.name).begins_with("Botanical_"):
			continue
		var view := child as MultiMeshInstance3D
		if view.multimesh.custom_aabb.position.x < -3.0 or view.multimesh.custom_aabb.end.z > 3.0:
			_fail("Imported batch escaped corporate district")
			return
	district_trial.queue_free()
	baseline.queue_free()
	flora.queue_free()
	await process_frame
	print("BOTANICAL PASS: ", stats)
	quit()
