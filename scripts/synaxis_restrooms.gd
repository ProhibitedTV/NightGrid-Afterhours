extends Node3D
const Finishes = preload("res://scripts/synaxis_architecture.gd")
## Physical washrooms with privacy stalls, original fixtures and an optional
## one-shot corporate facilities encounter. No identity or hygiene simulation.
const OFFSET=Vector3(-5.8,0,-9.5)
const MEN = "men"
const WOMEN = "women"
const BASIN_RIM_HEIGHT = .86
const BASIN_SIZE = Vector3(.46,.18,.54)
const WALL_INSIDE_X = 2.30
const CENTERS = {MEN:Vector3(-1.15,1.15,7.35),WOMEN:Vector3(1.15,1.15,7.35)}
const WALL_EDGES = [
	[Vector2(-2.35,6.25),Vector2(-2.35,9.76)],
	[Vector2(2.35,6.25),Vector2(2.35,9.76)],
	[Vector2(0,6.25),Vector2(0,9.76)],
	[Vector2(-2.35,6.25),Vector2(-1.82,6.25)],
	[Vector2(-.48,6.25),Vector2(0,6.25)],
	[Vector2(0,6.25),Vector2(.48,6.25)],
	[Vector2(1.82,6.25),Vector2(2.35,6.25)],
	[Vector2(-2.35,9.76),Vector2(2.35,9.76)]
]
const MEN_DIALOGUE = "DEV (FROM A CLOSED STALL): Did they fix the extractor fan?\nARJUN: No. Facilities classified the smell as a non-blocking defect.\nDEV: I came from Bengaluru on an H-1B to work on distributed systems. This is the worst distributed system I've ever encountered.\nARJUN: I told HR the appreciation-day pizza was expired. They asked me to be more culturally sensitive to the catering budget.\nVOICE FROM NEXT STALL: PLEASE OPEN A WINDOW.\nFACILITIES DISPLAY: AIR QUALITY WITHIN ACCEPTABLE BUSINESS PARAMETERS."
const WOMEN_DIALOGUE = "FACILITIES TERMINAL: Are you entering the women's restroom? Do you identify as a woman now?\nPLAYER: I was looking for the sink.\nTERMINAL: Your answer has been forwarded to People Experience.\nPLAYER: Can I just wash my hands?\nTERMINAL: Please complete the inclusive facilities training module. Estimated time: 47 minutes.\nEMPLOYEE: Ignore it. They installed that thing instead of fixing the soap dispenser."
var _seen: Dictionary = {}
var _active := false
var _haze: GPUParticles3D
var _materials: Dictionary = {}

func _ready() -> void:
	for edge in WALL_EDGES:
		var a: Vector2=edge[0]
		var b: Vector2=edge[1]
		var center: Vector2=(a+b)*.5
		var length: Vector2=(b-a).abs()
		_box("Partition",Vector3(center.x,1.675,center.y),Vector3(maxf(length.x,.10),3.35,maxf(length.y,.10)),"plaster",true)
		_install_washroom_tile(center,length)
	for id in [MEN,WOMEN]:
		var x: float=CENTERS[id].x
		_box("DoorHeader",Vector3(x,2.90,6.25),Vector3(1.34,.90,.12),"metal",true)
		Finishes.nameplate(self,id.capitalize()+"RestroomSign",id.to_upper()+" / RESTROOM",Vector3(x,2.95,6.17),PI,Vector2(1.13,.20))
		_box("FloorMat",Vector3(x,.009,7.8),Vector3(1.9,.012,2.6),"floor")
		# Shared bathroom partition with two individually shut stalls in each room.
		for dx in [-.52,.52]:
			_box("ClosedStall",Vector3(x+dx,1.19,8.52),Vector3(.96,1.9,.07),"stall",true)
			_box("StallLatch",Vector3(x+dx+.27,1.03,8.475),Vector3(.11,.045,.04),"metal")
			_box("OccupiedIndicator",Vector3(x+dx-.27,1.03,8.475),Vector3(.07,.05,.02),"red")
			_box("StallFoot",Vector3(x+dx,.14,8.52),Vector3(.07,.28,.07),"metal")
		_box("StallDivider",Vector3(x,1.17,9.14),Vector3(.065,1.94,1.2),"stall",true)
		_build_washstation(id)
		# Door hardware and functional ventilation rather than floating props.
		_box("ExtractorGrille",Vector3(x,3.325,8.88),Vector3(.48,.025,.34),"metal")
		for slat in range(6):
			_box("GrilleSlot",Vector3(x-.18+slat*.072,3.309,8.88),Vector3(.025,.008,.28),"floor")
	_build_haze()

