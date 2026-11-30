extends Node3D
## Isolated collision-backed architectural blockout, never loaded by the game.
const PLAN_PATH = "res://qa-candidates/synaxis-podium/ground-plan.json"
const StairCore = preload("res://qa-candidates/synaxis-podium/stair_core.gd")
var plan: Dictionary
var _gate: StaticBody3D
var _wall_count := 0
var _finish: StandardMaterial3D
var _floor: StandardMaterial3D

func _ready() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	_finish = StandardMaterial3D.new()
	_finish.albedo_color = Color("c9c4ba")
	_floor = StandardMaterial3D.new()
	_floor.albedo_color = Color("777b7b")
	_box("GroundSlab",Vector3(15,-.15,15),Vector3(30,.3,30),_floor)
	# Merge shared wall spans once: no coplanar room-boundary duplicates.
	var lines: Dictionary = {}
	for room in plan["rooms"].values():
		_span(lines,true,float(room[0]),float(room[1]),float(room[3]))
		_span(lines,true,float(room[2]),float(room[1]),float(room[3]))
		_span(lines,false,float(room[1]),float(room[0]),float(room[2]))
		_span(lines,false,float(room[3]),float(room[0]),float(room[2]))
	var apertures: Dictionary = {}
	for door in plan["doors"]:
		var a: Array = plan["rooms"][door[0]]
		var d: Array = plan["rooms"][door[1]]
		var x := float(door[2])
		var z := float(door[3])
		var vertical := (x==float(a[0]) and x==float(d[2])) or (x==float(a[2]) and x==float(d[0]))
		_opening(apertures,vertical,x if vertical else z,z if vertical else x,float(door[4]))
	for door in plan["exterior_doors"]:
		var x := float(door[1])
		var z := float(door[2])
		var vertical := x==0.0 or x==30.0
		_opening(apertures,vertical,x if vertical else z,z if vertical else x,float(door[3]))
	for key: String in lines:
		var vertical := key.begins_with("x:")
		var coordinate := float(key.get_slice(":",1))
		var spans: Array = lines[key]
		spans.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x<b.x)
		var merged: Array[Vector2] = []
		for interval: Vector2 in spans:
			if merged.is_empty() or interval.x>merged[-1].y:
				merged.append(interval)
			else:
				merged[-1].y=maxf(merged[-1].y,interval.y)
		var cuts: Array = apertures.get(key,[])
		cuts.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x<b.x)
		for interval in merged:
			var cursor := interval.x
			for cut: Vector2 in cuts:
				if cut.x<interval.x or cut.y>interval.y:
					continue
				_wall(vertical,coordinate,cursor,cut.x,0.0,3.35)
				_wall(vertical,coordinate,cut.x,cut.y,2.5,3.35)
				cursor=cut.y
			_wall(vertical,coordinate,cursor,interval.y,0.0,3.35)
	# The only public-to-secure door is explicitly locked until authorized.
	_gate = _box("BadgeGate",Vector3(8,1.25,6),Vector3(2.6,2.5,.18),_finish)
	var stair := StairCore.new()
	stair.name="StaffStairCore"
	stair.position=StairCore.CORE_ORIGIN
	add_child(stair)
	# Egress from the secure zone is separate from the public entrance.
	# These doors remain open in the layout review, not gameplay access policy.

func _key(vertical: bool,coordinate: float) -> String:
	return ("x:" if vertical else "z:")+str(coordinate)

func _span(lines: Dictionary,vertical: bool,coordinate: float,lo: float,hi: float) -> void:
	var key := _key(vertical,coordinate)
	if not lines.has(key):
		lines[key]=[]
	lines[key].append(Vector2(lo,hi))

func _opening(lines: Dictionary,vertical: bool,coordinate: float,center: float,width: float) -> void:
	_span(lines,vertical,coordinate,center-width*.5,center+width*.5)

func _wall(vertical: bool,coordinate: float,lo: float,hi: float,bottom: float,top: float) -> void:
	if hi-lo<.001:
		return
	var center := Vector3(coordinate,(bottom+top)*.5,(lo+hi)*.5) if vertical else Vector3((lo+hi)*.5,(bottom+top)*.5,coordinate)
	var size := Vector3(.20,top-bottom,hi-lo) if vertical else Vector3(hi-lo,top-bottom,.20)
	_wall_count+=1
	_box("Wall%03d"%_wall_count,center,size,_finish)

func _box(id: String,center: Vector3,size: Vector3,material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name=id
	body.position=center
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=size
	hit.shape=shape
	body.add_child(hit)
	var view := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size=size
	view.mesh=mesh
	view.material_override=material
	body.add_child(view)
	add_child(body)
	return body

func authorize(value: bool) -> void:
	(_gate.get_child(0) as CollisionShape3D).set_deferred("disabled",value)
	(_gate.get_child(1) as MeshInstance3D).visible=not value
