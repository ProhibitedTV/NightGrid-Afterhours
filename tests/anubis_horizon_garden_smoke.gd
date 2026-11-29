extends SceneTree
const Garden = preload("res://scripts/horizon_commons_garden.gd")
func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var garden := Garden.new()
	root.add_child(garden)
	var count := 0
	var shared: Material
	for side in ["W","E"]:
		for row in [-9,5]:
			var bed := garden.get_node("RaisedBed_%s_%d"%[side,row])
			var wall := bed.get_node("RetainingWall").get_child(1) as MeshInstance3D
			var tool := bed.get_node_or_null("BakedToolbox") as MeshInstance3D
			var pot := bed.get_node_or_null("BakedHosePot") as MeshInstance3D
			if tool == null or pot == null or not bed.has_node("BakedHosePotCollision"):
				push_error("Missing garden payload or collider")
				quit(1)
				return
			var tool_bounds: AABB = tool.transform * tool.mesh.get_aabb()
			var pot_bounds: AABB = pot.transform * pot.mesh.get_aabb()
			var mat := wall.material_override as StandardMaterial3D
			if absf(tool_bounds.position.y-.64)>.002 or absf(pot_bounds.position.y)>.002 or mat == null or mat.albedo_texture == null or not mat.normal_enabled or mat.roughness_texture == null or (shared != null and shared != mat):
				push_error("Garden fit or shared baked material missing")
				quit(1)
				return
			shared = mat
			count += 3
		for row in [-12,-4,4]:
			var drain := garden.get_node_or_null("GardenDrain_%s_%d/BakedDrain"%[side,row]) as MeshInstance3D
			if drain == null:
				push_error("Missing baked drain")
				quit(1)
				return
			var bounds: AABB = drain.transform * drain.mesh.get_aabb()
			if bounds.size.y > .056 or bounds.end.y > .0385:
				push_error("Drain exceeds original shallow envelope")
				quit(1)
				return
			count += 1
	if count != 18 or garden.trail_stop(Vector3(-9,.15,-9)) != 0:
		push_error("Garden sites or civic trail changed")
		quit(1)
		return
	print("ANUBIS_HORIZON PASS: 18 dressed sites")
	quit(0)
