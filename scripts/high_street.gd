extends RefCounted
## Instanced imported street kit, shared by settlement fronts and active rooms.
const Library = preload("res://assets/models/nightgrid/high_street/street.glb")
const Mats = preload("res://scripts/material_library.gd")
const TEXTURES = "res://assets/models/nightgrid/crane_gear/textures/"
static var _sources := {}
static var _models := {}
static var _materials := {}
static var _facades := {}

static func _finish(source: StandardMaterial3D, variant: int) -> Material:
	var name := source.resource_name
	var key := name+str(variant) if name in ["Kiln","Plaster","Awning","Upholstery","Opal"] else name
	if _materials.has(key):
		return _materials[key]
	var mat := source.duplicate() as StandardMaterial3D
	var map := str({"Kiln":"brick","Slate":"roof","Gunmetal":"steel"}.get(name,""))
	if not map.is_empty():
		mat.albedo_texture=load(TEXTURES+map+"_base_1k.jpg")
		mat.normal_texture=load(TEXTURES+map+"_normal_1k.jpg")
		mat.roughness_texture=load(TEXTURES+map+"_arm_1k.png")
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.normal_enabled=true
		mat.normal_scale=.71
		mat.roughness=.89
		mat.albedo_color=([Color("ecb295"),Color("bcafa8"),Color("edf2e8")][variant] if name=="Kiln" else Color("838c94"))
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	elif name=="Plaster":
		mat=Mats.surface("PHOTO_SIDEWALK",[Color("dcceae"),Color("a6c7c6"),Color("d1b2a3")][variant]).duplicate()
		mat.uv1_scale=Vector3.ONE*1.4
	elif name=="Laminated":
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color=Color(.31,.51,.62,.31)
		mat.cull_mode=BaseMaterial3D.CULL_BACK
		mat.clearcoat_enabled=true
		mat.clearcoat=.72
	elif name=="BlueGlass":
		mat.clearcoat_enabled=true
		mat.clearcoat=.75
	elif name=="Upholstery" or name=="Awning":
		mat.albedo_color=[Color("73392b"),Color("116366"),Color("455065")][variant]
	elif name=="Opal":
		mat.emission_enabled=true
		mat.emission=[Color("ffbb75"),Color("ffdfaa"),Color("9dc9d0")][variant]
		mat.emission_energy_multiplier=1.32
	_materials[key]=mat
	return mat

static func mesh_for(label: String,variant: int) -> Mesh:
	var key := label+str(variant)
	if not _models.has(key):
		if _sources.is_empty():
			var scene := Library.instantiate()
			for item in scene.get_children():
				if item is MeshInstance3D:
					_sources[str(item.name)] = item.mesh
			scene.free()
		var source: Mesh = _sources[label]
		var mesh := source.duplicate() as Mesh
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i,_finish(source.surface_get_material(i),variant))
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
	if label in ["Lodge","Foundry","Arcade","Stall"]:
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
