extends SceneTree
## Independent validation of real imported candidate receivers before and
## after native baking. Headless import is not evidence of a successful bake.

func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("CAMPUS_BAKE FAIL: "+message)
	quit(1)

func _verify() -> void:
	var baked := "--baked" in OS.get_cmdline_user_args()
	var inputs: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://inputs.json"))
	if not inputs is Dictionary or inputs.get("profile")!="synaxis-campus":
		_fail("Missing isolated campus staging contract")
		return
	var path := "res://"+str(inputs["scene"])
	var packed := load(path) as PackedScene
	if packed==null:
		_fail("Cannot load actual staged scene")
		return
	var room := packed.instantiate() as Node3D
	root.add_child(room)
	var gi := room.get_node_or_null("Indirect") as LightmapGI
	if gi==null or gi.get_child_count()!=int(inputs["probes"]) or gi.environment_mode!=LightmapGI.ENVIRONMENT_MODE_DISABLED or not gi.directional:
		_fail("Incorrect directional GI or probe inventory")
		return
	if not room.find_children("*","Light3D",true,false).is_empty():
		_fail("Realtime lights leaked into fixed-emitter bake")
		return
	var meshes := room.find_children("*","MeshInstance3D",true,false)
	if meshes.size()!=int(inputs["receivers"]):
		_fail("Receiver inventory: expected "+str(inputs["receivers"])+" actual "+str(meshes.size()))
		return
	for item: MeshInstance3D in meshes:
		if item.mesh==null or item.gi_mode!=GeometryInstance3D.GI_MODE_STATIC:
			_fail("Missing static receiver "+str(item.get_path()))
			return
		for slot in item.mesh.get_surface_count():
			var arrays := item.mesh.surface_get_arrays(slot)
			var uv: Variant = arrays[Mesh.ARRAY_TEX_UV2]
			if not uv is PackedVector2Array or uv.size()!=arrays[Mesh.ARRAY_VERTEX].size():
				_fail("Missing UV2 at "+str(item.get_path()))
				return
			for point: Vector2 in uv:
				if not point.is_finite() or point.x<0 or point.y<0 or point.x>1 or point.y>1:
					_fail("Invalid UV2 at "+str(item.get_path()))
					return
	for name in ["Floor","Walls","Ceiling","CampusFloor","CampusWalls","CampusCeiling"]:
		var view := room.get_node_or_null("Shell/"+name) as MeshInstance3D
		if view==null or view.material_override==null:
			_fail("Missing shell material override "+name)
			return
	var count := int(inputs.get("campus_fixture_count", 15))
	if count not in [15, 20] or int(inputs["receivers"]) != 9 + 5 * (count + 1):
		_fail("Unexpected fixture count")
		return
	for i in range(count):
		var fixture := room.get_node_or_null("CampusLuminaire%02d"%i) as Node3D
		var diffuser := fixture.get_node_or_null("Diffuser") as MeshInstance3D if fixture!=null else null
		if diffuser==null or not diffuser.material_override is StandardMaterial3D or not diffuser.material_override.emission_enabled:
			_fail("Missing authored emissive fixture "+str(i))
			return
	var data := gi.light_data
	if baked:
		if data==null or data.get_user_count()!=meshes.size() or data.lightmap_textures.is_empty() or not data.is_using_spherical_harmonics():
			_fail("Missing matched directional atlas")
			return
		var paths := {}
		for i in data.get_user_count():
			var user := data.get_user_path(i)
			if paths.has(user) or not gi.get_node_or_null(user) is MeshInstance3D:
				_fail("Invalid or duplicated receiver assignment "+str(user))
				return
			paths[user]=true
	elif data!=null:
		_fail("Staging reused old atlas")
		return
	print("CAMPUS_BAKE_INPUT PASS: ",meshes.size()," UV2 receivers, ",gi.get_child_count()," probes; baked=",baked)
	room.free()
	quit(0)
