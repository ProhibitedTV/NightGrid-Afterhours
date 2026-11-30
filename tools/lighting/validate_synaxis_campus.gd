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
	var fitout: Dictionary = inputs.get("fitout_inventory", {})
	var finish: Array = inputs.get("finish_inventory", [])
	var furniture: Dictionary=inputs.get("furniture_inventory",{})
	var experiment: String = inputs.get("experiment","baseline")
	var is_architectural := experiment.begins_with("architectural-")
	if count not in [15, 19, 20, 21] or (count in [19,21]) != (not fitout.is_empty()) or is_architectural != (not finish.is_empty()) or (experiment=="architectural-furnished") != (not furniture.is_empty()) or int(inputs["receivers"]) != 9 + 5 * (count + 1) + fitout.size() + finish.size() + furniture.size():
		_fail("Unexpected fixture count")
		return
	for i in range(count):
		var fixture := room.get_node_or_null("CampusLuminaire%02d"%i) as Node3D
		var diffuser := fixture.get_node_or_null("Diffuser") as MeshInstance3D if fixture!=null else null
		if diffuser==null or not diffuser.material_override is StandardMaterial3D or not diffuser.material_override.emission_enabled:
			_fail("Missing authored emissive fixture "+str(i))
			return
	if not fitout.is_empty():
		var art := room.get_node_or_null("BreakroomFitout") as Node3D
		if art == null or not art.position.is_equal_approx(Vector3(20.015,0,27.45)) or not art.basis.is_equal_approx(Basis(Vector3.UP, PI)) or art.find_children("*","MeshInstance3D",true,false).size()!=fitout.size():
			_fail("Missing rigid relocated fitout")
			return
		for label: String in fitout:
			var mesh := art.get_node_or_null(label) as MeshInstance3D
			if mesh == null:
				_fail("Missing authored room mesh "+label)
				return
			for slot: String in fitout[label]:
				var index := int(slot)
				if index >= mesh.mesh.get_surface_count():
					_fail("Missing authored material slot")
					return
				var original := mesh.mesh.surface_get_material(index)
				var material := mesh.get_surface_override_material(index) as StandardMaterial3D
				var expected: String = fitout[label][slot]
				if original == null or original.resource_name != expected or material == null or material.resource_name != expected or (expected == "Diffuser" and not material.emission_enabled):
					_fail("Incorrect room material "+label+"/"+slot)
					return
	if not finish.is_empty():
		var trim := room.get_node_or_null("CampusArchitecturalFinish") as Node3D
		if trim==null or trim.get_child_count()!=finish.size():
			_fail("Missing architectural finish inventory")
			return
		for row: Dictionary in finish:
			var view := trim.get_node_or_null(str(row["name"])) as MeshInstance3D
			if view==null or not view.mesh is BoxMesh or not view.material_override is StandardMaterial3D:
				_fail("Missing physical finish "+str(row["name"]))
				return
			var at: Array=row["center"]
			var size: Array=row["size"]
			if not view.position.is_equal_approx(Vector3(at[0],at[1],at[2])) or not view.mesh.size.is_equal_approx(Vector3(size[0],size[1],size[2])) or not view.mesh.add_uv2:
				_fail("Finish datum or UV2 mismatch "+str(row["name"]))
				return
	if not furniture.is_empty():
		var group:=room.get_node_or_null("CampusFurnitureFitout")
		if group==null or group.get_child_count()!=furniture.size():
			_fail("Missing actual furniture receiver hierarchy")
			return
		for id: String in furniture:
			var view:=group.get_node_or_null(id) as MeshInstance3D
			if view==null or view.mesh==null or view.mesh.get_surface_count()!=1 or not view.get_active_material(0) is BaseMaterial3D or view.get_active_material(0).transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
				_fail("Invalid furniture receiver "+id)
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
