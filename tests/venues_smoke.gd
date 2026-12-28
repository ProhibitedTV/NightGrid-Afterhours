extends SceneTree
## Integration test: fixed social addresses, hours, paid services, a linked
## delivery, minimap pins, and real save/load compatibility.
func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("VENUE_SMOKE: " + message)
	quit(1)

func _verify() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		_fail("Main scene failed to load")
		return
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	await process_frame
	var venues := world.get_node_or_null("SocialVenues")
	var session := root.get_node_or_null("GameSession")
	var plan = load("res://scripts/world_plan.gd")
	var catalog = load("res://scripts/venue_system.gd")
	if venues == null or session == null:
		_fail("SocialVenues or GameSession is missing")
		return
	if int(venues.call("get_venue_count")) != 13 or catalog.SIDE_JOBS.size() != 5:
		_fail("Expected 13 social hubs and five story contracts")
		return
	# Inspect the installed venue facade pads, not just synthetic fixtures.
	var pad_mesh: BoxMesh
	var pads := 0
	var sign_materials: Dictionary = venues.get("_sign_materials")
	var unique_signs := {}
	for spec in catalog.VENUES:
		var facade: Node3D = venues.get_node(str(spec["id"]))
		var depth := facade.get_node_or_null("FixtureDepth") as MultiMeshInstance3D
		if not depth or depth.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			_fail("Missing frontage depth batch for "+str(spec["id"]))
			return
		var casters := facade.find_children("PatronDepth","MeshInstance3D",true,false)
		if casters.size() != venues.get("_patrons")[spec["id"]].size():
			_fail("Missing patron shadows")
			return
		for caster: MeshInstance3D in casters:
			var actor := caster.get_parent() as MeshInstance3D
			if caster.skin != actor.skin or caster.get_node(caster.skeleton) != actor.get_node(actor.skeleton) or actor.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				_fail("Patron depth lost the original bind or skeleton")
				return
			if caster.mesh.get_surface_count() >= actor.mesh.get_surface_count():
				_fail("No shadow surface consolidation")
				return
		var pad: MeshInstance3D
		for child in facade.get_children():
			if child is MeshInstance3D and child.mesh is BoxMesh and child.mesh.size == Vector3(8.4, 0.09, 5.3) and child.position == Vector3(0.0, 0.19, -0.5):
				pad = child
				break
		if pad == null or (pad_mesh != null and pad.mesh != pad_mesh):
			_fail("Every authored venue pad must share exact fixture geometry")
			return
		pad_mesh = pad.mesh as BoxMesh
		pads += 1
		unique_signs[sign_materials[spec["id"]]] = true
	if pads != 13 or unique_signs.size() != 13:
		_fail("Shared geometry must not merge independent venue sign materials")
		return
	# Exercise the helper with distinct colors, repeated dimensions and an
	# explicit caller-owned dynamic material; no change to the actual world.
	var fixture := Node3D.new()
	root.add_child(fixture)
	var dimensions := Vector3(.31, .27, .49)
	var tint := Color(.11, .22, .33)
	var other_tint := Color(.11, .22, .331)
	var custom := StandardMaterial3D.new()
	venues.call("_box", fixture, Vector3.ZERO, dimensions, tint)
	venues.call("_box", fixture, Vector3.ONE, dimensions, tint)
	venues.call("_box", fixture, Vector3.UP, dimensions, other_tint)
	venues.call("_box", fixture, Vector3.DOWN, dimensions, tint, "", custom)
	var first := fixture.get_child(0) as MeshInstance3D
	var repeat := fixture.get_child(1) as MeshInstance3D
	var different := fixture.get_child(2) as MeshInstance3D
	var explicit := fixture.get_child(3) as MeshInstance3D
	if first.mesh != repeat.mesh or first.mesh != different.mesh or first.mesh != explicit.mesh or first.material_override != repeat.material_override or first.material_override == different.material_override or explicit.material_override != custom or repeat.position != Vector3.ONE:
		_fail("Fixture sharing must preserve exact tint, custom material and instance placement")
		return
	fixture.free()
	var seen := {}
	var kind_counts := {}
	if not (venues.call("venue_by_id", "__missing_venue__") as Dictionary).is_empty() or venues.call("venue_position", "__missing_venue__") != Vector3.ZERO:
		_fail("Unknown venue lookup contract changed")
		return
	for venue in catalog.VENUES:
		var venue_id: String = venue["id"]
		if seen.has(venue_id):
			_fail("Duplicate permanent venue ID " + venue_id)
			return
		seen[venue_id] = true
		var ix := int(venue["ix"])
		var iz := int(venue["iz"])
		if ix < -3 or ix > 2 or iz < -3 or iz > 2:
			_fail("Venue was placed outside the authored downtown grid")
			return
		if not plan.landmark_for_block(ix, iz).is_empty():
			_fail("Venue overlaps an immutable landmark block")
			return
		if venues.call("venue_by_id", venue_id) != venue:
			_fail("Indexed venue catalog differs from canonical row")
			return
		var pos: Vector3 = venues.call("venue_position", venue_id)
		var center := Vector3((float(ix) + 0.5) * 58.0, 0.0, (float(iz) + 0.5) * 58.0)
		var expected := center + Vector3(-10.5 if int(venue["side"]) == 0 else 10.5, 1.15, -19.3)
		if pos != expected:
			_fail("Social hub marker is not on its fixed sidewalk frontage")
			return
		var near: Dictionary = venues.call("nearest_venue", pos)
		if str(near.get("id", "")) != venue_id:
			_fail("Player cannot discover venue " + venue_id)
			return
		var kind: String = venue["kind"]
		kind_counts[kind] = int(kind_counts.get(kind, 0)) + 1
	for kind in ["STALL", "CAFE", "BAR", "CLUB"]:
		if int(kind_counts.get(kind, 0)) != 3:
			_fail("Missing distinctive venue category " + kind)
			return
	for job in catalog.SIDE_JOBS:
		if not seen.has(str(job["from"])) or not seen.has(str(job["to"])) or job["from"] == job["to"]:
			_fail("Broken authored quest source/destination")
			return
	# Both public-facing systems refresh at a fixed cadence as well as on
	# clock changes. Stable signage must not re-submit renderer properties.
	var civic: Node = world.get("civic_services")
	if not is_instance_valid(civic):
		_fail("Missing civic signage owner")
		return
	for owner in [venues, civic]:
		owner.call("set_focus", Vector3(999, 0, 999))
		owner.call("set_hour", 23.0)
		owner.call("set_hour", 23.0)
		if int(owner.get("_last_lighting_writes")) != 0:
			_fail("Stable signage refresh wrote redundant renderer properties")
			return
		var materials: Dictionary = owner.get("_sign_materials" if owner == venues else "_glow")
		var labels: Dictionary = owner.get("_open_labels" if owner == venues else "_labels")
		var id: String = str(materials.keys()[0])
		var sign: StandardMaterial3D = materials[id]
		var status_label: Label3D = labels[id]
		var expected_energy := sign.emission_energy_multiplier
		var expected_status := status_label.text
		sign.emission_energy_multiplier = 9.0
		status_label.text = "STALE"
		owner.call("set_hour", 23.0)
		if int(owner.get("_last_lighting_writes")) != 2 or not is_equal_approx(sign.emission_energy_multiplier, expected_energy) or status_label.text != expected_status:
			_fail("Signage live-value guard suppressed restoration")
			return
		owner.call("set_focus", Vector3.ZERO)
		owner.call("set_hour", 19.25)
	venues.call("set_hour", 12.0)
	var day: Dictionary = venues.call("get_lighting_state", "static_room")
	if day["open"] or float(day["energy"]) > 0.10:
		_fail("Nightclubs should be shut and nearly dark at noon")
		return
	venues.call("set_focus", venues.call("venue_position", "static_room"))
	venues.call("set_hour", 23.0)
	var night: Dictionary = venues.call("get_lighting_state", "static_room")
	if not night["open"] or float(night["energy"]) < 1.5:
		_fail("Nightclub signage should switch on after dark")
		return
	if int(venues.call("get_active_light_count")) > 2:
		_fail("More than the two budgeted local venue lights were enabled")
		return
	if int(venues.call("get_soundscape_count")) != 4 or int(venues.call("get_audio_player_count")) != 13:
		_fail("Four original soundscapes must be assigned to thirteen social venues")
		return
	var ambience = load("res://scripts/venue_ambience.gd")
	for kind in ["STALL", "CAFE", "BAR", "CLUB"]:
		var stream: AudioStreamWAV = ambience.soundscape(kind)
		if stream == null or stream.data.size() != 44100:
			_fail("Original spatial audio loop missing or malformed for " + kind)
			return
	if not venues.call("is_open", "moon_noodles", 1.0) or venues.call("is_open", "moon_noodles", 5.0):
		_fail("Stall hours wrapping midnight are broken")
		return
	if venues.call("is_open", "copper_cup", 23.0) or not venues.call("is_open", "copper_cup", 9.0):
		_fail("Daytime cafe operating hours are broken")
		return
	venues.call("set_focus", venues.call("venue_position", "blue_hour"))
	venues.call("set_hour", 23.0)
	var performer:Node3D=venues.get_node_or_null("blue_hour/AmbientSamplerPerformer")
	if performer==null or not performer.visible or not performer.has_node("StageSampler") or performer.get_node("PerformerRig").get("_music_role")!="sampler":
		_fail("Open nearby Blue Hour has no animated sampler performer")
		return
	venues.call("set_hour",12.0)
	if performer.visible or performer.get_node("PerformerRig").is_processing():
		_fail("Closed venue retained active performer")
		return
	venues.call("set_hour",23.0)
	if not performer.visible or performer!=venues.get_node_or_null("blue_hour/AmbientSamplerPerformer"):
		_fail("Venue performer was not reused")
		return
	venues.call("set_focus",Vector3(9999,0,9999))
	venues.call("set_hour",23.0)
	if performer.visible or performer.get_node("PerformerRig").is_processing():
		_fail("Far venue retained active performer")
		return
	var flyer:Label3D=venues.get_node("blue_hour/BandFlyer")
	if flyer.visible:
		_fail("Unbooked band has a visible flyer")
		return
	venues.call("set_band_promotion","Signal Rot",true,false,false,false)
	if not flyer.visible or not flyer.text.contains("SIGNAL ROT") or not flyer.text.contains("RESIDENT ACT"):
		_fail("Band debut flyer missing")
		return
	venues.call("set_band_promotion","Signal Rot",true,true,false,true)
	if not flyer.text.contains("NEXT SHOWCASE") or not flyer.text.contains("OUT NOW"):
		_fail("Showcase and release promotion must coexist")
		return
	venues.call("set_band_promotion","Signal Rot",true,false,true,true)
	if not flyer.text.contains("HEADLINER"):
		_fail("Completed showcase promotion missing")
		return
	world.call("_sync_band_flyers")
	if flyer.visible or not flyer.text.is_empty():
		_fail("Authoritative empty ledger clears stale promotion")
		return
	venues.call("set_focus",venues.call("venue_position","static_room"))
	venues.call("set_hour",23.0)
	var synth:Node3D=venues.get_node_or_null("static_room/AmbientSynthPerformer")
	if synth==null or not synth.visible or not synth.has_node("portable_synth") or synth.get_node("PerformerRig").get("_music_role")!="synth":
		_fail("Static Room late-night synth resident missing")
		return
	venues.call("set_hour",3.5)
	if synth.visible or synth.get_node("PerformerRig").is_processing():
		_fail("Synth performer outlived its residency hours")
		return
	venues.call("set_hour",23.0)
	if not synth.visible or synth!=venues.get_node_or_null("static_room/AmbientSynthPerformer"):
		_fail("Synth resident was not reused")
		return
	venues.call("set_focus",Vector3(9999,0,9999))
	venues.call("set_hour",23.0)
	if synth.visible or synth.get_node("PerformerRig").is_processing():
		_fail("Distant synth performer still active")
		return
	venues.call("set_focus",venues.call("venue_position","lantern_cup"))
	venues.call("set_hour",12.0)
	var acoustic:Node3D=venues.get_node_or_null("lantern_cup/AmbientAcousticPerformer")
	if acoustic==null or not acoustic.visible or not acoustic.has_node("PerformerRig/acoustic_guitar") or acoustic.get_node("PerformerRig").get("_music_role")!="guitar":
		_fail("Lantern Cup acoustic musician missing")
		return
	venues.call("set_hour",8.0)
	if acoustic.visible or acoustic.get_node("PerformerRig").is_processing():
		_fail("Acoustic musician active before residency")
		return
	venues.call("set_hour",21.0)
	if acoustic.visible or acoustic.get_node("PerformerRig").is_processing():
		_fail("Acoustic musician active after residency")
		return
	venues.call("set_hour",12.0)
	if not acoustic.visible or acoustic!=venues.get_node_or_null("lantern_cup/AmbientAcousticPerformer"):
		_fail("Acoustic musician not reused")
		return
	venues.call("set_focus",Vector3(9999,0,9999))
	venues.call("set_hour",12.0)
	if acoustic.visible or acoustic.get_node("PerformerRig").is_processing():
		_fail("Distant acoustic musician still active")
		return
	# Restore the night fixture: noodle stall open, Copper Cup closed.
	venues.call("set_hour",23.0)
	var player: CharacterBody3D = world.get("player")
	var ui: PanelContainer = world.get("venue_panel")
	world.set("cash", 100)
	world.set("health", 40.0)
	player.global_position = venues.call("venue_position", "moon_noodles")
	world.call("_toggle_venue")
	if not ui.visible or str(world.get("venue_selected_id")) != "moon_noodles":
		_fail("The venue interaction menu did not open at the food stall")
		return
	world.call("_venue_action", 1)
	if int(world.get("cash")) != 84 or absf(float(world.get("health")) - 68.0) > 0.01:
		_fail("Food purchase did not deduct cash and restore health")
		return
	world.call("_venue_action", 2)
	if str(world.get("venue_job_active")) != "midnight_thermos":
		_fail("Auntie Sol's local side job was not accepted")
		return
	var map_state: Dictionary = world.call("get_map_state")
	if not bool(map_state.get("side_quest_active", false)) or (map_state.get("venues", []) as Array).size() != 13:
		_fail("Minimap does not expose side job and discovered venue pins")
		return
	world.call("_toggle_venue")
	player.global_position = venues.call("venue_position", "copper_cup")
	world.call("_toggle_venue")
	world.call("_venue_action", 2)
	if str(world.get("venue_job_active")) != "midnight_thermos":
		_fail("A closed destination incorrectly completed a side job")
		return
	venues.call("set_hour", 9.0)
	world.call("_venue_action", 2)
	if not str(world.get("venue_job_active")).is_empty() or int(world.get("cash")) != 264:
		_fail("Authored job did not complete or pay its $180 reward")
		return
	var completed: Array = world.get("venue_job_completed")
	if not completed.has("midnight_thermos"):
		_fail("Completed side job not recorded")
		return
	world.call("_toggle_venue")
	venues.call("set_hour", 23.0)
	player.global_position = venues.call("venue_position", "ink_tonic")
	world.call("_toggle_venue")
	world.call("_venue_action", 2)
	if str(world.get("venue_job_active")) != "dead_frequency":
		_fail("Second story job did not become active")
		return
	var old_seed: int = session.get("world_seed")
	var before: Dictionary = world.call("_capture_snapshot")
	var record: Dictionary = session.call("make_snapshot", before)
	if record.has("seed") or record.get("layout_id") != "morrow-bay" or not session.call("is_valid_snapshot", record):
		_fail("Venue state caused an invalid world save")
		return
	var older: Dictionary = record.duplicate(true)
	older.erase("venue_job_active")
	older.erase("venue_job_completed")
	older.erase("progression")
	if not session.call("is_valid_snapshot", older):
		_fail("Canonical venue save failed schema validation")
		return
	var malformed: Dictionary = record.duplicate(true)
	malformed["progression"] = {"version":1,"receipts":["venue:midnight_thermos","venue:midnight_thermos"]}
	if session.call("is_valid_snapshot", malformed):
		_fail("Duplicate reward receipt accepted by save validator")
		return
	var isolated_path := "user://tests/venues_smoke_slot.json"
	if not session.call("save_snapshot_to", before, isolated_path):
		_fail("Cannot write the isolated venue save slot")
		return
	var after: Dictionary = session.call("read_snapshot_from", isolated_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(isolated_path))
	if after.is_empty():
		_fail("Could not load the on-disk venue save")
		return
	world.set("venue_job_active", "")
	world.set("cash", 0)
	world.call("_apply_snapshot", after)
	var restored_completed: Array = world.get("venue_job_completed")
	if str(world.get("venue_job_active")) != "dead_frequency" or not restored_completed.has("midnight_thermos"):
		_fail("Side job completion and in-progress state were not restored")
		return
	if int(world.get("cash")) != 264 or int(session.get("world_seed")) != old_seed:
		_fail("Loading a venue save changed currency or the city seed")
		return
	# Replaying a stale active contract after an actual disk restore must not pay.
	var ledger = world.get("progression")
	if not ledger.has_receipt("venue:midnight_thermos"):
		_fail("Paid venue receipt was lost on disk round trip")
		return
	world.set("venue_job_active", "midnight_thermos")
	world.set("venue_selected_id", "copper_cup")
	player.global_position = venues.call("venue_position", "copper_cup")
	venues.call("set_hour", 9.0)
	ui.visible = true
	world.call("_venue_action", 2)
	if int(world.get("cash")) != 264 or not str(world.get("venue_job_active")).is_empty():
		_fail("Stale paid job replay changed wallet or remained active")
		return
	# Old saves had only completed IDs; those still guard against duplicate pay.
	var pre_ledger: Dictionary = after.duplicate(true)
	pre_ledger.erase("progression")
	pre_ledger["venue_job_active"] = "midnight_thermos"
	world.call("_apply_snapshot", pre_ledger)
	world.set("venue_selected_id", "copper_cup")
	venues.call("set_hour", 9.0)
	ui.visible = true
	world.call("_venue_action", 2)
	if int(world.get("cash")) != 264 or not str(world.get("venue_job_active")).is_empty():
		_fail("Pre-ledger completed job replay changed wallet or remained active")
		return
	var music_job:Dictionary=venues.call("job_by_id","soundcheck_pass")
	if venues.call("job_unlocked",music_job,99) or not venues.call("job_unlocked",music_job,100):
		_fail("Exact music reputation threshold")
		return
	# A direct button/action call cannot bypass the reputation gate.
	world.call("_close_venue")
	world.set("venue_job_active","")
	venues.call("set_hour",23.0)
	player.global_position=venues.call("venue_position","static_room")
	world.call("_toggle_venue")
	world.call("_venue_action",2)
	if not str(world.get("venue_job_active")).is_empty():
		_fail("Low-reputation music contract bypass")
		return
	var music_ledger=world.get("progression")
	for id in ["midnight_thermos","dead_frequency","glass_invoice","last_shift_recipe"]:
		music_ledger.credit_once("venue:"+id,1)
	music_ledger.accept_cal_quest()
	music_ledger.collect_cal_gift()
	music_ledger.complete_cal_quest()
	if music_ledger.street_cred()!=105:
		_fail("Music contact threshold fixture failed")
		return
	world.call("_venue_action",2)
	if str(world.get("venue_job_active"))!="soundcheck_pass":
		_fail("Recognized player could not accept music introduction")
		return
	world.call("_close_venue")
	player.global_position=venues.call("venue_position","blue_hour")
	world.call("_toggle_venue")
	var before_cash:int=world.get("cash")
	world.call("_venue_action",2)
	if music_ledger.street_cred()!=135 or int(world.get("cash"))!=before_cash+125 or not music_ledger.has_receipt("venue:soundcheck_pass"):
		_fail("Music introduction reward or contact receipt missing")
		return
	world.call("_venue_action",2)
	if int(world.get("cash"))!=before_cash+125:
		_fail("Music introduction paid twice")
		return
	# Exercise real venue-to-menu-to-ledger bridge with the fixture clock.
	world.call("_venue_action",3)
	var menu:Node=world.get("game_menu")
	if menu.get("screen")!="blue_hour_set" or not paused:
		_fail("Opening set did not use the pause-safe music menu")
		return
	var run=menu.get("_rhythm")
	for lane in run.pattern:
		run.advance(run.target_time()-run.elapsed)
		run.strike(lane)
	var cash_before_set:int=world.get("cash")
	menu.call("_choice","rhythm_claim")
	if paused or menu.get("screen")!="hidden" or music_ledger.street_activity_runs("live_gig")!=1 or music_ledger.street_cred()!=147 or int(world.get("cash"))!=cash_before_set+45:
		_fail("Opening set did not settle and unpause exactly once")
		return
	world.call("_on_menu_action","rhythm_claim")
	if music_ledger.street_activity_runs("live_gig")!=1 or int(world.get("cash"))!=cash_before_set+45:
		_fail("Direct settlement replay awarded a second set")
		return
	# Street music is accessible before the underground introduction.
	var busk_ledger=world.get("progression")
	venues.call("set_hour",12.0)
	player.global_position=venues.call("venue_position","moon_noodles")
	world.call("_toggle_venue")
	world.call("_venue_action",3)
	if menu.get("screen")!="blue_hour_set" or menu.get("_rhythm").mode!="busking":
		_fail("Street sampler menu did not open")
		return
	var street_run=menu.get("_rhythm")
	for lane in street_run.pattern:
		street_run.advance(street_run.target_time()-street_run.elapsed)
		street_run.strike(lane)
	var cash_before_busk:int=world.get("cash")
	menu.call("_choice","rhythm_claim")
	if paused or busk_ledger.street_activity_runs("busking")!=1 or busk_ledger.street_activity_runs("live_gig")!=1 or int(world.get("cash"))!=cash_before_busk+8:
		_fail("Busking settlement crossed activity streams")
		return
	# A session is tied to its starting frontage, not any eligible venue.
	player.global_position=venues.call("venue_position","moon_noodles")
	world.call("_toggle_venue")
	world.call("_venue_action",3)
	var displaced=menu.get("_rhythm")
	for lane in displaced.pattern:
		displaced.advance(displaced.target_time()-displaced.elapsed)
		displaced.strike(lane)
	player.global_position=venues.call("venue_position","copper_cup")
	menu.call("_choice","rhythm_claim")
	if busk_ledger.street_activity_runs("busking")!=1 or int(world.get("cash"))!=cash_before_busk+8:
		_fail("A displaced set was incorrectly paid")
		return
	world.call("_toggle_venue")
	world.call("_venue_action",3)
	if menu.get("screen")!="music_desk":
		_fail("Copper Cup music desk unavailable")
		return
	menu.call("_choice","music_desk_busk")
	menu.call("_choice","rhythm_cancel")
	if paused or busk_ledger.street_activity_runs("busking")!=1 or int(world.get("cash"))!=cash_before_busk+8:
		_fail("Cancelled street set awarded progression")
		return
	world.call("_toggle_venue")
	world.call("_venue_action",3)
	var display:=venues.get_node_or_null("copper_cup/PocketBeatConsignment") as Node3D
	if display==null or display.find_children("*","MeshInstance3D",true,false).is_empty():
		_fail("PocketBeat GLB missing from actual consignment counter")
		return
	var strings:=venues.get_node_or_null("copper_cup/IronwakeConsignment") as Node3D
	if strings==null or strings.find_children("*","MeshInstance3D",true,false).size()<2:
		_fail("Original guitar and bass display missing")
		return
	venues.call("set_focus",venues.call("venue_position","copper_cup"))
	venues.call("set_hour",12.0)
	if not strings.visible:
		_fail("Open nearby string display hidden")
		return
	venues.call("set_hour",4.0)
	if strings.visible:
		_fail("Closed string display remained visible")
		return
	venues.call("set_hour",12.0)
	if menu.find_children("PocketBeatPreview","SubViewportContainer",true,false).is_empty():
		_fail("Music desk missing real model preview")
		return
	var before_instrument:int=world.get("cash")
	menu.call("_choice","music_desk_buy")
	menu.call("_choice","music_desk_buy")
	if not busk_ledger.owns_instrument("pocketbeat_m3") or int(world.get("cash"))!=before_instrument-40:
		_fail("Instrument purchase not idempotent")
		return
	menu.call("_choice","music_desk_practice")
	var practice=menu.get("_rhythm")
	for lane in practice.pattern:
		practice.advance(practice.target_time()-practice.elapsed)
		practice.strike(lane)
	var old_cred:int=busk_ledger.street_cred()
	menu.call("_choice","rhythm_claim")
	if paused or busk_ledger.sampler_practice!=1 or busk_ledger.street_cred()!=old_cred or int(world.get("cash"))!=before_instrument-40:
		_fail("Practice should only grant proficiency")
		return
	world.call("_toggle_venue")
	world.call("_venue_action",3)
	menu.call("_choice","music_desk_owned")
	if menu.get("screen")!="music_desk":
		_fail("Untrained owner bypassed personal set gate")
		return
	menu.call("_choice","music_desk_leave")
	busk_ledger.complete_sampler_practice(2)
	busk_ledger.complete_sampler_practice(3)
	world.call("_toggle_venue")
	world.call("_venue_action",3)
	menu.call("_choice","music_desk_owned")
	var personal=menu.get("_rhythm")
	if personal.mode!="owned_busking":
		_fail("Steady Hands personal set unavailable")
		return
	for lane in personal.pattern:
		personal.advance(personal.target_time()-personal.elapsed)
		personal.strike(lane)
	menu.call("_choice","rhythm_claim")
	if paused or busk_ledger.street_activity_runs("busking")!=2 or busk_ledger.street_cred()!=old_cred+4 or int(world.get("cash"))!=before_instrument-40+14:
		_fail("Owned set payout or shared street sequence incorrect")
		return
	venues.call("set_hour",4.0)
	world.call("_toggle_venue")
	world.call("_venue_action",3)
	if menu.get("screen")=="blue_hour_set":
		_fail("Closed frontage offered loaner sampler")
		return
	world.call("_close_venue")
	# Verify actual imported backline meshes in each existing enterable venue,
	# their bounded rear-bay placement and normal room teardown/restore.
	var music_rooms = world.get_node("Interiors")
	for id in ["copper_cup","dock_nine","blue_hour","static_room"]:
		var site: Dictionary = venues.call("venue_by_id",id)
		var outside: Vector3 = venues.call("venue_position",id)
		music_rooms.call("enter",site,"VENUE",outside)
		var kit := music_rooms.get_node_or_null("Interior_"+id+"/MusicBackline") as Node3D
		if kit == null:
			_fail("Missing imported music backline at "+id)
			return
		var count := 0
		for prop in kit.get_children():
			if prop is MeshInstance3D and prop.mesh is ArrayMesh:
				count += 1
				if absf(prop.position.x) < 2.8 or prop.position.z > -6.5 or prop.position.z < -8.7:
					_fail("Music prop obstructs service/exit path at "+id)
					return
		if count < 5:
			_fail("Expected five imported instrument/backline meshes at "+id)
			return
		var room_save: Dictionary = music_rooms.call("snapshot")
		music_rooms.call("leave")
		await process_frame
		if not music_rooms.call("restore",room_save,site):
			_fail("Music room restore failed at "+id)
			return
		if music_rooms.get_node_or_null("Interior_"+id+"/MusicBackline") == null:
			_fail("Restored music room lost backline at "+id)
			return
		music_rooms.call("leave")
		await process_frame
	print("VENUE_SMOKE PASS: ", kind_counts, " / quests=", catalog.SIDE_JOBS.size(),
		" / saved_seed=", old_seed, " / venue_lights=", venues.call("get_active_light_count"))
	await preload("res://tests/retire_fixture.gd").finish(self, world)
