extends RefCounted
## Shared right-hand prop for the courier and public resident skeletons.
const MODELS = {
	"pulse": preload("res://assets/models/nightgrid/ironwork/pulse.glb"),
	"arc": preload("res://assets/models/nightgrid/ironwork/arc.glb"),
	"rook": preload("res://assets/models/nightgrid/ironwork/rook.glb"),
	"breaker": preload("res://assets/models/nightgrid/ironwork/breaker.glb"),
	"lockers": preload("res://assets/models/nightgrid/ironwork/lockers.glb"),
	"rack": preload("res://assets/models/nightgrid/ironwork/rack.glb"),
	"counter": preload("res://assets/models/nightgrid/ironwork/counter.glb"),
}
static var _meshes := {}
static var _finish: ShaderMaterial

static func piece(id: String) -> MeshInstance3D:
	if _finish == null:
		_finish = ShaderMaterial.new()
		_finish.shader = preload("res://scripts/shaders/ironwork.gdshader")
		_finish.set_shader_parameter("finish_map", preload("res://assets/models/nightgrid/ironwork/machining.png"))
	if not _meshes.has(id):
		var scene: Node = MODELS[id].instantiate()
		var part := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_meshes[id] = part.mesh
		scene.free()
	var item := MeshInstance3D.new()
	item.name = id.capitalize()
	item.mesh = _meshes[id]
	item.material_override = _finish
	return item

static func select_prop(display: Node3D, id: String) -> void:
	if id == "holstered":
		return
	var label := id.capitalize()
	if not display.has_node(label):
		display.add_child(piece(id))
	for item in display.get_children():
		item.visible = item.name == label


static func attach(skeleton: Skeleton3D) -> Node3D:
	var hand := BoneAttachment3D.new()
	hand.name = "RightHandEquipment"
	hand.bone_name = "RightHand"
	skeleton.add_child(hand)
	var _weapon_display := Node3D.new()
	_weapon_display.name = "EquippedWeapon"
	# Barrel and up axes in the authored aim clip's right-hand frame.
	var barrel := Vector3(0.054, 0.936, 0.348)
	var up := Vector3(0.0014, -0.349, 0.937)
	_weapon_display.basis = Basis(up.cross(barrel), up, barrel).orthonormalized()
	# The wrist is behind the grip. Keep the backstrap inside the curled
	# fingers in the idle and aim clips without changing the sight axis.
	_weapon_display.position = _weapon_display.basis * Vector3(.025, -.009, .098)
	hand.add_child(_weapon_display)
	_weapon_display.hide()
	return _weapon_display
