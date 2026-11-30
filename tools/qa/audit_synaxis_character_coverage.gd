extends SceneTree
const Office=preload("res://scripts/synaxis_office.gd")
const Cast=preload("res://scripts/synaxis_cast.gd")
const FloorStaff=preload("res://scripts/synaxis_workfloor_staff.gd")
const Bank=preload("res://scripts/character_bank.gd")
func _initialize()->void:
	call_deferred("_run")
func _fail(message:String)->void:
	push_error("SYNAXIS_CAST_COVERAGE FAIL: "+message)
	quit(1)
func _run()->void:
	var office:=Office.new()
	office.position=Office.ORIGIN
	root.add_child(office)
	office.begin_prologue()
	await process_frame
	var rows:Array[Dictionary]=[]
	var actors:Dictionary=office.get("_staff")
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
		var people_node:Node3D=floors[i].get_node("DepartmentStaff")
		var people:Array=people_node.get("_people")
		if people.size()!=8:
			_fail("Missing department cast")
			return
		for j in people.size():
			var actor:Node3D=people[j]
			var state:Dictionary=actor.call("get_staff_state")
			var seated:bool=actor.get("seated")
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
	var ids:Dictionary={}
	for row in rows:
		if ids.has(row["id"]):
			_fail("Duplicate identity")
			return
		ids[row["id"]]=true
	if rows.size()!=41:
		_fail("Expected 8 named + 32 department + Cal")
		return
	var out:=OS.get_environment("NIGHTGRID_CAST_AUDIT_OUT")
	if not out.is_absolute_path() or out.simplify_path().begins_with(ProjectSettings.globalize_path("res://").simplify_path()) or FileAccess.file_exists(out):
		_fail("Require fresh external audit path")
		return
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:
		_fail("Cannot write inventory")
		return
	f.store_string(JSON.stringify({"scope":"actual named and employee department actors; Lin separately authored","actors":rows,"private_bank_slots":Bank.ids().size(),"promotion_approved":false},"\t"))
	f.close()
	office.finish_prologue()
	office.queue_free()
	await process_frame
	print("SYNAXIS_CAST_COVERAGE PASS: ",rows.size()," authored identities, ",Bank.ids().size()," private bank slots; review only")
	quit(0)
