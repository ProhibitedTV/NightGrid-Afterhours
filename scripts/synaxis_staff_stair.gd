extends Node3D
## Isolated architectural stair study for the 6 x 6 m staff core.
## Visible risers retain metric dimensions; continuous flight collision is a
## locomotion proxy for the existing capsule controller. Reusable engineering;
## caller must supply a real upper floor aperture and connected landings.
const Finish=preload("res://scripts/synaxis_architecture.gd")
const FLOOR_HEIGHT = 3.65
const RISERS_PER_FLIGHT = 11
const RISE = FLOOR_HEIGHT / (2.0*RISERS_PER_FLIGHT)
const GOING = .28
const CLEAR_WIDTH = 1.5
const LANDING_DEPTH = 1.5
const LOW_X = 1.05
const HIGH_X = 2.85
const START_Z = 1.5
const TURN_Z = START_Z + (RISERS_PER_FLIGHT-1)*GOING
const RAIL_HEIGHT = 1.05
const POST_THICKNESS = .055
## A connected caller owns the floor slab, landing and its aperture guards.
## Default preserves the independently verified standalone stair study.
var connected_landing := false
var _material: StandardMaterial3D
var _rail_material: StandardMaterial3D
var _rails: Node3D
var _box_meshes:Dictionary={}
var _guard_index:=0

func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color("92908b")
	_material.roughness = .85
	if connected_landing:
		_material=Finish.surface("Concrete")
	# The two flights rise in opposite directions. Each has ten treads
	# followed by its landing, with 11 uniform risers per flight.
	for i in range(RISERS_PER_FLIGHT-1):
		var low_y := float(i+1)*RISE
		var high_y := FLOOR_HEIGHT*.5+float(i+1)*RISE
		_step("Lower%02d"%i,LOW_X,START_Z+(float(i)+.5)*GOING,low_y)
		_step("Upper%02d"%i,HIGH_X,TURN_Z-(float(i)+.5)*GOING,high_y)
	_deck("HalfLanding",Vector3((LOW_X+HIGH_X)*.5,FLOOR_HEIGHT*.5,TURN_Z+LANDING_DEPTH*.5),Vector2(HIGH_X-LOW_X+CLEAR_WIDTH,LANDING_DEPTH))
	if not connected_landing:
		_deck("UpperLanding",Vector3(HIGH_X,FLOOR_HEIGHT,START_Z-LANDING_DEPTH*.5),Vector2(CLEAR_WIDTH,LANDING_DEPTH))
	_walkable_flight("LowerWalkSurface",LOW_X,START_Z,TURN_Z,0.0,FLOOR_HEIGHT*.5)
	_walkable_flight("UpperWalkSurface",HIGH_X,TURN_Z,START_Z,FLOOR_HEIGHT*.5,FLOOR_HEIGHT)
	_build_guards()
	# Existing ground slab belongs to podium. No ceiling or upper floor
	# outside the upper landing until the next level is authored.

func _step(id: String,x: float,z: float,top: float) -> void:
	# 180 mm structural tread thickness; riser faces join the next tread.
	_deck(id,Vector3(x,top,z),Vector2(CLEAR_WIDTH,GOING))
	# Discrete risers block move_and_slide without a step solver. The visible
	# authored dimensions remain, but the continuous flight owns physics.
	(get_node(id) as StaticBody3D).collision_layer=0
	(get_node(id) as StaticBody3D).collision_mask=0

func _walkable_flight(id: String,x: float,z0: float,z1: float,y0: float,y1: float) -> void:
	var points := PackedVector3Array()
	for side in [-1.0,1.0]:
		for depth in [0.0,-.18]:
			points.append(Vector3(x+float(side)*CLEAR_WIDTH*.5,y0+float(depth),z0))
			points.append(Vector3(x+float(side)*CLEAR_WIDTH*.5,y1+float(depth),z1))
	var shape := ConvexPolygonShape3D.new()
	shape.points=points
	var body := StaticBody3D.new()
	body.name=id
	var hit := CollisionShape3D.new()
	hit.shape=shape
	body.add_child(hit)
	add_child(body)

func _shared_box(size:Vector3) -> BoxMesh:
	# Same dimensions/UV2 settings share immutable mesh resources.
	# Physics remains separate; no approximation of flight or rail geometry.
	if not _box_meshes.has(size):
		var mesh:=BoxMesh.new()
		mesh.size=size
		mesh.add_uv2=connected_landing
		_box_meshes[size]=mesh
	return _box_meshes[size] as BoxMesh

func _deck(id: String,top: Vector3,extent: Vector2) -> void:
	var body := StaticBody3D.new()
	body.name=id
	body.position=top-Vector3.UP*.09
	var size := Vector3(extent.x,.18,extent.y)
	var shape := BoxShape3D.new()
	shape.size=size
	var hit := CollisionShape3D.new()
	hit.shape=shape
	body.add_child(hit)
	var view := MeshInstance3D.new()
	view.name="Surface"
	view.mesh=_shared_box(size)
	view.material_override=_material
	body.add_child(view)
	add_child(body)

