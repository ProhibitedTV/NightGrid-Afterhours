extends RefCounted
## One finite set of materials per city. Streamed chunks own both surfaces.
const Sites = preload("res://scripts/motion_sites.gd")
const Cabinet = preload("res://assets/models/nightgrid/motion_print/pier.glb")
const Truss = preload("res://assets/models/nightgrid/motion_print/roof.glb")
const Concourse = preload("res://assets/models/nightgrid/motion_print/concourse.glb")
const Motion = preload("res://shaders/motion_print.gdshader")
const STEEL = "res://assets/models/nightgrid/crane_gear/textures/"
const PLATES = [
	preload("res://assets/models/nightgrid/motion_print/blue.png"),
	preload("res://assets/models/nightgrid/motion_print/moon.png"),
	preload("res://assets/models/nightgrid/motion_print/volt.png"),
	preload("res://assets/models/nightgrid/motion_print/quay.png"),
	preload("res://assets/models/nightgrid/motion_print/synaxis.png"),
]

var _hardware := StandardMaterial3D.new()
var _prints: Array[ShaderMaterial] = []

func _init() -> void:
	_hardware.albedo_texture = preload(STEEL + "steel_base_1k.jpg")
	_hardware.albedo_color = Color("838990")
	_hardware.normal_enabled = true
	_hardware.normal_texture = preload(STEEL + "steel_normal_1k.jpg")
	_hardware.roughness_texture = preload(STEEL + "steel_arm_1k.png")
	_hardware.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	_hardware.metallic = .56
	_hardware.ao_enabled = true
	_hardware.ao_texture = _hardware.roughness_texture
	_hardware.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	for i in PLATES.size():
		var material := ShaderMaterial.new()
		material.shader = Motion
		material.set_shader_parameter("plates", PLATES[i])
		material.set_shader_parameter("campaign", i)
		_prints.append(material)

func set_night(value: float) -> void:
	for material in _prints:
		material.set_shader_parameter("night", value)

func install(chunk: Node3D, key: Vector3i) -> void:
	if not Sites.SITES.has(key):
		return
	var lease: Array = Sites.SITES[key]
	var wide: bool = lease[1] != Sites.PIER
	var phase := posmod(23 * key.x + 47 * key.y + 7 * key.z, 97) / 97.0
	_hang(chunk, Truss if wide else Cabinet, Sites.mount(key), lease[0], phase)

func install_concourse(line: Node3D) -> void:
	# Local to each M-Line platform. The four brackets meet the underside
	# of its deck, leaving the original lift, guardrail and signage clear.
	var pose := Transform3D(Basis.IDENTITY, Vector3(0, 9.80, 6.83))
	for index in [1, 2, 3]:
		var stop := line.get_node("MLineStation_%02d" % index) as Node3D
		_hang(stop, Concourse, pose, [Sites.BLUE, Sites.QUAY, Sites.SYNAXIS][index - 1], index * .19)

func install_roofs(roofs: Dictionary) -> void:
	for caption: String in roofs:
		var site: Array = Sites.REGIONAL[caption]
		var board := _hang(roofs[caption], Truss, Sites.regional_mount(caption), site[1], site[2])
		var building := roofs[caption].get_node("Model") as MeshInstance3D
		for part: MeshInstance3D in board.get_children():
			part.visibility_range_end = building.visibility_range_end
			part.visibility_range_end_margin = building.visibility_range_end_margin

func _hang(host: Node3D, model: PackedScene, pose: Transform3D, id: int, phase: float) -> Node3D:
	var board := model.instantiate() as Node3D
	board.name = "MotionPrint"
	board.transform = pose
	var steel := board.get_node("FoldedSteel") as MeshInstance3D
	var face := board.get_node("Phosphor") as MeshInstance3D
	steel.material_override = _hardware
	face.material_override = _prints[id]
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.set_instance_shader_parameter("landscape", model != Cabinet)
	face.set_instance_shader_parameter("offset", phase)
	host.add_child(board)
	return board
