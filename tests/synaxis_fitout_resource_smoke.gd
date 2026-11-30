extends SceneTree
const Office=preload("res://scripts/synaxis_office.gd")
const P=preload("res://scripts/synaxis_fitout_primitives.gd")
const Finish=preload("res://scripts/synaxis_office_finish.gd")
func _initialize()->void:
	call_deferred("_test")
func _fail(reason:String)->void:
	push_error("SYNAXIS_FITOUT_RESOURCES FAIL: "+reason)
	quit(1)
func _test()->void:
	var box:=P.mesh("box") as BoxMesh
	var quad:=P.mesh("quad") as QuadMesh
	var cyl10:=P.mesh("cyl10") as CylinderMesh
	var cyl16:=P.mesh("cyl16") as CylinderMesh
	var leaf:=P.mesh("leaf") as SphereMesh
	if box==null or quad==null or cyl10==null or cyl16==null or leaf==null:
		_fail("Missing shared primitive")
		return
	if box.size!=Vector3.ONE or quad.size!=Vector2.ONE or cyl10.radial_segments!=10 or cyl16.radial_segments!=16 or cyl10==cyl16 or cyl10.height!=1.0 or cyl16.height!=1.0 or cyl10.top_radius!=.5 or cyl10.bottom_radius!=.5 or cyl16.top_radius!=.5 or cyl16.bottom_radius!=.5 or leaf.radius!=.5 or leaf.height!=1.0 or leaf.radial_segments!=8 or leaf.rings!=4:
		_fail("Authored dimensions or topology changed")
		return
	var office:=Office.new()
	office.position=Office.ORIGIN
	root.add_child(office)
	office.begin_prologue()
	await process_frame
	var floors:Array=office.get("_workfloors").duplicate()
	floors.append(office.get("_basement"))
	floors.append(office.get("_executive_floor"))
	if floors.size()!=6:
		_fail("Missing actual department and special floors")
		return
	var shared_count:=0
	var unique_buffers:Dictionary={}
	for floor in floors:
		var local_count:=0
		for child in floor.get_children():
			var batch:=child as MultiMeshInstance3D
			if batch==null or batch.multimesh==null:
				continue
			var source:=batch.multimesh.mesh
			if source is BoxMesh or source is QuadMesh or source is CylinderMesh or source is SphereMesh:
				if source not in [box,quad,cyl10,leaf]:
					_fail("Duplicate fitout mesh on "+str(floor.name)+"/"+str(batch.name))
					return
				if batch.material_override==null or batch.multimesh.instance_count<=0 or unique_buffers.has(batch.multimesh):
					_fail("Material or independent transform buffer lost")
					return
				unique_buffers[batch.multimesh]=true
				local_count+=1
		if local_count==0:
			_fail("No actual batched primitives on "+str(floor.name))
			return
		shared_count+=local_count
	var finish:=Finish.new()
	office.add_child(finish)
	var finish_count:=0
	for child in finish.get_children():
		var batch:=child as MultiMeshInstance3D
		if batch==null or batch.multimesh==null or batch.name=="EntryCanopy":
			continue
		var source:=batch.multimesh.mesh
		if source is BoxMesh or source is QuadMesh or source is CylinderMesh:
			if source not in [box,quad,cyl16]:
				_fail("Ground-floor finish does not reuse its exact prototype")
				return
			finish_count+=1
	if finish_count==0:
		_fail("Missing finish batches")
		return
	finish.free()
	office.finish_prologue()
	office.queue_free()
	await process_frame
	print("SYNAXIS_FITOUT_RESOURCES PASS: ",shared_count," floor batches and ",finish_count," finish batches; five immutable prototypes, independent MultiMeshes")
	quit(0)
