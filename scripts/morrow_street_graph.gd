extends RefCounted
## Authoritative identity adapter for the existing v2 road network.
## IDs refer to streets and junctions, not streaming buckets.
const Plan=preload("res://scripts/world_plan.gd")
const CITY_ID=Plan.LAYOUT_ID
const REVISION=Plan.WORLD_LAYOUT_VERSION
const DIRECTIONS=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
static var _junctions:Dictionary={}
static var _streets:Dictionary={}
static var _adjacency:Dictionary={}

static func legacy_valid(index:Vector2i)->bool:
	return absi(index.x)<=Plan.GRID_RADIUS and absi(index.y)<=Plan.GRID_RADIUS

static func legacy_junction_id(index:Vector2i)->String:
	return "%d,%d"%[index.x,index.y] if legacy_valid(index) else ""

static func legacy_edge_id(a:Vector2i,b:Vector2i)->String:
	if not legacy_valid(a) or not legacy_valid(b) or absi(a.x-b.x)+absi(a.y-b.y)!=1:
		return ""
	if a.x>b.x or (a.x==b.x and a.y>b.y):
		var swap:=a
		a=b
		b=swap
	return "%s:%s"%[legacy_junction_id(a),legacy_junction_id(b)]

static func _ensure()->void:
	if not _junctions.is_empty():
		return
	for x in range(-Plan.GRID_RADIUS,Plan.GRID_RADIUS+1):
		for z in range(-Plan.GRID_RADIUS,Plan.GRID_RADIUS+1):
			var index:=Vector2i(x,z)
			var id:=legacy_junction_id(index)
			var item:Dictionary={"id":id,"position":Vector2(index)*Plan.BLOCK_SIZE,"legacy_index":index}
			item.make_read_only()
			_junctions[id]=item
			_adjacency[id]=[]
	for id in _junctions:
		var index:Vector2i=_junctions[id]["legacy_index"]
		var links:Array=_adjacency[id]
		for direction:Vector2i in DIRECTIONS:
			var next:=index+direction
			var edge:=legacy_edge_id(index,next)
			if edge.is_empty():
				continue
			var target:=legacy_junction_id(next)
			links.append(target)
			if not _streets.has(edge):
				var endpoints:=edge.split(":")
				var start:Vector2=_junctions[endpoints[0]]["position"]
				var finish:Vector2=_junctions[endpoints[1]]["position"]
				var street:Dictionary={"id":edge,"a":endpoints[0],"b":endpoints[1],"start":start,"end":finish,"length_m":start.distance_to(finish)}
				street.make_read_only()
				_streets[edge]=street
		links.make_read_only()
	_junctions.make_read_only()
	_streets.make_read_only()
	_adjacency.make_read_only()

static func junctions()->Dictionary:
	_ensure()
	return _junctions

static func streets()->Dictionary:
	_ensure()
	return _streets

static func neighbors(id:String)->Array:
	_ensure()
	return _adjacency.get(id,[])

static func segment(id:String)->PackedVector2Array:
	_ensure()
	if not _streets.has(id):
		return PackedVector2Array()
	var street:Dictionary=_streets[id]
	return PackedVector2Array([street["start"],street["end"]])

static func legacy_neighbors(index:Vector2i)->Array[Vector2i]:
	var out:Array[Vector2i]=[]
	for id in neighbors(legacy_junction_id(index)):
		out.append(_junctions[id]["legacy_index"])
	return out

static func legacy_position(index:Vector2i)->Vector2:
	_ensure()
	var id:=legacy_junction_id(index)
	if id.is_empty():
		return Vector2.INF
	return _junctions[id]["position"]
