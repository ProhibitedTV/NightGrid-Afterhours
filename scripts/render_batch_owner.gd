extends Node3D
## One node per city chunk instead of one MultiMeshInstance3D per material
## bucket. Static, non-interactive drawing is managed by RenderingServer.
## Physics/interaction/labels remain in the SceneTree. Batches are spatially
## separated upstream in city_details.gd, preserving their culling granularity.
##
## IMPORTANT: a server RID is not owned by the SceneTree. This node alone
## retains each backing MultiMesh and material, and frees all instance RIDs
## during chunk cancellation, teleport unload and world teardown.
var _instances: Array[RID] = []
var _meshes: Array[MultiMesh] = []
var _materials: Array[Material] = []
var _detail_count := 0

# RenderingServer.multimesh_set_buffer: 12 row-major floats per 3D
# transform when colors/custom data are disabled. No engine readback.
static func pack_transforms(transforms: Array) -> PackedFloat32Array:
	var buffer := PackedFloat32Array()
	buffer.resize(transforms.size() * 12)
	for i in range(transforms.size()):
		var pose: Transform3D = transforms[i]
		var basis := pose.basis
		var origin := pose.origin
		var offset := i * 12
		buffer[offset] = basis.x.x
		buffer[offset + 1] = basis.y.x
		buffer[offset + 2] = basis.z.x
		buffer[offset + 3] = origin.x
		buffer[offset + 4] = basis.x.y
		buffer[offset + 5] = basis.y.y
		buffer[offset + 6] = basis.z.y
		buffer[offset + 7] = origin.y
		buffer[offset + 8] = basis.x.z
		buffer[offset + 9] = basis.y.z
		buffer[offset + 10] = basis.z.z
		buffer[offset + 11] = origin.z
	return buffer

func add_batch(batch: MultiMesh, material: Material) -> void:
	assert(is_inside_tree(), "RenderingServer batches need a live World3D scenario")
	assert(batch != null and material != null and batch.instance_count > 0)
	# The upstream MultiMesh stores world-space transforms in the base mesh,
	# because the procedural chunk roots are intentionally all at origin.
	# Do not apply the parent transform again or move parcel collisions.
	var visual := RenderingServer.instance_create()
	RenderingServer.instance_set_base(visual, batch.get_rid())
	RenderingServer.instance_set_scenario(visual, get_world_3d().scenario)
	RenderingServer.instance_geometry_set_material_override(visual, material.get_rid())
	RenderingServer.instance_set_transform(visual, Transform3D.IDENTITY)
	_instances.append(visual)
	_meshes.append(batch)
	_materials.append(material)
	_detail_count += batch.instance_count

func get_batch_stats() -> Dictionary:
	return {
		"batches": _instances.size(),
		"instances": _detail_count,
		"retained_meshes": _meshes.size(),
		"retained_materials": _materials.size()
	}

func _exit_tree() -> void:
	for instance in _instances:
		if instance.is_valid():
			RenderingServer.free_rid(instance)
	_instances.clear()
	_meshes.clear()
	_materials.clear()
	_detail_count = 0
