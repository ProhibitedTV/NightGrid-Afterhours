extends SceneTree
## Coverage of the default public cast. Test actual imported geometry and
## animation owners, including the regions that share one pair of walkers.
const Cast = preload("res://scripts/resident_cast.gd")
const Rig = preload("res://scripts/pedestrian_rig_visual.gd")
const FloorStaff = preload("res://scripts/synaxis_workfloor_staff.gd")
var errors := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1

func _run() -> void:
	var assignments := {}
	for shop in preload("res://scripts/clothing_store.gd").THEMES:
		_check(Cast.staff(shop+"_clerk")>=0,shop)
	for key in preload("res://scripts/civilian_routines.gd").ROLES:
		_check(Cast.MIX.has(key) and Cast.MIX[key].size()==6,key)
	for key in preload("res://scripts/cascadia_graph.gd").new().sites:
		if key=="morrow-bay":
			continue
		_check(Cast.MIX.has(key) and Cast.MIX[key].size()==2,key)
		var pair := [Cast.style(key,0),Cast.style(key,1)]
		pair.sort()
		_check(pair[0]!=pair[1] and not assignments.has(str(pair)),key)
		assignments[str(pair)] = key
	for model in Cast.MODELS:
		var rig := Rig.new()
		rig.set_pedestrian_model(model)
		root.add_child(rig)
		_check(rig.is_pedestrian_visual_ready() and rig._skeleton.get_bone_count()==66,model.resource_path)
		_check(rig._resident_jacket and rig.animation_state().variants==6,"Missing resident jacket "+model.resource_path)
		for bone in ["RightArm","RightForeArm","RightHand","LeftArm","LeftForeArm","Head"]:
			_check(rig._skeleton.find_bone(bone)>=0,bone)
		rig.set_locomotion(1.2)
		for step in 8:
			rig._process(.05)
		_check(rig.animation_state().walking and rig.animation_state().clip.to_lower()=="walk",model.resource_path)
		rig.reset_pedestrian_visual()
		for pair in [["SOCIALIZE","wave"],["STOREFRONT","look_around"]]:
			rig.set_activity(pair[0])
			rig._process(.05)
			_check(rig.animation_state().clip==pair[1],pair[1])
		rig.free()
	var venues := preload("res://scripts/venue_system.gd").new()
	root.add_child(venues)
	var patrons := 0
	for venue in venues._patrons:
		var seen := []
		for anchor in venues._patrons[venue]:
			var rig: Node3D = anchor.get_node("CharacterRig")
			_check(rig.is_pedestrian_visual_ready() and rig._model in Cast.MODELS,venue)
			_check(not rig._model in seen and is_equal_approx(rig.global_position.y,venues.FRONTAGE_TOP),venue)
			seen.append(rig._model)
			patrons += 1
	venues.free()
	var workers := 0
	for level in range(1,5):
		var team := FloorStaff.new()
		team.level = level
		root.add_child(team)
		team.set_active(true)
		for actor in team._people:
			var rig: Node3D = actor.get_node("ResidentVisual")
			_check(rig.is_pedestrian_visual_ready() and not actor.has_node("BreathingTorso"),actor.resident_id)
			_check(rig._seated==actor.seated,actor.resident_id)
			actor._process(.1)
			rig._process(.1)
			if actor.seated:
				var hip: int = rig._skeleton.find_bone("Hips")
				var point: Vector3 = rig._skeleton.to_global(rig._skeleton.get_bone_global_pose(hip).origin)
				_check(absf(point.y-.565)<.01,"Desk "+actor.resident_id)
			workers += 1
		var walker: Node3D = team._people[FloorStaff.WALKER]
		walker.set_routine_pose("carry")
		walker._process(.1)
		walker._resident._process(.1)
		_check(walker._clipboard.is_visible_in_tree() and walker._mount.position.y>.4,"Lost wrist attachment")
		team.set_active(false)
		_check(team.stats().animated==0 and not walker._clipboard.visible,"Dormant workforce")
		team.free()
	_check(workers==32 and assignments.size()==6 and patrons==29,"Cast totals")
	print("RESIDENT CAST models=",Cast.MODELS.size()," settlements=",assignments.size()," patrons=",patrons," workers=",workers," errors=",errors)
	quit(int(errors>0))
