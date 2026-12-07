extends SceneTree
## Object-space proof that opt-in platform trim batching preserves original
## geometry and material settings. Solid bodies and lifts are not batched.
const Rail = preload("res://scripts/rail_system.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var baseline := Rail.new()
	baseline.set("_batch_static_platform_trim", false)
	root.add_child(baseline)
	var candidate := Rail.new()
	candidate.set("_batch_static_platform_trim", true)
	root.add_child(candidate)
	var valid := true
	for index in range(Rail.STATIONS.size()):
		var name := "MLineStation_%02d" % index
		var legacy := baseline.get_node(name)
		var batch := candidate.get_node(name)
		valid = valid and _pieces(legacy) == _pieces(batch)
		valid = valid and _colliders(legacy) == _colliders(batch)
		valid = valid and batch.has_node("LiveArrivalBoard") and batch.has_node("AccessibleLift")
	var stats: Dictionary = candidate.get_station_visual_stats()
	valid = valid and stats["platform_trim_instances"] > stats["platform_trim_batches"] \
		and stats["platform_trim_batches"] > 0
	print("MLINE_BATCH_SMOKE ", JSON.stringify({"ok": valid, "stats": stats}))
	quit(0 if valid else 1)

func _pieces(station: Node) -> Array[String]:
	var results: Array[String] = []
	for node in station.get_children():
		if node is MultiMeshInstance3D:
			for index in node.multimesh.instance_count:
				var pose: Transform3D = node.multimesh.get_instance_transform(index)
				results.append(_piece(pose.origin, pose.basis.get_scale(), node.material_override))
		elif node is MeshInstance3D and node.mesh is BoxMesh:
			results.append(_piece(node.position, node.mesh.size, node.material_override))
	results.sort()
	return results

func _piece(pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> String:
	var step := Vector3.ONE * 0.0001
	return "%s|%s|%s|%s|%.5f|%.5f|%s" % [str(pos.snapped(step)), str(size.snapped(step)),
		mat.albedo_color.to_html(), mat.emission.to_html(), mat.roughness, mat.metallic, mat.uv1_world_triplanar]

func _colliders(station: Node) -> Array[String]:
	var results: Array[String] = []
	for node in station.get_children():
		if node is StaticBody3D:
			for shape in node.get_children():
				if shape is CollisionShape3D and shape.shape is BoxShape3D:
					results.append("%s:%s:%s" % [node.name, str(node.position), str(shape.shape.size)])
	results.sort()
	return results
