extends RefCounted
## Campaign datum shared with CityPerimeter. Local soundings describe the
## physical North Slip basin, not the offshore horizon or Assembly.
const SEA = -.56
const BED = SEA-4.0
const EDGE = 46.75
const RAMP_END = 66.75
const RAMP_Z = -262.
const MOUTH = Vector3(41,0,-232)
const WAVE_X = 57.
const EXTENT = Vector2(9.,3.6)
const PERIOD = 16.
const RATE = 5.
const BERTH_X = 49.4
const FLEET = {
	"surf":{"model":"Surf","title":"Riptide 76","z":-273.,"size":Vector3(.62,.17,2.35),"draft":.057,"speed":3.4,"thrust":2.9,"turn":2.3,"drag":1.32,"spring":35.,"seat":Vector3(0,.073,0)},
	"jet":{"model":"Jet","title":"Koi S2 • Jet ski","z":-290.,"size":Vector3(1.08,1.18,3.20),"draft":.24,"speed":20.,"thrust":10.8,"turn":2.34,"drag":.72,"spring":27.,"seat":Vector3(0,.23,.16)},
	"skiff":{"model":"Skiff","title":"Utility 51 • Skiff","z":-307.,"size":Vector3(1.97,1.86,5.84),"draft":.38,"speed":13.,"thrust":5.6,"turn":1.35,"drag":.48,"spring":15.,"seat":Vector3(0,.363,.45)},
	"cruiser":{"model":"Cruiser","title":"Lumen 84 • Cabin cruiser","z":-326.,"size":Vector3(3.12,3.72,8.96),"draft":.74,"speed":10.,"thrust":2.55,"turn":.71,"drag":.27,"spring":8.,"seat":Vector3(0,.65,.64)}
}
var phase:=0.
var crest:=Vector3(WAVE_X,SEA,-274.)
var amplitude:=0.

func advance(delta: float) -> void:
	phase=fposmod(phase+delta,PERIOD)
	crest.z=-274.-RATE*phase
	amplitude=.88*smoothstep(.0,1.5,phase)*(1.-smoothstep(13.,15.,phase))

func lift(at: Vector3) -> float:
	var x:=absf(at.x-crest.x)/EXTENT.x
	var z:=absf(at.z-crest.z)/EXTENT.y
	if x>=1. or z>=1.:
		return 0.
	return amplitude*(1.-smoothstep(.42,1.,x))*(1.-smoothstep(.0,1.,z))

static func depth(at: Vector3) -> float:
	var left_limit:=41.3 if at.z> -254. else EDGE
	if at.x<left_limit or at.x>148.25 or at.z> -246. or at.z< -380.:
		return 0.
	if absf(at.z-RAMP_Z)<=3. and at.x<RAMP_END:
		return SEA-lerpf(.16,BED,(at.x-EDGE)/(RAMP_END-EDGE))
	return SEA-BED

static func berth(id: String) -> Vector3:
	var x: float=BERTH_X if id=="surf" else EDGE+.73+FLEET[id].size.x*.5
	return Vector3(x,SEA,FLEET[id].z)

static func valid(state: Variant) -> bool:
	if not state is Dictionary or state.size()>FLEET.size():
		return false
	for id in state:
		var pose: Variant=state[id]
		if not id is String or not FLEET.has(id) or not pose is Array or pose.size()!=3:
			return false
		for n in pose:
			if not (n is float or n is int) or not is_finite(n) or absf(n)>500.:
				return false
		var at:=Vector3(pose[0],SEA,pose[1])
		if at.x<41.3 or at.x>148. or at.z> -247. or at.z< -379. or depth(at)<FLEET[id].draft:
			return false
	return true
