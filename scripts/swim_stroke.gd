extends SkeletonModifier3D
## Stroke offsets applied after the regular idle. Same courier and wardrobe.
var phase:=0.
var power:=0.
var bones:=PackedInt32Array()
func _ready() -> void:
	for id in ["LeftArm","RightArm","LeftUpLeg","RightUpLeg","Head"]:
		bones.append(get_skeleton().find_bone(id))

func _process_modification_with_delta(_dt: float) -> void:
	var rig:=get_skeleton()
	for i in bones.size():
		if bones[i]<0:
			continue
		var pose:=rig.get_bone_global_pose(bones[i])
		var sign_x:=1. if i%2==0 else -1.
		var rotation:=Vector3.ZERO
		if i<2:
			rotation=Vector3(-1.4-power*.97*sign_x*sin(phase),0.,sign_x*(.29+.25*cos(phase)))
		elif i<4:
			rotation.x=sign_x*.27*power*sin(phase*2.)
		else:
			rotation.x=-.62
		pose.basis=Basis.from_euler(rotation)*pose.basis
		rig.set_bone_global_pose(bones[i],pose)
