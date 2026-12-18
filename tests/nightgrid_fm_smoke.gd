extends SceneTree
## Exercises the original packed library and the bounded asynchronous mixer.
func _initialize() -> void:
	create_timer(22.0, true, false, true).timeout.connect(func() -> void: quit(1))
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("NIGHTGRID_FM_SMOKE: " + message)
	quit(1)

func _wait_track(radio: Node, different_from: String = "") -> Dictionary:
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		var stats: Dictionary = radio.call("playback_stats")
		var track: String = stats["track"]
		if not track.is_empty() and track != different_from:
			return stats
		await process_frame
	return {}

func _prime_cached_track(radio: Node, track: String) -> bool:
	# Control decoder availability for the race reproduction. The regular
	# smoke below still uses the real threaded loader and engine frame loop.
	var available: Dictionary = radio.get("_available")
	var stream := load(available[track]) as AudioStreamOggVorbis
	if stream == null:
		return false
	var ready: Dictionary = radio.get("_ready_streams")
	ready[track] = stream
	return true

func _early_cached_skip(script: Script, playlist: Array) -> String:
	var radio: Node = script.new()
	root.add_child(radio)
	radio.set_process(false)
	var result := _exercise_early_cached_skip(radio, playlist, float(script.FADE_SECONDS))
	for deck: AudioStreamPlayer in radio.get("_decks"):
		deck.stop()
		deck.stream = null
	radio.free()
	return result

func _exercise_early_cached_skip(radio: Node, playlist: Array, fade: float) -> String:
	const STEP = 0.025
	var first: String = playlist[0]
	var second: String = playlist[1]
	var third: String = playlist[2]
	radio.call("restore", {"track": first, "position": 0.0})
	radio.call("update_listener", Vector3.ZERO, true, "", "")
	if not _prime_cached_track(radio, first):
		return "Cannot decode the cached-skip first Ogg"
	radio.call("_process", STEP)
	var old := radio.get("_front") as AudioStreamPlayer
	var gains: Dictionary = radio.get("_gain")
	if not is_instance_valid(old) or not old.playing or str(old.get_meta("track", "")) != first:
		return "Cannot start the requested cached-skip first Ogg"
	var first_stream := old.stream
	var starting_gain := float(gains[old])
	if starting_gain <= 0.0 or starting_gain >= 0.1 or not radio.call("next_car_track") or not _prime_cached_track(radio, second):
		return "Cannot arrange a cached skip during the first deck's fade-in"
	radio.call("_process", STEP)
	var incoming := radio.get("_front") as AudioStreamPlayer
	if incoming == old or not incoming.playing or str(incoming.get_meta("track", "")) != second:
		return "An early cached skip must immediately start the incoming Ogg"
	if not old.playing or old.stream != first_stream or float(gains[old]) <= 0.0 or float(gains[old]) >= starting_gain:
		return "Early cached skip dropped or restarted the outgoing decoder before its fade"
	if not radio.call("next_car_track") or not _prime_cached_track(radio, third):
		return "Cannot queue a second skip during the bounded overlap"
	radio.call("_process", fade * 0.5)
	if radio.get("_front") != incoming or not old.playing or old.stream != first_stream:
		return "Rapid skip reused a decoder before the outgoing fade ended"
	radio.call("_process", fade * 0.5)
	if old.playing or old.stream != null or float(gains[old]) != 0.0:
		return "Outgoing decoder did not retire at the bounded fade deadline"
	radio.call("_process", STEP)
	if radio.get("_front") != old or not old.playing or str(old.get_meta("track", "")) != third:
		return "Queued skip did not reuse the released decoder"
	return ""

