extends Node3D
## Reuse original authored furniture, never stretch the source asset.
const Room = preload("res://scripts/synaxis_breakroom.gd")
const Chair = preload("res://scripts/synaxis_chair_asset.gd")
const Equipment = preload("res://scripts/synaxis_equipment.gd")
const Fixtures = preload("res://scripts/anubis_office_fixtures.gd")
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
		var bounds := table.transform*table.mesh.get_aabb()
		_collision(table.name+"Collision",bounds)
		for x in [-1.10,0.0,1.10]:
			for side in [-1.0,1.0]:
				var chair_at := at+Vector3(x,0,side*1.16)
				chairs.append(Chair.pose(chair_at,-side,1.0))
				var chair_bounds := chairs[-1]*Chair.mesh_resource().get_aabb()
				_collision("MeetingChairCollision",chair_bounds)
		fixtures.add_fixture("power-a",Vector3(.32,.11,.18),at+Vector3(0,bounds.end.y,0))
	Chair.install(self,chairs)
	fixtures.finish()
	# The former breakroom becomes a records/copy room. Reuse the same
	# imported copier with the existing near/far mesh pair.
	var copier := Equipment.place(self,Equipment.COPIER,"RecordsCopier",RECORDS_COPIER)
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
