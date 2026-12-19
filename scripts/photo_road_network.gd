extends Node3D
## Both city batches, the regional decks and standing water use one finish.
## No collisions, runtime fetches, lights, animated effects or per-frame work.
const Plan = preload("res://scripts/world_plan.gd")
const FINISH = preload("res://shaders/city_road_puddles.gdshader")
var asphalt := ShaderMaterial.new()
const ROOT = "res:" + "//assets/pbr/asphalt_02/asphalt_02_"
const HALF = 7.0
const EDGE = 245.0
const Y = 0.008
const TILE_METRES = 3.0
const SHOULDER = 5.70
const CROSSING_CLEARANCE = 14.15
var _dry: Array[Rect2] = []
var _damp: Array[Rect2] = []

func _ready() -> void:
	var albedo := load(ROOT+"diff_2k.jpg") as Texture2D
	var normal := load(ROOT+"nor_gl_2k.png") as Texture2D
	var rough := load(ROOT+"rough_2k.png") as Texture2D
	if albedo==null or normal==null or rough==null:
		push_error("Photo road network requires the bundled CC0 Asphalt 02 scan")
		return
	var radius: int = Plan.GRID_RADIUS
	var step: float = Plan.BLOCK_SIZE
	# Tile the road union without overlapping perpendicular asphalt strips.
	for x in range(-radius,radius+1):
		for z in range(-radius,radius+1):
			_rect(_dry,x*step-HALF,x*step+HALF,z*step-HALF,z*step+HALF)
	for index in range(-radius,radius+1):
		var axis := index*step
		for along in range(-radius,radius):
			var low := along*step
			var high := low+step
			_segment(axis,low,high,false)
			_segment(axis,low,high,true)
		for horizontal in [false,true]:
			_strip(_dry,axis,-EDGE,-radius*step-HALF,-HALF,HALF,horizontal)
			_strip(_dry,axis,radius*step+HALF,EDGE,-HALF,HALF,horizontal)
	asphalt.shader = FINISH
	asphalt.set_shader_parameter(&"bitumen_color", albedo)
	asphalt.set_shader_parameter(&"bitumen_normal", normal)
	asphalt.set_shader_parameter(&"bitumen_roughness", rough)
	_build("DryPhotographicAsphalt",_dry)
	_build("DampPhotographicGutters",_damp)

func _rect(target: Array[Rect2],x0:float,x1:float,z0:float,z1:float) -> void:
	target.append(Rect2(x0,z0,x1-x0,z1-z0))

func _strip(target:Array[Rect2],axis:float,lo:float,hi:float,side0:float,side1:float,horizontal:bool) -> void:
	if horizontal:
		_rect(target,lo,hi,axis+side0,axis+side1)
	else:
		_rect(target,axis+side0,axis+side1,lo,hi)

func _segment(axis:float,lo:float,hi:float,horizontal:bool) -> void:
	var first := lo+CROSSING_CLEARANCE
	var last := hi-CROSSING_CLEARANCE
	_strip(_dry,axis,lo+HALF,first,-HALF,HALF,horizontal)
	_strip(_dry,axis,last,hi-HALF,-HALF,HALF,horizontal)
	_strip(_dry,axis,first,last,-SHOULDER,SHOULDER,horizontal)
	_strip(_damp,axis,first,last,-HALF,-SHOULDER,horizontal)
	_strip(_damp,axis,first,last,SHOULDER,HALF,horizontal)

# UV2.x is signed crossfall from centre (0) to either edge (+/-1). UV2.y
# eases out the shoulder and tire tracks on approach to an open crossing.
# Sample at construction so curved regional decks can use their own section.
static func section_uv(at: Vector3, horizontal: bool) -> Vector2:
	var side := at.z if horizontal else at.x
	var along := at.x if horizontal else at.z
	var offset := side - snappedf(side,Plan.BLOCK_SIZE)
	var station := absf(along - snappedf(along,Plan.BLOCK_SIZE))
	return Vector2(offset / HALF, smoothstep(HALF,CROSSING_CLEARANCE,station))

func _build(label:String,rects:Array[Rect2]) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var section := PackedVector2Array()
	var tangents := PackedFloat32Array()
	for rect in rects:
		var center := rect.get_center()
		var delta := (center - center.snapped(Vector2.ONE * Plan.BLOCK_SIZE)).abs()
		var horizontal := delta.x > delta.y
		var a := Vector3(rect.position.x,Y,rect.position.y)
		var b := Vector3(rect.end.x,Y,rect.position.y)
		var c := Vector3(rect.end.x,Y,rect.end.y)
		var d := Vector3(rect.position.x,Y,rect.end.y)
		# Godot uses clockwise front faces; cross product must oppose UP.
		# Otherwise the default back-face culling exposes the tiled foundation.
		for p in [a,b,c,a,c,d]:
			vertices.append(p)
			normals.append(Vector3.UP)
			uv.append(Vector2(p.x,p.z)/TILE_METRES)
			section.append(section_uv(p,horizontal))
			tangents.append_array(PackedFloat32Array([1.0,0.0,0.0,-1.0]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = section
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.material_override = asphalt
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func set_surface_film(film: float) -> void:
	asphalt.set_shader_parameter(&"surface_film", clampf(film,0.,1.))

func rectangles() -> Array[Rect2]:
	var all := _dry.duplicate()
	all.append_array(_damp)
	return all
