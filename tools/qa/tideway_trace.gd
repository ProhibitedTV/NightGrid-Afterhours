extends RefCounted
## Only allocated by the explicit QA driver. No disk writes or image readbacks
## in the sample window. Timers use monotonic microseconds, not physics delta.
const Profile = preload("res://scripts/streaming_profile.gd")
const MAX_ROWS := 9000
var rows: Array[Array] = []
var tree: SceneTree
var car: CharacterBody3D
var viewport: RID
var previous := 0
var pre := 0
var initialized := 0
var utc_at_ready := 0.0
var staging := 0
var focused := 0
var ready := 0
var input := 0
var cursor := 0

func start(scene_tree: SceneTree, vehicle: CharacterBody3D) -> void:
	tree = scene_tree
	car = vehicle
	viewport = tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	Profile.events.clear()
	Profile.take_frame_totals()
	Profile.enabled = true
	RenderingServer.frame_pre_draw.connect(_pre)
	RenderingServer.frame_post_draw.connect(_post)
	ready = Time.get_ticks_usec()
	utc_at_ready = Time.get_unix_time_from_system()

func _pre() -> void:
	pre = Time.get_ticks_usec()

func _post() -> void:
	var now := Time.get_ticks_usec()
	var layers := Profile.take_frame_totals()
	var stages := 0
	var build := 0
	while cursor < Profile.events.size():
		var event := Profile.events[cursor]
		if event.category == "chunk_stage":
			build += int(event.duration_us)
			stages += 1
		cursor += 1
	if rows.size() < MAX_ROWS:
		var p := car.global_position
		rows.append([Engine.get_process_frames(), now, now-previous if previous else 0,
			now-pre, p.x, p.z, car.rotation.y, Engine.get_physics_frames(),
			layers.get("tideway_world",0), layers.get("tideway_physics",0),
			layers.get("world_camera",0), stages, build,
			RenderingServer.viewport_get_measured_render_time_cpu(viewport), RenderingServer.viewport_get_measured_render_time_gpu(viewport),
			RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),
			int(DisplayServer.window_is_focused())])
	previous = now

func finish(folder: String, end: int) -> bool:
	RenderingServer.frame_pre_draw.disconnect(_pre)
	RenderingServer.frame_post_draw.disconnect(_post)
	Profile.enabled = false
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	if rows.is_empty() or rows.size() >= MAX_ROWS or Profile.events.size() >= Profile.MAX_EVENTS:
		return false
	var csv := FileAccess.open(folder.path_join("pacing.csv"),FileAccess.WRITE)
	if csv == null:
		return false
	csv.store_line("frame,t_us,wall_us,pre_post_us,x,z,yaw,physics_tick,world_us,physics_us,camera_us,stages,build_us,cpu_ms,gpu_ms,visible,shadow,canvas,draw_pipes,mesh_pipes,surface_pipes,specializations,focused")
	for row in rows:
		csv.store_csv_line(PackedStringArray(row))
	csv.close()
	var meta := FileAccess.open(folder.path_join("scope.json"),FileAccess.WRITE)
	if meta == null:
		return false
	meta.store_string(JSON.stringify({"init_us":initialized,"stage_us":staging,"focused_us":focused,
		"ready_us":ready,"ready_unix":utc_at_ready,"input_us":input,"end_us":end,"route_ms":(end-input)*.001,
		"stage_to_input_ms":(input-staging)*.001,"init_to_input_ms":(input-initialized)*.001,
		"flags":OS.get_cmdline_user_args(),"occlusion":tree.root.use_occlusion_culling,
		"weather":tree.current_scene.get("day_night").call("get_weather"),"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name(),
		"seed":tree.root.get_node("GameSession").get("world_seed"),"size":str(tree.root.size),
		"physics_hz":Engine.physics_ticks_per_second,"engine":Engine.get_version_info().string,
		"events":Profile.events}, "\t"))
	meta.close()
	_inventory(folder)
	return true

# A conservative count of nodes in the final chase frustum. Run only after
# recording. Skips server-only batches and makes no visibility/occlusion claim.
func _inventory(folder: String) -> void:
	var world := tree.current_scene
	var camera := tree.root.get_camera_3d()
	var planes := camera.get_frustum()
	var totals := {}
	for node: GeometryInstance3D in world.find_children("*","GeometryInstance3D",true,false):
		if not node.is_visible_in_tree():
			continue
		var bounds: AABB = node.global_transform * node.get_aabb()
		var inside := true
		for plane: Plane in planes:
			if plane.distance_to(bounds.get_center()) > plane.normal.abs().dot(bounds.size)*.5:
				inside = false
				break
		if not inside:
			continue
		var owner: Node = node
		while owner.get_parent() != world and not owner.get_script():
			owner = owner.get_parent()
		var key := str(owner.get_script().resource_path.get_file()) if owner.get_script() else owner.get_class()
		var kind := node.get_class()
		if node is MeshInstance3D and node.mesh:
			kind = node.mesh.get_class()
		var tag := key+"/"+kind
		totals[tag] = int(totals.get(tag,0))+1
	var report := FileAccess.open(folder.path_join("inventory.json"),FileAccess.WRITE)
	if report:
		report.store_string(JSON.stringify(totals,"\t"))
		report.close()
