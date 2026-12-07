extends RefCounted
## East employee cross-aisle, surveyed in #780. Experimental upper-floor
## connection only. Never alter the accepted ground receiver hierarchy.
const PORTAL_MIN=-3.65
const PORTAL_MAX=-1.65
const PORTAL_HEIGHT=2.35
const FIRST=1
const LAST=4
const PITCH=3.65
const ORIGIN=Vector3(10.0,PITCH,-.70)
const YAW=PI*.5
const BOUNDS=Rect2(8.25,-5.10,8.10,4.90)

static func spans(center:float,width:float) -> Array[Vector2]:
	var result:Array[Vector2]=[]
	var start:=center-width*.5
	var end:=center+width*.5
	for segment:Vector2 in [Vector2(start,minf(end,PORTAL_MIN)),Vector2(maxf(start,PORTAL_MAX),end)]:
		if segment.y>segment.x:
			result.append(segment)
	return result

static func contains(local:Vector3) -> bool:
	return local.is_finite() and BOUNDS.has_point(Vector2(local.x,local.z)) and local.y>=FIRST*PITCH+.35 and local.y<=LAST*PITCH+2.65

static func landing_floor(local:Vector3) -> int:
	if not contains(local) or local.x>11.35:
		return -1
	var level:=roundi((local.y-1.05)/PITCH)
	if level<FIRST or level>LAST or absf(local.y-level*PITCH-1.05)>.35:
		return -1
	return level