# Tile belongs on the wet-room side only. The office-facing enclosure
# is painted drywall, not a high-frequency tile grid extending into the hall.
func _install_washroom_tile(center: Vector2,length: Vector2) -> void:
	var sides: Array[float] = []
	var vertical := length.y>length.x
	if vertical:
		if is_zero_approx(center.x):
			sides=[-1.0,1.0]
		else:
			sides=[-signf(center.x)]
	else:
		sides=[1.0 if center.y<8.0 else -1.0]
	for side in sides:
		var at := Vector3(center.x,.825,center.y)
		var size := Vector3(maxf(length.x-.02,.008),1.65,.008)
		if vertical:
			at.x+=side*.054
			size=Vector3(.008,1.65,maxf(length.y-.02,.008))
		else:
			at.z+=side*.054
		_box("WetRoomTile",at,size,"tile")

func _build_washstation(id: String) -> void:
	var side: float = -1.0 if id==MEN else 1.0
	var prefix := id.capitalize()
	var x := side*(WALL_INSIDE_X-BASIN_SIZE.x*.5)
	var z := 7.46
	var rim := BASIN_RIM_HEIGHT
	# Recessed bowl: a base below the rim and four ceramic rim members,
	# not a dark rectangle painted onto a solid block.
	_box(prefix+"BasinBase",Vector3(x,rim-.16,z),Vector3(.46,.04,.54),"porcelain")
	for dx in [-.205,.205]:
		_box(prefix+"BasinSide",Vector3(x+dx,rim-.07,z),Vector3(.05,.14,.54),"porcelain")
	for dz in [-.245,.245]:
		_box(prefix+"BasinEnd",Vector3(x,rim-.07,z+dz),Vector3(.36,.14,.05),"porcelain")
	_box(prefix+"Drain",Vector3(x,rim-.137,z),Vector3(.055,.006,.055),"metal")
	# One conservative physical envelope; no additional aisle obstacle.
	var body := StaticBody3D.new()
	body.name = prefix+"BasinCollision"
	body.position = Vector3(x,rim-BASIN_SIZE.y*.5,z)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = BASIN_SIZE
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	# Wall bracket and trap physically connect the bowl to the substrate.
	_box(prefix+"BasinBracket",Vector3(side*2.20,.64,z),Vector3(.20,.12,.34),"metal")
	_box(prefix+"WastePipe",Vector3(x,.59,z),Vector3(.045,.22,.045),"metal")
	_box(prefix+"WasteReturn",Vector3(side*2.18,.49,z),Vector3(.23,.045,.045),"metal")
	# Faucet projects from the wall-side rim toward the bowl, mirrored.
	_box(prefix+"Tap",Vector3(side*2.267,rim+.08,z),Vector3(.06,.16,.06),"metal")
	_box(prefix+"TapSpout",Vector3(side*2.16,rim+.15,z),Vector3(.22,.04,.055),"metal")
	_box(prefix+"TapSensor",Vector3(side*2.065,rim+.123,z),Vector3(.022,.012,.025),"floor")
	# The back of the framed mirror touches the actual inner wall at x=±2.30.
	_box(prefix+"MirrorFrame",Vector3(side*2.282,1.49,z),Vector3(.036,.84,.68),"metal")
	_box(prefix+"Mirror",Vector3(side*2.259,1.49,z),Vector3(.010,.78,.62),"mirror")
	_box(prefix+"SoapDispenser",Vector3(side*2.235,1.07,z+.41),Vector3(.13,.20,.14),"porcelain")
	_box(prefix+"TowelDispenser",Vector3(side*2.235,1.27,z-.53),Vector3(.13,.32,.28),"metal")
	_box(prefix+"TowelSlot",Vector3(side*2.163,1.15,z-.53),Vector3(.012,.035,.20),"floor")

