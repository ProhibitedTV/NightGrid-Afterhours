extends SceneTree
const Restrictions = preload("res://scripts/road_restrictions.gd")
const Route = preload("res://scripts/street_route.gd")
const Graph = preload("res://scripts/morrow_street_graph.gd")
const Nav = preload("res://scripts/navigation_waypoint.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("ROAD_RESTRICTIONS: " + message)
		quit(1)
	return ok

func _verify_graph()->bool:
	var junctions:=Graph.junctions()
	var streets:=Graph.streets()
	if not _check(junctions.size()==81 and streets.size()==144 and Graph.REVISION==2 and Graph.CITY_ID=="morrow-bay","versioned legacy graph inventory"):
		return false
	if not _check(junctions.is_read_only() and streets.is_read_only(),"registry immutable"):
		return false
	var edges:=0
	for x in range(-4,5):
		for z in range(-4,5):
			var at:=Vector2i(x,z)
			var id:=Graph.legacy_junction_id(at)
			var record:Dictionary=junctions[id]
			if not _check(record.is_read_only() and record["position"]==Vector2(at)*58.0,"actual legacy junction datum"):
				return false
			var expected:Array[Vector2i]=[]
			for direction:Vector2i in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
				var next:=at+direction
				if absi(next.x)>4 or absi(next.y)>4:
					continue
				expected.append(next)
				var a:=at
				var b:=next
				if a.x>b.x or (a.x==b.x and a.y>b.y):
					a=next
					b=at
				var key:="%d,%d:%d,%d"%[a.x,a.y,b.x,b.y]
				var segment:=Graph.segment(key)
				if not _check(Graph.legacy_edge_id(at,next)==key and Graph.legacy_edge_id(next,at)==key and segment==PackedVector2Array([Vector2(a)*58.0,Vector2(b)*58.0]),"canonical edge and centerline parity"):
					return false
				if not _check(Nav.closure_segment({"a":at,"b":next})==PackedVector2Array([Vector2(at)*58.0,Vector2(next)*58.0]),"closure rendering direction parity"):
					return false
				edges+=1
			if not _check(Graph.legacy_neighbors(at)==expected and Graph.neighbors(id).is_read_only(),"adjacency and deterministic tie order"):
				return false
	if not _check(edges==288 and Graph.segment("missing").is_empty() and Graph.legacy_edge_id(Vector2i.ZERO,Vector2i(1,1)).is_empty() and Graph.legacy_neighbors(Vector2i(5,5)).is_empty(),"directed incidence and invalid IDs"):
		return false
	print("MORROW_STREET_GRAPH PASS: 81 junctions, 144 streets, 288 directed incidences; closure and adjacency parity")
	return true

func _verify() -> void:
	if not _verify_graph():
		return
	var r = Restrictions.new()
	var a := Vector2i.ZERO
	var b := Vector2i.RIGHT
	var start := Vector2.ZERO
	var goal := Vector2(58,0)
	var baseline := Route.plan(start,goal)
	if not _check(r.plan(start,goal) == baseline, "unrestricted baseline"):
		return
	if not _check(r.add(a,b,"CIV-1","traffic service",10.0) and r.is_closed(b,a), "bidirectional restriction"):
		return
	var detour: Dictionary = r.plan(start,goal)
	if not _check(not detour.is_empty() and is_equal_approx(float(detour["road_m"]),174.0) and detour == r.plan(start,goal), "deterministic alternate route"):
		return
	if not _check(is_equal_approx(float(r.plan(goal,start)["road_m"]),174.0) and r.plan(Vector2(20,0),goal).is_empty(), "reverse detour and closed edge fallback"):
		return
	var same: Dictionary = r.plan(Vector2(10,58),Vector2(43,58))
	if not _check(is_equal_approx(float(same["road_m"]),33.0), "same open edge"):
		return
	if not _check(not r.add(a,Vector2i(2,0),"bad","bad",10.0) and not r.add(b,a,"duplicate","bad",10.0), "invalid and duplicate edges"):
		return
	var corner := Vector2i(-4,-4)
	if not _check(r.add(corner,corner+Vector2i.RIGHT,"CIV-2","service",20.0), "first corner edge"):
		return
	var rev: int = r.revision
	if not _check(not r.add(corner,corner+Vector2i.DOWN,"CIV-3","service",20.0) and r.revision == rev, "reject disconnected network"):
		return
	var copy: Dictionary = r.catalog()
	copy.clear()
	if not _check(r.catalog().size() == 2, "defensive catalog"):
		return
	r.advance(10.0)
	if not _check(not r.is_closed(a,b) and r.is_closed(corner,corner+Vector2i.RIGHT), "expiration"):
		return
	r.advance(10.0)
	if not _check(r.catalog().is_empty() and r.plan(start,goal) == baseline, "restore baseline"):
		return
	print("ROAD_RESTRICTIONS_SMOKE PASS: edge validation, deterministic detours, safe rejection, expiry and fallback")
	quit(0)
