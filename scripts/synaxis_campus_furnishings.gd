extends Node3D
## Reuse original authored furniture, never stretch the source asset.
const Room = preload("res://scripts/synaxis_breakroom.gd")
const Chair = preload("res://scripts/synaxis_chair_asset.gd")
const Equipment = preload("res://scripts/synaxis_equipment.gd")
const Fixtures = preload("res://scripts/anubis_office_fixtures.gd")
const Finish = preload("res://scripts/synaxis_architecture.gd")
var survey_static_only := false
var static_sources: Array[Dictionary] = []
const TABLE_CENTERS = [Vector3(13.75,0,-2.6),Vector3(23.75,0,-2.6)]
const RECORDS_COPIER = Vector3(-7.05,0,8.8)
static var _table_mesh: Mesh
static var _table_basis: Basis
static var _table_bounds: AABB

static func _prepare_table() -> void:
	if _table_mesh!=null:
		return
	var kit := Room.ROOM.instantiate() as Node3D
	var source := kit.find_child("Table",true,false) as MeshInstance3D
	assert(source!=null and source.mesh!=null)
	var pose := source.transform
	var ancestor := source.get_parent() as Node3D
	while ancestor!=null:
		pose=ancestor.transform*pose
		ancestor=ancestor.get_parent() as Node3D
	var mesh := source.mesh.duplicate() as ArrayMesh
	for slot in mesh.get_surface_count():
		var material := mesh.surface_get_material(slot)
		if material!=null:
			var photo := Room.material_for(material.resource_name)
			if photo!=null:
				mesh.surface_set_material(slot,photo)
	_table_mesh=mesh
	_table_basis=pose.basis
	_table_bounds=Transform3D(pose.basis,Vector3.ZERO)*mesh.get_aabb()
	kit.free()

func _ready() -> void:
	_prepare_table()
	var fixtures := Fixtures.new()
	fixtures.name="MeetingFixtures"
	add_child(fixtures)
	var chairs: Array[Transform3D] = []
	for i in TABLE_CENTERS.size():
		var at: Vector3 = TABLE_CENTERS[i]
		var anchor := _table_bounds.get_center()
		anchor.y=_table_bounds.position.y
		var table := MeshInstance3D.new()
		table.name="MeetingTable%d"%i
		table.mesh=_table_mesh
		table.transform=Transform3D(_table_basis,at-anchor)
		add_child(table)
		_record(table.name,table.mesh,table.transform)
		var bounds := table.transform*table.mesh.get_aabb()
		_collision(table.name+"Collision",bounds)
		for x in [-1.10,0.0,1.10]:
			for side in [-1.0,1.0]:
				var chair_at := at+Vector3(x,0,side*1.16)
				chairs.append(Chair.pose(chair_at,-side,1.0))
				var chair_bounds := chairs[-1]*Chair.mesh_resource().get_aabb()
				_collision("MeetingChairCollision",chair_bounds)
		fixtures.add_fixture("power-a",Vector3(.32,.11,.18),at+Vector3(0,bounds.end.y,0))
		_room_fitout(i,at.x)
	for i in chairs.size():
		_record("MeetingChair%d"%i,Chair.mesh_resource(),chairs[i])
	var fixture_poses: Dictionary=fixtures.get("_poses")
	var fixture_meshes: Dictionary=fixtures.get("_meshes")
	for key in fixture_poses:
		for i in fixture_poses[key].size():
			_record("MeetingFixture_"+str(key).replace("-","_")+str(i),fixture_meshes[key],fixture_poses[key][i])
	if not survey_static_only:
		# Every annex chair already owns a fitted named body above.
		Chair.install(self,chairs,chairs.size())
		fixtures.finish()
	# The former breakroom becomes a records/copy room. Reuse the same
	# imported copier with the existing near/far mesh pair.
	var copier := Equipment.place(self,Equipment.COPIER,"RecordsCopier",RECORDS_COPIER)
	_record("RecordsCopier",copier.mesh,copier.transform)
	if not survey_static_only:
		var far := Equipment.place(self,Equipment.COPIER_FAR,"RecordsCopierFar",RECORDS_COPIER)
		copier.visibility_range_end=18
		far.visibility_range_begin=18
	_collision("RecordsCopierCollision",copier.transform*copier.mesh.get_aabb())

func _collision(label: String,bounds: AABB) -> void:
	var body := StaticBody3D.new()
	body.name=label
	body.position=bounds.get_center()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=bounds.size
	collider.shape=shape
	body.add_child(collider)
	add_child(body,true)

func _record(id:String,mesh:Mesh,pose:Transform3D,override:Material=null) -> void:
	if survey_static_only:
		static_sources.append({"id":id,"mesh":mesh,"pose":pose,"override":override})

func _detail(id:String,at:Vector3,size:Vector3,material:Material) -> void:
	var view:=MeshInstance3D.new()
	view.name=id
	var box:=BoxMesh.new()
	box.size=size
	view.mesh=box
	view.position=at
	view.material_override=material
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	_record(id,box,view.transform,material)

func _room_fitout(index:int,x:float) -> void:
	# Both rooms share a north wall at z=-8.5. Keep the existing north
	# approach to the table clear and all door/central circulation intact.
	var wood:=Finish.surface("Walnut")
	var metal:=Finish.surface("LiftSteel")
	var acoustic:=Finish.surface("Fabric")
	var matte:=StandardMaterial3D.new()
	matte.albedo_color=Color("273139")
	matte.roughness=.48
	var id: String="Conference" if index==0 else "Training"
	# 2.4 m storage credenza: recessed plinth, separate doors and pulls.
	_detail(id+"Plinth",Vector3(x,.065,-8.04),Vector3(2.24,.13,.43),metal)
	_detail(id+"Carcass",Vector3(x,.43,-8.04),Vector3(2.40,.60,.49),wood)
	_detail(id+"Counter",Vector3(x,.76,-8.04),Vector3(2.44,.06,.53),wood)
	for i in 4:
		var px:=x-0.9+float(i)*.60
		_detail(id+"Door%d"%i,Vector3(px,.43,-7.786),Vector3(.584,.56,.025),wood)
		_detail(id+"Pull%d"%i,Vector3(px,.62,-7.758),Vector3(.15,.021,.031),metal)
	_collision(id+"StorageCollision",AABB(Vector3(x-1.22,0,-8.31),Vector3(2.44,.79,.58)))
	# Mounted display housing is static; the changing screen is a separate
	# visible face that never becomes an emissive static bake receiver.
	_detail(id+"DisplayBack",Vector3(x,1.82,-8.36),Vector3(2.42,1.39,.08),metal)
	if not survey_static_only:
		_detail(id+"DisplayFace",Vector3(x,1.82,-8.307),Vector3(2.31,1.28,.018),matte)
	# Sound absorption panels sit on the wall, not as floating decorations.
	for side in [-1.0,1.0]:
		_detail(id+"Acoustic"+str(int(side+1)),Vector3(x+side*1.85,1.88,-8.35),Vector3(.62,1.35,.09),acoustic)
