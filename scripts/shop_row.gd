extends RefCounted
## The city owns this library. Imported surfaces and floor batches are shared
## by the finite WorldPlan profiles. Only the streamed lot owns draw instances.
const Library = preload("res://assets/models/nightgrid/shop_row/row.glb")
const Returns = preload("res://assets/models/nightgrid/shop_row/returns.glb")
const Glazing = preload("res://shaders/row_glass.gdshader")
const Passages = preload("res://assets/models/nightgrid/shop_row/passages.glb")
const Linings = preload("res://assets/models/nightgrid/shop_row/passage_lining.glb")
const RenderCoat = preload("res://shaders/passage_lining.gdshader")
const Paving = preload("res://shaders/passage_paving.gdshader")
const Metalwork = preload("res://shaders/passage_metal.gdshader")
# Baked slice centre, sRGB fixture swatch and task intensity. Keep one
# downward source per passage and reuse the clock for static receivers.
const FIXTURES = {
	"Rewind":[.125,Color("ffe4bb"),2.32],
	"Supper":[.375,Color("ffb574"),2.06],
	"Matinee":[.625,Color("ffc086"),1.93],
	"Tide":[.875,Color("dcebee"),2.18]
}
# Model, roof footprint (west/east/south/north), fixture and edge collision.
const LANES = {
	Vector2i(-3,1): ["Rewind",Vector4(-2.4,-.9,-6,-3),Vector3(-1.51,2.99,-4.5),Vector3(.75,2.4,2.8)],
	Vector2i(-3,-2): ["Supper",Vector4(.5,3.25,-11,-4),Vector3(.77,2.27,-7.5),Vector3(.75,2.4,5.02)],
	Vector2i(0,2): ["Matinee",Vector4(-2.5,-.7,-5,0),Vector3(-.97,2.27,-2.5),Vector3(.52,2.,3.79)],
	Vector2i(0,-4): ["Tide",Vector4(-.22,2.4,-12,-6),Vector3(1.51,2.99,-9),Vector3(.62,.99,5.52)],
}
const SCANS = "res://assets/models/nightgrid/crane_gear/textures/"
const CURB = "res://assets/models/nightgrid/central_exchange_curb/textures/"
const ROOM = "res://assets/pbr/synaxis_breakroom/"
const PLASTER = "res://assets/pbr/synaxis_architecture/" + "white_plaster_02_"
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
var _depth := preload("res://scripts/rigid_depth.gd").new()
var _window := ShaderMaterial.new()
var _lens := StandardMaterial3D.new()
var _paper := StandardMaterial3D.new()
var _night := 0.

func _init() -> void:
	_window.shader = Glazing
	_lens.albedo_color = Color("e1ded1")
	_lens.emission_enabled = true
	_lens.emission = Color("ffe3bc")
	_paper.albedo_color = Color("ffcf90")
	_paper.emission_enabled = true
	_paper.emission = Color("ff933a")
	set_night(0.)

func set_night(level: float) -> void:
	_night = level
	if _finishes.has("Paving"):
		_finishes["Paving"].set_shader_parameter("night",level)
	if _finishes.has("Lining"):
		_finishes["Lining"].set_shader_parameter("night",level)
	_lens.emission_energy_multiplier = level * 1.85
	_paper.emission_energy_multiplier = .15 + level * .57
	_window.set_shader_parameter("night", level)

