extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _bounds(stage: Node3D, id: String) -> Dictionary:
	var mi := stage.get_node_or_null(id) as MeshInstance3D
	if mi == null:
		return {}
	var a := mi.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var tangent: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	if vertices.size()!=6 or uv.size()!=6 or tangent.size()!=24:
		return {}
	for i in range(6):
		var at := vertices[i]
		if not uv[i].is_equal_approx(Vector2(at.x,at.z)/3.5) or absf(tangent[i*4]-1.0)>.001:
			return {}
	return {"minx":vertices[0].x,"maxx":vertices[2].x,"f":vertices[0].y,"t":vertices[2].y,
		"start_z":vertices[0].z,"end_z":vertices[2].z,"material":mi.mesh.surface_get_material(0)}

func _run() -> void:
	var owner: RefCounted = (load("res://tools/qa/quay_market_visual_swap.gd") as GDScript).new()
	var stage := Node3D.new()
	root.add_child(stage)
	var dry := StandardMaterial3D.new()
	var damp := StandardMaterial3D.new()
	owner.call("_layout",stage,dry,StandardMaterial3D.new(),damp)
	for slot: Array in [
		["WearingCourseNorthTaper","North"],["OnlyWearingCourse","Core"],["WearingCourseSouthTaper","South"],
	]:
		var base := _bounds(stage,slot[0])
		var west := _bounds(stage,"InlaidWest"+str(slot[1]))
		var east := _bounds(stage,"InlaidEast"+str(slot[1]))
		if base.is_empty() or west.is_empty() or east.is_empty():
			push_error("Missing flush seam surface")
			quit(1)
			return
		for key: String in ["f","t","start_z","end_z"]:
			if absf(base[key]-west[key])>.00001 or absf(base[key]-east[key])>.00001:
				push_error("Unowned stepped seam at "+str(slot[1]))
				quit(1)
				return
		if not is_equal_approx(west["minx"],-8.0) or not is_equal_approx(east["maxx"],-2.0) or not is_equal_approx(west["maxx"],base["minx"]) or not is_equal_approx(east["minx"],base["maxx"]) or base["material"]!=dry or west["material"]!=damp or east["material"]!=damp:
			push_error("Surface coverage or inherited material changed")
			quit(1)
			return
	for pair: Array in [["WarningTileWest",true],["WarningTileEast",false]]:
		var pad := stage.get_node_or_null(pair[0]) as MeshInstance3D
		var verts: PackedVector3Array = pad.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in verts:
			var skin := vertex.y-float(owner.call("_ramp_top",vertex.x,pair[1]))
			if absf(skin-.002)>.00001:
				push_error("Warning tile floats above the render ramp")
				quit(1)
				return
	if not stage.find_children("*","CollisionObject3D",true,false).is_empty() or stage.has_node("RibbonWest") or stage.has_node("RibbonEast"):
		push_error("This render inlay must not create physics or free-floating trim")
		quit(1)
		return
	print("QUAY_FLUSH_GEOMETRY_OK panels=9 bands=6 height_delta_m=0.000 tactile_skin_m=0.002 physical_bodies=0")
	quit()
