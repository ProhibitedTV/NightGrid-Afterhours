extends RefCounted
## One depth surface per rigid part, using its original indexed triangles.
## Only call during construction, after finishes are applied. The owner is
## the finite shop kit or fleet, never the set of streamed scene instances.
const WINDOW = preload("res://shaders/row_glass.gdshader")
const PAINT = preload("res://shaders/vehicle_paint.gdshader")
const GLASS = preload("res://shaders/vehicle_glazing.gdshader")
const RUBBER = preload("res://shaders/fleet_rubber.gdshader")
const HARDWARE = preload("res://shaders/traffic_hardware.gdshader")
const BANK = preload("res://assets/models/nightgrid/shop_row/exchange_depth.res")
var _meshes := {}
var _kit_depth := {}

# The row library owns the material slots. Its clock updates emission
# only. Cache eligibility as well as the result across streamed blocks.
func _static_depth(source: ArrayMesh) -> ArrayMesh:
	if not _kit_depth.has(source):
		_kit_depth[source] = _caster(source)
	return _kit_depth[source]

static func opaque_slots(source: Mesh, view: MeshInstance3D = null) -> Array[int]:
	if source == null or (source is ArrayMesh and source.get_blend_shape_count()):
		return []
	var surfaces: Array[int] = []
	for i in source.get_surface_count():
		if source is ArrayMesh and (source.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES or source.surface_get_format(i) & Mesh.ARRAY_FORMAT_BONES):
			return []
		var mat := view.get_active_material(i) if view else source.surface_get_material(i)
		if not mat:
			if view and view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				surfaces.append(i)
				continue
			return []
		if mat.next_pass:
			return []
		if mat is BaseMaterial3D:
			if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				continue
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.cull_mode != BaseMaterial3D.CULL_BACK or mat.grow:
				return []
		elif mat is ShaderMaterial:
			if mat.shader == GLASS:
				continue
			if mat.shader not in [WINDOW, PAINT, RUBBER, HARDWARE]:
				return []
		else:
			return []
		surfaces.append(i)
	return surfaces

static func display_parts(car: Node3D) -> Array:
	# Only fixed, parked exhibits have a single immutable local space.
	var parts := []
	for view: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
		if not view.mesh or view.skin or not view.is_visible_in_tree() or view.layers != 1:
			continue
		if view.visibility_range_begin or view.visibility_range_end or view.material_overlay:
			continue
		if view.cast_shadow not in [GeometryInstance3D.SHADOW_CASTING_SETTING_ON,GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY]:
			continue
		if not (view.mesh is ArrayMesh or view.mesh is BoxMesh or view.mesh is CylinderMesh):
			continue
		var slots := opaque_slots(view.mesh,view)
		if slots.is_empty():
			continue
		var pose := view.transform
		var owner_node := view.get_parent_node_3d()
		while owner_node != car:
			pose = owner_node.transform * pose
			owner_node = owner_node.get_parent_node_3d()
		if pose.basis.determinant() > 0.0:
			parts.append([view,slots,pose])
	return parts

static func display_signature(parts: Array) -> int:
	var values := []
	for part in parts:
		var mesh: Mesh = part[0].mesh
		values.append([part[2],part[1],mesh.get_aabb(),mesh.get_surface_count()])
	return hash(values)

static func row_signature(source: ArrayMesh, slots: Array[int]) -> int:
	# Glazing can extend past the casters. Validate the source bounds,
	# slot topology and opacity instead of comparing to the opaque AABB.
	var layout := [slots,source.get_aabb()]
	for i in slots:
		layout.append(Vector2i(source.surface_get_array_len(i),source.surface_get_array_index_len(i)))
	return hash(layout)

