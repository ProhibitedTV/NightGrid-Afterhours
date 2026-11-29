extends SceneTree
const Workfloor = preload("res://scripts/synaxis_workfloor.gd")
func _initialize() -> void:
	call_deferred("_verify")
func _fail(reason: String) -> void:
	push_error("ANUBIS_OFFICE: "+reason)
	quit(1)
func _verify() -> void:
	var total := 0
	var shared: Dictionary = {}
	for level in range(1,5):
		var floor := Workfloor.new()
		floor.level = level
		root.add_child(floor)
		var fixtures := floor.get_node("AnubisOfficeFixtures") as Node3D
		var trays := 0
		var pods := 0
		for child in fixtures.get_children():
			var view := child as MultiMeshInstance3D
			if view == null or view.multimesh == null or view.multimesh.mesh == null:
				_fail("invalid batch")
				return
			var id := str(view.name)
			if shared.has(id) and shared[id] != view.multimesh.mesh:
				_fail("mesh not shared")
				return
			shared[id] = view.multimesh.mesh
			if id.begins_with("tray"):
				trays += view.multimesh.instance_count
			elif id.begins_with("power"):
				pods += view.multimesh.instance_count
			else:
				_fail("unexpected fixture")
				return
			for i in view.multimesh.instance_count:
				var bounds: AABB = view.multimesh.get_instance_transform(i) * view.multimesh.mesh.get_aabb()
				if not bounds.position.is_finite() or bounds.size.length() <= .001:
					_fail("invalid fixture bounds")
					return
		if trays != 0 or pods != (1 if level==1 else 2):
			_fail("incorrect fixture count on floor "+str(level))
			return
		if floor.get_floor_stats()["desks"] != 28 or floor.get_floor_stats()["raceways"] != 28:
			_fail("desk/raceway count changed")
			return
		floor.set_occupied(true)
		if not fixtures.visible:
			_fail("occupied fixtures hidden")
			return
		floor.set_occupied(false)
		if fixtures.visible:
			_fail("inactive fixtures visible")
			return
		total += trays+pods
		floor.queue_free()
		await process_frame
	if total != 7 or shared.size()!=2:
		_fail("incomplete fixture population")
		return
	print("ANUBIS_OFFICE PASS: 112 authored raceway fallbacks, seven imported table power pods")
	quit(0)
