extends SceneTree
## Runtime test for deterministic generated WAVs, footfall distance scheduling,
## ambience identity and persisted SFX/ambience settings. Listening requires QA.
func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("WORLD_AUDIO_SMOKE: " + message)
	quit(1)

func _verify() -> void:
	var Foley = load("res://scripts/city_foley.gd")
	for kind in ["WIND", "TRAFFIC", "INDUSTRIAL", "WATER", "STEP_CONCRETE", "STEP_TILE", "UI"]:
		var stream: AudioStreamWAV = Foley.sound(kind)
		if stream == null or stream.format != AudioStreamWAV.FORMAT_16_BITS or stream.data.size() <= 1000:
			_fail("Missing or invalid original audio layer: " + kind)
			return
		if Foley.sound(kind) != stream:
			_fail("Waveform generation must be cached, not repeated on the render frame")
			return
	var scene := load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		_fail("Missing game scene")
		return
	var world := scene.instantiate() as Node3D
	root.add_child(world)
	await process_frame
	var director := world.get_node_or_null("WorldAudio")
	var menu := world.get_node_or_null("GameMenus")
	var player: CharacterBody3D = world.get("player")
	if director == null or menu == null or player == null:
		_fail("Audio director, menus or character are missing")
		return
	var stats: Dictionary = director.call("get_audio_stats")
	if int(stats["environment_layers"]) != 4:
		_fail("Expected four city atmosphere buses")
		return
	var bank: Dictionary = director.get("_step_bank")
	var surfaces := ["CONCRETE", "TILE", "ASPHALT", "GRAVEL", "CARPET"]
	if bank.size() != surfaces.size():
		_fail("Expected four original pavement classes plus carpet")
		return
	for surface in surfaces:
		var samples: Array = bank.get(surface, [])
		var minimum := .17 if surface == "CARPET" else .2
		if samples.size() != 4 or not samples.all(func(clip: AudioStream) -> bool: return clip != null and clip.get_length() > minimum):
			_fail("Expected four prewarmed footfalls for " + surface)
			return
	director.call("set_preferences", 0.65, 0.75)
	director.call("update_context", Vector3.ZERO, Vector3.ZERO,
		true, true, false, "SOUTHWORKS", 22.0, 8.0)
	var industry_db := float(director.call("_target_db", "INDUSTRIAL"))
	var sea_db := float(director.call("_target_db", "WATER"))
	if industry_db <= sea_db + 10.0:
		_fail("Southworks needs a distinct audible industrial bed")
		return
	director.call("update_context", Vector3.ZERO, Vector3.ZERO,
		true, true, true, "SOUTHWORKS", 22.0, 0.0)
	if float(director.call("_target_db", "INDUSTRIAL")) >= industry_db - 10.0:
		_fail("Interior entry should substantially attenuate the outside bed")
		return
	director.call("_process", 1.0)
	if float((director.call("get_audio_stats") as Dictionary)["exterior_cutoff"]) > 1400.0:
		_fail("The interior bus must lose outdoor high frequencies")
		return
	director.call("update_context", Vector3.ZERO, Vector3.ZERO,
		true, true, false, "GLASSLINE", 13.0, 7.5)
	director.call("update_context", Vector3(1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0),
		true, true, false, "GLASSLINE", 13.0, 7.5)
	director.call("update_context", Vector3(2.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0),
		true, true, false, "GLASSLINE", 13.0, 7.5)
	if int((director.call("get_audio_stats") as Dictionary)["steps"]) != 1:
		_fail("Two meters of walking should trigger one non-frame-count-driven footstep")
		return
	director.call("update_context", Vector3(250.0, 0.0, 0.0), Vector3(250.0, 0.0, 0.0),
		true, true, false, "GLASSLINE", 13.0, 7.5)
	if int((director.call("get_audio_stats") as Dictionary)["steps"]) != 1:
		_fail("Teleport must not emit a burst of phantom footsteps")
		return
	# Scripted grounded motion uses the existing approved samples and
	# distance cadence, without landing cues or carrying stride across skip.
	var steps_before := int(director.get("_step_index"))
	var events_before := int(director.get("_event_count"))
	director.call("set_room_kind", "SYNAXIS_LOBBY")
	for index in range(5):
		var point := Vector3(float(index) * .4, 1.15, 0)
		director.call("update_context", point, point, true, true, true, "GLASSLINE", 8.0, 1.3, 0.0, true)
	if int(director.get("_step_index")) <= steps_before or director.get("_step_surface") != "TILE" or int(director.get("_event_count")) != events_before:
		_fail("Arrival walking must use tile foley without synthetic landings")
		return
	var before_skip := int(director.get("_step_index"))
	var skip_point := Vector3(40, 1.15, 0)
	director.call("update_context", skip_point, skip_point, true, false, true, "GLASSLINE", 8.0, 0.0)
	director.call("update_context", skip_point, skip_point, true, true, true, "GLASSLINE", 8.0, 0.0)
	if int(director.get("_step_index")) != before_skip or int(director.get("_event_count")) != events_before:
		_fail("Skipping arrival must not emit a phantom step or landing")
		return
	# Direct, deterministic update steps: preserve transition rates and settled
	# values independently of the real audio backend or device.
	var beds: Dictionary = director.get("_beds")
	var industrial: AudioStreamPlayer = beds["INDUSTRIAL"]
	industrial.volume_db = -80.0
	director.call("_process", 0.25)
	if absf(industrial.volume_db - (-69.0)) > 0.001:
		_fail("Ambience fade rate changed")
		return
	director.call("_process", 10.0)
	var settled := industrial.volume_db
	director.call("_process", 0.25)
	if industrial.volume_db != settled:
		_fail("Settled ambience drifted")
		return
	var cabin: AudioStreamPlayer = director.get("_cabin")
	director.call("set_transport", "TRAIN", 12.0, false)
	director.call("_update_cabin", 0.25, false)
	if absf(cabin.pitch_scale - 0.922) > 0.001:
		_fail("Transport pitch changed")
		return
	director.call("set_transport", "", 0.0, false)
	director.call("_update_cabin", 10.0, false)
	director.call("_update_cabin", 0.25, false)
	if cabin.playing or absf(cabin.volume_db - (-80.0)) > 0.001:
		_fail("Idle cabin must remain stopped and silent")
		return
	# Muting a moving passenger loop must release playback, not just its bus.
	director.call("set_transport", "TRAIN", 12.0, false)
	director.call("_update_cabin", 1.0, false)
	if not cabin.playing:
		_fail("Moving train must start the passenger loop")
		return
	var active_db := cabin.volume_db
	director.call("set_preferences", 0.65, 0.0)
	director.call("_update_cabin", 0.1, false)
	if not cabin.playing or absf(cabin.volume_db - (active_db - 8.0)) > 0.001:
		_fail("Muted passenger loop must retain the existing fade")
		return
	director.call("_update_cabin", 1.0, false)
	director.call("_update_cabin", 0.25, false)
	if cabin.playing or absf(cabin.volume_db - (-80.0)) > 0.001:
		_fail("Muted moving passenger loop must stop at quiet gain")
		return
	director.call("set_preferences", 0.65, 0.75)
	director.call("_update_cabin", 0.25, false)
	if not cabin.playing or absf(cabin.volume_db - (-60.0)) > 0.001 or absf(cabin.pitch_scale - 0.922) > 0.001:
		_fail("Unmuted moving passenger loop must resume with its normal fade and pitch")
		return
	director.call("set_transport", "TRAIN", 12.0, false, true)
	director.call("_update_cabin", 1.0, false)
	if cabin.playing:
		_fail("Dedicated transport foley must release the generic passenger loop")
		return
	director.call("set_transport", "", 0.0, false)
	var saved: Dictionary = menu.call("get_settings")
	menu.call("update_setting", "ambience_volume", 0.4)
	menu.call("update_setting", "sfx_volume", 0.2)
	menu.call("update_setting", "dialogue_volume", 0.34)
	if absf(float(director.get("ambience_volume")) - 0.4) > 0.001 or absf(float(director.get("sfx_volume")) - 0.2) > 0.001:
		_fail("Audio settings are not applied to the live soundscape")
		return
	var config := ConfigFile.new()
	if config.load("user://settings.cfg") != OK or absf(float(config.get_value("player", "sfx_volume", -1.0)) - 0.2) > 0.001 or (
			absf(float(config.get_value("player", "dialogue_volume", -1.0)) - 0.34) > 0.001):
		_fail("SFX preferences did not persist")
		return
	for key in saved:
		menu.call("update_setting", key, saved[key])
	if not await preload("res://tests/retire_fixture.gd").release(self,world):
		quit(1)
		return
	print("WORLD_AUDIO_SMOKE PASS: original cached effects, four district layers, footsteps, teleport and settings")
	quit(0)
