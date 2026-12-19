extends RefCounted
## One depth surface per rigid part, using its original indexed triangles.
## Only call during construction, after finishes are applied. The owner is
## the finite shop kit or fleet, never the set of streamed scene instances.
const WINDOW = preload("res://shaders/row_glass.gdshader")
const PAINT = preload("res://shaders/vehicle_paint.gdshader")
const GLASS = preload("res://shaders/vehicle_glazing.gdshader")
var _meshes := {}
var _kit_depth := {}

# The row library owns the material slots. Its clock updates emission
# only. Cache eligibility as well as the result across streamed blocks.
func _static_depth(source: ArrayMesh) -> ArrayMesh:
	if not _kit_depth.has(source):
		_kit_depth[source] = _caster(source)
	return _kit_depth[source]

func _caster(source: ArrayMesh, view: MeshInstance3D = null) -> ArrayMesh:
	if source == null or source.get_blend_shape_count() or source.get_surface_count() < 3:
		return null
	var surfaces: Array[int] = []
	for i in source.get_surface_count():
		if source.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES or source.surface_get_format(i) & Mesh.ARRAY_FORMAT_BONES:
			return null
		var mat := view.get_active_material(i) if view else source.surface_get_material(i)
		if not mat or mat.next_pass:
			return null
		if mat is BaseMaterial3D:
			if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				continue
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.cull_mode != BaseMaterial3D.CULL_BACK or mat.grow:
				return null
		elif mat is ShaderMaterial:
			if mat.shader == GLASS:
				continue
			if mat.shader != WINDOW and mat.shader != PAINT:
				return null
		else:
			return null
		surfaces.append(i)
	if surfaces.size() < 3:
		return null
	# Instances can have different finishes. Include the actual opaque set.
	var key := [source, surfaces]
	if _meshes.has(key):
		return _meshes[key]
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	var depth := source.shadow_mesh if source.shadow_mesh != null else source
	for i in surfaces:
		var data := depth.surface_get_arrays(i)
		var offset := points.size()
		points.append_array(data[Mesh.ARRAY_VERTEX])
		if data[Mesh.ARRAY_INDEX] == null:
			return null
		var local: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for j in local.size():
			local[j] += offset
		indices.append_array(local)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	var merged := ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[key] = merged
	return merged

func attach(view: MeshInstance3D, fixed_slots := false) -> void:
	if not view.mesh is ArrayMesh or view.skin or view.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		return
	var mesh := _static_depth(view.mesh) if fixed_slots else _caster(view.mesh,view)
	if mesh:
		var caster := MeshInstance3D.new()
		caster.mesh = mesh
		_mount(view,caster)

# Populate both immutable stacks with the original transforms, without a
# rendering-server readback. Their lifetimes match the original stack.
func stack(source: Mesh, poses: Array[Transform3D]) -> Array[MultiMesh]:
	var pair: Array[MultiMesh] = []
	for mesh in [source,_static_depth(source as ArrayMesh)]:
		if mesh == null:
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i,poses[i])
		pair.append(batch)
	return pair

func mount_stack(view: MultiMeshInstance3D, pair: Array[MultiMesh]) -> void:
	view.multimesh = pair[0]
	if pair.size() == 2:
		var caster := MultiMeshInstance3D.new()
		caster.multimesh = pair[1]
		_mount(view,caster)

func _mount(view: GeometryInstance3D, caster: GeometryInstance3D) -> void:
	caster.name = "RigidDepth"
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.layers = view.layers
	caster.visibility_range_begin = view.visibility_range_begin
	caster.visibility_range_end = view.visibility_range_end
	caster.visibility_range_begin_margin = view.visibility_range_begin_margin
	caster.visibility_range_end_margin = view.visibility_range_end_margin
	view.add_child(caster)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
