extends RefCounted
## Bounded, deterministic deformation of the original authored ArrayMesh.
## Started only by damage events. Near impacts use the same math in one pass.
## Keep source topology, UVs, materials and the collision envelope intact.
static func vertex_delta(p: Vector3, end_sign: float, damage: float, end_offset: float = 0.0) -> Vector3:
	var strength := clampf(damage, 0.0, 1.0)
	var tip := smoothstep(1.80, 2.34, p.z * end_sign - end_offset)
	var fold := 0.72 + 0.28 * cos(p.x * 7.2 + p.y * 5.0)
	var crease := sin(p.x * 10.0 + p.y * 6.3)
	return Vector3(0.018 * crease, 0.065 * crease, -end_sign * 0.24 * fold) * tip * strength

static func _deform(vertices: PackedVector3Array, normals: PackedVector3Array, first: int, limit: int,
		end_sign: float, damage: float, end_offset: float) -> void:
	for j in range(first, limit):
		var p := vertices[j]
		if p.z * end_sign <= 1.799 + end_offset:
			continue
		var d := vertex_delta(p, end_sign, damage, end_offset)
		vertices[j] = p + d
		# Approximate the inverse-transpose normal transform using local
		# Jacobian columns of the same smooth displacement field.
		if j < normals.size():
			var h := 0.001
			var jac := Basis(
				Vector3.RIGHT + (vertex_delta(p + Vector3.RIGHT * h, end_sign, damage, end_offset) - d) / h,
				Vector3.UP + (vertex_delta(p + Vector3.UP * h, end_sign, damage, end_offset) - d) / h,
				Vector3.BACK + (vertex_delta(p + Vector3.BACK * h, end_sign, damage, end_offset) - d) / h)
			if absf(jac.determinant()) > 0.10:
				normals[j] = (jac.inverse().transposed() * normals[j]).normalized()

# One private work item per damaged body, never attached to the scene tree.
# Publish only the complete mesh. Front then rear matches the synchronous path.
var _source: ArrayMesh
var _result := ArrayMesh.new()
var _zones: Vector2
var _offset: float
var _surface := 0
var _arrays: Array = []
var _cursor := 0
var _vertices: PackedVector3Array
var _normals: PackedVector3Array

func _init(source: ArrayMesh, zones: Vector2, offset: float) -> void:
	_source = source
	_zones = zones
	_offset = offset

func advance(budget: int) -> ArrayMesh:
	while _surface < _source.get_surface_count():
		if _arrays.is_empty():
			_arrays = _source.surface_get_arrays(_surface)
			_vertices = _arrays[Mesh.ARRAY_VERTEX]
			_normals = _arrays[Mesh.ARRAY_NORMAL] if _arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			_cursor = 0
		var limit := mini(_vertices.size(), _cursor + budget)
		if _zones.x > .001:
			_deform(_vertices, _normals, _cursor, limit, -1.0, _zones.x, _offset)
		if _zones.y > .001:
			_deform(_vertices, _normals, _cursor, limit, 1.0, _zones.y, _offset)
		budget -= limit - _cursor
		_cursor = limit
		if limit < _vertices.size():
			return null
		_arrays[Mesh.ARRAY_VERTEX] = _vertices
		if not _normals.is_empty():
			_arrays[Mesh.ARRAY_NORMAL] = _normals
		_result.add_surface_from_arrays(_source.surface_get_primitive_type(_surface), _arrays)
		_result.surface_set_material(_surface, _source.surface_get_material(_surface))
		_result.surface_set_name(_surface, _source.surface_get_name(_surface))
		_surface += 1
		_arrays = []
		if budget <= 0:
			break
	return _result if _surface == _source.get_surface_count() else null

static func build(source: ArrayMesh, end_sign: float, damage: float, end_offset: float = 0.0) -> ArrayMesh:
	if damage <= 0.001:
		return source
	var zones := Vector2(damage,0) if end_sign < 0.0 else Vector2(0,damage)
	return new(source, zones, end_offset).advance(0x7fffffff)
