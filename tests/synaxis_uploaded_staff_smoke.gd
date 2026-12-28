extends SceneTree
const Office = preload("res://scripts/synaxis_office.gd")
const Staff = preload("res://scripts/synaxis_staff.gd")
const Cast = preload("res://scripts/synaxis_cast.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _fail(reason: String) -> void:
	push_error("SYNAXIS_UPLOADED_STAFF: "+reason)
	quit(1)

func _verify() -> void:
	var office := Office.new()
	office.position = Office.ORIGIN
	root.add_child(office)
	office.begin_prologue()
	await process_frame
	var actors: Dictionary = office.get("_staff")
	for id in Staff.STAFF_MODELS:
		var actor := actors.get(id) as Node3D
		if actor == null or not actor.call("imported_staff_ready"):
			_fail("Uploaded actor failed to install: "+id)
			return
		var floor_id: int = office.call("staff_floor",id)
		var other := 1 if floor_id != 1 else 0
		office.call("_select_floor",floor_id)
		await process_frame
		var rig := actor.get_node_or_null("ImportedStaffVisual") as Node3D
		if rig == null or not rig.is_visible_in_tree() or not rig.can_process() or actor.is_processing() or not rig.is_processing():
			_fail("Active floor actor rig unavailable: "+id)
			return
		var skeletons := rig.find_children("*","Skeleton3D",true,false)
		var players := rig.find_children("*","AnimationPlayer",true,false)
		if skeletons.size()!=1 or players.size()!=1:
			_fail("Unexpected rig structure: "+id)
			return
		var skeleton := skeletons[0] as Skeleton3D
		var player := players[0] as AnimationPlayer
		if skeleton.get_bone_count()<55 or not player.has_animation("Idle") or not player.has_animation("Walk") or not player.is_playing():
			_fail("Missing weighted named actor clips: "+id)
			return
		if actor.get_child_count() != 1 or actor.get_child(0) != rig or actor.get_node_or_null("BreathingTorso") != null or int(actor.call("get_visual_stats")["mesh_parts"]) != 0:
			_fail("Imported pilot must never allocate the legacy primitive visual: "+id)
			return
		actor.call("enable_routine_props")
		if actor.get_child_count() != 1:
			_fail("Imported actor unexpectedly allocated routine geometry: "+id)
			return
		actor.call("set_walk_speed",.85)
		actor.call("attend",actor.global_position+Vector3.FORWARD,true)
		if not is_equal_approx(float(rig.get("_measured_speed")),.85) or rig.get("_activity")!="SOCIALIZE":
			_fail("Event-driven actor state did not reach rig: "+id)
			return
		actor.call("set_walk_speed",0.0)
		actor.call("attend",Vector3.ZERO,false)
		if not is_zero_approx(float(rig.get("_measured_speed"))) or rig.get("_activity")!="WALK":
			_fail("Imported actor state did not reset: "+id)
			return
		var at := player.current_animation_position
		office.call("_select_floor",other)
		await create_timer(.12).timeout
		if rig.can_process() or rig.is_visible_in_tree() or not is_equal_approx(at,player.current_animation_position):
			_fail("Inactive floor rig not suspended: "+id)
			return
		office.call("_select_floor",floor_id)
		await process_frame
		if actor.get_node_or_null("ImportedStaffVisual") != rig or not rig.is_visible_in_tree():
			_fail("Returning floor lost rig: "+id)
			return
	# Verify the actual imported guard and reader state respond together
	# to the cinematic insert, with a single preallocated positional cue.
	office.call("_select_floor",0)
	var guard := actors["security"] as Node3D
	var reader: StandardMaterial3D = office.get("_badge_reader_material")
	var cue: AudioStreamPlayer3D = office.get("_gate_audio")
	if reader == null or cue == null or reader.albedo_color != Office.BADGE_LOCKED or not is_zero_approx(float(office.get("_gate_fraction"))):
		_fail("Lobby readers and committed door sound must be present in the locked state")
		return
	office.call("_set_gate_open",true)
	office.call("_update_arrival_security",true,office.to_global(Vector3(0,1.15,-8.0)))
	if reader.albedo_color != Office.BADGE_GRANTED or reader.emission != Office.BADGE_GRANTED or not is_equal_approx(float(office.get("_gate_fraction")),1.0) or not guard.call("get_staff_state")["attention"] or not cue.playing:
		_fail("Granted access must change the physical reader and imported guard attention")
		return
	office.call("_set_gate_open",false)
	office.call("_update_arrival_security",false,Vector3.ZERO)
	if reader.albedo_color != Office.BADGE_LOCKED or reader.emission != Office.BADGE_LOCKED or not office.get_node("SecurityGate").visible or guard.call("get_staff_state")["attention"] or cue.playing:
		_fail("Ingress cleanup must restore locked readers, guard and sound")
		return
	# Keep fallback badge validation explicit; seated named fixtures must
	# decline standing-only rigs and construct their original printed badges.
	var badge_textures: Array[Texture2D] = []
	for source in Cast.STAFF:
		if not Staff.STAFF_MODELS.has(source["id"]):
			continue
		var spec: Dictionary = source.duplicate(true)
		spec["seated"] = true
		var fallback := Staff.new()
		fallback.configure_staff(spec)
		root.add_child(fallback)
		var face := fallback.get_node_or_null("BreathingTorso/SynaxisEmployeeBadge/RoleBadgePrint") as MeshInstance3D
		if fallback.imported_staff_ready() or face == null or not face.mesh is QuadMesh or face.material_override.albedo_texture == null or badge_textures.has(face.material_override.albedo_texture) or not face.is_visible_in_tree():
			_fail("Fallback must preserve distinct visible printed role badge: "+str(spec["id"]))
			return
		badge_textures.append(face.material_override.albedo_texture)
		fallback.free()
	if badge_textures.size() != 4:
		_fail("All four fallback role badges must be checked")
		return
	office.finish_prologue()
	if not await preload("res://tests/retire_fixture.gd").release(self, office):
		quit(1)
		return
	print("SYNAXIS_UPLOADED_STAFF PASS: four distinct uploaded weighted rigs, active floor, no duplicate primitive allocation, fallback badges")
	quit(0)
