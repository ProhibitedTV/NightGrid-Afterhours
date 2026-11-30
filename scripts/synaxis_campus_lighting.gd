extends Node3D
## Reuse the authored recessed luminaire; bounded direct light for the
## unbaked playable preview. No new per-frame processing or shadow passes.
const Fixture = preload("res://assets/models/nightgrid/synaxis_architecture/reception_luminaire.glb")
# Centres in real HQ-local metres; stay clear of walls and apertures.
const CENTERS = [
	Vector3(13.75,3.294,-5.5),Vector3(13.75,3.294,.3),
	Vector3(23.75,3.294,-5.5),Vector3(23.75,3.294,.3),
	Vector3(12,3.294,4.75),Vector3(18.3,3.294,4.75),Vector3(24.6,3.294,4.75),
	Vector3(11.2,3.294,9.2),Vector3(11.2,3.294,15.0),Vector3(11.2,3.294,20.5),
	Vector3(15.5,3.294,10.0),Vector3(15.5,3.294,16.5),Vector3(15.5,3.294,21.1),
	Vector3(22.5,3.294,9.5),Vector3(22.5,3.294,14.3),
]
# Narrow circulation spine uses the same asset rotated along its length.
const ROTATED = [10,11,12]
var _lights: Array[SpotLight3D] = []

func _ready() -> void:
	var original := Fixture.instantiate() as Node3D
	var diffuser := original.get_node("Diffuser") as MeshInstance3D
	var lens := diffuser.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	lens.emission_enabled=true
	lens.emission=Color("fff0da")
	lens.emission_energy_multiplier=.85
	for part in original.get_children():
		if not part is MeshInstance3D:
			continue
		var source := part as MeshInstance3D
		var batch := MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=source.mesh
		batch.instance_count=CENTERS.size()
		for i in CENTERS.size():
			var pose := Transform3D(Basis(Vector3.UP,PI*.5 if i in ROTATED else 0.0),CENTERS[i])
			batch.set_instance_transform(i,pose*source.transform)
		var view := MultiMeshInstance3D.new()
		view.name=source.name
		view.multimesh=batch
		view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if source==diffuser:
			view.material_override=lens
		add_child(view)
	original.free()
	for at: Vector3 in CENTERS:
		_add_direct(at)
	# Existing breakroom GLB already has its own fixtures; do not duplicate
	# the visible luminaire. Two small pools support its reused room.
	_add_direct(Vector3(23.3,3.14,19.3))
	_add_direct(Vector3(26.5,3.14,20.4))
	set_occupied(false)

func _add_direct(at: Vector3) -> void:
	var light := SpotLight3D.new()
	light.position=Vector3(at.x,3.14,at.z)
	light.rotation.x=-PI*.5
	light.spot_range=4.4
	light.spot_angle=40.0
	light.spot_attenuation=1.1
	light.light_color=Color("fff0da")
	light.light_energy=.85
	light.light_specular=.30
	light.light_bake_mode=Light3D.BAKE_DISABLED
	light.shadow_enabled=false
	add_child(light)
	_lights.append(light)

func set_occupied(active: bool) -> void:
	for light in _lights:
		light.visible=active
