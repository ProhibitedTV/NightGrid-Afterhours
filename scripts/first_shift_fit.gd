extends RefCounted
## Authored, metre-scale assemblies. Only the lamp lenses belong to individual
## business clocks. Immutable surface materials are shared across the street.
const MOON = preload("res://assets/models/nightgrid/first_shift/moon.glb")
const COFFEE = preload("res://assets/models/nightgrid/first_shift/coffee.glb")
const FREIGHT = preload("res://assets/models/nightgrid/first_shift/freight.glb")
const BAR = preload("res://assets/models/nightgrid/first_shift/bar.glb")
const PRINT = preload("res://assets/models/nightgrid/first_shift/counter_print.png")
const STEAM = preload("res://shaders/kitchen_steam.gdshader")
const SCANS = {
	"Joinery": [
		preload("res://assets/pbr/synaxis_breakroom/black_walnut_veneer_02_diff_1k.jpg"),
		preload("res://assets/pbr/synaxis_breakroom/black_walnut_veneer_02_nor_gl_1k.jpg"),
		preload("res://assets/pbr/synaxis_breakroom/black_walnut_veneer_02_arm_1k.jpg")],
	"Tile": [
		preload("res://assets/pbr/synaxis_breakroom/long_white_tiles_diff_1k.jpg"),
		preload("res://assets/pbr/synaxis_breakroom/long_white_tiles_nor_gl_1k.jpg"),
		preload("res://assets/pbr/synaxis_breakroom/long_white_tiles_arm_1k.jpg")]
}
static var _finishes := {}

static func _finish(slot: String) -> StandardMaterial3D:
	if _finishes.has(slot):
		return _finishes[slot]
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .54
	if SCANS.has(slot):
		var maps: Array = SCANS[slot]
		mat.albedo_texture = maps[0]
		mat.normal_enabled = true
		mat.normal_texture = maps[1]
		mat.normal_scale = .65
		mat.ao_enabled = true
		mat.ao_texture = maps[2]
		mat.roughness = 1.
		mat.roughness_texture = maps[2]
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	elif slot == "Metal":
		mat.metallic = .68
		mat.normal_enabled = true
		mat.normal_texture = preload("res://assets/pbr/polyhaven/blue_metal_plate_nor_gl_2k.png")
		mat.normal_scale = .18
		mat.roughness = .81
		mat.roughness_texture = preload("res://assets/pbr/polyhaven/blue_metal_plate_rough_2k.png")
	elif slot == "Print":
		mat.albedo_texture = PRINT
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = .75
	_finishes[slot] = mat
	return mat

static func install(parent: Node3D, scene: PackedScene, lamp: StandardMaterial3D = null) -> Node3D:
	var fit := scene.instantiate() as Node3D
	fit.name = "CounterFit"
	for view: MeshInstance3D in fit.find_children("*","MeshInstance3D",true,false):
		var slot := str(view.name)
		if slot == "Light":
			lamp.vertex_color_use_as_albedo = true
			lamp.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			view.material_override = lamp
		else:
			view.material_override = _finish(slot)
		if slot in ["Light","Print"]:
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.visibility_range_end = 110.
		view.visibility_range_end_margin = 6.
	if scene == MOON:
		var vapor := MeshInstance3D.new()
		vapor.name = "Steam"
		var plane := QuadMesh.new()
		plane.size = Vector2(1.85, .86)
		var mat := ShaderMaterial.new()
		mat.shader = STEAM
		vapor.material_override = mat
		vapor.mesh = plane
		vapor.position = Vector3(-2.135,2.033,-.58)
		vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vapor.visibility_range_end = 19.
		fit.add_child(vapor)
	parent.add_child(fit)
	return fit
