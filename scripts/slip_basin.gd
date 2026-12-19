extends RefCounted
## Campaign datum shared with CityPerimeter. Local soundings describe the
## physical North Slip basin, not the offshore horizon or Assembly.
const SEA = -.56
const BED = SEA-4.0
const EDGE = 46.75
const RAMP_END = 66.75
const RAMP_Z = -262.
const MOUTH = Vector3(41,0,-232)
# Wind sea travels shoreward (+Z). Components are (kx, kz, rad/s, amplitude).
# All frequencies are integer hundredths, so wrapping the clock is seamless.
const SWELL = Vector4(.026,.235,1.29,.69)
const CROSS = Vector4(-.19,.27,1.68,.137)
const CHOP = Vector4(.59,.49,2.31,.053)
const CLOCK = TAU*100.
const BERTH_X = 49.4
const FLEET = {
	"surf":{"model":"Surf","title":"Riptide 76","z":-273.,"size":Vector3(.62,.17,2.35),"draft":.057,"speed":3.4,"thrust":2.9,"turn":2.3,"drag":1.32,"mass":88.,"plane":0.,"keel":6.,"spring":35.,"seat":Vector3(0,.073,0)},
	"jet":{"model":"Jet","title":"Koi S2 • Jet ski","z":-290.,"size":Vector3(1.08,1.18,3.20),"draft":.24,"speed":20.,"thrust":10.8,"turn":2.34,"drag":.72,"mass":382.,"plane":1.,"keel":4.8,"spring":27.,"seat":Vector3(0,.23,.34)},
	"skiff":{"model":"Skiff","title":"Utility 51 • Skiff","z":-307.,"size":Vector3(1.97,1.86,5.84),"draft":.38,"speed":13.,"thrust":5.6,"turn":1.35,"drag":.48,"mass":1280.,"plane":.74,"keel":6.3,"spring":15.,"seat":Vector3(0,.363,.45)},
	"cruiser":{"model":"Cruiser","title":"Lumen 84 • Cabin cruiser","z":-326.,"size":Vector3(3.12,3.72,8.96),"draft":.74,"speed":10.,"thrust":2.55,"turn":.71,"drag":.27,"mass":5420.,"plane":.28,"keel":8.4,"spring":8.,"seat":Vector3(0,.65,.64)}
}
var time:=0.
# Sea-state gain is eased on the authoritative tick. Component periods
# still close exactly at CLOCK. Leave calm, moored hulls in the pier lee.
var wind:=0.
const WEATHER={"clear":0., "cloudy":.22, "overcast":.41, "rain":.67, "storm":1.}
var wake_origin:=Vector3.ZERO
var wake_aft:=Vector3.ZERO
var wake_strength:=0.
var wake_beam:=1.

func sea_state(weather:String,dt:float) -> void:
	wind=move_toward(wind,float(WEATHER.get(weather,0.)),dt*.48)

func set_wash(at:Vector3,aft:Vector3,beam:float,amount:float) -> void:
	wake_origin=at
	wake_aft=aft
	wake_beam=beam
	wake_strength=amount

# Short divergent train behind the transom. A 19.47 degree outer cusp,
# a smooth start behind the propeller, and finite support out to 26 m.
func wash(at:Vector3) -> float:
	if wake_strength<=.001:
		return 0.
	var p:=at-wake_origin
	var along:=p.dot(wake_aft)
	if along<=0. or along>=26.:
		return 0.
	var side:=absf(p.x*wake_aft.z-p.z*wake_aft.x)
	var d:=side-.35355*along-.34*wake_beam
	var a:=wake_strength*smoothstep(0.,1.5,along)*(1.-smoothstep(2.,26.,along))
	return a*(.092*cos(d*4.)*exp(-d*d)+.035*cos(2.6*along)*exp(-side*side))

# Do not extrapolate soundings. Only the launch strip has a rising bed.
func runup(at:Vector3) -> float:
	var edge:=absf(at.z-RAMP_Z)
	if edge>=3. or at.x<EDGE or at.x>=RAMP_END:
		return 0.
	var h:=depth(at)
	var wave:=(at.x-EDGE)*.92+time*1.72+.41*sin(at.z*1.34-time*.43)
	var uprush:=sin(wave)-.24*cos(2.*wave)
	return (.062+.052*wind)*uprush*(1.-smoothstep(.18,3.1,h))*(1.-smoothstep(2.35,3.,edge))*smoothstep(-.15,.13,h)


class Face:
	var height: float
	var slope: Vector3
	var direction: Vector3
	var speed: float
	var phase: float
	var exposure: float

func advance(delta: float) -> void:
	time=fposmod(time+delta,CLOCK)

static func exposure(at: Vector3) -> float:
	var apron:=smoothstep(266.,286.,-at.z)*(1.-smoothstep(360.,379.,-at.z))
	return apron*smoothstep(51.,68.,at.x)*(1.-smoothstep(128.,146.,at.x))

func _phase(at: Vector3,band: Vector4) -> float:
	return at.x*band.x+at.z*band.y-time*band.z

func _front(at: Vector3) -> float:
	return _phase(at,SWELL)+.62*sin(at.x*.082+time*.22)+.37*sin(at.z*.094-time*.33)

# Same profile as harbor_water.gdshader. Shorter waves cross the broad,
# asymmetric swell. Its shoulders weaken in the lee of both piers.
func lift(at: Vector3) -> float:
	var e:=exposure(at)
	var a:=_front(at)
	var group:=.86+.21*sin(.071*at.x+.048*at.z-time*.43)
	var primary:=SWELL.w*group*(cos(a)+.23*cos(2.*a)+.045*sin(3.*a))
	var short_sea:=CROSS.w*sin(_phase(at,CROSS))+CHOP.w*sin(_phase(at,CHOP))
	return primary*(.027+.973*e)*(1.+.14*wind*e) \
		+short_sea*(.19+.81*e)*(1.+.72*wind*e)+runup(at)+wash(at)

func sample(at: Vector3,face: Face) -> void:
	face.height=SEA+lift(at)
	face.exposure=exposure(at)
	face.phase=wrapf(_front(at),-PI,PI)
	# Phase gradient and temporal derivative give local crest velocity.
	var x:=.62*cos(at.x*.082+time*.22)
	var z:=.37*cos(at.z*.094-time*.33)
	var gradient:=Vector3(SWELL.x+.082*x,0.,SWELL.y+.094*z)
	face.direction=gradient.normalized()
	face.speed=(SWELL.z-.22*x+.33*z)/gradient.length()
	const DX=Vector3(.12,0,0)
	const DZ=Vector3(0,0,.12)
	face.slope=Vector3(lift(at+DX)-lift(at-DX),0,lift(at+DZ)-lift(at-DZ))/.24

static func takeoff(face: Face,forward: Vector3,speed: float) -> bool:
	return face.exposure>.48 and speed>1.05 and forward.dot(face.direction)>.55 \
		and face.phase>-.16 and face.phase<1.22 and face.height>SEA+.085 \
		and face.slope.dot(face.direction)<.025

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
