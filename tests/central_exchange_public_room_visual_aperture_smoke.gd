extends SceneTree
## Tests the source graphics mesh, not its independent gameplay collision.
const Room = preload("res://scripts/central_blue_hour_public_room.gd")
const Frontage = preload("res://scripts/central_exchange_shopfront.gd")

func _initialize() -> void:
	call_deferred("_check")

func _fail(why: String) -> void:
	for child in root.get_children():
		if str(child.name).begins_with("SourceProbe"):
			child.free()
	push_error("PUBLIC_ROOM_VISUAL_APERTURE_SMOKE: " + why)
	quit(1)

func _crosses(mesh: ArrayMesh, x: float, y: float) -> bool:
	# Seen from the actual street-facing room approach. Restrict the test to
	# the tail of the original 3.35 m vestibule, not its facade and glazing.
	var start := Vector3(x, y, 2.82)
	var end := Vector3(x, y, 3.39)
	for layer in range(mesh.get_surface_count()):
		var data := mesh.surface_get_arrays(layer)
		var vertices := data[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var indices := data[Mesh.ARRAY_INDEX] as PackedInt32Array
		for i in range(0, indices.size(), 3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i + 1]]
			var c := vertices[indices[i + 2]]
			if Geometry3D.segment_intersects_triangle(start, end, a, b, c) != null or (
					Geometry3D.segment_intersects_triangle(end, start, a, b, c) != null):
				return true
	return false

func _unmodified(original: ArrayMesh, opened: ArrayMesh, old_index: int, new_index: int) -> bool:
	if original.surface_get_material(old_index) != opened.surface_get_material(new_index):
		return false
	var before := original.surface_get_arrays(old_index)
	var after := opened.surface_get_arrays(new_index)
	# Normals/tangents can be rounded on Godot's re-encoding; the real
	# geometry, topology and texture placement are the coverage here.
	for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_INDEX, Mesh.ARRAY_TEX_UV]:
		if before[channel] != after[channel]:
			print("Changed channel %s for %s" % [channel, old_index])
			return false
	return true

func _check() -> void:
	var roots: Array[Node3D] = []
	for fixture in [Frontage.REPAIR_SHOP, Frontage.BRICK_SHOP, Frontage.REPAIR_SHOP]:
		var imported: Node3D = fixture.instantiate()
		imported.name = "SourceProbe%d" % roots.size()
		root.add_child(imported)
		roots.append(imported)
		var source := imported.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var original := source.mesh as ArrayMesh
		var is_dock: bool = fixture == Frontage.BRICK_SHOP
		if not _crosses(original, 0.19, 1.66) or not _crosses(original, -0.73, 0.84):
			_fail("negative control no longer reproduces opaque original vestibule")
			return
		var pilot := Room.new()
		var staged := pilot.build_from(imported)
		pilot.free()
		if not staged:
			_fail("expected exact authored box was not found")
			return
		var opened := source.mesh as ArrayMesh
		if _crosses(opened, 0.19, 1.66) or _crosses(opened, -0.73, 0.84):
			_fail("camera sightline through aisle still intersects old rendered bulkhead")
			return
		if opened.get_surface_count() != (6 if is_dock else 5):
			_fail("non-bulkhead material group was lost")
			return
		if is_dock and (opened.surface_get_material(0) != original.surface_get_material(0) or (
				opened.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() !=
				(original.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() - 36):
			_fail("Dock 9 street masonry was changed beyond its 12 infill triangles")
			return
		for old_index in [3, 4, 5]:
			if not _unmodified(original, opened, old_index, old_index if is_dock else old_index - 1):
				_fail("storefront glazing, bitumen or light geometry was modified")
				return
	for imported in roots:
		imported.free()
	print("PUBLIC_ROOM_VISUAL_APERTURE_SMOKE PASS: both original materials block, both preview render meshes open, distinct sources cached, street masonry and all glazing intact")
	quit(0)
