extends SceneTree
## Two real instantiations in a fresh process. Headless timings diagnose CPU
## and resource loading, not native GPU upload time or render presentation.
const Profile = preload("res://scripts/streaming_profile.gd")
const Art = preload("res://scripts/synaxis_breakroom.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	Profile.enabled = true
	for mode in ["cold", "repeat"]:
		Profile.events.clear()
		var started := Time.get_ticks_usec()
		var room := Art.new()
		root.add_child(room)
		var total := Time.get_ticks_usec() - started
		var meshes := room.find_children("*", "MeshInstance3D", true, false).size()
		var colliders := room.find_children("*", "CollisionShape3D", true, false).size()
		if meshes != 15 or colliders != 2:
			push_error("Breakroom profile detected authored mesh or chair collision drift")
			quit(1)
			return
		print("BREAKROOM_PROFILE ", JSON.stringify({
			"mode": mode, "wall_usec": total, "mesh_nodes": meshes,
			"collision_shapes": colliders, "engine": Engine.get_version_info().get("string"),
			"display_backend": DisplayServer.get_name(), "spans": Profile.events}))
		room.queue_free()
		await process_frame
	quit(0)
