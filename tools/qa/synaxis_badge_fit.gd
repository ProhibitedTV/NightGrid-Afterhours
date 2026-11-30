extends RefCounted
## Review-only physical fit in a meter-scale upper-spine frame.
const SIZE := Vector2(.054,.0765)
const MIN_GAP := .002
const MAX_GAP := .018
const PHASE_COUNT := 8
static func candidates() -> Array[Vector2]:
	var result:Array[Vector2]=[]
	for x:float in [.09,.12,.15]:
		for y:float in [.025,.06,.095]:
			result.append(Vector2(x,y))
	return result
static func points(center:Vector2)->Array[Vector2]:
	var result:Array[Vector2]=[]
	for x:float in [-.5,0.0,.5]:
		for y:float in [-.5,0.0,.5]:
			result.append(center+SIZE*Vector2(x,y))
	return result
## Front-most actual surface, including non-garment occluders.
static func depth_at(point:Vector2, triangles:Array[Dictionary])->Dictionary:
	var from:=Vector3(point.x,point.y,.35)
	var to:=Vector3(point.x,point.y,-.08)
	var result:Dictionary={}
	for triangle in triangles:
		var hit:Variant=Geometry3D.segment_intersects_triangle(from,to,triangle["a"],triangle["b"],triangle["c"])
		if hit is Vector3 and (result.is_empty() or hit.z>float(result["z"])):
			result={"z":hit.z,"garment":triangle["garment"]}
	return result
## Require all nine surface witnesses at each of eight sampled poses.
## The rigid badge back stays outside every witness without excessive gap.
static func fit(frames:Array)->Dictionary:
	if frames.size()!=PHASE_COUNT:
		return {}
	var nearest:=INF
	var farthest:=-INF
	for frame in frames:
		if not frame is Array or frame.size()!=9:
			return {}
		for hit in frame:
			if not hit is Dictionary or not hit.get("garment",false):
				return {}
			var depth:=float(hit.get("z",NAN))
			if not is_finite(depth) or depth<.015 or depth>.30:
				return {}
			nearest=minf(nearest,depth)
			farthest=maxf(farthest,depth)
	var back:=farthest+MIN_GAP
	if back-nearest>MAX_GAP:
		return {}
	return {"back_z":back,"min_gap":MIN_GAP,"max_gap":back-nearest,"witnesses":PHASE_COUNT*9}
