extends SceneTree
const Fit=preload("res://tools/qa/synaxis_badge_fit.gd")
func _initialize()->void:
	var cloth:Dictionary={"a":Vector3(-1,-1,.12),"b":Vector3(1,-1,.12),"c":Vector3(0,1,.12),"garment":true}
	var obstacle:Dictionary={"a":Vector3(-1,-1,.14),"b":Vector3(1,-1,.14),"c":Vector3(0,1,.14),"garment":false}
	var triangles:Array[Dictionary]=[cloth]
	var hit:=Fit.depth_at(Vector2.ZERO,triangles)
	var frames:Array=[]
	for i in Fit.PHASE_COUNT:
		var samples:Array=[]
		for point in Fit.points(Vector2.ZERO):
			samples.append(Fit.depth_at(point,triangles))
		frames.append(samples)
	var solution:=Fit.fit(frames)
	if hit.is_empty() or solution.is_empty() or not is_equal_approx(float(solution["back_z"]),.122) or solution["witnesses"]!=72:
		push_error("SYNAXIS_BADGE_FIT FAIL: flat garment witness")
		quit(1)
		return
	triangles.append(obstacle)
	if Fit.depth_at(Vector2.ZERO,triangles).get("garment",true):
		push_error("SYNAXIS_BADGE_FIT FAIL: foreground obstacle ignored")
		quit(1)
		return
	frames[0][0]={"z":.15,"garment":true}
	if not Fit.fit(frames).is_empty():
		push_error("SYNAXIS_BADGE_FIT FAIL: clearance envelope")
		quit(1)
		return
	frames[0][0]={"z":.12,"garment":false}
	if not Fit.fit(frames).is_empty() or not Fit.fit([]).is_empty():
		push_error("SYNAXIS_BADGE_FIT FAIL: non-garment or missing witness")
		quit(1)
		return
	print("SYNAXIS_BADGE_FIT PASS: rigid clearance, occluders, missing evidence; synthetic gate only")
	quit(0)
