extends SceneTree
const Office = preload("res://scripts/synaxis_office.gd")
const Staff = preload("res://scripts/synaxis_staff.gd")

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
		if rig == null or not rig.is_visible_in_tree() or not rig.can_process():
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
		for child in actor.get_children():
			if child is Node3D and child != rig and child.visible:
				_fail("Duplicate primitive visual: "+id)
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
	office.finish_prologue()
	office.queue_free()
	await process_frame
	print("SYNAXIS_UPLOADED_STAFF PASS: four distinct uploaded weighted rigs, active floor, legacy visuals hidden")
	quit(0)