static func patron(rig: Node3D) -> void:
	# The original mesh remains the sole visible body. Its child shares
	# the same skin and skeleton, including every animation and pose edit.
	for view: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		if not view.skin or not view.mesh is ArrayMesh or view.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			continue
		if view.mesh.get_blend_shape_count() or not BANK.has_meta(view.mesh.resource_name):
			continue
		var mesh := BANK.get_meta(view.mesh.resource_name) as ArrayMesh
		if not mesh.has_meta("slots") or mesh.get_meta("signature") != view.mesh.get_surface_count():
			continue
		var caster := MeshInstance3D.new()
		caster.name = "PatronDepth"
		caster.mesh = mesh
		caster.skin = view.skin
		caster.skeleton = NodePath("../"+str(view.skeleton))
		var slots: Array = mesh.get_meta("slots")
		for i in slots.size():
			if slots[i] >= 0:
				caster.set_surface_override_material(i,view.get_active_material(slots[i]))
		mount(view,caster)

static func fixtures(front: Node3D, unit: BoxMesh) -> void:
	# One shadow-only batch per frontage, never across building boundaries.
	var parts: Array[MeshInstance3D] = []
	for child in front.get_children():
		var part := child as MeshInstance3D
		if not part or not part.mesh is BoxMesh or not part.visible:
			continue
		if part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or part.visibility_range_end:
			continue
		if opaque_slots(part.mesh,part).size() == 1:
			parts.append(part)
	if parts.size() < 3:
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = unit
	batch.instance_count = parts.size()
	for i in parts.size():
		var part := parts[i]
		batch.set_instance_transform(i,part.transform.scaled_local(part.mesh.size))
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var caster := MultiMeshInstance3D.new()
	caster.name = "FixtureDepth"
	caster.multimesh = batch
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	front.add_child(caster)

static func park(car: Node3D, key: StringName, restore: Variant = null) -> void:
	var mesh := BANK.get_meta(key) as ArrayMesh
	var parts := display_parts(car)
	if mesh == null or mesh.get_meta("signature") != display_signature(parts):
		return
	var caster := MeshInstance3D.new()
	caster.name = "DisplayDepth"
	caster.mesh = mesh
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	car.add_child(caster)
	for entry in parts:
		var part: MeshInstance3D = entry[0]
		if restore != null:
			restore.append([part,part.cast_shadow])
		if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			part.hide()
		else:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func attach_baked(part: MeshInstance3D, bank: Resource) -> bool:
	var mesh := part.mesh as ArrayMesh
	if not mesh or part.skin or part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		return false
	if mesh.resource_name.is_empty() or not bank.has_meta(mesh.resource_name):
		return false
	var depth := bank.get_meta(mesh.resource_name) as ArrayMesh
	var slots := opaque_slots(mesh,part)
	if slots.size()<3 or row_signature(mesh,slots)!=depth.get_meta("signature"):
		return false
	var caster := MeshInstance3D.new()
	caster.mesh = depth
	mount(part,caster)
	return true

func _caster(source: ArrayMesh, view: MeshInstance3D = null) -> ArrayMesh:
	if source == null or source.get_surface_count() < 3:
		return null
	var surfaces := opaque_slots(source,view)
	if surfaces.size() < 3:
		return null
	# Instances can have different finishes. Include the actual opaque set.
	var key := [source, surfaces]
	if _meshes.has(key):
		return _meshes[key]
	if source.resource_name != "" and BANK.has_meta(source.resource_name):
		var baked := BANK.get_meta(source.resource_name) as ArrayMesh
		if baked and baked.get_meta("signature") == row_signature(source,surfaces):
			_meshes[key] = baked
			return baked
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
		mount(view,caster)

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
		mount(view,caster)

static func mount(view: GeometryInstance3D, caster: GeometryInstance3D) -> void:
	if caster.name == &"":
		caster.name = "RigidDepth"
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.layers = view.layers
	caster.visibility_range_begin = view.visibility_range_begin
	caster.visibility_range_end = view.visibility_range_end
	caster.visibility_range_begin_margin = view.visibility_range_begin_margin
	caster.visibility_range_end_margin = view.visibility_range_end_margin
	view.add_child(caster)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
