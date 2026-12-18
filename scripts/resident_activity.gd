extends "res://scripts/pedestrian_rig_visual.gd"
## Map the existing activity controls to the Blender skeleton. The actor
## still owns each desk task, attention, route, prop and animation phase.
var _seated := false
var _head_control: Node3D
var _hand_control: Node3D
var _left_control: Node3D
var _prop_mount: Node3D
var _hand := -1
var _fore := -1
var _upper := -1
var _left_fore := -1
var _left_upper := -1
var _left_upper_rest: Quaternion
var _typing := false
var _head_rest: Quaternion
var _arm_rest: Quaternion
var _fore_rest: Quaternion
var _left_rest: Quaternion
var _gesture := false
var _elapsed := 0.0

func bind_activity(seat_height: float, head: Node3D, hand: Node3D, left: Node3D, mount: Node3D, typing: bool) -> void:
	_head_control = head
	_hand_control = hand
	_left_control = left
	_prop_mount = mount
	_seated = seat_height > 0
	_typing = typing
	_hand = _skeleton.find_bone("RightHand")
	_fore = _skeleton.find_bone("RightForeArm")
	_upper = _skeleton.find_bone("RightArm")
	_left_fore = _skeleton.find_bone("LeftForeArm")
	_left_upper = _skeleton.find_bone("LeftArm")
	reset_pedestrian_visual()
	if _seated:
		var pose := pose_taxi_seated()
		assert(not pose.is_empty())
		position = Vector3.UP*seat_height - (pose.hip as Vector3)*scale
		if typing:
			position.z += .07
		set_process(true)
	_head_rest = _skeleton.get_bone_pose_rotation(_attention_bone)
	_arm_rest = _skeleton.get_bone_pose_rotation(_upper)
	_fore_rest = _skeleton.get_bone_pose_rotation(_fore)
	_left_rest = _skeleton.get_bone_pose_rotation(_left_fore)
	_left_upper_rest = _skeleton.get_bone_pose_rotation(_left_upper)
	_apply_controls()

func set_gesture(enabled: bool) -> void:
	_gesture = enabled

func _process(delta: float) -> void:
	if _head_control == null:
		return
	_elapsed += delta
	if _elapsed < 1.0/30.0:
		return
	if not _seated:
		# Restore before sampling the authored gait, including when the
		# off-screen mixer deliberately holds its previous frame.
		_skeleton.set_bone_pose_rotation(_attention_bone,_head_rest)
		_skeleton.set_bone_pose_rotation(_upper,_arm_rest)
		_skeleton.set_bone_pose_rotation(_fore,_fore_rest)
		super._process(_elapsed)
		_head_rest = _skeleton.get_bone_pose_rotation(_attention_bone)
		_arm_rest = _skeleton.get_bone_pose_rotation(_upper)
		_fore_rest = _skeleton.get_bone_pose_rotation(_fore)
	_elapsed = 0.0
	_apply_controls()

func _turn(bone: int, original: Quaternion, axis: Vector3, radians: float) -> void:
	var parent := _skeleton.get_bone_parent(bone)
	var local := _skeleton.get_bone_global_pose(parent).basis.inverse()*axis
	_skeleton.set_bone_pose_rotation(bone,(Quaternion(local.normalized(),radians)*original).normalized())

func _apply_controls() -> void:
	var axes := _skeleton.global_basis.inverse()*global_basis
	var look := _head_control.rotation
	var parent := _skeleton.get_bone_parent(_attention_bone)
	var local := _skeleton.get_bone_global_pose(parent).basis.inverse()*axes
	var yaw := Quaternion(local.y.normalized(),look.y)
	var pitch := Quaternion(local.x.normalized(),look.x)
	_skeleton.set_bone_pose_rotation(_attention_bone,(yaw*pitch*_head_rest).normalized())
	if _seated or _gesture:
		var lift := _hand_control.position.y + .40
		var reach := _hand_control.position.z - .19
		var advance := .60 if _typing else .0
		var shoulder := -reach*1.4 - advance
		_turn(_upper,_arm_rest,axes.x,shoulder)
		var bend := .14 if _typing else (-.12 if _seated else -1.18)
		_turn(_fore,_fore_rest,axes.x,-lift*3.4 + bend - shoulder)
		if _seated:
			_turn(_left_upper,_left_upper_rest,axes.x,-advance)
			_turn(_left_fore,_left_rest,axes.x,advance + (.13 if _typing else .0) - (_left_control.position.y+.40)*3.4)
		var wrist := _skeleton.get_bone_global_pose(_hand).origin
		_prop_mount.global_position = _skeleton.to_global(wrist)
		_prop_mount.rotation.x = _hand_control.rotation.x
