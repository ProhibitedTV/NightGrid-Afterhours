extends SkeletonModifier3D
## Stroke offsets applied after the regular idle. Same courier and wardrobe.
var climbing:=false
var phase:=0.
var power:=0.
var bones:=PackedInt32Array()
func _ready() -> void:
	for id in ["LeftArm","RightArm","LeftUpLeg","RightUpLeg","Head","LeftForeArm","RightForeArm","LeftLeg","RightLeg"]:
		bones.append(get_skeleton().find_bone(id))

func _process_modification_with_delta(_dt: float) -> void:
	var rig:=get_skeleton()
	for i in bones.size():
		if bones[i]<0:
			continue
		var pose:=rig.get_bone_global_pose(bones[i])
		var sign_x:=1. if i%2==0 else -1.
		var rotation:=Vector3.ZERO
		if climbing:
			if i<2:
				rotation=Vector3(-1.92+.45*sign_x*sin(phase),0.,.12*sign_x)
			elif i<4:
				rotation.x=-.48-.38*sign_x*sin(phase)
			elif i>=7:
				rotation.x=.62-.37*sign_x*sin(phase)
		elif i<2:
			var recovery:=maxf(0.,sign_x*cos(phase))
			rotation=Vector3(-1.35-power*1.19*sign_x*sin(phase),.18*power*cos(phase),sign_x*(.23+.58*power*recovery))
		elif i<4:
			rotation.x=sign_x*.27*power*sin(phase*2.)
		elif i==4:
			rotation=Vector3(-.72,.31*power*sin(phase),0.)
		elif i<7:
			rotation.x=-.29-.85*power*maxf(0.,-sign_x*cos(phase))
		else:
			rotation.x=.12+.43*power*maxf(0.,sign_x*cos(phase*2.))
		pose.basis=Basis.from_euler(rotation)*pose.basis
		rig.set_bone_global_pose(bones[i],pose)
