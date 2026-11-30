extends SceneTree
## Offline conversion of real workfloor placement data into static chunks.
## Keep the runtime MultiMesh paths untouched. The resulting scene is an
## isolated candidate, never an atlas that can be bound to the old batches.
const Deck=preload("res://scripts/synaxis_workfloor.gd")
const Basement=preload("res://scripts/synaxis_basement.gd")
const Executive=preload("res://scripts/synaxis_executive_floor.gd")
const Equipment=preload("res://scripts/synaxis_equipment.gd")
const Robotics=preload("res://scripts/synaxis_robotics_lab.gd")
const Finish=preload("res://scripts/synaxis_architecture.gd")
const Chairs=preload("res://scripts/synaxis_chair_asset.gd")
const TEXEL=.05
const CHUNK=64
var _scene: Node3D
var _inventory: Dictionary={}
var _failed:=false

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("WORKFLOOR_STAGE FAIL: "+reason)
	_failed=true
	quit(1)

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_valid_int() or int(args[0]) not in [-1,1,2,3,4,13] or not args[1].is_absolute_path():
		_fail("Require authored internal floor -1, 1–4 or 13 and existing external scratch directory")
		return
	var out:=args[1].simplify_path()
	var checkout:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	if out==checkout or out.begins_with(checkout+"/") or not DirAccess.dir_exists_absolute(out) or FileAccess.file_exists(out.path_join("workfloor.tscn")) or FileAccess.file_exists(out.path_join("receiver_inventory.json")):
		_fail("Do not overwrite source or staged output")
		return
	var level:=int(args[0])
	print("WORKFLOOR_STAGE BEGIN: ",level)
	create_timer(840.0,true,false,true).timeout.connect(func()->void: _fail("Exporter watchdog expired"))
	var deck: Deck=Basement.new() if level==-1 else (Executive.new() if level==13 else Deck.new())
	deck.level=level
	deck.survey_static_datums=true
	root.add_child(deck)
	var survey:=deck.static_survey
	print("WORKFLOOR_STAGE SURVEY: ",level)
	if survey.is_empty() or (level in [1,2,3,4] and (survey.get("desks",0)!=28 or survey.get("chair_poses",[]).size()<28)) or (level==-1 and survey.get("rack_poses",[]).size()!=20) or (level==13 and survey.get("chair_poses",[]).size()<8):
		_fail("Actual workfloor survey incomplete")
		return
	_scene=Node3D.new()
	_scene.name="WorkfloorBake"
	var primitives: Dictionary={}
	var box:=BoxMesh.new()
	box.size=Vector3.ONE
	primitives["box"]=box
	var cyl:=CylinderMesh.new()
	cyl.top_radius=.5
	cyl.bottom_radius=.5
	cyl.height=1.0
	cyl.radial_segments=10
	primitives["cyl"]=cyl
	var leaf:=SphereMesh.new()
	leaf.radius=.5
	leaf.height=1.0
	leaf.radial_segments=8
	leaf.rings=4
	primitives["leaf"]=leaf
	for key: String in survey["groups"]:
		var shape:=key.get_slice("|",1)
		if not primitives.has(shape):
			_fail("Unclassified primitive "+key)
			return
		var material:=deck._material(key.get_slice("|",0))
		# Candidate emission is higher than the visible runtime lens, as in
		# the existing ground-floor bake. Never alter the runtime resource.
		if key.begins_with("light|") or key.begins_with("gold_light|"):
			material=material.duplicate() as StandardMaterial3D
			material.emission_energy_multiplier=6.0
		if not _chunks(key.replace("|","_"),primitives[shape],survey["groups"][key],material,CHUNK):
			return
	if not _chunks("Chair",Chairs.mesh_resource(),survey["chair_poses"],null,4):
		return
	if level==-1 and not _chunks("ServerRacks",Equipment.mesh_for(Equipment.RACK),survey["rack_poses"],null,2):
		return
	var fitted:=deck.get_node_or_null("AnubisOfficeFixtures")
	var fixtures: Dictionary=fitted.get("_meshes") if fitted!=null else {}
	for id: String in survey["fitted_fixture_poses"]:
		if not _chunks("Fixture_"+id.replace("-","_"),fixtures[id],survey["fitted_fixture_poses"][id],null,8):
			return
	print("WORKFLOOR_STAGE FURNITURE: ",level," / ",_inventory.size())
	var lab_inventory: Array=[]
	if level==1:
		var lab:=Robotics.new()
		lab.name="RoboticsLabSurvey"
		lab.survey_static_only=true
		deck.add_child(lab)
		var static_root: Node3D=lab.static_bake_root()
		if static_root==null or static_root.get_child_count()<30 or lab.has_node("CARETAKER_03") or lab.has_node("HARMONY_08"):
			_fail("Missing isolated opaque lab architecture or unexpected dynamic unit")
			return
		# All lab parts are actual runtime meshes. Do not traverse siblings,
		# transparent glazing, telemetry, engineer or animated units.
		print("WORKFLOOR_STAGE LAB: ",static_root.get_child_count()," sources")
		for child in static_root.get_children():
			var view:=child as MeshInstance3D
			if view==null or view.mesh==null or not view.material_override is BaseMaterial3D or view.material_override.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
				_fail("Unexpected lab receiver")
				return
			var id: String="Lab_%03d"%lab_inventory.size()
			print("WORKFLOOR_STAGE LAB SOURCE: ",id," / ",view.name)
			var at: Transform3D=deck.global_transform.affine_inverse()*view.global_transform
			if not _chunks(id,view.mesh,[Deck._survey_pose(at)],view.material_override,1):
				return
			lab_inventory.append({"source_name":str(view.name),"receiver_prefix":id,"transform":Deck._survey_pose(at)})
		lab.free()
	# Exact retained tower shell bounds, in floor-local metres. The floor
	# under the carpet uses a non-emitting stone substrate. No facade,
	# dynamic doors, separate lift, glazing or neighbouring floors.
	var wall:=Finish.surface("Concrete" if level==-1 else "Drywall")
	var floor_mat:=Finish.surface("Concrete" if level==-1 else "Stone")
	var shell_rows: Array=[
		["Slab",Vector3(0,-.15,0),Vector3(17,.3,20),floor_mat],
		["CeilingSlab",Vector3(0,3.5,0),Vector3(17,.3,20),wall],
		["West",Vector3(-8.5,1.675,0),Vector3(.25,3.35,20),wall],
		["North",Vector3(0,1.675,-10),Vector3(17,3.35,.25),wall],
		["South",Vector3(0,1.675,10),Vector3(17,3.35,.25),wall]]
	if level==13:
		# Crown glazing and terrace door are not solid wall receivers.
		shell_rows.append(["EastUtility",Vector3(8.5,1.675,4.65),Vector3(.25,3.35,10.7),wall])
		shell_rows.append(["EastHeader",Vector3(8.5,3.07,-4),Vector3(.25,.56,2),wall])
		for z in [-9.95,-7.5,-5.05,-2.95,-.75]:
			shell_rows.append(["CrownMullion"+str(z).replace("-","N").replace(".","_"),Vector3(8.5,1.675,z),Vector3(.19,3.35,.08),Finish.surface("LiftSteel")])
		for i in 2:
			var bounds: Vector2=[Vector2(-10,-5),Vector2(-3,-.7)][i]
			for y in [.07,3.29]:
				shell_rows.append(["CrownFrame%d_%d"%[i,roundi(y*100)],Vector3(8.5,y,(bounds.x+bounds.y)*.5),Vector3(.18,.10,bounds.y-bounds.x),Finish.surface("LiftSteel")])
		shell_rows.append(["CrownThreshold",Vector3(8.5,.018,-4),Vector3(.30,.036,2.0),Finish.surface("LiftSteel")])
	else:
		shell_rows.append(["East",Vector3(8.5,1.675,0),Vector3(.25,3.35,20),wall])
	for row in shell_rows:
		var pose:=Transform3D(Basis.from_scale(row[2]),row[1])
		if not _chunks(row[0],box,[Deck._survey_pose(pose)],row[3],1):
			return
	var gi:=LightmapGI.new()
	gi.name="Indirect"
	gi.directional=true
	gi.interior=true
	gi.environment_mode=LightmapGI.ENVIRONMENT_MODE_DISABLED
	_scene.add_child(gi)
	gi.owner=_scene
	var probes: Dictionary={
		"NorthAisle":Vector3(0,1.48,-8.0),
		"CentralAisle":Vector3(0,1.48,-1.7),
		"LiftApproach":Vector3(0,1.48,3.7),
		"EastCollaborationApproach":Vector3(6.95,1.48,4.65)}
	if level==-1:
		probes={"ColdAisleNorth":Vector3(0,1.48,-6.5),"ColdAisleSouth":Vector3(0,1.48,-2.4),"FolderApproach":Vector3(-5,1.48,4.3),"WorkbenchApproach":Vector3(5,1.48,4.3)}
	elif level==13:
		probes={"BoardroomApproach":Vector3(0,1.48,-2.0),"FounderApproach":Vector3(5.2,1.48,-3.9),"PeopleApproach":Vector3(-5.6,1.48,3.7),"LiftApproach":Vector3(0,1.48,3.7)}
	for id: String in probes:
		var probe:=LightmapProbe.new()
		probe.name=id
		probe.position=probes[id]
		gi.add_child(probe)
		probe.owner=_scene
	var packed:=PackedScene.new()
	if packed.pack(_scene)!=OK or ResourceSaver.save(packed,out.path_join("workfloor.tscn"))!=OK:
		_fail("Cannot serialize real receiver candidate")
		return
	var report:={
		"status":"unbaked-candidate","level":deck.level,"department":survey["department"],
		"receivers":_inventory,"probes":{},"survey":survey,"texel_m":TEXEL,"lab_inventory":lab_inventory,
		"scope":"opaque authored floor primitive batches, chairs, fitted fixtures or server racks and isolated retained shell",
		"excluded":["transparent meeting glazing and manifestation","changing display faces","actors and animated robotics","interactive appliances and their moving props","separate lift and attached architectural decorations"],
		"source_hashes":{"workfloor":FileAccess.get_sha256("res://scripts/synaxis_workfloor.gd"),
		"ceiling":FileAccess.get_sha256("res://scripts/synaxis_workfloor_ceiling.gd"),
		"glazing":FileAccess.get_sha256("res://scripts/synaxis_meeting_glazing.gd"),
		"basement":FileAccess.get_sha256("res://scripts/synaxis_basement.gd"),"executive":FileAccess.get_sha256("res://scripts/synaxis_executive_floor.gd"),"robotics_lab":FileAccess.get_sha256("res://scripts/synaxis_robotics_lab.gd"),"office_structure":FileAccess.get_sha256("res://scripts/synaxis_office.gd"),"staff_stair":FileAccess.get_sha256("res://scripts/synaxis_staff_stair.gd"),"connected_staff_core":FileAccess.get_sha256("res://scripts/synaxis_connected_staff_core.gd"),"exporter":FileAccess.get_sha256(get_script().resource_path)}}
	for id: String in probes:
		var at: Vector3=probes[id]
		report["probes"][id]=[at.x,at.y,at.z]
	var file:=FileAccess.open(out.path_join("receiver_inventory.json"),FileAccess.WRITE)
	if file==null:
		_fail("Cannot write inventory")
		return
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("WORKFLOOR_STAGE PASS: floor ",deck.level," / ",_inventory.size()," opaque receivers")
	deck.free()
	_scene.free()
	quit(0)

