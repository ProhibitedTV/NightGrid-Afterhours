extends "res://scripts/tideway_pier.gd"
## One original pull-in kit. Metres relative to the parking datum.
const Art=preload("res://assets/models/nightgrid/relay_charge/relay_charge.glb")
const Finish=preload("res://scripts/high_street.gd")
const SITES=[Vector2(-203,19),Vector2(29,193)]
const NAMES=["Pier Nine","Southworks"]
const TOP=.187
var lamps: Array[OmniLight3D]=[]
var site: int
var space:=PhysicsShapeQueryParameters3D.new()
var _clock

func install(game,index: int) -> void:
	site=index
	_clock=game.day_night
	name="Relay"+str(index)
	position=Vector3(SITES[index].x,TOP,SITES[index].y)
	game.add_child(self)

func _ready() -> void:
	var kit:=Art.instantiate()
	add_child(kit)
	for part: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end=170.
		part.visibility_range_end_margin=15.
		for i in part.mesh.get_surface_count():
			var mat:=part.mesh.surface_get_material(i)
			if mat.resource_name in ["Opal","Gunmetal","BlueGlass"]:
				part.set_surface_override_material(i,Finish._finish(mat,2))
		if part.name=="Relay":
			part.create_trimesh_collision()
		else:
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Make the pad a single swept surface, with bevels down to the same
	# -8 cm foundation at all edges. Paint never enters the collision mesh.
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_batches[WALK]=tool
	var zs: Array[float]=[-13.9,-11.08,6.,9.]
	var xs: Array[float]=[-5.65,-3.77,3.96,5.65]
	for i in 3:
		for j in 3:
			var v: Array[Vector3]=[]
			for corner in [Vector2i(i,j),Vector2i(i,j+1),Vector2i(i+1,j+1),Vector2i(i+1,j)]:
				var height:=0. if corner.x in [1,2] and corner.y in [1,2] else -.08-TOP
				v.append(Vector3(xs[corner.x],height,zs[corner.y]))
			_quad(WALK,v[0],v[1],v[2],v[3],Vector3.UP)
	tool.generate_tangents()
	tool.index()
	var pavement:=MeshInstance3D.new()
	pavement.mesh=tool.commit()
	pavement.material_override=Materials.surface("CONCRETE",Color("525b61"))
	add_child(pavement)
	pavement.create_trimesh_collision()
	_batches.clear()
	for side: float in [-1.,1.]:
		var text:=Label3D.new()
		text.text="R E L A Y     /     "+NAMES[site].to_upper()+"     •     EV"
		text.rotation.y=PI if side<0. else 0.
		text.position=Vector3(.18,4.18,side*4.57)
		text.font_size=48
		text.pixel_size=.0055
		text.outline_size=4
		text.no_depth_test=false
		text.modulate=Color("afffed")
		text.visibility_range_end=95
		add_child(text)
		var light:=OmniLight3D.new()
		light.position=Vector3(0.,3.4,side*2.)
		light.light_color=Color("cefff3")
		light.omni_range=7.
		light.distance_fade_enabled=true
		light.distance_fade_begin=40.
		light.distance_fade_length=20.
		add_child(light)
		lamps.append(light)
	light_for(_clock.hour)
	var shape:=BoxShape3D.new()
	shape.size=Vector3(3.81,2.8,8.58)
	space.shape=shape
	space.transform=Transform3D(Basis.IDENTITY,position+Vector3.UP*1.53)
	space.collision_mask=1

func light_for(hour: float) -> void:
	var level: float=_clock._daylight(fposmod(hour,24.))
	for lamp in lamps:
		lamp.light_energy=lerpf(2.85,.21,level)

func nearby(car: Node3D) -> bool:
	return position.distance_squared_to(car.global_position)<8.*8.

func aligned(car: Node3D) -> bool:
	var offset:=car.global_position-position
	return absf(offset.x)<=.54 and absf(offset.z)<=1.24 and offset.y>.25 and offset.y<1.65 and absf(car.global_basis.z.z)>=.983

func clear_for(car: CollisionObject3D) -> bool:
	space.exclude=[car.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(space,1).is_empty()
