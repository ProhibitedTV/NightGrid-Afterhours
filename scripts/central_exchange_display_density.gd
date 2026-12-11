extends MeshInstance3D
## Printed displays behind the original glazing. Per-store one material,
## one surface, no shadow submission, no gameplay nodes or per-frame work.
const CAMPAIGNS = "res://assets/art/central_exchange/shop_bay_campaigns.png"
const REVIEW_FLAG = "--central-display-density"
const HALF_ATLAS: float = 0.5
const ATLAS_GUTTER: float = 1.0 / 1024.0

static var _shared_finish: StandardMaterial3D

func build(brickwater: bool) -> void:
	name = "CentralExchangeRetailDisplays"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var print_mesh := SurfaceTool.new()
	print_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	print_mesh.set_material(_finish())
	var atlas_y := 0.0 if brickwater else HALF_ATLAS
	# Glass: z=.12, shelves start at z=.62; inner edge: |x|=1.71. Leave
	# glass/steel frames and 2.84m central doorway exactly as authored.
	_add_print(print_mesh, Vector3(2.36, 2.14, 0.25), Vector2(0.95, 1.02), Vector2(0.0, atlas_y))
	_add_print(print_mesh, Vector3(-2.37, 1.66, 0.42), Vector2(0.79, 0.84), Vector2(HALF_ATLAS, atlas_y))
	mesh = print_mesh.commit()

static func _finish() -> StandardMaterial3D:
	if _shared_finish == null:
		_shared_finish = StandardMaterial3D.new()
		var atlas := load(CAMPAIGNS) as Texture2D
		_shared_finish.albedo_texture = atlas
		_shared_finish.roughness = 0.83
		_shared_finish.emission_enabled = true
		_shared_finish.emission_texture = atlas
		_shared_finish.emission_energy_multiplier = 0.14
		_shared_finish.emission = Color.WHITE
	return _shared_finish

static func _add_print(surface: SurfaceTool, center: Vector3, size: Vector2, atlas_origin: Vector2) -> void:
	var half_size := size * 0.5
	var points: Array[Vector3] = [
		Vector3(half_size.x, half_size.y, 0), Vector3(-half_size.x, half_size.y, 0),
		Vector3(-half_size.x, -half_size.y, 0), Vector3(half_size.x, -half_size.y, 0)]
	var uvs: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	for corner in [0, 1, 2, 0, 2, 3]:
		surface.set_normal(Vector3.FORWARD)
		surface.set_uv(atlas_origin + Vector2.ONE * ATLAS_GUTTER + uvs[corner] * (HALF_ATLAS - ATLAS_GUTTER * 2.0))
		surface.add_vertex(center + points[corner])