func _finish(slot: String) -> Material:
	if slot == "Spandrel":
		return _window
	if slot == "Lens":
		return _lens
	if slot == "Paper":
		return _paper
	if _finishes.has(slot):
		return _finishes[slot]
	if slot=="Paving":
		var mix := ShaderMaterial.new()
		mix.shader = Paving
		mix.set_shader_parameter("field",preload("res://assets/models/nightgrid/shop_row/passage_field.png"))
		mix.set_shader_parameter("night",_night)
		mix.set_shader_parameter("concrete",load(CURB+"concrete_base_1k.jpg"))
		mix.set_shader_parameter("relief",load(CURB+"concrete_normal_1k.jpg"))
		mix.set_shader_parameter("arm",load(CURB+"concrete_arm_1k.png"))
		_finishes[slot] = mix
		return mix
	if slot=="Lining":
		var coat := ShaderMaterial.new()
		coat.shader = RenderCoat
		coat.set_shader_parameter("mineral",load(PLASTER+"diff_1k.jpg"))
		coat.set_shader_parameter("relief",load(PLASTER+"nor_gl_1k.jpg"))
		coat.set_shader_parameter("arm",load(PLASTER+"arm_1k.jpg"))
		coat.set_shader_parameter("prints",preload("res://assets/models/nightgrid/shop_row/passage_print.png"))
		coat.set_shader_parameter("night",_night)
		_finishes[slot] = coat
		return coat
	if slot=="Metalwork":
		var metal := ShaderMaterial.new()
		metal.shader = Metalwork
		metal.set_shader_parameter("paint",load(SCANS+"steel_base_1k.jpg"))
		metal.set_shader_parameter("arm",load(SCANS+"steel_arm_1k.png"))
		metal.set_shader_parameter("relief",load(SCANS+"steel_normal_1k.jpg"))
		_finishes[slot] = metal
		return metal
	var mat := StandardMaterial3D.new()
	if slot == "Register":
		mat.albedo_texture = preload("res://assets/models/nightgrid/shop_row/utility_marks.svg")
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = .56
	elif slot == "Cool":
		mat.albedo_color = Color("377478")
		mat.emission_enabled = true
		mat.emission = Color("8bd9de")
		mat.emission_energy_multiplier = .54
	elif slot == "Leaf":
		mat.albedo_color = Color("577a39")
		mat.roughness = .62
	elif slot in ["Walnut","Terrazzo","Tile"]:
		var prefix := ROOM+str({"Walnut":"black_walnut_veneer_02_","Terrazzo":"terrazzo_tiles_","Tile":"long_white_tiles_"}[slot])
		mat.albedo_texture = load(prefix+"diff_1k.jpg")
		mat.normal_texture = load(prefix+"nor_gl_1k.jpg")
		mat.roughness_texture = load(prefix+"arm_1k.jpg")
		mat.normal_scale = .43
		if slot=="Tile":
			mat.albedo_color=Color("b7c8be")
			mat.roughness=.73
			mat.uv1_scale=Vector3.ONE*1.25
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
	elif slot == "Display" or slot == "CaseGlass":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(.34,.49,.56,.19)
		mat.roughness = .089
		mat.clearcoat_enabled = true
		mat.clearcoat = .55
		mat.clearcoat_roughness = .12
		if slot=="CaseGlass":
			mat.clearcoat=.12
			mat.clearcoat_roughness=.31
			mat.roughness=.27
			mat.metallic_specular=.28
			mat.albedo_color=Color(.28,.36,.39,.112)
			mat.roughness_texture=load(CURB+"concrete_arm_1k.png")
			mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			mat.uv1_scale=Vector3.ONE*1.26
	else:
		var root := SCANS+"steel"
		match slot:
			"Patina","Galvanized":
				mat.albedo_color = Color("83bdb8") if slot=="Patina" else Color("d6d5c9")
				mat.metallic = .19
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
	if mat.roughness_texture != null and slot!="CaseGlass":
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
	if not _models.has(label):
		var library := Returns if label.begins_with("Works") or label.begins_with("Office") or label in ["Outreach","Hydrant"] else Library
		if label in ["Reclaim","Rewind","Supper","Matinee","Tide"]:
			library = Passages
		elif label.ends_with("Lining"):
			library = Linings
		var scene := library.instantiate()
		for item in scene.get_children():
			if item is MeshInstance3D:
				var source: Mesh = item.mesh
				var model := source.duplicate() as Mesh
				for i in model.get_surface_count():
					var slot := source.surface_get_material(i).resource_name
					if library == Passages and slot == "Display":
						slot = "CaseGlass"
					if library == Passages and slot == "Lintel":
						slot = "Galvanized"
					if library == Passages and slot == "Lens" and item.name != &"Tide":
						slot = "Paper"
					model.surface_set_material(i, _finish(slot))
				_models[str(item.name)] = model
		scene.free()
	return _models[label]