func _chunks(id: String, source: Mesh, raw: Array, override: Material, chunk: int) -> bool:
	if source==null or raw.is_empty():
		_fail("Missing mesh or transforms: "+id)
		return false
	for surface in source.get_surface_count():
		var material:=override if override!=null else source.surface_get_material(surface)
		if not material is BaseMaterial3D or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
			_fail("Unclassified nonopaque material: "+id+"/"+str(surface))
			return false
		for first in range(0,raw.size(),chunk):
			var tool:=SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(first,mini(first+chunk,raw.size())):
				var a: Array=raw[i]
				if a.size()!=12:
					_fail("Invalid authored transform")
					return false
				var pose:=Transform3D(Vector3(a[0],a[1],a[2]),Vector3(a[3],a[4],a[5]),Vector3(a[6],a[7],a[8]),Vector3(a[9],a[10],a[11]))
				if not pose.is_finite() or pose.basis.determinant()<=0.0000000001:
					_fail("Invalid or mirrored authored transform: "+id)
					return false
				tool.append_from(source,surface,pose)
			tool.set_material(material)
			var mesh:=tool.commit()
			if mesh==null or mesh.lightmap_unwrap(Transform3D.IDENTITY,TEXEL)!=OK:
				_fail("Native UV2 unwrap failed: "+id+"/"+str(first))
				return false
			var view:=MeshInstance3D.new()
			view.name="%s_S%d_C%d"%[id,surface,first]
			view.mesh=mesh
			view.gi_mode=GeometryInstance3D.GI_MODE_STATIC
			_scene.add_child(view)
			view.owner=_scene
			_inventory[str(view.name)]={"source_instances":mini(chunk,raw.size()-first),"source_surface":surface,"surfaces":mesh.get_surface_count()}
	return true
