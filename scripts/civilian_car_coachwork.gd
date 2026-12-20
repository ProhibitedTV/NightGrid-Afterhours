extends RefCounted
## Closed-door derivatives of the seven campaign rigs. No procedural car or
## distant stand-in. Keep identity independent of the reusable actor slot.
const Cars = preload("res://scripts/road_car_catalog.gd")
const Bank = preload("res://assets/models/nightgrid/motor_pool/traffic.res")
const ROSTER = [Cars.KITE, Cars.S6, Cars.LX, Cars.RELAY, Cars.KITE,
	Cars.TOR, Cars.S6, Cars.V2, Cars.LX, Cars.KITE, Cars.S6, Cars.R9]
static var _paints := {}

static func model_for(identifier: String) -> String:
	return ROSTER[posmod(identifier.hash(), ROSTER.size())]

static func fit(body: MeshInstance3D, model: String, color: Color) -> Dictionary:
	var data: Dictionary = Bank.get_meta(model)
	var mesh: ArrayMesh = data.body
	var slot := mesh.surface_find_by_name("paint")
	var key := model + color.to_html(false)
	if not _paints.has(key):
		var enamel := mesh.surface_get_material(slot).duplicate() as ShaderMaterial
		enamel.set_shader_parameter("enamel", color)
		_paints[key] = enamel
	# Surface order varies across imports. Never carry a previous override
	# into the trim, glazing or registration of the next car.
	for i in body.get_surface_override_material_count():
		body.set_surface_override_material(i, null)
	body.mesh = mesh
	body.set_surface_override_material(slot, _paints[key])
	body.set_instance_shader_parameter("panel_origin_y", .992)
	return data