func _build_guards() -> void:
	_rails=Node3D.new()
	_rails.name="StairGuards"
	add_child(_rails)
	_rail_material=StandardMaterial3D.new()
	_rail_material.albedo_color=Color("596164")
	_rail_material.metallic=.65
	_rail_material.roughness=.40
	if connected_landing:
		_rail_material=Finish.surface("LiftSteel")
	# Guard surfaces are inset at the flight edge; maintain a clear
	# passage between the posts. Handrails follow the same stair pitch.
	for flight in [0,1]:
		var x := LOW_X if flight==0 else HIGH_X
		var start := START_Z if flight==0 else TURN_Z
		var end := TURN_Z if flight==0 else START_Z
		var base := 0.0 if flight==0 else FLOOR_HEIGHT*.5
		for side in [-1.0,1.0]:
			var edge_x: float = x+float(side)*(CLEAR_WIDTH*.5-POST_THICKNESS*.5)
			var a := Vector3(edge_x,base+RAIL_HEIGHT,start)
			var b := Vector3(edge_x,base+FLOOR_HEIGHT*.5+RAIL_HEIGHT,end)
			_guard_beam(a,b)
			for i in range(20):
				var fraction := (float(i)+.5)/20.0
				var z := lerpf(start,end,fraction)
				var y := base+floorf(fraction*10.0+1.0)*RISE
				var rail_y := base+fraction*FLOOR_HEIGHT*.5+RAIL_HEIGHT
				_guard_beam(Vector3(edge_x,y,z),Vector3(edge_x,rail_y,z))
	# Closed outer edge at the half landing. Leave both stair approaches open.
	var y := FLOOR_HEIGHT*.5
	var left := LOW_X-CLEAR_WIDTH*.5+POST_THICKNESS*.5
	var right := HIGH_X+CLEAR_WIDTH*.5-POST_THICKNESS*.5
	var rear := TURN_Z+LANDING_DEPTH-POST_THICKNESS*.5
	_guard_beam(Vector3(left,y+RAIL_HEIGHT,rear),Vector3(right,y+RAIL_HEIGHT,rear))
	for i in range(24):
		var x := lerpf(left,right,float(i)/23.0)
		_guard_beam(Vector3(x,y,rear),Vector3(x,y+RAIL_HEIGHT,rear))
	for x in [left,right]:
		_guard_beam(Vector3(x,y+RAIL_HEIGHT,TURN_Z),Vector3(x,y+RAIL_HEIGHT,rear))
		for i in range(11):
			var z := lerpf(TURN_Z,rear,float(i)/10.0)
			_guard_beam(Vector3(x,y,z),Vector3(x,y+RAIL_HEIGHT,z))

	if connected_landing:
		return
	# Until a real upper-floor opening is installed, protect the isolated
	# upper landing on all three exposed edges. No implied floor exit.
	var upper_left := HIGH_X-CLEAR_WIDTH*.5+POST_THICKNESS*.5
	var upper_right := HIGH_X+CLEAR_WIDTH*.5-POST_THICKNESS*.5
	var upper_front := START_Z-LANDING_DEPTH+POST_THICKNESS*.5
	_guard_beam(Vector3(upper_left,FLOOR_HEIGHT+RAIL_HEIGHT,upper_front),Vector3(upper_right,FLOOR_HEIGHT+RAIL_HEIGHT,upper_front))
	for i in range(12):
		var px := lerpf(upper_left,upper_right,float(i)/11.0)
		_guard_beam(Vector3(px,FLOOR_HEIGHT,upper_front),Vector3(px,FLOOR_HEIGHT+RAIL_HEIGHT,upper_front))
	for px in [upper_left,upper_right]:
		_guard_beam(Vector3(px,FLOOR_HEIGHT+RAIL_HEIGHT,upper_front),Vector3(px,FLOOR_HEIGHT+RAIL_HEIGHT,START_Z))
		for i in range(11):
			var pz := lerpf(upper_front,START_Z,float(i)/10.0)
			_guard_beam(Vector3(px,FLOOR_HEIGHT,pz),Vector3(px,FLOOR_HEIGHT+RAIL_HEIGHT,pz))

func _guard_beam(a: Vector3,b: Vector3) -> void:
	var direction := b-a
	var body := StaticBody3D.new()
	body.name="Guard%03d"%_guard_index
	_guard_index+=1
	body.position=(a+b)*.5
	# Align a box's local Y with the beam. Avoid a collinear up vector.
	var axis := direction.normalized()
	var cross := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT))<.98 else Vector3.BACK
	var z := cross.cross(axis).normalized()
	body.basis=Basis(axis.cross(z).normalized(),axis,z)
	var size := Vector3(POST_THICKNESS,direction.length(),POST_THICKNESS)
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=size
	hit.shape=shape
	body.add_child(hit)
	var view := MeshInstance3D.new()
	view.name="Surface"
	view.mesh=_shared_box(size)
	view.material_override=_rail_material
	body.add_child(view)
	_rails.add_child(body)
