extends Node3D
## The original sixteen street stations now collect water in wheel ruts or
## just inside the solid edge line, instead of straddling the painted crown.
const Road = preload("res://scripts/photo_road_network.gd")
const SEGMENTS = 20
const HEIGHT = Road.Y + .006
# X, Z and the two shoreline radii in metres. Long axis follows traffic.
const PATCHES = [
	Vector4(-168.05,-145,.57,2.87), Vector4(-120.05,-88,.32,1.68),
	Vector4(-63.92,-23,.61,2.35), Vector4(5.97,-34,.56,3.24),
	Vector4(52.19,-88,.70,1.94), Vector4(113.54,-33,.27,2.38),
	Vector4(179.73,-88,.74,2.18), Vector4(-179.91,88,.61,2.96),
	Vector4(-118.45,145,.31,1.85), Vector4(-52.02,88,.53,2.73),
	Vector4(-5.79,91,.70,1.92), Vector4(53.95,146,.28,2.27),
	Vector4(121.84,88,.65,2.64), Vector4(168.02,147,.56,2.21),
	Vector4(-34,-121.92,3.31,.56), Vector4(91,118.44,1.86,.31)
]
var _batch: MeshInstance3D

func _ready() -> void:
	_batch = make_batch(get_node("../PhotoRoadNetwork") as Road, PATCHES)
	add_child(_batch)

static func make_batch(road: Road, patches: Array, crossing := false) -> MeshInstance3D:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in patches.size():
		var site: Vector4 = patches[index]
		var center := Vector3(site.x,HEIGHT,site.y)
		for segment in SEGMENTS:
			var first := _shoreline(TAU * float(segment) / SEGMENTS, index, site.z, site.w)
			var second := _shoreline(TAU * float(segment + 1) / SEGMENTS, index, site.z, site.w)
			# Godot's clockwise upward-facing triangles match PhotoRoadNetwork.
			for point in [Vector3.ZERO, first, second]:
				var at: Vector3 = center + point
				builder.set_normal(Vector3.UP)
				builder.set_uv(Vector2(at.x, at.z) / Road.TILE_METRES)
				# Negative Y encodes the radial falloff (-1 core, -2 rim).
				var side := 0.0 if crossing else Road.section_uv(at, site.z > site.w).x
				builder.set_uv2(Vector2(side, -1.0 if point == Vector3.ZERO else -2.0))
				builder.set_tangent(Plane(1, 0, 0, -1))
				builder.add_vertex(at)
	var batch := MeshInstance3D.new()
	batch.name = "WeatherPuddleBatch"
	batch.mesh = builder.commit()
	batch.material_override = road.asphalt
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.hide()
	return batch

func set_surface_film(film: float) -> void:
	if is_instance_valid(_batch):
		_batch.visible = film > .06

static func _shoreline(angle: float, index: int, radius_x: float, radius_z: float) -> Vector3:
	var wave := .84 + sin(angle * 3.0 + float(index) * .83) * .095
	wave += sin(angle * 7.0 - float(index) * .47) * .047
	wave += cos(angle * 11.0 + float(index) * .19) * .025
	return Vector3(cos(angle) * radius_x * wave, 0.0, sin(angle) * radius_z * wave)

func patch_count() -> int:
	return PATCHES.size() if is_instance_valid(_batch) else 0