func _verify() -> void:
	var script = load("res://scripts/nightgrid_fm.gd")
	if script == null:
		_fail("Cannot load NightGrid FM director")
		return
	var radio: Node = script.new()
	root.add_child(radio)
	await process_frame
	var tracks: Dictionary = radio.call("get_track_titles")
	var playlists: Dictionary = radio.call("get_playlists")
	if tracks.size() != 20:
		_fail("Expected the 20 creator-supplied soundtrack tracks")
		return
	for category in ["title", "car", "club", "bar", "cafe", "stall"]:
		if not playlists.has(category) or (playlists[category] as Array).is_empty():
			_fail("Playlist missing: " + category)
			return
		for id in playlists[category]:
			if not tracks.has(id):
				_fail("Playlist contains unknown track: " + str(id))
				return
	if (playlists["car"] as Array).size() != tracks.size():
		_fail("In-car NightGrid FM must carry the whole library")
		return
	for id in tracks:
		if not (playlists["car"] as Array).has(id):
			_fail("Car station omitted track: " + str(id))
			return
	if str(radio.call("_group", "street:club:prism_club")) != "club":
		_fail("Street venue playlist grouping is broken")
		return
	if str(radio.call("_group", "interior:cafe:lantern_cup")) != "cafe":
		_fail("Interior programming is broken")
		return
	if script.menu_music_factor("blue_hour_set")!=0.0 or script.menu_music_factor("pause")!=0.44 or script.menu_music_factor("hidden")!=1.0 or script.menu_music_factor("title")!=1.0:
		_fail("Rhythm cues must own their mix without muting ordinary menu music")
		return
	var available: int = radio.call("available_tracks")
	if available != tracks.size():
		_fail("Incomplete audio pack: expected twenty original Ogg assets, found %d" % available)
		return
	var early_failure := _early_cached_skip(script, playlists["car"])
	if not early_failure.is_empty():
		_fail(early_failure)
		return
	radio.call("set_preferences", 0.25, true)
	radio.call("update_listener", Vector3.ZERO, true, "", "")
	var first := await _wait_track(radio)
	if first.is_empty() or first["context"] != "car" or not radio.call("next_car_track"):
		_fail("Installed soundtrack does not tune into or skip through the car station")
		return
	var second := await _wait_track(radio, first["track"])
	if second.is_empty() or int(second["playing"]) != 2 or int(second["pending_loads"]) > 3:
		_fail("Car skip must keep the outgoing decoder during the bounded crossfade")
		return
	var saved: Dictionary = radio.call("snapshot")
	var restored: Node = script.new()
	root.add_child(restored)
	restored.call("restore", saved)
	restored.call("update_listener", Vector3.ZERO, true, "", "")
	var resume := await _wait_track(restored)
	if resume.get("track", "") != second["track"]:
		_fail("The v1 optional tuning slot did not restore the saved track")
		return
	radio.call("set_preferences", 0.0, false)
	await process_frame
	if radio.call("next_car_track") or str(radio.call("get_now_playing")) != "NIGHTGRID FM  /  OFF":
		_fail("Car radio power must block skip and clear the station display")
		return
	# Queue an otherwise unused track then destroy the director without polling.
	var pending_id:="boot_sequence"
	var pending_path:String=restored.get("_available")[pending_id]
	restored.call("_request",pending_id)
	if not restored.get("_loading").has(pending_id):
		_fail("Expected an owned pending load for teardown")
		return
	var restored_ref:WeakRef=weakref(restored)
	var radio_ref:WeakRef=weakref(radio)
	restored.queue_free()
	radio.queue_free()
	await process_frame
	await process_frame
	if restored_ref.get_ref()!=null or radio_ref.get_ref()!=null or ResourceLoader.load_threaded_get_status(pending_path)!=ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_fail("Director teardown left a live node or threaded request")
		return
	# Allow outstanding audio-server playback retirements after director deletion.
	await create_timer(.25,true,false,true).timeout
	print("NIGHTGRID_FM_SHUTDOWN PASS: directors freed and owned pending load consumed")
	print("NIGHTGRID_FM_SMOKE PASS: twenty original tracks, asynchronous skip, overlapping decks and v1 tuning restore")
	quit(0)
