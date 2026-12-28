extends SceneTree
## Read-only authored keyboard and workstation targets. No generated motion,
## character replacements, changes to static receivers or mesh snapshots.
const Office=preload("res://scripts/synaxis_office.gd")
const Floor=preload("res://scripts/synaxis_workfloor.gd")
const Executive=preload("res://scripts/synaxis_executive_floor.gd")
func _initialize()->void:
	call_deferred("_run")
func _fail(reason:String)->void:
	push_error("SYNAXIS_TYPING_DATUMS FAIL: "+reason)
	quit(1)
func _v(v:Vector3)->Array:
	return [v.x,v.y,v.z]
func _near_keyboard(poses:Array,anchor:Vector3,forward:Vector3)->Array[Transform3D]:
	var hits:Array[Transform3D]=[]
	for pose:Transform3D in poses:
		if not pose.basis.get_scale().is_equal_approx(Vector3(.41,.008,.12)):
			continue
		var delta:=pose.origin-anchor
		var ahead:=delta.dot(forward)
		var lateral:float=absf(delta.dot(Vector3.UP.cross(forward)))
		if ahead>.4 and ahead<.95 and lateral<.35:
			hits.append(pose)
	return hits
func _target(actor:Node3D,floor:Node3D,center:Vector3,size:Vector3)->Dictionary:
	var top:=center+Vector3.UP*size.y*.5
	var origin:=floor.to_local(actor.global_position)
	var basis:=floor.global_basis.inverse()*actor.global_basis.orthonormalized()
	var local:=basis.inverse()*(top-origin)
	# Contact targets are a review window, not certified finger poses.
	return {"keyboard_top_floor_m":_v(top),"keyboard_size_m":_v(size),
		"keyboard_top_actor_m":_v(local),"left_hand_target_actor_m":_v(local-Vector3.RIGHT*size.x*.23),
		"right_hand_target_actor_m":_v(local+Vector3.RIGHT*size.x*.23),
		"worktop_height_m":Floor.STATION_HEIGHT,"status":"contact-datum-only"}
