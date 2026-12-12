extends SceneTree
const Desk = preload("res://scripts/central_blue_hour_sound_desk.gd")
const Edge = preload("res://scripts/central_blue_hour_counter_edge.gd")
const Room = preload("res://scripts/central_blue_hour_public_room.gd")

func _initialize() -> void:
	var dims := Vector3(Room.COUNTER_SIZE.x, 0.030, Room.COUNTER_SIZE.z)
	var at := Room.COUNTER_AT + Vector3(0, 0.486, 0)
	var prop := Edge.stage(at, dims, Desk.wal())
	var mesh := prop.mesh as ArrayMesh
	var surface := mesh.surface_get_arrays(0)
	var vertices := surface[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var shades := surface[Mesh.ARRAY_COLOR] as PackedColorArray
	var uv := surface[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var normal := surface[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var tangents := surface[Mesh.ARRAY_TANGENT] as PackedFloat32Array
	var bounds := mesh.get_aabb()
	var valid := bounds.size.is_equal_approx(dims) and bounds.get_center().is_equal_approx(at) and (
			prop.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) and prop.get_child_count() == 0
	var hand_polish := 0
	var bad_triangles := 0
	for i in range(0, vertices.size(), 3):
		var face := (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i]).normalized()
		if not face.is_finite() or face.dot(normal[i]) >= -0.1:
			bad_triangles += 1
		if not uv[i].is_finite() or not is_finite(tangents[i * 4]):
			valid = false
		if shades[i].r > 0.94:
			hand_polish += 1
			if absf(vertices[i].x - at.x) > dims.x * 0.4 or vertices[i].z > at.z - dims.z * 0.42:
				valid = false
	prop.free()
	if not valid or bad_triangles > 0 or hand_polish == 0:
		push_error("COUNTER_EDGE_MESH_SMOKE: bounds/finish/winding mismatch (%d bad triangles, %d polished)" % [bad_triangles, hand_polish])
		quit(1)
		return
	print("COUNTER_EDGE_MESH_SMOKE PASS: rounded geometry inside original bounds, native face winding/finite UVs, localized hand polish")
	quit(0)
