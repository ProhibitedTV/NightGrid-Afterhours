extends RefCounted
## One asset owner per loaded pilot. The mesh and two shader resources are shared.
const Spine = preload("res://assets/models/nightgrid/brickwater_alley/service_spine.glb")
const Plates = preload("res://assets/models/nightgrid/brickwater_alley/shift_plates.png")
const Receivers = preload("res://assets/models/nightgrid/brickwater_alley/shift_receivers.png")
const Face = preload("res://scripts/brickwater_business_frontage.gd")
const Brick = preload("res://scripts/photo_masonry.gd")
static var _assembly: ShaderMaterial
static var _facade: ShaderMaterial
var _receivers: Array[MeshInstance3D] = []
var _lamps: Array[SpotLight3D] = []
var _power := -1.
static var _shop_glass: StandardMaterial3D

static func _finishes() -> void:
	if _assembly: return
	_assembly = ShaderMaterial.new()
	_assembly.shader = preload("res://scripts/shaders/shift_spine.gdshader")
	_assembly.set_shader_parameter("substrate",Face.METAL_COLOR)
	_assembly.set_shader_parameter("relief",Face.METAL_NORMAL)
	_assembly.set_shader_parameter("scuffs",Face.METAL_ROUGH)
	_assembly.set_shader_parameter("labels",Plates)
	_facade = ShaderMaterial.new()
	_facade.shader = preload("res://scripts/shaders/shift_masonry.gdshader")
	_facade.set_shader_parameter("brick",load(Brick.ROOT+"diffuse_2k.jpg"))
	_facade.set_shader_parameter("bump",load(Brick.ROOT+"nor_gl_2k.png"))
	_facade.set_shader_parameter("grain",load(Brick.ROOT+"rough_2k.png"))
	_facade.set_shader_parameter("receivers",Receivers)

func install(site: Node3D, floor_view: MeshInstance3D) -> void:
	var args := OS.get_cmdline_user_args()
	if "--shift-reference" in args: return
	_finishes()
	var fitted := Spine.instantiate() as Node3D
	fitted.name = "NightShiftServiceSpine"
	site.add_child(fitted)
	var mesh := fitted as MeshInstance3D
	if not mesh: mesh = fitted.find_children("*","MeshInstance3D",true,false)[0]
	mesh.material_override = _assembly
	_receivers.append(mesh)
	if "--shift-kit" in args: return
	for index in 2:
		var shell := site.get_parent().get_node_or_null("BrickwaterEnvelope_%d"%index)
		if not shell: continue
		for panel in shell.get_children():
			if not panel is MeshInstance3D: continue
			if str(panel.name).begins_with("GroundMasonry") or panel.name in [&"WorkroomHeader",&"EntranceHeader"]:
				panel.material_override = _facade
				panel.set_instance_shader_parameter("origin",site.global_position)
				_receivers.append(panel)
	floor_view.set_instance_shader_parameter("shift_fitted",1.)
	_receivers.append(floor_view)
	if "--shift-bake" in args: return
	# Keep the actual moving leaf. Its two thin glass faces previously
	# obscured the service desk when viewed under the new task light.
	for leaf: MeshInstance3D in site.get_node("NightShiftRepairs/ShopDoor").find_children("*","MeshInstance3D",true,false):
		for i in leaf.mesh.get_surface_count():
			var original := leaf.get_active_material(i) as StandardMaterial3D
			if not original or original.resource_name.to_lower()!="glass": continue
			if not _shop_glass:
				_shop_glass = original.duplicate()
				_shop_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_shop_glass.albedo_color = Color(.63,.74,.69,.095)
				_shop_glass.metallic_specular = .3
				_shop_glass.roughness = .14
			leaf.set_surface_override_material(i,_shop_glass)
	# Only the active threshold needs direct light on the player and swing door.
	var lamp := SpotLight3D.new()
	lamp.name = "DoorLight"
	lamp.position = Vector3(-2.18,2.92,.90)
	lamp.light_color = Color("ffbd78")
	lamp.spot_angle = 54.
	lamp.spot_angle_attenuation = .73
	lamp.spot_range = 3.65
	lamp.spot_attenuation = 1.65
	lamp.light_size = .22
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 14.
	lamp.distance_fade_length = 5.
	lamp.rotation.x = -PI*.5
	site.add_child(lamp)
	_lamps.append(lamp)

func set_night_factor(night: float) -> void:
	var power := smoothstep(.16,.76,night)
	if power == _power: return
	_power = power
	for target in _receivers:
		target.set_instance_shader_parameter("practical",power)
	for lamp in _lamps:
		lamp.visible = power>.001
		lamp.light_energy = power*3.2
