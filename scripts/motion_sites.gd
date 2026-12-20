extends RefCounted
## Permanent media leases on the existing street grid. The third component
## selects the west/east lot. No random placement or changes to WorldPlan.
const Plan = preload("res://scripts/world_plan.gd")
enum { BLUE, MOON, VOLT, QUAY, SYNAXIS }
enum { PIER, ROOF, AVENUE }
# Fixed shop identity, shell, campaign and relative truss size. Smaller
# signs keep the lower coastal towns subordinate to the city approaches.
const REGIONAL = {
	"PORT DISPATCH": ["Foundry", VOLT, .71],
	"CAMPUS BOOKS": ["Foundry", BLUE, .61],
	"GALLERIA": ["Foundry", SYNAXIS, .68],
	"MOTOR INN": ["Arcade", VOLT, .62],
	"INN": ["Arcade", MOON, .56],
	"TRAIL SUPPLY": ["Arcade", QUAY, .49],
}

static func regional_mount(caption: String) -> Transform3D:
	# Top of the membrane in author_high_street.elevation, forward of
	# the roof plant, behind the front coping.
	var booking: Array = REGIONAL[caption]
	var floors := 4 if booking[0] == "Foundry" else 3
	var y := 3.8 + floors * 3.1 + .399
	return Transform3D(Basis.from_scale(Vector3.ONE * float(booking[2])), Vector3(0, y, 3.65))

const SITES = {
	Vector3i(-1, 0, 1): [BLUE, AVENUE],
	Vector3i(-1, -1, 1): [MOON, ROOF],
	Vector3i(0, -1, 0): [SYNAXIS, PIER],
	Vector3i(0, 1, 0): [VOLT, PIER],
	Vector3i(-3, -2, 0): [MOON, PIER],
	Vector3i(-2, -1, 0): [QUAY, ROOF],
	Vector3i(-3, 1, 1): [VOLT, ROOF],
	Vector3i(-2, 2, 1): [BLUE, PIER],
	Vector3i(1, -3, 1): [SYNAXIS, PIER],
	Vector3i(2, 0, 0): [BLUE, PIER],
	Vector3i(0, -4, 0): [QUAY, PIER],
	Vector3i(2, -4, 1): [MOON, ROOF],
	Vector3i(-4, 1, 1): [QUAY, ROOF],
	Vector3i(3, -1, 0): [SYNAXIS, PIER],
	Vector3i(-1, 3, 0): [VOLT, ROOF],
	Vector3i(1, 3, 1): [MOON, PIER],
}

static func mount(key: Vector3i) -> Transform3D:
	var profile := Plan.lot_profile(key.x, key.y, key.z)
	var side := -1.0 if key.z == 0 else 1.0
	var center := Vector3((key.x + .5) * Plan.BLOCK_SIZE + 10.5 * side, .15,
		(key.y + .5) * Plan.BLOCK_SIZE - Plan.PUBLIC_FACADE_SETBACK)
	var kind: int = SITES[key][1]
	if kind == ROOF:
		return Transform3D(Basis(Vector3.UP, PI), center + Vector3(0, profile.height, 1.1))
	center.x += side * float(profile.width) * .5
	center.z += float(profile.depth) * .5
	if kind == AVENUE:
		center.x -= side * 1.1
		center.y += float(profile.height)
	else:
		# Clear strip between the outer return's two window banks. The
		# opening scales with the 24 m course in author_shop_row.py.
		center.z += .785 * float(profile.depth) / 24.
		center.y += 12.48
	return Transform3D(Basis(Vector3.UP, side * PI * .5), center)
