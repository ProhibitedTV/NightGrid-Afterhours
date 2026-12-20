extends RefCounted
## Lantern Garage. The permanent sidewalk owns the finish and the streamed
## garage owns the matching contact surface. Coordinates below are in metres.
const Plan = preload("res://scripts/world_plan.gd")
const SPAN = 3.20
const HALF_WIDTH = 4.8
const LOT_X = -10.5
const FLARE = 1.20
const DECK = .15
const STREET = -.08
const Road = preload("res://scripts/photo_road_network.gd")
const ROAD_FINISH = Road.Y
const EASE = .12
# The middle of the grade is linear. Retain the fixture's 4 cm samples
# through the toe and crest and use a single interval in between.
const STATIONS = [0.,.04,.08,EASE,SPAN-EASE,SPAN-.08,SPAN-.04,SPAN]

static func _rise(t: float) -> float:
	return _eased(clampf(t,0.,SPAN),SPAN,EASE)

static func install(garage: StaticBody3D) -> void:
	var faces := PackedVector3Array()
	for i in range(STATIONS.size()-1):
		var a: float = STATIONS[i]
		var b: float = STATIONS[i+1]
		var y0 := (STREET-DECK)*(1.0-_rise(a))
		var y1 := (STREET-DECK)*(1.0-_rise(b))
		for v in [Vector3(-HALF_WIDTH,y0,a-SPAN),Vector3(HALF_WIDTH,y0,a-SPAN),Vector3(HALF_WIDTH,y1,b-SPAN),
				Vector3(-HALF_WIDTH,y0,a-SPAN),Vector3(HALF_WIDTH,y1,b-SPAN),Vector3(-HALF_WIDTH,y1,b-SPAN)]:
			faces.append(v)
	var surface := ConcavePolygonShape3D.new()
	surface.set_faces(faces)
	var body := CollisionShape3D.new()
	body.name = "DrivewaySurface"
	body.shape = surface
	garage.add_child(body)

static func _point(x: float,z: float) -> Vector3:
	var t := z + Plan.PUBLIC_FACADE_SETBACK + SPAN
	var shoulder := smoothstep(HALF_WIDTH,HALF_WIDTH+FLARE,absf(x-LOT_X))
	# Blend the road's visual offset above its collision plane to zero at
	# the garage floor. Keep the full public crossing flat before the toe.
	var height := lerpf(ROAD_FINISH,DECK,_rise(t))
	if t>SPAN:
		height = .14
	return Vector3(x,lerpf(height,.14,shoulder)-.07,z)

static func _quad(b: SurfaceTool,a: Vector3,c: Vector3,d: Vector3,e: Vector3) -> void:
	for p in [a,c,d,a,d,e]:
		b.add_vertex(p)

static func slab() -> ArrayMesh:
	# One shared-material parcel surface. No second plane beneath the cut.
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := [-21.0,LOT_X-HALF_WIDTH-FLARE,LOT_X-HALF_WIDTH,LOT_X+HALF_WIDTH,LOT_X+HALF_WIDTH+FLARE,21.0]
	var toe := -Plan.PUBLIC_FACADE_SETBACK-SPAN
	var zs: Array[float] = [-21.0]
	for station: float in STATIONS:
		zs.append(toe+station)
	zs.append(toe+SPAN+.02)
	zs.append(21.0)
	for j in range(zs.size()-1):
		for i in range(xs.size()-1):
			_quad(b,_point(xs[i],zs[j]),_point(xs[i+1],zs[j]),_point(xs[i+1],zs[j+1]),_point(xs[i],zs[j+1]))
	# The original 42 m slab starts a metre behind the asphalt edge.
	# Carry the opening across that gutter to the existing asphalt.
	var lip := LOT_X-HALF_WIDTH
	var rim := LOT_X+HALF_WIDTH
	var street_edge := Road.HALF-Plan.BLOCK_SIZE*.5
	_quad(b,_point(lip,street_edge),_point(rim,street_edge),_point(rim,-21.),_point(lip,-21.))
	# Curb returns taper into the flush apron and meet the two retained runs.
	for side: float in [-1.0,1.0]:
		var inner := LOT_X+side*HALF_WIDTH
		var outer := inner+side*FLARE
		var left := minf(inner,outer)
		var right := maxf(inner,outer)
		var a := Vector3(left,(.30 if left==outer else ROAD_FINISH)-.07,-21.04)
		var c := Vector3(right,(.30 if right==outer else ROAD_FINISH)-.07,-21.04)
		var back := Vector3.BACK*.48
		_quad(b,a,c,c+back,a+back)
		_quad(b,Vector3(left,-.07,a.z),Vector3(right,-.07,a.z),c,a)
		_quad(b,c+back,a+back,Vector3(left,-.07,a.z)+back,Vector3(right,-.07,a.z)+back)
		# Close the exposed side of the shallow throat down to the road foundation.
		var front := _point(inner,street_edge)
		var rear := _point(inner,-21.)
		var low := Vector3.DOWN*(ROAD_FINISH-STREET)
		if side<0:
			_quad(b,front+low,front,rear,rear+low)
		else:
			_quad(b,rear+low,rear,front,front+low)
	b.generate_normals()
	b.index()
	return b.commit()

static func _eased(at: float, length: float, ease: float) -> float:
	if at<ease:
		return at*at/(2*ease*(length-ease))
	if at>length-ease:
		return 1-(length-at)*(length-at)/(2*ease*(length-ease))
	return (at-ease*.5)/(length-ease)
