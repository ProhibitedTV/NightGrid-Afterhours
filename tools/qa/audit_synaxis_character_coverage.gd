extends SceneTree
const Office=preload("res://scripts/synaxis_office.gd")
const Cast=preload("res://scripts/synaxis_cast.gd")
const FloorStaff=preload("res://scripts/synaxis_workfloor_staff.gd")
const Bank=preload("res://scripts/character_bank.gd")
const Staff=preload("res://scripts/synaxis_staff.gd")
const Workfloor=preload("res://scripts/synaxis_workfloor.gd")
const Executive=preload("res://scripts/synaxis_executive_floor.gd")
const Chair=preload("res://scripts/synaxis_chair_asset.gd")
func _initialize()->void:
	call_deferred("_run")
func _fail(message:String)->void:
	push_error("SYNAXIS_CAST_COVERAGE FAIL: "+message)
	quit(1)
func _v(v:Vector3)->Array:
	return [v.x,v.y,v.z]

# Reuse the actual floor builders' pre-upload furniture transforms; do not
# rely on headless rendering readback of MultiMesh buffers.
func _chair_datums()->Dictionary:
	var result:Dictionary={}
	for level in [1,2,3,4,Executive.FLOOR]:
		var floor:Node3D=Executive.new() if level==Executive.FLOOR else Workfloor.new()
		floor.set("level",level)
		floor.set("survey_static_datums",true)
		root.add_child(floor)
		var poses:Array=floor.get("_chair_poses").duplicate()
		result[level]=poses
		floor.free()
	return result

func _seat_evidence(actor:Node3D, floor:Node3D, poses:Array)->Dictionary:
	var local:=floor.to_local(actor.global_position)
	var front:Vector3=(floor.global_basis.inverse()*actor.global_basis.z).normalized()
	var best:=INF
	var nearest:=Transform3D.IDENTITY
	for pose:Transform3D in poses:
		var distance:=local.distance_to(pose.origin)
		if distance<best:
			best=distance
			nearest=pose
	if not is_finite(best):
		return {"status":"no-chair-datum"}
	var dot:=clampf(front.dot(nearest.basis.z.normalized()),-1.0,1.0)
	var angle:=rad_to_deg(acos(dot))
	return {"status":"anchor-aligned" if best<=.015 and angle<=2.0 else "review-anchor-mismatch",
		"actor_floor_local_m":_v(local),"chair_origin_m":_v(nearest.origin),
		"chair_front":_v(nearest.basis.z.normalized()),"chair_scale":_v(nearest.basis.get_scale()),
		"anchor_distance_m":best,"yaw_error_deg":angle,
		"worktop_height_m":Workfloor.STATION_HEIGHT if int(floor.get("level"))!=Executive.FLOOR else Executive.DESK_HEIGHT}

