extends SceneTree
## Private fit review only. Uses the actual Lantern Cup room and existing rigs.
## Never changes the game scene, the bank, or the original NPC definitions.
const Bank = preload("res://scripts/character_bank.gd")
const Rig = preload("res://scripts/pedestrian_rig_visual.gd")
const Interior = preload("res://scripts/interior_system.gd")
const Pose = preload("res://scripts/taxi_seated_pose.gd")
const DONORS = {
	"rin":"dock_worker_01", "ivo":"brickwater_night_worker_01",
	"tamsin":"dock_worker_02", "len":"horizon_visitor_01", "aya":"brickwater_resident_02"
}
const CUSHION_TOP = .78
const HIP_ABOVE_CUSHION = .10
var output := ""
var revision := ""
var camera: Camera3D
var capture := false
var rows: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("SEATED_REVIEW FAIL: " + message)
	quit(1)

func _run() -> void:
	if "--check-tool" in OS.get_cmdline_user_args():
		if DONORS.size()!=5 or CUSHION_TOP<=0 or not is_equal_approx(CUSHION_TOP,.78):
			_fail("Review fixture contract changed")
			return
		for id in DONORS.values():
			if not Bank.ids().has(id):
				_fail("Unknown bank identity "+str(id))
				return
		print("SEATED_REVIEW TOOL PASS: candidate mapping and script load")
		quit(0)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
		elif arg.begins_with("--revision="):
			revision = arg.trim_prefix("--revision=")
	output = output.simplify_path()
	if output.is_empty() or not output.is_absolute_path() or revision.length() != 40:
		_fail("Supply absolute --out and exact --revision")
		return
	var pattern := RegEx.new()
	pattern.compile("^[0-9a-f]{40}$")
	var source := ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	var out_compare := output.trim_suffix("/")
	if OS.get_name() == "Windows":
		source = source.to_lower()
		out_compare = out_compare.to_lower()
	if pattern.search(revision) == null or out_compare == source or out_compare.begins_with(source+"/"):
		_fail("Invalid revision or output inside source checkout")
		return
	if DirAccess.dir_exists_absolute(output) or FileAccess.file_exists(output):
		_fail("Output already exists; choose a fresh directory")
		return
	if not Bank.available():
		_fail("Complete staged private character bank required")
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail("Cannot create review output")
		return
	capture = DisplayServer.get_name() != "headless"
	var interior := Interior.new()
	root.add_child(interior)
	interior.enter({"id":"lantern_cup","kind":"CAFE","name":"Lantern Cup"}, "VENUE", Vector3.ZERO)
	var cafe := interior.get_node_or_null("Interior_lantern_cup/LanternCupHero")
	if cafe == null:
		_fail("Actual Lantern Cup room missing")
		return
	if capture:
		root.size = Vector2i(1280, 720)
		camera = Camera3D.new()
		root.add_child(camera)
		camera.current = true
		camera.fov = 55
		var world_environment := WorldEnvironment.new()
		var environment := Environment.new()
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color("24272c")
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color("d6dce5")
		environment.ambient_light_energy = .7
		world_environment.environment = environment
		root.add_child(world_environment)
	await process_frame
	var guests: Array = cafe.get("_patrons")
	if guests.size() != 5:
		_fail("Cafe roster drift")
		return
	for guest in guests:
		var actor := guest as Node3D
		var id := str(actor.get("resident_id"))
		if not DONORS.has(id):
			_fail("Unexpected patron " + id)
			return
		var row := {"patron":id, "candidate":DONORS[id], "cushion_top_m":CUSHION_TOP,
			"pose":"provisional static seated", "accepted":false}
		rows.append(row)
		if capture:
			camera.global_position = actor.to_global(Vector3(.95,1.52,1.8))
			camera.look_at(actor.to_global(Vector3(0,1.03,0)),Vector3.UP)
			if not await _shot(id+"-baseline.png"):
				_fail("Baseline screenshot failed")
				return
		var model := Bank.model(DONORS[id])
		if model == null:
			row["reason"] = "candidate missing"
			continue
		var legacy := actor.get_children()
		var rig := Rig.new()
		rig.set_pedestrian_model(model)
		actor.add_child(rig)
		var posed := rig.pose_taxi_seated() if rig.is_pedestrian_visual_ready() else {}
		if posed.is_empty():
			row["reason"] = "unsupported skeletal pose"
			actor.remove_child(rig)
			rig.free()
			continue
		var hip: Vector3 = posed["hip"]
		var anchor := actor.to_global(Vector3(0,CUSHION_TOP+HIP_ABOVE_CUSHION,-.045))
		rig.global_position += anchor-rig.to_global(hip)
		var skeletons := rig.find_children("*","Skeleton3D",true,false)
		if skeletons.size()!=1:
			row["reason"] = "unexpected skeleton count"
			actor.remove_child(rig)
			rig.free()
			continue
		var skeleton := skeletons[0] as Skeleton3D
		var ankles: Array = []
		var knees: Array = []
		for side in ["left","right"]:
			var foot := Pose._bone(skeleton,["foot","ankle"],side)
			var thigh := Pose._bone(skeleton,["upleg","thigh","upperleg"],side)
			var shin := Pose._bone(skeleton,["lowerleg","calf","shin"],side)
			if shin<0 and thigh>=0:
				for bone in skeleton.get_bone_count():
					if skeleton.get_bone_parent(bone)==thigh:
						shin=bone
						break
			if foot<0 or shin<0:
				continue
			var f := actor.to_local(skeleton.to_global(skeleton.get_bone_global_pose(foot).origin))
			var k := actor.to_local(skeleton.to_global(skeleton.get_bone_global_pose(shin).origin))
			ankles.append([f.x,f.y,f.z])
			knees.append([k.x,k.y,k.z])
		row["ankles_actor_m"] = ankles
		row["knees_actor_m"] = knees
		row["hip_actor_m"] = [0,CUSHION_TOP+HIP_ABOVE_CUSHION,-.045]
		# Ankle is not sole: this is a conservative triage criterion, not
		# collision proof or a final pose/prop acceptance decision.
		var plausible := ankles.size()==2 and knees.size()==2
		for ankle in ankles:
			plausible = plausible and float(ankle[1])>=.025 and float(ankle[1])<=.20
		row["ankle_height_plausible"] = plausible
		row["reason"] = "visual, clothing, prop and seat interference review pending" if plausible else "ankle height or bone fit requires repair"
		var visible_before: Dictionary = {}
		for child in legacy:
			if child is Node3D:
				visible_before[child] = child.visible
				child.hide()
		if capture and not await _shot(id+"-candidate.png"):
			_fail("Candidate screenshot failed")
			return
		for child in visible_before:
			child.visible = visible_before[child]
		actor.remove_child(rig)
		rig.free()
	var file := FileAccess.open(output.path_join("seated-fit.json"),FileAccess.WRITE)
	if file == null:
		_fail("Cannot write report")
		return
	file.store_string(JSON.stringify({"revision_supplied":revision,"bank_manifest_sha256":FileAccess.get_sha256(Bank.ROOT+"bank.json"),
		"native_capture":capture,"lighting":"review ambient plus actual room lights; not production camera parity",
		"final_acceptance":false,"rows":rows}, "\t")+"\n")
	file.close()
	var measured := 0
	for row in rows:
		if row.has("ankles_actor_m"):
			measured += 1
	print("SEATED_REVIEW COMPLETE: measured ",measured," of ",rows.size()," patron candidates; no art acceptance asserted")
	if measured != DONORS.size():
		_fail("Incomplete skeletal measurements; inspect partial report")
		return
	print("SEATED_REVIEW PASS: all five candidates measured")
	quit(0)

func _shot(filename: String) -> bool:
	for i in range(8):
		await process_frame
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	return frame != null and not frame.is_empty() and frame.save_png(output.path_join(filename)) == OK
