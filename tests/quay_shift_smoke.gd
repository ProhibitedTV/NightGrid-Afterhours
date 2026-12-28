extends SceneTree
## Run after import using an isolated user directory. Load the real entry,
## verify save routing and ensure pilot flags on their own never open the quay.
const Session = preload("res://scripts/game_session.gd")
const A = preload("res://scripts/tideway_alignment.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("QUAY_SHIFT: "+message)
	quit(1)

func _verify() -> void:
	if DisplayServer.get_name() != "headless" or not OS.get_user_data_dir().replace("\\","/").contains("quay-placement-audit"):
		_fail("Requires isolated headless execution")
		return
	var flags := OS.get_cmdline_user_args()
	var pilot := "--tideway-pilot" in flags
	var canopy := pilot and "--quay-canopy" in flags
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		_fail("Cannot start project")
		return
	for tick in 600:
		await physics_frame
		if current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn":
			break
	if current_scene == null or not current_scene.has_node("MorrowBayPerimeter"):
		_fail("Studio did not hand off to Main")
		return
	var session := root.get_node("GameSession")
	var path: String = session.call("active_save_path")
	var expected := "user://saves/tideway_pilot.json" if pilot else Session.SAVE_PATH
	if path != expected or Session.save_path_for_args(PackedStringArray(["--creator-qa-save"])) != Session.CREATOR_QA_SAVE_PATH:
		_fail("Save slot changed")
		return
	var edge := current_scene.get_node("MorrowBayPerimeter")
	var pier := edge.get_node_or_null("Tideway")
	if (pier != null) != pilot or int(edge.call("get_perimeter_stats").road_gates) != (34 if pilot else 36):
		_fail("Unexpected shore access")
		return
	if A.parcel_culling() != (pilot and "--quay-cull" in flags and not "--tideway-reference" in flags):
		_fail("Unexpected occlusion mode")
		return
	if pilot:
		var enamel := pier.get_node_or_null("QuayEnamel") as MeshInstance3D
		if (enamel != null) != canopy or pier.has_node("QuayEnamelCollision") != canopy:
			_fail("Missing or unexpected finish or collision")
			return
		var lights := pier.find_children("*","OmniLight3D",false,false)
		if lights.size() != (4 if canopy else 2):
			_fail("Lighting budget changed")
			return
		for light: OmniLight3D in lights:
			if light.shadow_enabled or not light.distance_fade_enabled or light.omni_range > 6.0:
				_fail("Unbounded service light")
				return
		if canopy:
			await physics_frame
			var space := (current_scene as Node3D).get_world_3d().direct_space_state
			for x: float in [-34.5,-23.5]:
				var foot := Vector3(x,A.TOP+.1,-336.0)
				var cover: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(foot,foot+Vector3.UP*3,1))
				if cover.is_empty() or cover.collider != pier.get_node("QuayEnamelCollision") or cover.position.y < A.TOP+2.3:
					_fail("Service shade missing, low or not physically supported")
					return
			var center := Vector3(-29,A.TOP+.1,-336.0)
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(center,center+Vector3.UP*2.5,1)).is_empty():
				_fail("Center portal obstructed")
				return
	print("QUAY_SHIFT PASS pilot=",pilot," cull=",A.parcel_culling()," canopy=",canopy," slot=",path)
	await preload("res://tests/retire_fixture.gd").finish(self, current_scene)
