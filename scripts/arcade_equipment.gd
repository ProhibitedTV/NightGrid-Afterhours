extends RefCounted
## Shared right-hand prop for the courier and public resident skeletons.
const Materials = preload("res://scripts/material_library.gd")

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
	_weapon_display.position = barrel * 0.051 + up * 0.012
	hand.add_child(_weapon_display)
	for id in ["Pulse", "Arc"]:
		var item := Node3D.new()
		item.name = id
		_weapon_display.add_child(item)
		var tint := Color("567b83") if id == "Pulse" else Color("926f67")
		_equipment_part(item, Vector3(0, 0.041, 0.075), Vector3(0.069, 0.074, 0.21 if id == "Pulse" else 0.27), tint)
		_equipment_part(item, Vector3(0, -0.022, -0.008), Vector3(0.056, 0.105, 0.062), Color("26353e"))
		_equipment_part(item, Vector3(0, 0.081, 0.084), Vector3(0.047, 0.014, 0.082),
			Color("81d5cd") if id == "Pulse" else Color("e3bb83"))
	_weapon_display.hide()
	return _weapon_display

static func _equipment_part(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = Materials.surface("METAL", tint)
	part.position = at
	parent.add_child(part)
