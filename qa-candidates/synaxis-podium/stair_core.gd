extends Node3D
## Isolated architectural stair study for the 6 x 6 m staff core.
## Geometry and collision share dimensions; never part of production exports.
const FLOOR_HEIGHT = 3.65
const RISERS_PER_FLIGHT = 11
const RISE = FLOOR_HEIGHT / (2.0*RISERS_PER_FLIGHT)
const GOING = .28
const CLEAR_WIDTH = 1.5
const LANDING_DEPTH = 1.5
const CORE_ORIGIN = Vector3(0,0,24)
const LOW_X = 1.05
const HIGH_X = 2.85
const START_Z = 1.5
const TURN_Z = START_Z + (RISERS_PER_FLIGHT-1)*GOING
var _material: StandardMaterial3D

func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color("92908b")
	_material.roughness = .85
	# The two flights rise in opposite directions. Each has ten treads
	# followed by its landing, with 11 uniform risers per flight.
	for i in range(RISERS_PER_FLIGHT-1):
		var low_y := float(i+1)*RISE
		var high_y := FLOOR_HEIGHT*.5+float(i+1)*RISE
		_step("Lower%02d"%i,LOW_X,START_Z+(float(i)+.5)*GOING,low_y)
		_step("Upper%02d"%i,HIGH_X,TURN_Z-(float(i)+.5)*GOING,high_y)
	_deck("HalfLanding",Vector3((LOW_X+HIGH_X)*.5,FLOOR_HEIGHT*.5,TURN_Z+LANDING_DEPTH*.5),Vector2(HIGH_X-LOW_X+CLEAR_WIDTH,LANDING_DEPTH))
	_deck("UpperLanding",Vector3(HIGH_X,FLOOR_HEIGHT,START_Z-LANDING_DEPTH*.5),Vector2(CLEAR_WIDTH,LANDING_DEPTH))
	# Existing ground slab belongs to podium. No ceiling or upper floor
	# outside the upper landing until the next level is authored.

func _step(id: String,x: float,z: float,top: float) -> void:
	# 180 mm structural tread thickness; riser faces join the next tread.
	_deck(id,Vector3(x,top,z),Vector2(CLEAR_WIDTH,GOING))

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
	var mesh := BoxMesh.new()
	mesh.size=size
	view.mesh=mesh
	view.material_override=_material
	body.add_child(view)
	add_child(body)
