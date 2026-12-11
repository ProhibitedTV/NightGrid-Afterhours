extends SceneTree
## Compare the actual staging state for the fixed diagnostic replay waypoints.
## Counts are resident resources, not rendered draw calls.
const CITY_SCRIPT = "res://scripts/city_details.gd"
const WAYPOINTS = [203.0, 170.0, 130.0, 75.0, 20.0, -24.0]

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var args := OS.get_cmdline_user_args()
	# An explicit script path lets a source-only CI checkout reuse an already
	# imported 4.8 fixture from the same code base without modifying its assets.
	var city_script := load(args[0] if args.size() == 1 else CITY_SCRIPT) as GDScript
	if city_script == null or not city_script.can_instantiate():
		_fail("CityDetails did not compile")
		return
	var result := {}
	for mode in ["velocity", "zero", "corridor"]:
		var zero: bool = mode == "zero"
		var city := city_script.new() as Node3D
		root.add_child(city)
		city.call("generate")
		if city.get("diagnostic_zero_prefetch_lead") != false or city.get("diagnostic_narrow_prefetch_corridor") != false:
			_fail("Normal gameplay no longer uses velocity lead")
			return
		city.set("diagnostic_zero_prefetch_lead", zero)
		city.set("diagnostic_narrow_prefetch_corridor", mode == "corridor")
		city.call("set_focus", Vector3(3.35, 0.0, WAYPOINTS[0]))
		var snapshots: Array[Dictionary] = []
		var diverged := false
		for z: float in WAYPOINTS:
			var at := Vector3(3.35, 0.0, z)
			city.call("request_focus", at, Vector3(0.0, 0.0, -35.0))
			for frame in range(900):
				await process_frame
				if city.get("_pending").is_empty() and not city.get("_prune_due"):
					break
			var sample: Dictionary = city.call("get_prefetch_probe_frame", at, Vector3.FORWARD)
			if not sample["occupied_complete"] or sample["pending_blocks"] != 0 or sample["staging_blocks"] != 0:
				_fail("Staging did not finish at " + str(at))
				return
			diverged = diverged or sample["forecast"] != sample["occupied"]
			var inventory: Dictionary = city.call("get_render_batch_stats")
			snapshots.append({"z": z, "resident": sample["loaded_blocks"], "forecast": sample["forecast"],
				"occupied": sample["occupied"], "live_batches": inventory["live_batches"],
				"two_ahead_complete": sample["two_ahead_complete"]})
		if diverged == zero:
			_fail("Invalid predicted focus for zero=" + str(zero))
			return
		result[mode] = snapshots
		city.queue_free()
		await process_frame
	var saved_batches := 0
	for index in range(WAYPOINTS.size()):
		var control: Dictionary = result["velocity"][index]
		var corridor: Dictionary = result["corridor"][index]
		if corridor["forecast"] != control["forecast"] or corridor["occupied"] != control["occupied"] or (control["two_ahead_complete"] and not corridor["two_ahead_complete"]):
			_fail("Corridor did not preserve the predictive horizon or settled forward readiness")
			return
		saved_batches += control["live_batches"] - corridor["live_batches"]
	if saved_batches <= 0:
		_fail("Corridor did not remove optional lateral full-detail work")
		return
	var continuous := {}
	for mode in ["velocity", "zero", "corridor"]:
		continuous[mode] = await _continuous(city_script, mode)
	var reference: Dictionary = continuous["velocity"]
	var trial: Dictionary = continuous["corridor"]
	for key in ["two_ahead_misses", "occupied_incomplete", "occupied_collision_fallback_stages"]:
		if trial[key] > reference[key]:
			_fail("Continuous corridor readiness regressed: " + key)
			return
	print("PREFETCH_LEAD_CONTINUOUS: ", JSON.stringify(continuous))
	print("PREFETCH_LEAD_PROBE PASS: ", JSON.stringify(result))
	quit(0)

func _continuous(city_script: GDScript, mode: String) -> Dictionary:
	var city := city_script.new() as Node3D
	root.add_child(city)
	city.call("generate")
	city.set("diagnostic_zero_prefetch_lead", mode == "zero")
	city.set("diagnostic_narrow_prefetch_corridor", mode == "corridor")
	city.call("set_focus", Vector3(3.35, 0.0, 203.0))
	var misses := 0
	var current_misses := 0
	var peak_pending := 0
	var initial: Dictionary = city.call("get_frame_streaming_stats")
	# Fixed synthetic 350-frame schedule: request every third frame, one
	# normal city staging step per frame. No native renderer or elapsed-time
	# assumptions. Approximate spacing only, not actual drive physics.
	for frame in range(350):
		var at := Vector3(3.35, 0.0, lerpf(203.0, -24.0, float(frame) / 349.0))
		if frame % 3 == 0:
			city.call("request_focus", at, Vector3(0.0, 0.0, -19.5))
		await process_frame
		var sample: Dictionary = city.call("get_prefetch_probe_frame", at, Vector3.FORWARD)
		misses += int(not sample["two_ahead_complete"])
		current_misses += int(not sample["occupied_complete"])
		peak_pending = maxi(peak_pending, sample["pending_blocks"])
	var end: Dictionary = city.call("get_frame_streaming_stats")
	var inventory: Dictionary = city.call("get_render_batch_stats")
	city.queue_free()
	await process_frame
	return {"frames": 350, "two_ahead_misses": misses, "occupied_incomplete": current_misses,
		"peak_pending": peak_pending, "final_live_batches": inventory["live_batches"],
		"occupied_collision_fallback_stages": int(end["occupied_collision_fallback_stages"]) - int(initial["occupied_collision_fallback_stages"])}

func _fail(reason: String) -> void:
	push_error("PREFETCH_LEAD_PROBE: " + reason)
	quit(1)
