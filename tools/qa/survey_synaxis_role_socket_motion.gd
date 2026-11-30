extends SceneTree
## Read-only live rig fitting evidence. No accessory is mounted or approved.
const Office = preload("res://scripts/synaxis_office.gd")
const Staff = preload("res://scripts/synaxis_staff.gd")
const PHASES = [0.0, .25, .5, .75]
func _initialize() -> void:
	call_deferred("_survey")
func _fail(reason: String) -> void:
	push_error("SYNAXIS_ROLE_SOCKET FAIL: " + reason)
	quit(1)
func _vec(v: Vector3) -> Array:
	return [v.x, v.y, v.z]
func _transform(t: Transform3D) -> Dictionary:
	return {"origin":_vec(t.origin),"basis":[_vec(t.basis.x),_vec(t.basis.y),_vec(t.basis.z)]}
func _socket_group(name: String) -> String:
	var key := name.to_lower().replace("_","").replace(":","").replace(" ","")
	if "spine" in key or "chest" in key or "clavicle" in key:
		return "torso"
	if key.ends_with("lefthand") or key.ends_with("handl") or key.ends_with("leftwrist"):
		return "left_hand"
	if key.ends_with("righthand") or key.ends_with("handr") or key.ends_with("rightwrist"):
		return "right_hand"
	if key.ends_with("hips") or key.ends_with("pelvis"):
		return "hips"
	return ""
func _survey() -> void:
	var out := OS.get_environment("NIGHTGRID_ROLE_SOCKET_OUT")
	if not out.is_absolute_path() or out.simplify_path().begins_with(ProjectSettings.globalize_path("res://").simplify_path()) or FileAccess.file_exists(out):
		_fail("Require fresh external report path")
		return
	var office := Office.new()
	office.position = Office.ORIGIN
	root.add_child(office)
	office.begin_prologue()
	await process_frame
	var staff: Dictionary = office.get("_staff")
	var report: Dictionary = {}
	for id in Staff.STAFF_MODELS:
		var actor := staff.get(id) as Node3D
		if actor == null or not actor.call("imported_staff_ready"):
			_fail("Missing imported identity " + id)
			return
		office.call("_select_floor", office.call("staff_floor", id))
		var rig := actor.get_node("ImportedStaffVisual") as Node3D
		rig.set_process(false)
		var skeletons := rig.find_children("*", "Skeleton3D", true, false)
		var players := rig.find_children("*", "AnimationPlayer", true, false)
		if skeletons.size() != 1 or players.size() != 1:
			_fail("Ambiguous rig " + id)
			return
		var skeleton := skeletons[0] as Skeleton3D
		var player := players[0] as AnimationPlayer
		var indices: Array[int] = []
		var groups: Dictionary = {}
		for i in skeleton.get_bone_count():
			var group := _socket_group(str(skeleton.get_bone_name(i)))
			if group.is_empty():
				continue
			indices.append(i)
			groups[group] = int(groups.get(group,0)) + 1
		for group in ["torso","left_hand","right_hand","hips"]:
			if not groups.has(group):
				_fail("Missing socket group " + id + "/" + group)
				return
		var clips: Dictionary = {}
		for clip in ["Idle","Walk"]:
			if not player.has_animation(clip):
				_fail("Missing actual clip " + id + "/" + clip)
				return
			var animation := player.get_animation(clip)
			if animation.length <= 0.0:
				_fail("Invalid clip length")
				return
			player.play(clip,0.0)
			var frames: Array[Dictionary] = []
			for phase in PHASES:
				player.seek(animation.length*float(phase),true)
				skeleton.force_update_all_bone_transforms()
				var joints: Dictionary = {}
				for index in indices:
					var pose := actor.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_pose(index)
					if not pose.is_finite():
						_fail("Nonfinite socket " + id)
						return
					var bone := str(skeleton.get_bone_name(index))
					joints[bone] = {"group":_socket_group(bone),"actor_local":_transform(pose)}
				frames.append({"phase":phase,"joints":joints})
			clips[clip] = {"length_seconds":animation.length,"samples":frames}
		var path := Staff.pilot_model_path(id)
		var texture: Texture2D = Staff.ROLE_BADGES[id]
		var digest := FileAccess.get_sha256(path)
		if digest.length()!=64 or texture == null or texture.get_width()<=0 or texture.get_height()<=0:
			_fail("Missing original model hash or badge " + id)
			return
		report[id] = {"model":path,"model_sha256":digest,"badge_resource":texture.resource_path,"badge_pixels":[texture.get_width(),texture.get_height()],"joint_groups":groups,"clips":clips}
		player.play("Idle",0.0)
		rig.set_process(true)
	var f := FileAccess.open(out,FileAccess.WRITE)
	if f == null:
		_fail("Cannot retain socket survey")
		return
	f.store_string(JSON.stringify({"schema":1,"scope":"actual imported named staff in HQ; actor-local transforms include actor scale","promotion_approved":false,"actors":report},"\t"))
	f.close()
	office.finish_prologue()
	office.queue_free()
	await process_frame
	print("SYNAXIS_ROLE_SOCKET PASS: ",report.size()," rigs; Idle and Walk, four phases each; no accessory promotion")
	quit(0)
