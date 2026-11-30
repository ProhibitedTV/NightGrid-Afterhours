extends SceneTree
## Load the isolated scene in a fresh process. Never trust staging alone.
func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("WORKFLOOR_INPUT FAIL: "+reason)
	quit(1)

func _run() -> void:
	var inputs: Variant=JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("inputs.json")))
	var inv: Variant=JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("receiver_inventory.json")))
	if not inputs is Dictionary or inputs.get("profile")!="synaxis-workfloor" or not inv is Dictionary or inv.get("status")!="unbaked-candidate":
		_fail("Missing workfloor contracts")
		return
	var packed:=load("res://"+str(inputs["scene"])) as PackedScene
	if packed==null:
		_fail("Scene cannot reload")
		return
	var scene:=packed.instantiate() as Node3D
	root.add_child(scene)
	var gi:=scene.get_node_or_null("Indirect") as LightmapGI
	var meshes:=scene.find_children("*","MeshInstance3D",true,false)
	if gi==null or not gi.directional or not gi.interior or gi.environment_mode!=LightmapGI.ENVIRONMENT_MODE_DISABLED or meshes.size()!=int(inputs["receivers"]) or meshes.size()!=inv["receivers"].size() or gi.get_child_count()!=int(inputs["probes"]) or not scene.find_children("*","Light3D",true,false).is_empty():
		_fail("Scene inventory mismatch")
		return
	for mesh: MeshInstance3D in meshes:
		if not inv["receivers"].has(str(mesh.name)) or mesh.gi_mode!=GeometryInstance3D.GI_MODE_STATIC or mesh.mesh==null or mesh.mesh.lightmap_size_hint.x<=0 or mesh.mesh.lightmap_size_hint.y<=0:
			_fail("Invalid receiver "+str(mesh.name))
			return
		for surface in mesh.mesh.get_surface_count():
			var material:=mesh.get_active_material(surface) as BaseMaterial3D
			var arrays:=mesh.mesh.surface_get_arrays(surface)
			var uv: Variant=arrays[Mesh.ARRAY_TEX_UV2]
			if material==null or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or not uv is PackedVector2Array or uv.is_empty() or uv.size()!=arrays[Mesh.ARRAY_VERTEX].size():
				_fail("Invalid opaque material or UV2: "+str(mesh.name))
				return
			for at: Vector2 in uv:
				if not at.is_finite() or at.x<0 or at.y<0 or at.x>1 or at.y>1:
					_fail("Non-normalized UV2")
					return
	var lab_rows: Array=inv.get("lab_inventory",[])
	if int(inputs["level"])==1:
		if lab_rows.size()<30:
			_fail("Engineering lab opaque inventory missing")
			return
		for row: Dictionary in lab_rows:
			var prefix: String=row["receiver_prefix"]
			if not inv["receivers"].has(prefix+"_S0_C0") or not scene.has_node(prefix+"_S0_C0"):
				_fail("Missing matching opaque lab receiver")
				return
	elif not lab_rows.is_empty():
		_fail("Lab receivers on another floor")
		return
	for probe: LightmapProbe in gi.get_children():
		var at: Array=inv["probes"].get(str(probe.name),[])
		if at.size()!=3 or not probe.position.is_equal_approx(Vector3(at[0],at[1],at[2])):
			_fail("Probe datum changed")
			return
	var data:=gi.light_data
	if "--baked" in OS.get_cmdline_user_args():
		if data==null or data.get_user_count()!=meshes.size() or data.lightmap_textures.is_empty() or not data.is_using_spherical_harmonics():
			_fail("Missing matched directional atlas")
			return
		var seen: Dictionary={}
		for i in data.get_user_count():
			var path:=data.get_user_path(i)
			if seen.has(path) or not gi.get_node_or_null(path) is MeshInstance3D:
				_fail("Invalid atlas receiver path")
				return
			seen[path]=true
	elif data!=null:
		_fail("Unbaked scene contains an atlas")
		return
	print("WORKFLOOR_INPUT PASS: ",meshes.size()," receivers and ",gi.get_child_count()," probes")
	scene.free()
	quit(0)
