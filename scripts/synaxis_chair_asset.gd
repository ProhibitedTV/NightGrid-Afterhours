extends RefCounted
## Imported original mesh shared across floors, no per-chair scene processing.
const MODEL=preload("res://assets/models/nightgrid/synaxis_task_chair/task_chair.gltf")
static var _mesh:Mesh

static func mesh_resource() -> Mesh:
	if _mesh==null:
		var root:=MODEL.instantiate()
		var instance:=root as MeshInstance3D
		if instance==null:
			for child in root.find_children("*","MeshInstance3D",true,false):
				instance=child as MeshInstance3D
				break
		if instance!=null:
			_mesh=instance.mesh
		root.free()
	return _mesh

static func pose(at:Vector3,face:float,scale_factor:float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,0.0 if face>0 else PI).scaled_local(Vector3.ONE*scale_factor),at)

static func install(parent:Node3D,transforms:Array[Transform3D], existing_tail_colliders:int=0) -> int:
	if transforms.is_empty():
		return 0
	var mesh:=mesh_resource()
	assert(mesh!=null,"Synaxis original task chair import missing")
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i,transforms[i])
	var node:=MultiMeshInstance3D.new()
	node.name="AuthoredTaskChairs"
	node.multimesh=mm
	# Preserve the previous furniture shadow budget.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

	# One static body per floor; one conservative box per chair. The exact
	# imported mesh bounds determine the footprint, rather than a guessed
	# oversized blocker. Keep physics transforms unscaled.
	# Existing named owners are preserved, including fully pre-collided annex chairs.
	var count:=transforms.size()-existing_tail_colliders
	assert(existing_tail_colliders>=0 and count>=0)
	if count==0:
		return 0
	var body:=StaticBody3D.new()
	body.name="TaskChairCollision"
	var bounds:=mesh.get_aabb()
	var shapes:Dictionary={}
	for i in count:
		var pose:=transforms[i]
		var size:=bounds.size*pose.basis.get_scale()
		if not shapes.has(size):
			var shape:=BoxShape3D.new()
			shape.size=size
			shapes[size]=shape
		var collider:=CollisionShape3D.new()
		collider.name="Chair%03d"%i
		collider.shape=shapes[size]
		collider.transform=Transform3D(pose.basis.orthonormalized(),pose*bounds.get_center())
		body.add_child(collider)
	parent.add_child(body)
	return count
