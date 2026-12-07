extends RefCounted
## Actual preview geometry, separate from all nine approved-scope HQ jobs.
## No editor bake plugin, no native atlas, no runtime install.
const Site=preload("res://scripts/synaxis_staff_core_site.gd")
const Deck=preload("res://scripts/synaxis_workfloor.gd")
const Survey=preload("res://tools/lighting/survey_synaxis_staff_preview_receivers.gd")

static func write(office:Node3D,out:String,survey_path:String) -> bool:
	var checkout:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	out=out.simplify_path()
	if not out.is_absolute_path() or out==checkout or out.begins_with(checkout+"/") or DirAccess.dir_exists_absolute(out):
		return false
	if not office.has_meta("staff_core_preview") or not FileAccess.file_exists(survey_path):
		return false
	var core:=office.get_node_or_null("EastStaffCore") as Node3D
	if core==null or DirAccess.make_dir_recursive_absolute(out)!=OK:
		return false
	var scene:=Node3D.new()
	scene.name="StaffCoreCandidate"
	var sources:Array[MeshInstance3D]=[]
	for child in core.get_children():
		if not (str(child.name).begins_with("FlightPair") or str(child.name) in ["CoreStructure","ArchitecturalDetail"]):
			continue
		for node in child.find_children("*","MeshInstance3D",true,false):
			# Parked door leaves and their attached hardware are movable in
			# the eventual design. Do not bake them into the fixed hierarchy.
			if str(node.name).begins_with("ParkedDoorLeaf") or str(node.name).begins_with("DoorPushPlate"):
				continue
			sources.append(node as MeshInstance3D)
	for level in range(Site.FIRST,Site.LAST+1):
		for id in ["UpperSideJamb%d_0"%level,"UpperSideJamb%d_1"%level,"UpperSideHeader%d"%level]:
			var view:=office.get_node_or_null(id) as MeshInstance3D
			if view==null:
				scene.free()
				return false
			sources.append(view)
	var inventory:Dictionary={}
	for source in sources:
		var mesh:=source.mesh as BoxMesh
		var mat:=source.get_active_material(0) as BaseMaterial3D
		var pose:=office.global_transform.affine_inverse()*source.global_transform
		if mesh==null or mat==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or not pose.is_finite() or pose.basis.determinant()<=0:
			scene.free()
			return false
		var view:=MeshInstance3D.new()
		view.name="Receiver%04d"%inventory.size()
		var box:=mesh.duplicate() as BoxMesh
		box.add_uv2=true
		view.mesh=box
		view.material_override=mat
		view.transform=pose
		view.gi_mode=GeometryInstance3D.GI_MODE_STATIC
		scene.add_child(view)
		view.owner=scene
		inventory[str(view.name)]={"source":str(office.get_path_to(source)),"transform":Deck._survey_pose(pose),"dimensions_m":[box.size.x,box.size.y,box.size.z]}
	if inventory.size()<100:
		scene.free()
		return false
	var gi:=LightmapGI.new()
	gi.name="Indirect"
	gi.directional=true
	gi.interior=true
	gi.environment_mode=LightmapGI.ENVIRONMENT_MODE_DISABLED
	scene.add_child(gi)
	gi.owner=scene
	var probes:Dictionary={}
	for level in range(Site.FIRST,Site.LAST+1):
		var at:=office.to_local(core.to_global(Vector3(1.95,(level-Site.FIRST)*Site.PITCH+1.45,.70)))
		probes["Landing%d"%level]=[at.x,at.y,at.z]
		if level<Site.LAST:
			at=office.to_local(core.to_global(Vector3(1.95,(level-Site.FIRST+.5)*Site.PITCH+1.45,5.05)))
			probes["Turn%d"%level]=[at.x,at.y,at.z]
	for id:String in probes:
		var p:=LightmapProbe.new()
		p.name=id
		var row:Array=probes[id]
		p.position=Vector3(row[0],row[1],row[2])
		gi.add_child(p)
		p.owner=scene
	var packed:=PackedScene.new()
	if packed.pack(scene)!=OK or ResourceSaver.save(packed,out.path_join("staff_core.tscn"))!=OK:
		scene.free()
		return false
	scene.free()
	var hashes:Dictionary={}
	for path in Survey.SOURCES:
		hashes[path]=FileAccess.get_sha256("res://"+path)
	var file:=FileAccess.open(out.path_join("staff_core_inventory.json"),FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(JSON.stringify({"status":"unbaked-stair-core-review-only","source_survey_sha256":FileAccess.get_sha256(survey_path),"source_hashes":hashes,"receivers":inventory,"probes":probes,"excluded":["moving door leaves and hardware","signage","dynamic lights and actors","adjacent department geometry beyond aperture walls"],"native_bake_approved":false},"\t"))
	file.close()
	print("STAFF_CORE_CANDIDATE STAGED: ",inventory.size()," fixed receivers, ",probes.size()," probes; no atlas")
	return true