func _run()->void:
	var office:=Office.new()
	office.position=Office.ORIGIN
	root.add_child(office)
	office.begin_prologue()
	await process_frame
	var rows:Array[Dictionary]=[]
	var actors:Dictionary=office.get("_staff")
	var live:Dictionary=actors.duplicate()
	var floor_nodes:Dictionary={}
	for spec:Dictionary in Cast.STAFF:
		var id:String=spec["id"]
		var actor:=actors.get(id) as Node3D
		if actor==null:
			_fail("Missing named actor "+id)
			return
		var state:String="tracked-imported" if actor.call("imported_staff_ready") else ("private-cinematic-installed" if actor.has_node("CreatorCastVisual") else "procedural-private-candidate")
		rows.append({"id":id,"name":spec["name"],"role":spec["role"],"floor":office.call("staff_floor",id),"seated":spec["seated"],"activity":spec["activity"],"visual":state,"candidate":Bank.NAMED.get(id,""),"needs":["chair alignment","seated animation","cinematic beats"] if spec["seated"] else ["role prop fit","dialogue gestures","floor pause"]})
	var floors:Array=office.get("_workfloors")
	if floors.size()!=4:
		_fail("Expected four employee departments")
		return
	for i in floors.size():
		floor_nodes[i+1]=floors[i]
		var people_node:Node3D=floors[i].get_node("DepartmentStaff")
		var people:Array=people_node.get("_people")
		if people.size()!=8:
			_fail("Missing department cast")
			return
		for j in people.size():
			var actor:Node3D=people[j]
			var state:Dictionary=actor.call("get_staff_state")
			var seated:bool=actor.get("seated")
			live[state["id"]]=actor
			if seated!=(j<6) or state["id"]!="worker_%d_%d"%[i+1,j]:
				_fail("Changed authored seat or identity")
				return
			var needs:Array=["chair alignment","seated idle","desk interaction",str(state["activity"]).to_lower()] if seated else ["standing idle","talk gestures"]
			if j==FloorStaff.WALKER:
				needs.append_array(["in-place walk","clipboard grip","coffee grip","service interaction","meeting gestures"])
			rows.append({"id":state["id"],"name":state["name"],"floor":i+1,"seated":seated,"activity":state["activity"],"visual":"procedural","candidate":"","needs":needs})
	var rage:Node3D=floors[1].get("_rage")
	if not is_instance_valid(rage) or not rage.has_method("get_gag_state"):
		_fail("Missing scripted Cal actor")
		return
	rows.append({"id":"cal","name":"Cal Mercer","floor":2,"seated":true,"activity":"TYPE","visual":"procedural-specialist","candidate":"","needs":["seated typing","stand transition","two-hand keyboard grip","impact choreography","reset pose"]})
	live["cal"]=rage
	# The original 41-row contract intentionally omitted these additional
	# executive and specialist characters. Extend it without losing old IDs.
	if rows.size()!=41:
		_fail("Expected original 41 named, department and Cal identities")
		return
	var executive:=office.get("_executive_floor") as Node3D
	floor_nodes[Executive.FLOOR]=executive
	var additional:Dictionary=executive.get("_executives").duplicate()
	var robotics:=floors[0].get("_robotics") as Node3D
	var eggs:=floors[3].get("_eggs") as Node3D
	if robotics==null or eggs==null:
		_fail("Missing specialist owners")
		return
	additional["imani"]=robotics.get("_engineer")
	additional["arthur"]=eggs.get("_owner")
	var parking:=office.get_node_or_null("FounderParking")
	if parking==null:
		_fail("Missing permanent parking owner")
		return
	additional["marcus_vale"]=parking.get("_guard")
	if additional.size()!=10:
		_fail("Expected seven executives, two department specialists and parking guard")
		return
	for id in additional:
		var actor:=additional[id] as Node3D
		if actor==null or not actor is Staff:
			_fail("Missing actual additional staff "+str(id))
			return
		var state:Dictionary=actor.call("get_staff_state")
		if state["id"]!=id or live.has(id):
			_fail("Incorrect additional identity "+str(id))
			return
		live[id]=actor
		var seated:bool=actor.get("seated")
		var needs:Array=["chair alignment","seated idle","desk interaction",str(state["activity"]).to_lower()] if seated else ["standing idle","role-specific gestures"]
		if id=="imani":
			needs.append_array(["tablet grip","robotics lab interaction"])
		if id=="arthur":
			needs.append("stapler dialogue and desk ownership")
		if id=="marcus_vale":
			needs.append_array(["security wardrobe","parking dialogue","proximity activation"])
		rows.append({"id":id,"name":state["name"],"floor":0 if id=="marcus_vale" else (1 if id=="imani" else (4 if id=="arthur" else Executive.FLOOR)),
			"seated":seated,"activity":state["activity"],"visual":"procedural-specialist" if id in ["imani","arthur","marcus_vale"] else "procedural-executive","candidate":"","needs":needs})
	# Verify no actual Staff subclass is silently omitted.
	var actual_count:=0
	for node in office.find_children("*","Node3D",true,false):
		if node is Staff:
			actual_count+=1
			var identity:Dictionary=node.call("get_staff_state")
			if live.get(identity["id"])!=node:
				_fail("Unaccounted live staff "+str(identity["id"]))
				return
	if actual_count!=51 or live.size()!=51:
		_fail("Expected 51 live Staff instances")
		return
	var assistant:=office.get("_assistant") as Node3D
	if assistant==null or not assistant.has_method("set_phone_call"):
		_fail("Missing Lin's phone choreography")
		return
	rows.append({"id":"lin","name":"Lin Xue","floor":Executive.FLOOR,"seated":false,
		"activity":"PHONE","visual":"procedural-specialist","candidate":"",
		"needs":["exact identity","phone hand grip","cinematic call transitions","speech and attention"]})
	var chairs:=_chair_datums()
	var seat_count:=0
	var mismatches:=0
	for row in rows:
		if not row["seated"]:
			continue
		var floor_id:int=row["floor"]
		if not floor_nodes.has(floor_id):
			_fail("Missing floor for seated character "+str(row["id"]))
			return
		var evidence:=_seat_evidence(live[row["id"]],floor_nodes[floor_id],chairs[floor_id])
		row["seat_evidence"]=evidence
		seat_count+=1
		if evidence["status"]!="anchor-aligned":
			mismatches+=1
	if seat_count!=32:
		_fail("Expected 32 seated identities")
		return
	var ids:Dictionary={}
	for row in rows:
		if ids.has(row["id"]):
			_fail("Duplicate identity")
			return
		ids[row["id"]]=true
	if rows.size()!=52:
		_fail("Expected 51 Staff instances and Lin")
		return
	var out:=OS.get_environment("NIGHTGRID_CAST_AUDIT_OUT")
	if not out.is_absolute_path() or out.simplify_path().begins_with(ProjectSettings.globalize_path("res://").simplify_path()) or FileAccess.file_exists(out):
		_fail("Require fresh external audit path")
		return
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:
		_fail("Cannot write inventory")
		return
	f.store_string(JSON.stringify({"schema":2,"scope":"actual HQ Staff instances and Lin; chair datums from matching authored floor builders","original_scope_count":41,"actors":rows,"private_bank_slots":Bank.ids().size(),"seated_count":seat_count,"seat_anchor_mismatches":mismatches,"chair_source":"authored pre-upload task chair transforms; not cushion/skin clearance proof","promotion_approved":false},"\t"))
	f.close()
	office.finish_prologue()
	if not await preload("res://tests/retire_fixture.gd").release(self,office):
		quit(1)
		return
	print("SYNAXIS_CAST_COVERAGE PASS: ",rows.size()," authored identities, ",seat_count," seated; ",mismatches," seat anchor reviews; ",Bank.ids().size()," private bank slots; review only")
	quit(0)