func collection_bin(body:StaticBody3D) -> void:
	_place(body,"Reclaim",Vector3.ZERO)

func passage(chunk:Node3D, block:Vector2i, center:Vector3) -> void:
	var spec:Array = LANES[block]
	var roof:Vector4 = spec[1]
	var view := MeshInstance3D.new()
	view.name = spec[0]
	view.mesh = _model(spec[0])
	view.position = center
	view.visibility_range_end = 86.
	view.visibility_range_end_margin = 6.
	chunk.add_child(view)
	view.set_instance_shader_parameter("shelter",roof)
	var source:Array = FIXTURES[spec[0]]
	var tint:Color = source[1].srgb_to_linear()
	view.set_instance_shader_parameter("spill",Vector4(source[0],tint.r,tint.g,tint.b))
	var pendant := view.name in [&"Supper",&"Matinee"]
	var lamp:Vector3 = spec[2]
	view.set_instance_shader_parameter("fixture",Vector4(lamp.x,2.51 if pendant else 3.03,lamp.z,float(pendant)))
	view.set_instance_shader_parameter("marine",1. if view.name==&"Tide" else 0.)
	# Quay is an A/B station only until its dry and rainy close-ups meet budget.
	var args := OS.get_cmdline_user_args()
	var fitted:bool = view.name in [&"Supper",&"Matinee"] or (view.name==&"Tide" and "--lining-quay" in args)
	if fitted and "--lining-reference" not in args:
		var lining := MeshInstance3D.new()
		lining.name = "Lining"
		lining.mesh = _model(str(spec[0])+"Lining")
		lining.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lining.visibility_range_end = view.visibility_range_end
		lining.visibility_range_end_margin = view.visibility_range_end_margin
		view.add_child(lining)
		lining.set_instance_shader_parameter("spill",Vector4(source[0],tint.r,tint.g,tint.b))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = spec[3]
	shape.shape = box
	var edge := roof.x+box.size.x*.5 if roof.x < -1. else roof.y-box.size.x*.5
	body.position = center+Vector3(edge,.15+box.size.y*.5,(roof.z+roof.w)*.5)
	body.add_child(shape)
	chunk.add_child(body)
	# Downward fixture stays lit inside the deep slot, including during the day.
	var light := SpotLight3D.new()
	light.position = center+spec[2]
	light.rotation.x = -PI*.5
	# Aim into the display from outside the glass. Keep the spot away from
	# the solid demising wall behind the case.
	if view.name in [&"Supper",&"Rewind"]:
		light.look_at_from_position(light.position,center+Vector3(edge,1.25,light.position.z-center.z))
	light.light_color = source[1]
	light.light_energy = source[2]
	light.light_specular = .37
	light.spot_range = 4.7
	light.spot_angle = 63.
	light.distance_fade_enabled = true
	light.distance_fade_begin = 18.
	light.distance_fade_length = 9.
	chunk.add_child(light)

func _place(lot: Node3D, label: String, at: Vector3, size := Vector3.ONE, yaw := 0.) -> void:
	var view := MeshInstance3D.new()
	view.mesh = _model(label)
	view.name = label
	view.position = at
	view.rotation.y = yaw
	view.scale = size
	_depth.attach(view,true)
	lot.add_child(view, true)

