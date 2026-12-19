extends "res://tools/qa/pipeline_sites.gd"
## Capture the inland reveal independently. Keep diagnostics out of clean runs.
const Markers = preload("res://scripts/streaming_profile.gd")
var trace := []
var before := 0
var start := 0
var last := 0

func _before() -> void:
	before = Time.get_ticks_usec()

func _after() -> void:
	var now := Time.get_ticks_usec()
	trace.append([now-start, now-last, now-before, Engine.get_process_frames(),
		Engine.get_physics_frames(), get_node_count(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		Markers.take_frame_totals()])
	last = now

func _collect(key: String, timed: bool) -> bool:
	if key != "quayside":
		return await super._collect(key,timed)
	Markers.events.clear()
	Markers.take_frame_totals()
	Markers.enabled = true
	RenderingServer.frame_pre_draw.connect(_before)
	RenderingServer.frame_post_draw.connect(_after)
	start = Time.get_ticks_usec()
	last = start
	var ok := await super._collect(key,timed)
	RenderingServer.frame_pre_draw.disconnect(_before)
	RenderingServer.frame_post_draw.disconnect(_after)
	Markers.enabled = false
	var file := FileAccess.open(out.path_join("quay_trace.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"frames":trace,"events":Markers.events,"start_us":start,
		"columns":["elapsed_us","wall_us","draw_phase_us","process","physics","nodes","pipelines","layers"]}))
	file.close()
	return ok
