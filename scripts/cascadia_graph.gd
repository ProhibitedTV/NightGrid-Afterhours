extends RefCounted
## Assembly projection of the regional survey. X east, +Z south. Keep the
## schematic source independent of the playable metre calibration.
const SOURCE = "res://tools/asset_refinement/regional_concept.json"
const BUNDLE = "res://cascadia_region.json"
const METRES = 1000.0
const HOME = "morrow-bay"
const PORT = "ironhaven"
const APRON = 26.0
const HALF = 5.8
const NORTH_GATE = -116.0
# Outward compass tangents at each end. A single free port per road at a hub.
const PORTS = {
	"morrow-bay/ironhaven":[Vector3.RIGHT,Vector3.LEFT,32.0],
	"morrow-bay/redwood-heights":[Vector3.FORWARD,Vector3.BACK,24.0],
	"morrow-bay/saltmere":[Vector3.BACK,Vector3.FORWARD,9.0],
	"saltmere/silica-valley":[Vector3.RIGHT,Vector3.LEFT,12.0],
	"ironhaven/ashford":[Vector3.FORWARD,Vector3.BACK,16.0],
	"ironhaven/silica-valley":[Vector3.BACK,Vector3.FORWARD,14.0],
	"ashford/delta-junction":[Vector3.RIGHT,Vector3.LEFT,31.0],
	"ironhaven/delta-junction":[Vector3.RIGHT,Vector3.BACK,12.0],
}
var names := {}
var sites := {}
var roads: Array[Dictionary] = []
var exits := {}
var revision: String

static func source_path() -> String:
	return BUNDLE if OS.has_feature("cascadia_assembly") or OS.has_feature("cascadia_world") else SOURCE

static func layout_key() -> String:
	return "cs1-"+FileAccess.get_file_as_string(source_path()).sha256_text().left(12)

var shores: Array[PackedVector2Array] = []
var hills: Array[Vector3] = []

func _init() -> void:
	var path := source_path()
	var raw := FileAccess.get_file_as_string(path)
	var data: Dictionary = JSON.parse_string(raw)
	revision = layout_key()
	for entry: Dictionary in data.places:
		var id: String = entry.id
		names[id] = entry.name
		sites[id] = Vector3(entry.position[0]*METRES,0,entry.position[1]*METRES)
		exits[id] = {}
	for link: Dictionary in data.links:
		if "road" in link.modes:
			_connect(link.a,link.b,link.type)
	_landscape()

func _connect(a: String,b: String,kind: String) -> void:
	var ports: Array = PORTS[a+"/"+b]
	var u: Vector3 = ports[0]
	var v: Vector3 = ports[1]
	var p: Vector3 = sites[a]+u*APRON
	var q: Vector3 = sites[b]+v*APRON
	if a == HOME:
		p = u*244.75
		if u == Vector3.FORWARD:
			p.x = NORTH_GATE
	var reach := p.distance_to(q)*.34
	var count := ceili(p.distance_to(q)/5.0)
	var line := PackedVector3Array()
	var length := 0.0
	for i in count+1:
		var t := float(i)/count
		var point := p.bezier_interpolate(p+u*reach,q+v*reach,q,t)
		var approach := minf(t,1-t)*p.distance_to(q)
		point.y = .008 + float(ports[2])*smoothstep(35.0,minf(1100,reach),approach)
		if i == 0 and a == HOME:
			# The final actual street collider is 88 mm below the photo overlay.
			point.y = -.081
		if i > 0:
			length += line[-1].distance_to(point)
		line.append(point)
	var id := roads.size()
	roads.append({"a":a,"b":b,"kind":kind,"line":line,"length":length,"u":u,"v":v})
	exits[a][b] = id
	exits[b][a] = id

func _landscape() -> void:
	# Coastal shelves, expressed relative to the survey anchors. The atlas
	# draws the very polygons triangulated by the physical terrain builder.
	var peninsula := xy(sites["saltmere"])
	var south := xy(sites["silica-valley"])
	var port := xy(sites[PORT])
	var north := xy(sites["redwood-heights"])
	var delta := xy(sites["delta-junction"])
	var college := xy(sites["ashford"])
	shores.append(PackedVector2Array([Vector2(-245,245),Vector2(245,245),
		Vector2(580,1200),peninsula+Vector2(420,-580),peninsula+Vector2(1150,540),
		south+Vector2(-180, -970),south+Vector2(1000,-1000),south+Vector2(1600,900),
		south+Vector2(-1700,1200),peninsula+Vector2(-930,240),Vector2(-680,1050)]))
	shores.append(PackedVector2Array([north+Vector2(-1800,-1600),north+Vector2(2250,-1350),
		north+Vector2(1100,780),north+Vector2(500,940),north+Vector2(-480,1700),north+Vector2(-1580,1200)]))
	shores.append(PackedVector2Array([college+Vector2(-1250,-2100),delta+Vector2(970,-2300),
		delta+Vector2(1460,0),delta+Vector2(290,260),delta+Vector2(920,870),
		port+Vector2(1960,3630),south+Vector2(1000,-1000),south+Vector2(-180,-970),
		port+Vector2(-220,2660),port+Vector2(-340,590),port+Vector2(-630,85),
		port+Vector2(-490,-540),college+Vector2(-950,150)]))
	# The causeway runs between two fingers of the city shelf. Leave the
	# dredged navigation span open between the basalt outcrops.
	var bay: PackedVector3Array = roads[exits[HOME][PORT]].line
	for spec in [[.042,1,128,106,33],[.092,-1,145,84,24],
			[.178,1,111,74,41],[.308,-1,135,87,59],
			[.618,1,173,104,74],[.74,-1,96,49,24]]:
		var i := roundi(float(spec[0])*bay.size())
		var side := right(bay,i)*float(spec[1])
		var heading := Vector3.UP.cross(side)
		var center := bay[i]+side*float(spec[3])*1.41
		var island := PackedVector2Array()
		for j in 32:
			var a := TAU*j/32.0
			var taper := 1.0+.11*sin(a*3.0)+.085*cos(a*7.0)
			var offset := heading*cos(a)*float(spec[2])+side*sin(a)*float(spec[3])
			island.append(xy(center+offset*taper))
		shores.append(island)
		hills.append(Vector3(center.x,float(spec[4]),center.z))
	for id: String in sites:
		if id == HOME:
			continue
		var center: Vector3 = sites[id]
		for side in [-1,1]:
			hills.append(center+Vector3(195*side,38 if id == PORT else 85,210*side))

static func xy(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

static func right(line: PackedVector3Array,i: int) -> Vector3:
	return (line[mini(i+1,line.size()-1)]-line[maxi(0,i-1)]).cross(Vector3.UP).normalized()

func route(start: String,goal: String) -> Array:
	var cost := {start:0.0}
	var via := {}
	var pending := sites.keys()
	while not pending.is_empty():
		var here: String = pending[0]
		for key: String in pending:
			if cost.get(key,INF) < cost.get(here,INF):
				here = key
		if not cost.has(here):
			return []
		pending.erase(here)
		if here == goal:
			var path := []
			while here != start:
				var previous: String = via[here]
				path.push_front(exits[previous][here])
				here = previous
			return path
		for other: String in exits[here]:
			var road: Dictionary = roads[exits[here][other]]
			var total: float = cost[here]+road.length
			if total < cost.get(other,INF):
				cost[other] = total
				via[other] = here
	return []
