extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var owner: RefCounted = (load("res://tools/qa/quay_market_visual_swap.gd") as GDScript).new()
	var stage := Node3D.new()
	root.add_child(stage)
	owner.call("_lay_course_limits",stage,StandardMaterial3D.new())
	var expected := {"WearingCourseNorthTaper":[-220.0,-219.52],
		"OnlyWearingCourse":[-219.52,-192.4],"WearingCourseSouthTaper":[-192.4,-192.0],
		"NorthConstructionJoint":[-219.935,-219.910],"SouthConstructionJoint":[-192.090,-192.065]}
	var corners := 0
	for name_value: String in expected:
		var node := stage.get_node_or_null(name_value) as MeshInstance3D
		if node == null or node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			push_error("Missing expected geometry "+name_value)
			quit(1)
			return
		var arrays := node.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var tangent: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		if vertices.size()!=6 or uv.size()!=vertices.size() or tangent.size()!=24:
			push_error("Course surface lost standard PBR arrays")
			quit(1)
			return
		for i in range(vertices.size()):
			var v := vertices[i]
			var interval: Array = expected[name_value]
			if not is_equal_approx(v.z,interval[0]) and not is_equal_approx(v.z,interval[1]):
				push_error("Course surface drifted from the owned edge")
				quit(1)
				return
			if not uv[i].is_equal_approx(Vector2(v.x,v.z)/3.5) or absf(tangent[4*i]-1.0)>.001:
				push_error("Legacy road UV stationing or tangent changed at seam")
				quit(1)
				return
			if is_equal_approx(v.z,-220.0) or is_equal_approx(v.z,-192.0):
				if absf(v.y-.008)>.0001:
					push_error("Unchanged asphalt seam is not flush")
					quit(1)
					return
				corners += 1
	if corners!=6 or not stage.find_children("*","CollisionObject3D",true,false).is_empty():
		push_error("Unexpected physical ownership or join endpoints")
		quit(1)
		return
	print("QUAY_CONSTRUCTION_LIMIT_OK joints=2 owned_surfaces=5 edge_datum_m=0.008 source_world_uv=true physical_bodies=0")
	quit()
