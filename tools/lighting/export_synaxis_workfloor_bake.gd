extends SceneTree
## Offline conversion of real workfloor placement data into static chunks.
## Keep the runtime MultiMesh paths untouched. The resulting scene is an
## isolated candidate, never an atlas that can be bound to the old batches.
const Deck=preload("res://scripts/synaxis_workfloor.gd")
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
	if args.size()!=2 or not args[0].is_valid_int() or int(args[0]) not in [1,2,3,4] or not args[1].is_absolute_path():
		_fail("Require authored internal floor 1–4 and existing external scratch directory")
		return
	var out:=args[1].simplify_path()
	var checkout:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	if out==checkout or out.begins_with(checkout+"/") or not DirAccess.dir_exists_absolute(out) or FileAccess.file_exists(out.path_join("workfloor.tscn")) or FileAccess.file_exists(out.path_join("receiver_inventory.json")):
		_fail("Do not overwrite source or staged output")
		return
	var deck:=Deck.new()
	deck.level=int(args[0])
	deck.survey_static_datums=true
	root.add_child(deck)
	var survey:=deck.static_survey
	if survey.get("desks",0)!=28 or survey.get("chair_poses",[]).size()<28:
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
		if key.begins_with("light|"):
			material=material.duplicate() as StandardMaterial3D
			material.emission_energy_multiplier=6.0
		if not _chunks(key.replace("|","_"),primitives[shape],survey["groups"][key],material,CHUNK):
			return
	if not _chunks("Chair",Chairs.mesh_resource(),survey["chair_poses"],null,4):
		return
	var fixtures: Dictionary=deck.get_node("AnubisOfficeFixtures").get("_meshes")
	for id: String in survey["fitted_fixture_poses"]:
		if not _chunks("Fixture_"+id.replace("-","_"),fixtures[id],survey["fitted_fixture_poses"][id],null,8):
			return
	# Exact retained tower shell bounds, in floor-local metres. The floor
	# under the carpet uses a non-emitting stone substrate. No facade,
	# dynamic doors, separate lift, glazing or neighbouring floors.
	var wall:=Finish.surface("Drywall")
	var floor_mat:=Finish.surface("Stone")
	for row in [
		["Slab",Vector3(0,-.15,0),Vector3(17,.3,20),floor_mat],
		["CeilingSlab",Vector3(0,3.5,0),Vector3(17,.3,20),wall],
		["West",Vector3(-8.5,1.675,0),Vector3(.25,3.35,20),wall],
		["East",Vector3(8.5,1.675,0),Vector3(.25,3.35,20),wall],
		["North",Vector3(0,1.675,-10),Vector3(17,3.35,.25),wall],
		["South",Vector3(0,1.675,10),Vector3(17,3.35,.25),wall]]:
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
		"receivers":_inventory,"probes":{},"survey":survey,"texel_m":TEXEL,
		"scope":"opaque workfloor primitive batches, chairs, fitted fixtures and isolated retained shell",
		"excluded":["transparent meeting glazing and manifestation","changing display faces","actors and robotics","interactive appliances and their moving props","separate lift and attached architectural decorations"],
		"source_hashes":{"workfloor":FileAccess.get_sha256("res://scripts/synaxis_workfloor.gd"),
		"ceiling":FileAccess.get_sha256("res://scripts/synaxis_workfloor_ceiling.gd"),
		"glazing":FileAccess.get_sha256("res://scripts/synaxis_meeting_glazing.gd"),
		"exporter":FileAccess.get_sha256(get_script().resource_path)}}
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