func _mat(key: String) -> StandardMaterial3D:
	if not _materials.has(key):
		var colors := {"tile":"7f8b8e","floor":"4a5a60","metal":"a7b3b7","stall":"58676e","porcelain":"dce5e1","mirror":"6a8996","red":"c86b61"}
		var mat := StandardMaterial3D.new()
		mat.albedo_color=Color(colors[key])
		mat.roughness=.35 if key in ["metal","mirror","porcelain"] else .78
		mat.metallic=.55 if key in ["metal","mirror"] else 0.0
		_materials[key]=mat
	return _materials[key]

func _box(id: String,at: Vector3,size: Vector3,key: String,solid: bool=false) -> void:
	var node := MeshInstance3D.new()
	node.name=id
	node.position=at
	var mesh := BoxMesh.new()
	mesh.size=size
	node.mesh=mesh
	if key=="tile" or key=="plaster":
		node.material_override=Finishes.surface("Tile" if key=="tile" else "Drywall")
	else:
		node.material_override=_mat(key)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if solid:
		var body := StaticBody3D.new()
		body.position=at
		var shape := BoxShape3D.new()
		shape.size=size
		var collider := CollisionShape3D.new()
		collider.shape=shape
		body.add_child(collider)
		add_child(body)

func _build_haze() -> void:
	# Small bounded soft sprites; only active near the men's washroom in prologue.
	var gradient := Gradient.new()
	gradient.colors=PackedColorArray([Color(.51,.78,.18,.32),Color(.35,.62,.13,0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient=gradient
	texture.width=64
	texture.height=64
	texture.fill=GradientTexture2D.FILL_RADIAL
	texture.fill_from=Vector2(.5,.5)
	texture.fill_to=Vector2(1,.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture=texture
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	var quad := QuadMesh.new()
	quad.size=Vector2(.65,.65)
	quad.material=mat
	var motion := ParticleProcessMaterial.new()
	motion.direction=Vector3(0,.45,-1)
	motion.spread=34
	motion.gravity=Vector3(0,.16,0)
	motion.initial_velocity_min=.12
	motion.initial_velocity_max=.35
	motion.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents=Vector3(.82,.025,.03)
	motion.scale_min=.55
	motion.scale_max=1.25
	_haze=GPUParticles3D.new()
	_haze.name="ExtractorHaze"
	_haze.position=Vector3(-1.15,.30,8.43)
	_haze.amount=24
	_haze.lifetime=3.5
	_haze.process_material=motion
	_haze.draw_pass_1=quad
	_haze.visibility_aabb=AABB(Vector3(-1.4,-.3,-2),Vector3(2.8,2.4,2.5))
	_haze.emitting=false
	_haze.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_haze)

func begin_visit() -> void:
	_seen.clear()
	_active=true

func end_visit() -> void:
	_active=false
	_haze.emitting=false

func encounter(at: Vector3) -> String:
	if not _active or not at.is_finite():
		return ""
	# Require actual interior occupancy beyond the doorway, not wall proximity.
	for id in [MEN,WOMEN]:
		var center: Vector3=CENTERS[id]
		if absf(at.x-center.x)<.91 and at.z>6.85 and at.z<8.36 and absf(at.y-center.y)<.8 and not _seen.has(id):
			_seen[id]=true
			return id
	return ""

func update_effects(at: Vector3) -> void:
	var active := _active and at.is_finite() and absf(at.x-CENTERS[MEN].x)<.91 and at.z>6.85 and at.z<8.36 and absf(at.y-1.15)<.8
	if _haze.emitting!=active:
		_haze.emitting=active
