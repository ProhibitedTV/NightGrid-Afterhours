extends SceneTree
## Offline only. Keep the exact first index buffer and reuse Godot-imported
## decimations. No mesh readback or simplification during lot construction.
const Row = preload("res://scripts/shop_row.gd")
const Parking = preload("res://scripts/synaxis_founder_parking.gd")
const Depth = preload("res://scripts/rigid_depth.gd")
const OUTPUT = "res://assets/models/nightgrid/shop_row/exchange_depth.res"

var _points := PackedVector3Array()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _streams := []
var _thresholds := {}

func _initialize() -> void:
	call_deferred("_build")

func _append(mesh: Mesh, slots: Array, pose: Transform3D) -> void:
	var source := mesh
	if mesh is ArrayMesh and mesh.shadow_mesh != null:
		source = mesh.shadow_mesh
	for i: int in slots:
		var data := source.surface_get_arrays(i)
		var offset := _points.size()
		var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		_points.append_array(pose * verts)
		if data[Mesh.ARRAY_BONES] != null:
			assert(data[Mesh.ARRAY_BONES].size() == 4*verts.size())
			_bones.append_array(data[Mesh.ARRAY_BONES])
			_weights.append_array(data[Mesh.ARRAY_WEIGHTS])
		var base: PackedInt32Array
		if data[Mesh.ARRAY_INDEX] == null:
			base = PackedInt32Array(range(verts.size()))
		else:
			base = data[Mesh.ARRAY_INDEX]
		for j in base.size():
			base[j] += offset
		var levels := {0.0:base}
		var surface := RenderingServer.mesh_get_surface(source.get_rid(),i) if source is ArrayMesh else {}
		for level in surface.get("lods",[]):
			var raw: PackedByteArray = level.index_data
			var indices := PackedInt32Array()
			var stride := 2 if verts.size() <= 65536 else 4
			for j in range(0,raw.size(),stride):
				var idx := raw.decode_u16(j) if stride == 2 else raw.decode_u32(j)
				assert(idx < verts.size())
				indices.append(idx+offset)
			# Round up to a shared threshold. Never switch a surface earlier.
			var edge := float(level.edge_length)
			var scale := pose.basis.get_scale().abs()
			edge *= scale[scale.max_axis_index()]
			var threshold := pow(2.,ceilf(log(edge)/log(2.0)*2.)*.5)
			levels[threshold] = indices
			_thresholds[threshold] = true
		_streams.append(levels)

func _combine(edge: float) -> PackedInt32Array:
	var output := PackedInt32Array()
	for levels: Dictionary in _streams:
		var chosen := 0.0
		for key: float in levels:
			if key > chosen and key <= edge:
				chosen = key
		output.append_array(levels[chosen])
	return output

func _finish(key: String, signature: int, result := ArrayMesh.new()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_INDEX] = _combine(0.)
	if not _bones.is_empty():
		arrays[Mesh.ARRAY_BONES] = _bones
		arrays[Mesh.ARRAY_WEIGHTS] = _weights
	var lods := {}
	var edges := _thresholds.keys()
	edges.sort()
	var count: int = arrays[Mesh.ARRAY_INDEX].size()
	for edge: float in edges:
		var reduced := _combine(edge)
		# Avoid storing nearly-identical buffers for minor changes.
		if reduced.size() <= count*.85:
			lods[edge] = reduced
			count = reduced.size()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	result.resource_name = key
	result.set_meta("signature",signature)
	print("BAKE ",key," ",_streams.size()," surfaces ",arrays[Mesh.ARRAY_INDEX].size()/3," -> ",count/3," triangles ",lods.size()," levels")
	_points = PackedVector3Array()
	_bones = PackedInt32Array()
	_weights = PackedFloat32Array()
	_streams.clear()
	_thresholds.clear()
	return result

func _resident(source: ArrayMesh) -> ArrayMesh:
	var groups := {}
	var cutouts: Array[int] = []
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as BaseMaterial3D
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			cutouts.append(i)
			continue
		if not groups.has(mat.cull_mode):
			groups[mat.cull_mode] = []
		groups[mat.cull_mode].append(i)
	var mesh := ArrayMesh.new()
	var slots: Array[int] = []
	for group: Array in groups.values():
		slots.append(-1)
		_append(source,group,Transform3D.IDENTITY)
		_finish(source.resource_name,source.get_surface_count(),mesh)
		# Depth-only opaque streams have no tangents or normal maps.
		var mat := StandardMaterial3D.new()
		mat.cull_mode = source.surface_get_material(group[0]).cull_mode
		mesh.surface_set_material(mesh.get_surface_count()-1,mat)
	# Preserve each mask's UVs, weights and per-instance material rather
	# than treating hair, brows or faint details as a solid silhouette.
	for i in cutouts:
		slots.append(i)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(i))
	mesh.set_meta("slots",slots)
	return mesh

func _build() -> void:
	var bank := Resource.new()
	var row := Row.new()
	row._model("Gallery")
	row._model("WorksStreet")
	row._model("Reclaim")
	for id: String in row._models:
		var mesh: ArrayMesh = row._models[id]
		var slots := Depth.opaque_slots(mesh)
		if slots.size() < 3 or id in ["Outreach","Hydrant","Rewind","Supper","Matinee","Tide"]:
			continue
		_append(mesh,slots,Transform3D.IDENTITY)
		bank.set_meta(mesh.resource_name,_finish(mesh.resource_name,Depth.row_signature(mesh,slots)))
	var parking := Parking.new()
	parking.set_meta("bake_depth",true)
	root.add_child(parking)
	for key in ["JetsonFounderR9","CapitalAllocationS6"]:
		var car := parking.get_node(key)
		var parts := Depth.display_parts(car)
		for part in parts:
			_append(part[0].mesh,part[1],part[2])
		bank.set_meta(key,_finish(key,Depth.display_signature(parts)))
	parking.free()
	for scene: PackedScene in preload("res://scripts/resident_cast.gd").MODELS:
		var rig := scene.instantiate()
		var actor: MeshInstance3D = rig.find_children("*","MeshInstance3D",true,false)[0]
		bank.set_meta(actor.mesh.resource_name,_resident(actor.mesh))
		rig.free()
	var error := ResourceSaver.save(bank,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	print("EXCHANGE DEPTH ",error_string(error))
	quit(int(error != OK))
