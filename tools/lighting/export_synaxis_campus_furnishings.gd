extends SceneTree
## Actual imported annex furnishings, no GPU MultiMesh readback.
## Export a detached candidate with real PBR materials and UV2; no atlas.
const Furnishings=preload("res://scripts/synaxis_campus_furnishings.gd")
const GroundFinish=preload("res://scripts/synaxis_office_finish.gd")
const Office=preload("res://scripts/synaxis_office.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason:String) -> void:
	push_error("CAMPUS_FURNISHINGS FAIL: "+reason)
	quit(1)

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]):
		_fail("Supply existing absolute external scratch directory")
		return
	var out:=args[0].simplify_path()
	var checkout:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	if out==checkout or out.begins_with(checkout+"/") or FileAccess.file_exists(out.path_join("campus_furnishings.tscn")) or FileAccess.file_exists(out.path_join("furnishings_inventory.json")):
		_fail("Preserve checkout and existing candidates")
		return
	var authored:=Furnishings.new()
	authored.survey_static_only=true
	root.add_child(authored)
	var sources:Array[Dictionary]=authored.static_sources.duplicate()
	var core:=GroundFinish.new()
	core.survey_workplaces_only=true
	root.add_child(core)
	sources.append_array(core.static_workplace_sources)
	var reception:=Office.new()
	reception.survey_public_reception_only=true
	root.add_child(reception)
	if reception.public_reception_sources.size()<18:
		_fail("Incomplete public security counter and waiting bench inventory")
		return
	sources.append_array(reception.public_reception_sources)
	var result:=Node3D.new()
	result.name="CampusFurnitureFitout"
	var inventory:Dictionary={}
	var source_names:Dictionary={}
	var excluded:Array[String]=[]
	for source:Dictionary in sources:
		var id:String=source["id"]
		if source_names.has(id):
			_fail("Duplicate source "+id)
			return
		source_names[id]=true
		if id.begins_with("Reception_SecurityScreen_"):
			_fail("Changing security display leaked into receivers")
			return
		var mesh:Mesh=source["mesh"]
		var poses:Array=source["poses"] if source.has("poses") else [source["pose"]]
		if mesh==null or poses.is_empty():
			_fail("Invalid source "+id)
			return
		for pose:Transform3D in poses:
			if not pose.is_finite() or pose.basis.determinant()<=0.00000001:
				_fail("Invalid source transform "+id)
				return
		for slot in mesh.get_surface_count():
			var material:Material=source["override"] if source["override"]!=null else mesh.surface_get_material(slot)
			if not material is BaseMaterial3D:
				_fail("Unclassified material "+id)
				return
			if material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
				excluded.append(id+"/"+str(slot))
				continue
			for first in range(0,poses.size(),32):
				var tool:=SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				for index in range(first,mini(first+32,poses.size())):
					tool.append_from(mesh,slot,poses[index])
				tool.set_material(material)
				var baked_mesh:=tool.commit()
				if baked_mesh==null or baked_mesh.lightmap_unwrap(Transform3D.IDENTITY,.05)!=OK:
					_fail("UV2 unwrap "+id+"/"+str(slot))
					return
				var view:=MeshInstance3D.new()
				view.name=id+"_S"+str(slot)+"_C"+str(first)
				view.mesh=baked_mesh
				view.gi_mode=GeometryInstance3D.GI_MODE_STATIC
				result.add_child(view)
				view.owner=result
				inventory[str(view.name)]={"source":id,"surface":slot,"instances":mini(32,poses.size()-first)}
	if not source_names.has("MeetingTable0") or not source_names.has("MeetingTable1") or not source_names.has("MeetingChair11") or not source_names.has("RecordsCopier") or source_names.has("RecordsCopierFar") or not source_names.has("CoreTaskChairs") or not source_names.has("Core_furniture_laminate_box") or inventory.size()<40:
		_fail("Incomplete actual furniture inventory")
		return
	var packed:=PackedScene.new()
	if packed.pack(result)!=OK or ResourceSaver.save(packed,out.path_join("campus_furnishings.tscn"))!=OK:
		_fail("Cannot serialize candidate")
		return
	var report:=FileAccess.open(out.path_join("furnishings_inventory.json"),FileAccess.WRITE)
	if report==null:
		_fail("Cannot write inventory")
		return
	report.store_string(JSON.stringify({"status":"unbaked-candidate","receivers":inventory,"source_count":sources.size(),"excluded_transparent_surfaces":excluded,"excluded":["dynamic display faces","far copier LOD","core dynamic desktop and status faces","attached architecture, signage, active badge readers and security screen face"],"reception_count":reception.public_reception_sources.size(),"reception_source_sha256":FileAccess.get_sha256("res://scripts/synaxis_office.gd"),"core_source_sha256":FileAccess.get_sha256("res://scripts/synaxis_office_finish.gd"),"source_sha256":FileAccess.get_sha256("res://scripts/synaxis_campus_furnishings.gd")}, "\t"))
	report.close()
	print("CAMPUS_FURNISHINGS PASS: ",inventory.size()," actual opaque receivers")
	authored.free()
	core.free()
	reception.free()
	result.free()
	quit(0)
