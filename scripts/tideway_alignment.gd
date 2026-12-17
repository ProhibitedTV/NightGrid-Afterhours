extends RefCounted
## Station zero faces north through the X=0 terminal. Positive offsets are
## always to the driver's right. Distances and elevations are in metres.
const Route = preload("res://scripts/street_route.gd")
const Plan = preload("res://scripts/world_plan.gd")
const MOUTH_Z := -245.0
const GRID_Z := -Plan.BLOCK_SIZE * Plan.GRID_RADIUS
const WEST_X := -Plan.BLOCK_SIZE
const RUN := 65.0
const RADIUS := 18.0
const BEND := PI * RADIUS / 2.0
const CROWN := RUN + BEND
const WHARF := Plan.BLOCK_SIZE - RADIUS * 2.0
const LENGTH := CROWN * 2.0 + WHARF
const HIGH_Z := MOUTH_Z - RUN - RADIUS
const TOP := 2.748
const HALF_ROAD := 4.0
const EDGE := 7.0
const WALK := 5.4
const APRON := 11.0
const BASE := .008
const GATES := [WEST_X, 0.0]

static func parcel_culling() -> bool:
	var args := OS.get_cmdline_user_args()
	return "--tideway-pilot" in args and "--quay-cull" in args and not "--tideway-reference" in args

static func map_line() -> PackedVector2Array:
	# The atlas and local radar share this simplified centerline, built once.
	var line := PackedVector2Array([Vector2(0,GRID_Z)])
	for i in 13:
		line.append(xy(RUN+BEND*i/12.0))
	for i in 13:
		line.append(xy(CROWN+WHARF+BEND*i/12.0))
	line.append(Vector2(WEST_X,GRID_Z))
	return line

static func height(s: float) -> float:
	# 10 m vertical easements at both ends of the 5% ramp.
	var d := clampf(minf(s, LENGTH-s), 0.0, RUN)
	var rise := d - 5.0
	if d < 10.0:
		rise = d*d / 20.0
	elif d > RUN-10.0:
		rise = RUN-10.0 - (RUN-d)*(RUN-d) / 20.0
	return lerpf(BASE, TOP, rise / (RUN-10.0))

static func point(s: float, offset: float = 0.0) -> Vector3:
	var y := height(s)
	if s < RUN:
		return Vector3(offset, y, MOUTH_Z-s)
	if s > LENGTH-RUN:
		return Vector3(WEST_X-offset, y, MOUTH_Z-(LENGTH-s))
	if s < CROWN:
		var angle := (s-RUN) / RADIUS
		return Vector3(-RADIUS + (RADIUS+offset)*cos(angle), y,
			MOUTH_Z-RUN - (RADIUS+offset)*sin(angle))
	if s > CROWN+WHARF:
		var angle := (LENGTH-s-RUN) / RADIUS
		return Vector3(WEST_X+RADIUS - (RADIUS+offset)*cos(angle), y,
			MOUTH_Z-RUN - (RADIUS+offset)*sin(angle))
	return Vector3(-RADIUS-(s-CROWN), y, HIGH_Z-offset)

static func stations() -> PackedFloat32Array:
	var steps := PackedFloat32Array()
	for i in range(0, int(RUN)+1):
		steps.append(i)
	for i in range(1, 25):
		steps.append(RUN+BEND*i/24.0)
	for i in range(1, int(WHARF)+1):
		steps.append(CROWN+i)
	for i in range(1, 25):
		steps.append(CROWN+WHARF+BEND*i/24.0)
	for i in range(1, int(RUN)+1):
		steps.append(LENGTH-RUN+i)
	return steps

static func xy(s: float) -> Vector2:
	var p := point(s)
	return Vector2(p.x,p.z)

static func nearest(origin: Vector2) -> float:
	# Analytic projection onto two tangents, the crown and the two arcs.
	if origin.y >= MOUTH_Z-RUN:
		var along := clampf(MOUTH_Z-origin.y, MOUTH_Z-GRID_Z, RUN)
		return along if origin.x > WEST_X*.5 else LENGTH-along
	if origin.x > -RADIUS:
		return RUN+RADIUS*atan2(MOUTH_Z-RUN-origin.y,origin.x+RADIUS)
	if origin.x < WEST_X+RADIUS:
		return LENGTH-RUN-RADIUS*atan2(MOUTH_Z-RUN-origin.y,WEST_X+RADIUS-origin.x)
	return CROWN-RADIUS-origin.x

static func return_route(origin: Vector2, target: Vector2, restrictions: RefCounted) -> Dictionary:
	# Existing waypoints remain on the grid. Price both legal exits, including
	# closures, before joining the shortest route at the legacy junction.
	var station := nearest(origin)
	var best := {}
	var cost := INF
	for gate: float in GATES:
		var junction := Vector2(gate,GRID_Z)
		var onward: Dictionary = restrictions.call("plan",junction,target)
		if onward.is_empty():
			continue
		var end := MOUTH_Z-GRID_Z if gate == 0.0 else LENGTH-(MOUTH_Z-GRID_Z)
		var score := absf(end-station)+float(onward["road_m"])
		if score >= cost:
			continue
		var points: Array[Vector2] = []
		var count := maxi(1,ceili(absf(end-station)/2.0))
		for i in count:
			Route._push(points,xy(lerpf(station,end,float(i)/count)))
		for p: Vector2 in onward["points"]:
			Route._push(points,p)
		cost = score
		best = onward.duplicate()
		best["points"] = points
		best["road_m"] = Route.length_of(points)
		best["entry"] = xy(station)
		best["access_m"] = origin.distance_to(xy(station))
	return best
