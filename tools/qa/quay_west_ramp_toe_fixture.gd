extends MeshInstance3D
## West curb-toe engineering fixture only. No production link.
## Dimensions refer to actual city foundation, not overlay elevation.
const Materials = preload("res://scripts/material_library.gd")
const TOX: float = -8.0
const CROSS: float = -195.30
const FLOOR: float = -0.08
const PLAZA: float = 0.14
const RISE: float = PLAZA - FLOOR
const CLEAR_HALF: float = 1.20
const FLARE_LENGTH: float = 3.30
const RUN: float = 3.00
const LANDING: float = 1.40
# An isolated landward tie brings the prototype back to today's flat physics
# floor; it is not intended as the final physical market-side plateau.
const TEST_TIE: float = 3.60
const SMOOTHING: float = 0.18

static func ease_grade(distance: float, span: float, eased: float) -> float:
	var x := clampf(distance, 0.0, span)
	var denom := span - eased
	if x < eased:
		return x * x / (2.0 * eased * denom)
	if x > span - eased:
		return 1.0 - (span - x) * (span - x) / (2.0 * eased * denom)
	return (x - eased * 0.5) / denom

static func height(x: float, z: float) -> float:
	var travel := TOX - x
	var transverse := absf(z - CROSS) - CLEAR_HALF
	var falloff := 1.0 - ease_grade(transverse, FLARE_LENGTH, 0.31)
	var rise := ease_grade(travel, RUN, SMOOTHING)
	var tie := 1.0 - ease_grade(travel - RUN - LANDING, TEST_TIE, 0.22)
	return FLOOR + RISE * rise * falloff * tie

func _ready() -> void:
	name = "QuayWestRampToeFixture"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var concrete: StandardMaterial3D = Materials.surface("PHOTO_SIDEWALK", Color("b2afa6")).duplicate()
	concrete.vertex_color_use_as_albedo = true
	concrete.vertex_color_is_srgb = true
	b.set_material(concrete)
	# Explicit top/bottom/wing stations preserve exact transitions. The same
	# sewn mesh is used visually and for actual physics; no capsule-only trick.
	var xs: Array[float] = _stations([0.0, SMOOTHING, RUN - SMOOTHING, RUN,
		RUN + LANDING, RUN + LANDING + 0.22, RUN + LANDING + TEST_TIE - 0.22, RUN + LANDING + TEST_TIE], 0.14)
	var zs: Array[float] = _stations([-CLEAR_HALF-FLARE_LENGTH, -CLEAR_HALF-FLARE_LENGTH+0.31,
		-CLEAR_HALF-0.31, -CLEAR_HALF, CLEAR_HALF, CLEAR_HALF+0.31,
		CLEAR_HALF+FLARE_LENGTH-0.31, CLEAR_HALF+FLARE_LENGTH], 0.14)
	for i in range(xs.size() - 1):
		for j in range(zs.size() - 1):
			var ax := TOX - xs[i]
			var bx := TOX - xs[i+1]
			var az := CROSS + zs[j]
			var bz := CROSS + zs[j+1]
			# Clockwise front shown from above. Soft longitudinal transitions
			# and flared sides join the same outer substrate without a lip.
			for pair: Vector2 in [Vector2(ax,az), Vector2(bx,bz), Vector2(bx,az),
					Vector2(ax,az), Vector2(ax,bz), Vector2(bx,bz)]:
				var shade := Color("dedad0") if absf(pair.y - CROSS) > CLEAR_HALF else Color("f7f4ee")
				b.set_color(shade)
				var y := height(pair.x,pair.y)
				var dx := (height(pair.x+0.002,pair.y)-height(pair.x-0.002,pair.y))/0.004
				var dz := (height(pair.x,pair.y+0.002)-height(pair.x,pair.y-0.002))/0.004
				b.set_normal(Vector3(-dx,1.0,-dz).normalized())
				b.add_vertex(Vector3(pair.x,y,pair.y))
	mesh = b.commit()
	create_trimesh_collision()
	get_child(0).name = "RampToeRealSurface"

func _stations(hard: Array[float], max_spacing: float) -> Array[float]:
	var stations: Array[float] = [hard[0]]
	for i in range(1, hard.size()):
		var splits := ceili((hard[i] - hard[i-1]) / max_spacing)
		for sub in range(1, splits+1):
			stations.append(lerpf(hard[i-1],hard[i],float(sub)/float(splits)))
	return stations
