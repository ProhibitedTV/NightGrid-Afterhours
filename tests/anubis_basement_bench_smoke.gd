extends SceneTree
const Basement = preload("res://scripts/synaxis_basement.gd")
func _initialize() -> void:
	call_deferred("_verify")
func _fail(reason: String) -> void:
	push_error("ANUBIS_BASEMENT: "+reason)
	quit(1)
func _verify() -> void:
	var floor := Basement.new()
	root.add_child(floor)
	var stats: Dictionary = floor.basement_stats()
	if stats["racks"] != 20 or stats["colliders"] < 8:
		_fail("Original rack/collision contract changed")
		return
	for i in range(3):
		var view := floor.get_node_or_null("BakedBenchEquipment%d"%i) as MeshInstance3D
		if view == null or view.mesh == null or view.get_meta("anubis_dressing_asset","") != Basement.BENCH_IDS[i]:
			_fail("Missing imported bench equipment")
			return
		var bounds: AABB = view.transform * view.mesh.get_aabb()
		if absf(bounds.position.y-.98)>.002 or bounds.size.x>.421 or bounds.size.y>.231 or bounds.size.z>.451 or not bounds.position.is_finite():
			_fail("Equipment exceeds original bench envelope")
			return
		if absf(bounds.get_center().x-(4.05+i*.55))>.002:
			_fail("Bench anchor changed")
			return
	print("ANUBIS_BASEMENT PASS: three imported bench props, 20 original server racks")
	quit(0)
