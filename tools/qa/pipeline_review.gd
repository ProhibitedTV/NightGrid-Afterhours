extends "res://tools/qa/urban_review.gd"
## Uses the actual release main scene. Optional diagnostic markers only.
const Profile = preload("res://scripts/streaming_profile.gd")
var _trace := "--trace-pipeline" in OS.get_cmdline_user_args()
var _rows := []
var _first_physics := 0
var _idle := 0
var _pre := 0
var _last := 0
var _physics_count := 0
var _first_time := 0
var _peak_kph := 0.0

func _drive(film: bool) -> bool:
	info["render_thread_setting"] = ProjectSettings.get_setting("rendering/driver/threads/thread_model",-1)
	info["processors"] = OS.get_processor_count()
	info["vendor"] = RenderingServer.get_video_adapter_vendor()
	info["device_type"] = RenderingServer.get_video_adapter_type()
	info["main_tid"] = OS.get_main_thread_id()
	info["driver_options"] = Array(OS.get_cmdline_args()).filter(func(x):return x in ["--render-thread","separate","safe","--gpu-profile"])
	RenderingServer.call_on_render_thread(_render_id)
	return await super._drive(film)

func _render_id() -> void:
	call_deferred("_record_tid",OS.get_thread_caller_id())

func _record_tid(tid: int) -> void:
	info["render_tid"] = tid

func _physics_start() -> void:
	if _first_physics == 0:
		_first_physics = Time.get_ticks_usec()
	_physics_count += 1

func _idle_start() -> void:
	_idle = Time.get_ticks_usec()

func _before() -> void:
	_pre = Time.get_ticks_usec()

func _post() -> void:
	var now := Time.get_ticks_usec()
	var physics := (_idle-_first_physics) if _first_physics > 0 else 0
	var layers := Profile.take_frame_totals()
	var car: CharacterBody3D = world.current_car
	var p := car.global_position
	_peak_kph = maxf(_peak_kph,car.speed_kph())
	_rows.append([now-_last,now-_first_time,p.x,p.z,_physics_count,physics,_pre-_idle,now-_pre,
		(_first_physics if _first_physics else _idle)-_last,
		Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
		Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.AUDIO_OUTPUT_LATENCY),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),
		layers])
	_first_physics = 0
	_physics_count = 0
	_last = now

func _lap_started(lap: int) -> void:
	info["start%d"%lap] = Time.get_unix_time_from_system()
	if not _trace:
		return
	_rows.clear()
	Profile.events.clear()
	Profile.take_frame_totals()
	Profile.enabled = true
	_first_physics = 0
	_physics_count = 0
	_peak_kph = 0
	physics_frame.connect(_physics_start)
	process_frame.connect(_idle_start)
	RenderingServer.frame_pre_draw.connect(_before)
	RenderingServer.frame_post_draw.connect(_post)
	_first_time = Time.get_ticks_usec()
	_last = _first_time

func _lap_finished(lap: int) -> void:
	info["end%d"%lap] = Time.get_unix_time_from_system()
	if not _trace:
		return
	Profile.enabled = false
	physics_frame.disconnect(_physics_start)
	process_frame.disconnect(_idle_start)
	RenderingServer.frame_pre_draw.disconnect(_before)
	RenderingServer.frame_post_draw.disconnect(_post)
	info["peak_kph%d"%lap] = _peak_kph
	var f := FileAccess.open(out.path_join("diagnostic%d.json"%lap),FileAccess.WRITE)
	f.store_string(JSON.stringify({"events":Profile.events,"us_start":_first_time,
		"columns":["wall","elapsed","x","z","ticks","physics_phase","idle_to_pre","pre_post","post_to_start",
		"active","pairs","islands","objects","resources","audio_latency","draw","mesh","surface","spec","layers"],"frames":_rows}))
	f.close()
