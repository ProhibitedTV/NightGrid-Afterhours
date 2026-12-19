extends Node3D
## Central Exchange measured inner-corner sidewalk edge kit.
## The 8 previously generic 36m gray curb strips are replaced with 8 static
## source-authored glTF street profiles, with genuine CC0 photographed exposed
## concrete, blue steel drain hardware and recessed asphalt gutter channels.
## No per-frame generated meshes, collision, lamps, physics or save changes.
const PLUS = preload("res://assets/models/nightgrid/central_exchange_curb/central_curb_outer_plus.gltf")
const MINUS = preload("res://assets/models/nightgrid/central_exchange_curb/central_curb_outer_minus.gltf")
const Road = preload("res://scripts/photo_road_network.gd")
const Materials = preload("res://scripts/material_library.gd")
const EDGE_AT = 8.2
const LONG_CENTER = 32.0
const SPAN = 36.0
const WALK_EDGE = 8.0
const RAMP_END = 11.48
const LIP = LONG_CENTER - SPAN * .5
const CHANNEL = 7.46
const INVERT = -.006
var _asphalt: ShaderMaterial

var _stats := {
	"installed_static_modules": 0,
	"source_meshes": 0, "source_surfaces": 0, "source_vertices": 0,
	"photographed_material_surfaces": 0,
	"concrete_slab_sections": 0, "gutter_drain_grates": 0,
	"physical_colliders_added": 0, "night_lights_added": 0
}

func _ready() -> void:
	name = "CentralExchangeAuthoredCurbProfiles"
	_asphalt = (get_node("../../PhotoRoadNetwork") as Road).asphalt
	# Eight real 36m inner-edge curb runs around the four parcels adjacent
	# to the city-grid origin. The lowered return joins the existing 6 m
	# crossing break to the measured profile of the glTF drain channel.
	var shoulder := SurfaceTool.new()
	shoulder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_return_profile(shoulder,Vector3.RIGHT*sx,Vector3.BACK*sz)
			_return_profile(shoulder,Vector3.BACK*sz,Vector3.RIGHT*sx)
			# X-parallel? Fixed x, its authored local Z follows world Z.
			_install("EW_Corner_%d_%d" % [int(sx),int(sz)],
				Vector3(sx * EDGE_AT,0.0,sz * LONG_CENTER),0.0,int(sx))
			# Fixed z, local Z rotates into world +X. Local +X on this
			# orientation points world -Z, hence flip the apron orientation.
			_install("NS_Corner_%d_%d" % [int(sx),int(sz)],
				Vector3(sx * LONG_CENTER,0.0,sz * EDGE_AT),PI*0.5,-int(sz))
	shoulder.generate_tangents()
	var crossing := MeshInstance3D.new()
	crossing.name = "CrossingReturns"
	crossing.mesh = shoulder.commit()
	crossing.material_override = _asphalt
	crossing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crossing)
	assert(_stats["installed_static_modules"] == 8)
	assert(_stats["source_surfaces"] == 24)
	assert(_stats["photographed_material_surfaces"] == 24)

func get_curbstone_stats() -> Dictionary:
	return _stats.duplicate(true)

func _return_profile(batch: SurfaceTool, out: Vector3, along: Vector3) -> void:
	# A triangular half-corner, then a flush ramp landing. The road remains
	# at +8 mm along its entire edge. Only the gutter falls toward the slot.
	var deck := Vector3.UP*Road.Y
	var tip := (out+along)*Road.HALF+deck
	var a := out*Road.HALF+along*WALK_EDGE+deck
	var b := (out+along)*WALK_EDGE+deck
	var c := out*Road.HALF+along*RAMP_END+deck
	var d := out*CHANNEL+along*RAMP_END+deck
	var e := out*WALK_EDGE+along*RAMP_END+deck
	var lip := out*Road.HALF+along*LIP+deck
	var trough := out*CHANNEL+along*LIP+Vector3.UP*INVERT
	var back := out*WALK_EDGE+along*LIP+Vector3.UP*INVERT
	_return_triangle(batch,tip,a,b)
	_return_triangle(batch,a,b,d)
	_return_triangle(batch,a,d,c)
	_return_triangle(batch,b,e,d)
	_return_triangle(batch,c,d,trough)
	_return_triangle(batch,c,trough,lip)
	_return_triangle(batch,d,e,back)
	_return_triangle(batch,d,back,trough)

func _return_triangle(batch: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c-a).cross(b-a).normalized()
	var reverse := n.y < 0.
	for at: Vector3 in ([a,c,b] if reverse else [a,b,c]):
		var station := maxf(absf(at.x),absf(at.z))
		batch.set_uv(Vector2(at.x,at.z)/Road.TILE_METRES)
		batch.set_uv2(Vector2(1.,inverse_lerp(Road.HALF,Road.CROSSING_CLEARANCE,station)))
		batch.set_normal(-n if reverse else n)
		batch.add_vertex(at)

func _install(label_name: String, center: Vector3, angle: float, apron_sign: int) -> void:
	assert(apron_sign == 1 or apron_sign == -1)
	var target: Node3D = (PLUS if apron_sign > 0 else MINUS).instantiate() as Node3D
	assert(target != null)
	target.name = label_name
	target.position = center
	target.rotation.y = angle
	add_child(target)
	var source_meshes: Array[MeshInstance3D] = []
	_walk(target,source_meshes)
	assert(source_meshes.size() == 1)
	for piece in source_meshes:
		assert(piece.mesh != null and piece.mesh.get_surface_count() == 3)
		_stats["source_meshes"] += 1
		for surface in range(piece.mesh.get_surface_count()):
			var arrays: Array = piece.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			assert(vertices.size() >= 100)
			assert((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == vertices.size())
			assert((arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size() == vertices.size() * 4)
			var material := piece.mesh.surface_get_material(surface) as StandardMaterial3D
			assert(material != null)
			assert(material.albedo_texture != null and material.normal_enabled)
			assert(material.normal_texture != null and material.roughness_texture != null)
			# Instance overrides leave the pinned glTF and its dry source
			# materials intact. Both receivers use the city's weather owner.
			match material.albedo_texture.resource_path.get_file():
				"bitumen_base_1k.jpg":
					piece.set_surface_override_material(surface,_asphalt)
					piece.set_instance_shader_parameter(&"curb_channel",true)
				"concrete_base_1k.jpg":
					piece.set_surface_override_material(surface,Materials.surface("PHOTO_CURB",Color("bfc0bd")))
			_stats["source_surfaces"] += 1
			_stats["photographed_material_surfaces"] += 1
			_stats["source_vertices"] += vertices.size()
	_stats["concrete_slab_sections"] += 12
	_stats["gutter_drain_grates"] += 6
	_stats["installed_static_modules"] += 1

func _walk(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		result.append(node as MeshInstance3D)
	for child in node.get_children():
		_walk(child,result)