func exchange_back(lot: Node3D, size: Vector3, masonry: bool) -> void:
	var elevation := Node3D.new()
	elevation.name = "RearServiceElevation"
	lot.add_child(elevation)
	var family := "Works" if masonry else "Office"
	var back := size.z+.08
	_place(elevation,family+"Dock",Vector3(0,0,back),Vector3(size.x/16.,1.,1.))
	var poses: Array[Transform3D] = []
	var count := maxi(1,roundi((size.y-4.55)/3.45))
	var pitch := (size.y-4.55)/count
	for i in count:
		var axis := Basis.from_scale(Vector3(size.x/16.,pitch/3.45,1.))
		poses.append(Transform3D(axis,Vector3(0,4.55+i*pitch,back)))
	var view := MultiMeshInstance3D.new()
	view.name = family+"Rear"
	_depth.mount_stack(view,_depth.stack(_model(family+"Rear"),poses))
	elevation.add_child(view)

func service_return(lot: Node3D, size: Vector3, district: String, frontage_side: float) -> void:
	var family := "Works" if district in ["BRICKWATER","WEST DOCKS","SOUTHWORKS","VESPER MARKET"] else "Office"
	# The street side is the outside flank of each pair. Keep the narrow
	# party-wall gap and the front hinge completely clear.
	_place(lot,family+"Street",Vector3(frontage_side*size.x*.5,0,size.z*.5),
		Vector3(size.z/24.,1.,1.),frontage_side*PI*.5)
	_place(lot,family+"Dock",Vector3(0,0,size.z),Vector3(size.x/16.,1.,1.))
	_place(lot,family+"Rear",Vector3(0,4.55,size.z),Vector3(size.x/16.,3.65/3.45,1.))

func mill_flank(envelope: Node3D, size: Vector3) -> void:
	# Outer east wall only. The west wall opens onto the apartment alley.
	var spine := Node3D.new()
	spine.name = "MillStreetElevation"
	spine.position.x = size.x*.5
	spine.rotation.y = PI*.5
	envelope.add_child(spine)
	_place(spine,"WorksStreet",Vector3.ZERO,Vector3(size.z/24.,1.,1.))
	var rise := size.y-8.2
	var count := maxi(1,roundi(rise/3.45))
	var poses: Array[Transform3D] = []
	for i in count:
		for j in 2:
			var axis := Basis.from_scale(Vector3(size.z/32.,rise/count/3.45,1.))
			var anchor := Vector3((j-.5)*size.z*.5,8.2+i*rise/count,0)
			poses.append(Transform3D(axis,anchor))
	var view := MultiMeshInstance3D.new()
	_depth.mount_stack(view,_depth.stack(_model("WorksRear"),poses))
	spine.add_child(view)

func utilities(city: Node3D, groups: Dictionary) -> void:
	for key: Vector3i in groups:
		var label := "Outreach" if key.y==1 else "Hydrant"
		var poses: Array = groups[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _model(label)
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,poses[i]))
		var view := MultiMeshInstance3D.new()
		view.name = label+"Sector"
		view.multimesh = batch
		city.add_child(view,true)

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
		var poses: Array[Transform3D] = []
		var rise := size.y-start
		var pitch := 3.86 if course in ["Curtain","Freight"] else 3.34
		var count := maxi(1,roundi(rise/pitch))
		var step := minf(rise/count,4.1)
		var scale := Vector3(size.x/16.,step/3.4,size.z/24.)
		for floor_index in count:
			var base := Vector3(0.,start+floor_index*step,size.z*.5)
			poses.append(Transform3D(Basis.from_scale(scale),base))
		_stacks[key] = _depth.stack(_model(course),poses)
	var windows := MultiMeshInstance3D.new()
	windows.name = course
	_depth.mount_stack(windows,_stacks[key])
	lot.add_child(windows)
	_place(lot, top, Vector3(0,size.y,size.z*.5), Vector3(size.x/16.,1.,size.z/24.))
	# Two continuous roof leaders outside the display cases and ingress.
	for hand: float in [-1.,1.]:
		_place(lot, "Leader", Vector3(hand*(size.x*.5-.22),0.,0.), Vector3(1.,size.y/3.4,1.))
