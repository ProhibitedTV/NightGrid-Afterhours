extends RefCounted
## Motor pool only. All hardware lives in the spring-mounted coachwork space.
const Parts = preload("res://assets/models/nightgrid/motor_pool/finish.glb")
const Plates = preload("res://assets/models/nightgrid/motor_pool/registrations.png")
const Paint = preload("res://shaders/vehicle_paint.gdshader")
const Cars = preload("res://scripts/road_car_catalog.gd")
const Graphics = {
	Cars.KITE: preload("res://assets/models/nightgrid/motor_pool/kite_rs_ink.png"),
	Cars.S6: preload("res://assets/models/nightgrid/motor_pool/kestrel_s6_ink.png"),
	Cars.TOR: preload("res://assets/models/nightgrid/motor_pool/tor_t4_ink.png"),
	Cars.RELAY: preload("res://assets/models/nightgrid/motor_pool/relay_c8_ink.png"),
}
static var _library := {}
static var _paints := {}

static func mount(visual: Node3D, id: String) -> void:
	if _library.is_empty():
		var all := Parts.instantiate()
		var tag := StandardMaterial3D.new()
		tag.albedo_texture = Plates
		tag.metallic = .31
		tag.roughness = .29
		tag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		for child: MeshInstance3D in all.get_children():
			var mesh := child.mesh
			for i in mesh.get_surface_count():
				if mesh.surface_get_material(i).resource_name=="Registration":
					mesh.surface_set_material(i,tag)
			_library[str(child.name)] = mesh
		all.free()
	var body: Node3D = visual.get_node("Coachwork")
	var trim := MeshInstance3D.new()
	trim.name = "FinishPack"
	trim.mesh = _library[id]
	body.add_child(trim)
	if id==Cars.R9:
		for side in ["Left","Right"]:
			var light := body.get_node_or_null("Key"+side+"Beam") as SpotLight3D
			if light:
				light.light_energy = 8.1
				light.rotation.x = -.143
	# Cache separately from the campaign paint, including the Cinder's
	# articulated door skins. Nothing is bound to world coordinates.
	for instance: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		for i in instance.mesh.get_surface_count():
			var source := instance.get_active_material(i) as ShaderMaterial
			if source == null or source.shader != Paint:
				continue
			if not _paints.has(id):
				var material := source.duplicate() as ShaderMaterial
				material.set_shader_parameter("coach_finish",true)
				material.set_shader_parameter("contrast_roof",id==Cars.KITE)
				if Graphics.has(id):
					material.set_shader_parameter("signwriting",Graphics[id])
					material.set_shader_parameter("has_signwriting",true)
				_paints[id] = material
			instance.set_surface_override_material(i,_paints[id])
	preload("res://scripts/driver_station.gd").new().fit(visual,id)
