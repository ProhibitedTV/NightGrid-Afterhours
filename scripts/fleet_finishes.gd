extends RefCounted
## Shared by the city fleet and Assembly. All hardware lives in the spring-mounted coachwork space.
const Parts = preload("res://assets/models/nightgrid/motor_pool/finish.glb")
const Rear = preload("res://assets/models/nightgrid/motor_pool/rear_hardware.glb")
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
static var _rear := {}
static var _stop_on: StandardMaterial3D
static var _stop_off: StandardMaterial3D

const Rubber = preload("res://shaders/fleet_rubber.gdshader")
const Relief = preload("res://assets/models/nightgrid/motor_pool/rubber.png")
static var _rubber := {}

static func _fit_wheels(visual: Node3D, id: String) -> void:
	var work := id in [Cars.S6,Cars.TOR,Cars.RELAY]
	var size := Vector2(.359,.147)
	if id==Cars.V2:
		size = Vector2(.365,.102)
	elif id in [Cars.LX,Cars.R9]:
		size = Vector2(.359,.143)
	var key := Vector3(size.x,size.y,float(work))
	if not _rubber.has(key):
		var material := ShaderMaterial.new()
		material.shader = Rubber
		material.set_shader_parameter("relief",Relief)
		material.set_shader_parameter("pattern",float(work))
		material.set_shader_parameter("dimensions",size)
		_rubber[key] = material
	# The Vesper master exports in chassis coordinates. The other wheel
	# libraries pivot at zero. Keep the texture on the spinning local mesh.
	for piece: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		if piece.mesh==null:
			continue
		for slot in piece.mesh.get_surface_count():
			var source := piece.mesh.surface_get_material(slot)
			if source and source.resource_name in ["Tire","TireRubber"]:
				piece.set_surface_override_material(slot,_rubber[key])
				if id==Cars.V2:
					piece.set_instance_shader_parameter("rubber_center",piece.mesh.get_aabb().get_center())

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
		var hardware := Rear.instantiate()
		for piece: MeshInstance3D in hardware.get_children():
			_rear[str(piece.name)] = piece.mesh
		hardware.free()
		_stop_off = StandardMaterial3D.new()
		_stop_off.albedo_color = Color("6b0e15")
		_stop_off.roughness = .18
		_stop_off.clearcoat_enabled = true
		_stop_on = _stop_off.duplicate()
		_stop_on.emission_enabled = true
		_stop_on.emission = Color("ff1e0f")
		_stop_on.emission_energy_multiplier = 4.6
	var body: Node3D = visual.get_node("Coachwork")
	var trim := MeshInstance3D.new()
	trim.name = "FinishPack"
	trim.mesh = _library[id]
	body.add_child(trim)
	var panel := MeshInstance3D.new()
	panel.name = "RearHardware"
	panel.mesh = _rear[id]
	body.add_child(panel)
	var optic := -1
	for i in panel.mesh.get_surface_count():
		if panel.mesh.surface_get_material(i).resource_name=="StopRail":
			optic = i
			panel.set_surface_override_material(i,_stop_off)
			break
	assert(optic>=0,"Missing brake rail on "+id)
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
	var station := preload("res://scripts/driver_station.gd").new()
	station.fit(visual,id)
	station.fit_stop(panel,optic,_stop_on,_stop_off)
	_fit_wheels(visual,id)