func _run()->void:
	var out:=OS.get_environment("NIGHTGRID_TYPING_DATUMS_OUT")
	if not out.is_absolute_path() or out.simplify_path().begins_with(ProjectSettings.globalize_path("res://").simplify_path()) or FileAccess.file_exists(out):
		_fail("Require fresh external evidence path")
		return
	var office:=Office.new()
	office.position=Office.ORIGIN
	root.add_child(office)
	office.begin_prologue()
	await process_frame
	var floors:Array=office.get("_workfloors")
	var rows:Dictionary={}
	for i in floors.size():
		var floor:=floors[i] as Node3D
		var survey:=Floor.new()
		survey.level=i+1
		survey.survey_static_datums=true
		root.add_child(survey)
		var poses:Array=survey.get("_groups").get("steel|box",[])
		var people:Array=floor.get_node("DepartmentStaff").get("_people")
		for actor:Node3D in people:
			var state:Dictionary=actor.call("get_staff_state")
			if not actor.get("seated") or state["activity"]!="TYPE":
				continue
			var forward:Vector3=(floor.global_basis.inverse()*actor.global_basis.z).normalized()
			var matches:=_near_keyboard(poses,floor.to_local(actor.global_position),forward)
			if matches.size()!=1:
				_fail("Expected one actual authored keyboard for "+str(state["id"]))
				return
			var pose:Transform3D=matches[0]
			var row:=_target(actor,floor,pose.origin,pose.basis.get_scale())
			row["floor"]=i+1
			row["keyboard_source"]="authored steel key surface"
			rows[state["id"]]=row
		survey.free()
	if rows.size()!=12:
		_fail("Expected twelve ordinary seated typing employees")
		return
	var cal:=floors[1].get("_rage") as Node3D
	var keyboard:=cal.get("_desk_keyboard") as Node3D
	var keys:=keyboard.get_node("Keys") as MeshInstance3D
	var body:=keyboard.get_node("Keyboard") as MeshInstance3D
	var cal_floor:=floors[1] as Node3D
	var body_size:Vector3=(body.mesh as BoxMesh).size
	var local_body:=cal_floor.global_transform.affine_inverse()*body.global_transform
	var local_keys:=cal_floor.global_transform.affine_inverse()*keys.global_transform
	var expected_center:=Vector3(4-.22,.861-Floor.STATION_DROP,2.05+.19)
	var bottom:=INF
	for corner in range(8):
		var sign_vector:=Vector3(-1 if (corner&1)==0 else 1,-1 if (corner&2)==0 else 1,-1 if (corner&4)==0 else 1)
		bottom=minf(bottom,(local_body*(body_size*.5*sign_vector)).y)
	if absf(bottom-Floor.STATION_HEIGHT)>.003 or not local_body.basis.is_equal_approx(Basis.IDENTITY) or not local_keys.basis.is_equal_approx(Basis.IDENTITY) or not local_body.origin.is_equal_approx(expected_center):
		_fail("Cal's keyboard transform mismatch: bottom=%s basis=%s center=%s expected=%s" % [bottom,local_body.basis,local_body.origin,expected_center])
		return
	var monitor:=cal.get("_monitor") as Node3D
	var foot:=monitor.get_node("MonitorFoot") as MeshInstance3D
	var local_foot:=cal_floor.global_transform.affine_inverse()*foot.global_transform
	var foot_bottom:=local_foot.origin.y-(foot.mesh as BoxMesh).size.y*.5
	if not local_foot.basis.is_equal_approx(Basis.IDENTITY) or absf(foot_bottom-Floor.STATION_HEIGHT)>.003:
		_fail("Cal's monitor foot transform mismatch: "+str(local_foot))
		return
	var row:=_target(cal,cal_floor,local_keys.origin,(keys.mesh as BoxMesh).size)
	row["monitor_foot_bottom_m"]=foot_bottom
	row["keyboard_basis_floor"]=[_v(local_body.basis.x),_v(local_body.basis.y),_v(local_body.basis.z)]
	row["floor"]=2
	row["keyboard_source"]="actual dynamic DeskKeyboard/Keys"
	row["keyboard_case_bottom_m"]=bottom
	row["status"]="specialist-choreography-required"
	rows["cal"]=row
	var named:Dictionary=office.get("_staff")
	var dana:=named.get("people_ops") as Node3D
	var executive:=office.get("_executive_floor") as Node3D
	var exec_survey:=Executive.new()
	exec_survey.level=Executive.FLOOR
	exec_survey.survey_static_datums=true
	root.add_child(exec_survey)
	var groups:Dictionary=exec_survey.get("_groups")
	var anchor:=executive.to_local(dana.global_position)
	var desks:=0
	for pose:Transform3D in groups.get("walnut|box",[]):
		if pose.basis.get_scale().is_equal_approx(Vector3(Executive.PEOPLE_DESK_SIZE.x,.05,Executive.PEOPLE_DESK_SIZE.z)) and absf(pose.origin.x-anchor.x)<.02 and pose.origin.z>anchor.z and pose.origin.z-anchor.z<1.5:
			desks+=1
	if desks!=1:
		_fail("Missing actual Dana worktop")
		return
	var keyboards:=0
	for pose:Transform3D in groups.get("black|box",[]):
		var size:=pose.basis.get_scale()
		if size.x>=.35 and size.x<=.60 and size.y<=.06 and size.z>=.10 and size.z<=.22 and absf(pose.origin.x-anchor.x)<.95 and pose.origin.z>anchor.z and pose.origin.z-anchor.z<1.5:
			keyboards+=1
	exec_survey.free()
	rows["people_ops"]={"floor":Executive.FLOOR,"worktop_height_m":Executive.DESK_HEIGHT,"keyboard_candidates":keyboards,
		"status":"blocked-no-authored-keyboard" if keyboards==0 else "requires-keyboard-review",
		"identity_pin_unchanged":true}
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:
		_fail("Cannot retain contact evidence")
		return
	f.store_string(JSON.stringify({"schema":1,"typing_roles":rows,"promotion_approved":false,
		"scope":"authored keyboard surface datums, not animation acceptance or finger collision proof"},"\t"))
	f.close()
	office.finish_prologue()
	if not await preload("res://tests/retire_fixture.gd").release(self,office):
		quit(1)
		return
	print("SYNAXIS_TYPING_DATUMS PASS: ",rows.size()," roles, 12 ordinary keyboard targets, Cal dynamic worktop contact, Dana keyboard candidates=",keyboards)
	quit(0)
