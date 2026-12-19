extends SceneTree
## Validate the packed resources against the real kit and the six fixed
## parking displays, including every near-field triangle in draw order.
const Row = preload("res://scripts/shop_row.gd")
const Parking = preload("res://scripts/synaxis_founder_parking.gd")
const Depth = preload("res://scripts/rigid_depth.gd")
const Fit = preload("res://scripts/anubis_fitted_dressing.gd")
const Machine = preload("res://assets/art/anubis/hospitality/espresso.glb")
const Cast = preload("res://scripts/resident_cast.gd")
var failures := 0
var levels := 0

func _initialize() -> void:
	call_deferred("_verify")

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _faces(source: Mesh, slots: Array, pose := Transform3D.IDENTITY) -> PackedVector3Array:
	var result := PackedVector3Array()
	if source is ArrayMesh and source.shadow_mesh:
		source = source.shadow_mesh
	for i: int in slots:
		var arrays := source.surface_get_arrays(i)
		var verts: PackedVector3Array = pose * arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_INDEX] == null:
			result.append_array(verts)
		else:
			for index in arrays[Mesh.ARRAY_INDEX]:
				result.append(verts[index])
	return result

func _lods(mesh: ArrayMesh) -> void:
	for i in mesh.get_surface_count():
		var surface := RenderingServer.mesh_get_surface(mesh.get_rid(),i)
		var count: int = surface.index_count
		var edge := 0.0
		var stride := 2 if surface.vertex_count <= 65536 else 4
		for lod in surface.get("lods",[]):
			var buffer: PackedByteArray = lod.index_data
			_check(lod.edge_length > edge and buffer.size()% (3*stride) == 0, "LOD order or alignment")
			_check(buffer.size()/stride < count,"LOD must reduce triangle count")
			for j in range(0,buffer.size(),stride):
				var index := buffer.decode_u16(j) if stride == 2 else buffer.decode_u32(j)
				if index >= surface.vertex_count:
					_check(false,"invalid LOD index")
					return
			edge = lod.edge_length
			count = buffer.size()/stride
			levels += 1

func _verify() -> void:
	var kit := Row.new()
	kit._model("Gallery")
	kit._model("WorksStreet")
	kit._model("Reclaim")
	var models := 0
	for mesh: ArrayMesh in kit._models.values():
		if not Depth.BANK.has_meta(mesh.resource_name):
			continue
		var baked := kit._depth._static_depth(mesh) as ArrayMesh
		_check(baked == Depth.BANK.get_meta(mesh.resource_name), "cache miss "+mesh.resource_name)
		_check(_faces(baked,[0]) == _faces(mesh,Depth.opaque_slots(mesh)), "row topology "+mesh.resource_name)
		_lods(baked)
		models += 1
	_check(models >= 20,"incomplete kit")
	var original := Parking.new()
	original.set_meta("bake_depth",true)
	root.add_child(original)
	var candidate := Parking.new()
	root.add_child(candidate)
	for car in [original._car]+original._parked:
		var view := candidate.get_node(str(car.name)+"/DisplayDepth") as MeshInstance3D
		var points := PackedVector3Array()
		for entry in Depth.display_parts(car):
			points.append_array(_faces(entry[0].mesh,entry[1],entry[2]))
		_check(view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"parked caster")
		_check(points == _faces(view.mesh,[0]),"display topology "+str(car.name))
		_lods(view.mesh)
	candidate.free()
	original.free()
	for scene in Cast.MODELS:
		var rig := scene.instantiate()
		var actor := rig.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var mesh := actor.mesh as ArrayMesh
		var baked := Depth.BANK.get_meta(mesh.resource_name) as ArrayMesh
		_lods(baked)
		var slots: Array = baked.get_meta("slots")
		for i in slots.size():
			var group := []
			if slots[i] >= 0:
				group.append(slots[i])
			else:
				for j in mesh.get_surface_count():
					var mat := mesh.surface_get_material(j) as BaseMaterial3D
					if mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and mat.cull_mode == baked.surface_get_material(i).cull_mode:
						group.append(j)
			_check(_faces(baked,[i]) == _faces(mesh,group),"skin triangles "+mesh.resource_name)
			var binds := PackedInt32Array()
			var weights := PackedFloat32Array()
			for j: int in group:
				var data := mesh.surface_get_arrays(j)
				binds.append_array(data[Mesh.ARRAY_BONES])
				weights.append_array(data[Mesh.ARRAY_WEIGHTS])
			var streams := baked.surface_get_arrays(i)
			_check(binds == streams[Mesh.ARRAY_BONES],"bone indices")
			var packed: PackedFloat32Array = streams[Mesh.ARRAY_WEIGHTS]
			_check(weights.size() == packed.size(),"skin weight count")
			for j in packed.size():
				if absf(weights[j]-packed[j]) > .000016:
					_check(false,"skin weight drift")
					break
		rig.free()
	var model := Machine.instantiate()
	var source := model.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var pose := source.transform
	var parent := source.get_parent() as Node3D
	while parent:
		pose = parent.transform * pose
		parent = parent.get_parent() as Node3D
	pose = Transform3D(Fit._source_orientation(Machine.resource_path),Vector3.ZERO)*pose
	var host := Node3D.new()
	var machine := Fit.place(host,"Espresso",Machine,"espresso",Vector3(.78,.53,.58),Vector3.UP*1.12)
	_check(machine.mesh == Fit.ESPRESSO_FIT and machine.get_active_material(0)==source.get_active_material(0),"fit or finish fallback")
	# Recreate the former visible SurfaceTool path exactly. The GLB's
	# optimized shadow index stream can have a different index order.
	var reference := ArrayMesh.new()
	for i in source.mesh.get_surface_count():
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		builder.append_from(source.mesh,i,pose)
		builder.commit(reference)
		var live := machine.mesh.surface_get_arrays(i)
		var expected := reference.surface_get_arrays(i)
		for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT]:
			_check(live[slot] == expected[slot],"espresso fit stream "+str(slot))
	model.free()
	host.free()
	_check(levels > 0,"missing native LODs")
	print("EXCHANGE DEPTH rows=",models," parking=6 cast=6 levels=",levels," failures=",failures)
	quit(int(failures>0))
