extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _fail(reason:String) -> void:
	push_error("STAFF_CORE_UV2 FAIL: "+reason)
	quit(1)
func _run() -> void:
	var inv:Variant=JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("staff_core_inventory.json")))
	if not inv is Dictionary or inv.get("status")!="unbaked-stair-core-review-only" or inv.get("native_bake_approved")!=false:
		_fail("Invalid review-only inventory")
		return
	var packed:=load("res://".path_join("staff_core.tscn")) as PackedScene
	if packed==null:
		_fail("Missing staged scene")
		return
	var scene:=packed.instantiate() as Node3D
	root.add_child(scene)
	var meshes:=scene.find_children("*","MeshInstance3D",true,false)
	var gi:=scene.get_node_or_null("Indirect") as LightmapGI
	if gi==null or not gi.directional or not gi.interior or gi.light_data!=null or gi.environment_mode!=LightmapGI.ENVIRONMENT_MODE_DISABLED or gi.get_child_count()!=7 or meshes.size()!=inv["receivers"].size() or not scene.find_children("*","Light3D",true,false).is_empty():
		_fail("Receiver or probe inventory, or unexpected atlas/lights")
		return
	var seen:Dictionary={}
	for node:MeshInstance3D in meshes:
		var id:=str(node.name)
		var row:Dictionary=inv["receivers"].get(id,{})
		var mesh:=node.mesh as BoxMesh
		var mat:=node.get_active_material(0) as BaseMaterial3D
		if row.is_empty() or seen.has(id) or mesh==null or not mesh.add_uv2 or mat==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or node.gi_mode!=GeometryInstance3D.GI_MODE_STATIC:
			_fail("Invalid fixed receiver "+id)
			return
		seen[id]=true
		var a:Array=row["transform"]
		var expected:=Transform3D(Vector3(a[0],a[1],a[2]),Vector3(a[3],a[4],a[5]),Vector3(a[6],a[7],a[8]),Vector3(a[9],a[10],a[11]))
		var size:Array=row["dimensions_m"]
		if not node.transform.is_equal_approx(expected) or not mesh.size.is_equal_approx(Vector3(size[0],size[1],size[2])):
			_fail("Changed source geometry "+id)
			return
		for slot in mesh.get_surface_count():
			var arrays:=mesh.surface_get_arrays(slot)
			var uv:Variant=arrays[Mesh.ARRAY_TEX_UV2]
			if not uv is PackedVector2Array or uv.is_empty() or uv.size()!=arrays[Mesh.ARRAY_VERTEX].size():
				_fail("Missing UV2 "+id)
				return
			for point:Vector2 in uv:
				if not point.is_finite() or point.x<0 or point.x>1 or point.y<0 or point.y>1:
					_fail("Invalid UV2 "+id)
					return
	for probe:LightmapProbe in gi.get_children():
		var at:Array=inv["probes"].get(str(probe.name),[])
		if at.size()!=3 or not probe.position.is_equal_approx(Vector3(at[0],at[1],at[2])):
			_fail("Changed probe datum")
			return
	print("STAFF_CORE_UV2 PASS: ",meshes.size()," receivers and ",gi.get_child_count()," probes; unbaked review only")
	scene.free()
	quit(0)
