extends RefCounted
## The city owns this library. Imported surfaces and floor batches are shared
## by the finite WorldPlan profiles. Only the streamed lot owns draw instances.
const Library = preload("res://assets/models/nightgrid/shop_row/row.glb")
const Glazing = preload("res://shaders/row_glass.gdshader")
const SCANS = "res://assets/models/nightgrid/crane_gear/textures/"
const CURB = "res://assets/models/nightgrid/central_exchange_curb/textures/"
const ROOM = "res://assets/pbr/synaxis_breakroom/"
# Front, repeating upper course and roof plant. A second option within a block
# follows the structural material or roof height of the actual building.
const SECTIONS = {
	"BRICKWATER": ["Steel", "Loft", "Stair"],
	"GLASSLINE": ["Gallery", "Curtain", "Plant"],
	"VESPER MARKET": ["Textile", "Mercantile", "Stair"],
	"NORTH QUAY": ["Gallery", "Marine", "Plant"],
	"WEST DOCKS": ["Steel", "Freight", "Monitor"],
	"AFTERHOURS": ["Textile", "Hotel", "Stair"],
	"HORIZON GARDENS": ["Textile", "Garden", "Plant"],
	"SOUTHWORKS": ["Steel", "Civic", "Stair"],
}
var _models := {}
var _finishes := {}
var _stacks := {}
var _window := ShaderMaterial.new()
var _lens := StandardMaterial3D.new()

func _init() -> void:
	_window.shader = Glazing
	_lens.albedo_color = Color("e1ded1")
	_lens.emission_enabled = true
	_lens.emission = Color("ffe3bc")
	set_night(0.)

func set_night(level: float) -> void:
	_lens.emission_energy_multiplier = level * 1.85
	_window.set_shader_parameter("night", level)

func _finish(slot: String) -> Material:
	if slot == "Spandrel":
		return _window
	if slot == "Lens":
		return _lens
	if _finishes.has(slot):
		return _finishes[slot]
	var mat := StandardMaterial3D.new()
	if slot == "Walnut" or slot == "Terrazzo":
		var prefix := ROOM+("black_walnut_veneer_02_" if slot == "Walnut" else "terrazzo_tiles_")
		mat.albedo_texture = load(prefix+"diff_1k.jpg")
		mat.normal_texture = load(prefix+"nor_gl_1k.jpg")
		mat.roughness_texture = load(prefix+"arm_1k.jpg")
		mat.normal_scale = .43
		if slot == "Terrazzo":
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE*.67
	elif slot == "Porcelain":
		mat.albedo_color = Color("ebe3cf")
		mat.roughness = .25
	elif slot == "Vermilion":
		mat.albedo_color = Color("b33b2a")
		mat.metallic = .29
		mat.roughness = .33
	elif slot == "Display":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(.34,.49,.56,.19)
		mat.roughness = .089
		mat.clearcoat_enabled = true
		mat.clearcoat = .55
		mat.clearcoat_roughness = .12
	else:
		var root := SCANS+"steel"
		match slot:
			"Cast":
				root = CURB+"concrete"
				mat.albedo_color = Color("d2cabb")
			"Membrane":
				root = SCANS+"roof"
				mat.albedo_color = Color("a19e97")
			"Shade":
				mat.albedo_color = Color("d89964")
				mat.roughness = .81
			"Sash", "Lintel":
				mat.albedo_color = Color("404b50") if slot == "Sash" else Color("959691")
				mat.metallic = .46
				mat.roughness = .78
			_:
				push_error("Unknown shop row finish "+slot)
		mat.albedo_texture = load(root+"_base_1k.jpg")
		mat.normal_texture = load(root+"_normal_1k.jpg")
		mat.roughness_texture = load(root+"_arm_1k.png")
		mat.normal_scale = .68 if slot == "Cast" else .39
	if mat.roughness_texture != null:
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.ao_texture = mat.roughness_texture
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.ao_enabled = true
		mat.normal_enabled = true
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.resource_name = slot
	_finishes[slot] = mat
	return mat

func _model(label: String) -> Mesh:
	if _models.is_empty():
		var scene := Library.instantiate()
		for item in scene.get_children():
			if item is MeshInstance3D:
				var source: Mesh = item.mesh
				var model := source.duplicate() as Mesh
				for i in model.get_surface_count():
					model.surface_set_material(i, _finish(source.surface_get_material(i).resource_name))
				_models[str(item.name)] = model
		scene.free()
	return _models[label]

func _place(lot: Node3D, label: String, at: Vector3, size := Vector3.ONE) -> void:
	var view := MeshInstance3D.new()
	view.mesh = _model(label)
	view.name = label
	view.position = at
	view.scale = size
	lot.add_child(view, true)

func threshold(lot: Node3D, district: String, kind: String, upper_height: float) -> void:
	var shop: String = SECTIONS[district][0]
	if district == "VESPER MARKET" and kind != "BRICK":
		shop = "Gallery"
	if district == "BRICKWATER" and kind == "METAL":
		shop = "Textile"
	_place(lot, shop, Vector3.ZERO)
	_place(lot, "Clerestory", Vector3.UP * upper_height)

func fit_rescue(lot: Node3D) -> void:
	_place(lot, "Rescue", Vector3.ZERO)

func fit_cafe(lot: Node3D) -> void:
	_place(lot, "Espresso", Vector3.ZERO)
	(lot.get_node("Floor") as MeshInstance3D).material_override = _finish("Terrazzo")

func complete(lot: Node3D, district: String, size: Vector3, start: float, kind: String) -> void:
	var profile: Array = SECTIONS[district]
	var course: String = profile[1]
	var top: String = profile[2]
	if district == "BRICKWATER" and kind == "METAL":
		top = "Monitor"
	elif district == "SOUTHWORKS" and kind == "METAL":
		top = "Plant"
	elif district == "GLASSLINE" and kind == "METAL":
		course = "Civic"
	elif district == "NORTH QUAY" and kind == "BRICK":
		course = "Loft"
	elif district == "AFTERHOURS" and kind == "BRICK":
		course = "Mercantile"
	var key := course + str(size)
	if not _stacks.has(key):
		var levels := MultiMesh.new()
		levels.transform_format = MultiMesh.TRANSFORM_3D
		levels.mesh = _model(course)
		var rise := size.y-start
		var pitch := 3.86 if course in ["Curtain","Freight"] else 3.34
		var count := maxi(1,roundi(rise/pitch))
		var step := minf(rise/count,4.1)
		var scale := Vector3(size.x/16.,step/3.4,size.z/24.)
		levels.instance_count = count
		for floor_index in count:
			var base := Vector3(0.,start+floor_index*step,size.z*.5)
			levels.set_instance_transform(floor_index,Transform3D(Basis.from_scale(scale),base))
		_stacks[key] = levels
	var windows := MultiMeshInstance3D.new()
	windows.name = course
	windows.multimesh = _stacks[key]
	lot.add_child(windows)
	_place(lot, top, Vector3(0,size.y,size.z*.5), Vector3(size.x/16.,1.,size.z/24.))
	# Two continuous roof leaders outside the display cases and ingress.
	for hand: float in [-1.,1.]:
		_place(lot, "Leader", Vector3(hand*(size.x*.5-.22),0.,0.), Vector3(1.,size.y/3.4,1.))
