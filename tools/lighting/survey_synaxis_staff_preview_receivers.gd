extends RefCounted
## Preview geometry source inventory; not a native bake or UV2 acceptance.
const Deck=preload("res://scripts/synaxis_workfloor.gd")
const Site=preload("res://scripts/synaxis_staff_core_site.gd")
const SOURCES=["scripts/synaxis_office.gd","scripts/synaxis_workfloor.gd","scripts/synaxis_office_finish.gd","scripts/synaxis_connected_staff_core.gd","scripts/synaxis_staff_stair.gd","scripts/synaxis_staff_core_site.gd"]

static func _box_record(office:Node3D,view:MeshInstance3D) -> Dictionary:
	var mesh:=view.mesh as BoxMesh
	var mat:=view.get_active_material(0) as BaseMaterial3D
	if mesh==null or mat==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
		return {}
	var pose:=office.global_transform.affine_inverse()*view.global_transform
	if not pose.is_finite() or pose.basis.determinant()<=0:
		return {}
	return {"path":str(office.get_path_to(view)),"transform":Deck._survey_pose(pose),"dimensions_m":[mesh.size.x,mesh.size.y,mesh.size.z],"uv2_requested":mesh.add_uv2,"material":{"albedo":mat.albedo_color.to_html(),"roughness":mat.roughness,"metallic":mat.metallic,"albedo_texture":mat.albedo_texture.resource_path if mat.albedo_texture!=null else ""}}

static func write(office:Node3D,out:String) -> bool:
	var checkout:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	out=out.simplify_path()
	if not out.is_absolute_path() or out.begins_with(checkout+"/") or FileAccess.file_exists(out) or not office.has_meta("staff_core_preview"):
		return false
	var core:=office.get_node_or_null("EastStaffCore") as Node3D
	if core==null:
		return false
	var core_rows:Array[Dictionary]=[]
	for child in core.get_children():
		if not (str(child.name).begins_with("FlightPair") or str(child.name) in ["CoreStructure","ArchitecturalDetail"]):
			continue
		for node in child.find_children("*","MeshInstance3D",true,false):
			var record:=_box_record(office,node as MeshInstance3D)
			if record.is_empty() or not record["uv2_requested"]:
				return false
			record["receiver_id"]="Core_%04d"%core_rows.size()
			core_rows.append(record)
	if core_rows.size()<100:
		return false
	var floors:Array[Dictionary]=[]
	for level in range(Site.FIRST,Site.LAST+1):
		var walls:Array[Dictionary]=[]
		for id in ["UpperSideJamb%d_0"%level,"UpperSideJamb%d_1"%level,"UpperSideHeader%d"%level]:
			var view:=office.get_node_or_null(id) as MeshInstance3D
			if view==null:
				return false
			var record:=_box_record(office,view)
			if record.is_empty():
				return false
			walls.append(record)
		var survey:=Deck.new()
		survey.level=level
		survey.staff_core_preview=true
		survey.survey_static_datums=true
		office.add_child(survey)
		var data:=survey.static_survey
		survey.free()
		if data.get("desks",0)!=28 or data.get("chair_poses",[]).size()<28 or data.get("groups",{}).is_empty():
			return false
		floors.append({"level":level,"aperture_wall_sources":walls,"prebatch_receiver_sources":data})
	var hashes:Dictionary={}
	for source in SOURCES:
		hashes[source]=FileAccess.get_sha256("res://"+source)
	var file:=FileAccess.open(out,FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(JSON.stringify({"status":"preview-source-survey-only","source_hashes":hashes,"core_receivers":core_rows,"floors":floors,"atlas_approved":false,"excluded":["dynamic actors","moving displays","signage","realtime lights","unsupported adjacent-floor baked bindings"]},"\t"))
	file.close()
	print("STAFF_PREVIEW_RECEIVERS PASS: ",core_rows.size()," core mesh sources, ",floors.size()," changed employee floor source inventories; no atlas")
	return true
