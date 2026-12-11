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
	for zero in [false, true]:
		var city := city_script.new() as Node3D
		root.add_child(city)
		city.call("generate")
		if city.get("diagnostic_zero_prefetch_lead") != false:
			_fail("Normal gameplay no longer uses velocity lead")
			return
		city.set("diagnostic_zero_prefetch_lead", zero)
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
				"occupied": sample["occupied"], "live_batches": inventory["live_batches"]})
		if diverged == zero:
			_fail("Invalid predicted focus for zero=" + str(zero))
			return
		result["zero" if zero else "velocity"] = snapshots
		city.queue_free()
		await process_frame
	print("PREFETCH_LEAD_PROBE PASS: ", JSON.stringify(result))
	quit(0)

func _fail(reason: String) -> void:
	push_error("PREFETCH_LEAD_PROBE: " + reason)
	quit(1)
