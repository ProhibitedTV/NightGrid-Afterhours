extends RefCounted
## Instanced imported street kit, shared by settlement fronts and active rooms.
const Library = preload("res://assets/models/nightgrid/high_street/street.glb")
const TEXTURES = "res://assets/models/nightgrid/crane_gear/textures/"
const SERVICE_LANE = "res://assets/models/nightgrid/high_street/service_lane.glb"
const PROFILES = ["Exchange","MachineHall","Research","AirPlant","Duplex","Residence"]
const PLASTER = "res://assets/pbr/synaxis_architecture/" + "white_plaster_02_"
const WALNUT = "res://assets/pbr/synaxis_breakroom/" + "black_walnut_veneer_02_"
static var _sources := {}
static var _models := {}
static var _materials := {}
static var _facades := {}
static var _windows: Array[ShaderMaterial] = []
const RoomShader = preload("res://shaders/high_street_lights.gdshader")
const TONES = [Color("ffbb75"),Color("ffdfaa"),Color("9dc9d0")]
# Local glass courses from author_high_street and author_service_lane.
const FLATS = Vector4(2.088,3.09,.83,1.903)
const COURSES = {
	"Duplex":FLATS, "Residence":FLATS,
	"Research":Vector4(1.573,3.96,4.72,2.74),
	"Exchange":Vector4(3.225,6.,5.31,4.51)
}
static var _night := 0.0

# The three shared exterior finishes follow the existing practical light
# clock. Keep indoor lamps, Relay and illuminated counter stock independent.
static func set_window_level(night: float) -> void:
	if night == _night:
		return
	_night = night
	for mat in _windows:
		mat.set_shader_parameter("power",.74 * _night)

static func _finish(source: StandardMaterial3D, variant: int, exterior := false) -> Material:
	var name := source.resource_name
	var key := name+str(variant) if name in ["Kiln","Plaster","Awning","Upholstery","Opal"] else name
	if exterior and name == "Opal":
		key = "Window"+str(variant)
	elif exterior and name in ["BlueGlass","Laminated"]:
		key = "Street"+name
	if _materials.has(key):
		return _materials[key]
	if exterior and name=="Opal":
		var pane := ShaderMaterial.new()
		pane.shader = RoomShader
		pane.set_shader_parameter("lamp",TONES[variant])
		pane.set_shader_parameter("power",.74*_night)
		_windows.append(pane)
		_materials[key]=pane
		return pane
	var mat := source.duplicate() as StandardMaterial3D
	var map := str({"Kiln":"brick","Slate":"roof","Gunmetal":"steel"}.get(name,""))
	if not map.is_empty() or name in ["Oak","Veneer","Plaster"]:
		if map.is_empty():
			# High Street's planar UVs advance .33 tiles/m. Use the 1 m
			# plaster scan and a 1.5 m veneer repeat on that same UV set.
			var plaster := name=="Plaster"
			var root := PLASTER if plaster else WALNUT
			mat.albedo_texture=load(root+"diff_1k.jpg")
			mat.normal_texture=load(root+"nor_gl_1k.jpg")
			mat.roughness_texture=load(root+"arm_1k.jpg")
			mat.uv1_scale=Vector3.ONE / (.33 * (1. if plaster else 1.5))
			mat.albedo_color=([Color("e6ddc8"),Color("c1d2cf"),Color("e5ccc0")][variant] if plaster else Color.WHITE)
		else:
			mat.albedo_texture=load(TEXTURES+map+"_base_1k.jpg")
			mat.normal_texture=load(TEXTURES+map+"_normal_1k.jpg")
			mat.roughness_texture=load(TEXTURES+map+"_arm_1k.png")
			mat.albedo_color=([Color("ecb295"),Color("bcafa8"),Color("edf2e8")][variant] if name=="Kiln" else Color("838c94"))
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.ao_enabled=true
		mat.ao_texture=mat.roughness_texture
		mat.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.normal_enabled=true
		mat.normal_scale=.43 if name=="Plaster" else .71
		mat.roughness=.89
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	elif name=="Laminated":
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color=Color(.31,.51,.62,.31)
		mat.cull_mode=BaseMaterial3D.CULL_BACK
		mat.clearcoat_enabled=true
		mat.clearcoat=.72
		if exterior:
			mat.clearcoat=.25
			mat.clearcoat_roughness=.24
			mat.albedo_color=Color(.26,.36,.38,.16)
			mat.roughness=.19
	elif name=="BlueGlass":
		mat.clearcoat_enabled=true
		mat.clearcoat=.75
		if exterior:
			mat.metallic=.02
			mat.clearcoat=.24
			mat.roughness=.21
	elif name=="Upholstery" or name=="Awning":
		mat.albedo_color=[Color("73392b"),Color("116366"),Color("455065")][variant]
	elif name=="Opal":
		mat.emission_enabled=true
		mat.emission=TONES[variant]
		mat.emission_energy_multiplier=1.32
	_materials[key]=mat
	return mat

static func mesh_for(label: String,variant: int) -> Mesh:
	var key := label+str(variant)
	if not _models.has(key):
		if not _sources.has(label):
			# Keep the regional library out of ordinary campaign rooms.
			var packed := (load(SERVICE_LANE) as PackedScene) if label in PROFILES else Library
			var scene := packed.instantiate()
			for item in scene.get_children():
				if item is MeshInstance3D:
					_sources[str(item.name)] = item.mesh
			scene.free()
		var source: Mesh = _sources[label]
		var mesh := source.duplicate() as Mesh
		var exterior := label in PROFILES or label in ["Lodge","Foundry","Arcade"]
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i,_finish(source.surface_get_material(i),variant,exterior))
		_models[key]=mesh
	return _models[key]

static func put(owner: Node3D, label: String, pos: Vector3, yaw := 0.0, variant := 0) -> Node3D:
	var anchor := StaticBody3D.new()
	anchor.name=label
	anchor.position=pos
	anchor.rotation.y=yaw
	owner.add_child(anchor,true)
	var view:=MeshInstance3D.new()
	view.mesh=mesh_for(label,variant)
	view.visibility_range_end=145
	view.visibility_range_end_margin=10
	view.name="Model"
	anchor.add_child(view)
	if label in PROFILES or label in ["Lodge","Foundry","Arcade","Stall"]:
		if label not in ["Stall","AirPlant","MachineHall"]:
			view.set_instance_shader_parameter("bay",COURSES.get(label,Vector4(2.65,3.10,4.475,1.958)))
		# Collide with the actual recessed shopfront, including the entrance
		# piers and porch ceiling. Reuse one shape per profile.
		if not _facades.has(label):
			var shell := view.mesh.create_trimesh_shape() as ConcavePolygonShape3D
			shell.backface_collision=true
			_facades[label]=shell
		var wall:=CollisionShape3D.new()
		wall.shape=_facades[label]
		anchor.add_child(wall)
		view.visibility_range_end=850 if label!="Stall" else 210
		view.visibility_range_end_margin=32
	elif label not in ["Coffer","Pendant"]:
		var bounds := view.mesh.get_aabb()
		var shape := BoxShape3D.new()
		shape.size=bounds.size
		var collision := CollisionShape3D.new()
		collision.position=bounds.get_center()
		collision.shape=shape
		anchor.add_child(collision)
	return anchor

static func spot(owner: Node3D, at: Vector3, tone: Color, energy: float) -> void:
	var lamp:=OmniLight3D.new()
	lamp.position=at
	lamp.light_color=tone
	lamp.light_energy=energy
	lamp.omni_range=5.2
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=27.
	lamp.distance_fade_length=13.
	owner.add_child(lamp)
