extends RefCounted
## Authored service-counter dressing, sharing the public-room mesh batches.
const FLAG = "--blue-hour-sound-desk"
const WALNUT = "res:" + "//assets/pbr/synaxis_breakroom/black_walnut_veneer_02_"
const WOOL = "res:" + "//assets/pbr/synaxis_architecture/poly_wool_herringbone_"

static func enabled() -> bool:
	return OS.get_cmdline_user_args().has(FLAG)

static func wal() -> StandardMaterial3D:
	return _scanned(WALNUT, Color("caac97"), 0.65, Vector3(1.0, 0.75, 1.0), 0.67)

static func felt() -> StandardMaterial3D:
	return _scanned(WOOL, Color("566068"), 0.94, Vector3(2.0, 2.5, 1.0), 0.45)

static func runner() -> StandardMaterial3D:
	return _scanned(WOOL, Color("58514d"), 0.98, Vector3(1.0, 3.0, 1.0), 0.35)

static func _scanned(root: String, tint: Color, roughness: float, uv: Vector3, bump: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(root + "diff_1k.jpg")
	material.albedo_color = tint
	material.normal_enabled = true
	material.normal_texture = load(root + "nor_gl_1k.jpg")
	material.normal_scale = bump
	material.roughness_texture = load(root + "arm_1k.jpg")
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	material.roughness = roughness
	material.uv1_scale = uv
	return material

static func stage(room: Node3D, counter: Vector3, z_back: float, lens_y: float, lens_z: float, walnut: Material, wool: Material) -> void:
	var painted: Material = room._finish(Color("333c3b"), 0.75)
	var grille: Material = room._finish(Color("151a1d"), 0.91)
	var anodized: Material = room._finish(Color("968567"), 0.54)
	var copper: Material = room._finish(Color("c78a61"), 0.62)
	var jacket: Material = room._finish(Color("252827"), 0.66)
	var amber: StandardMaterial3D = room._finish(Color("dfaa6e"), 0.57)
	amber.emission_enabled = true
	amber.emission = Color("e8ac63")
	amber.emission_energy_multiplier = 0.45
	# Visible rubbed handrail, seated plugs and restrained wear, all inside
	# the existing physical service counter. No decorative geometry spills into
	# the player's clear circulation.
	for x: float in [0.47, 0.82, 1.52, 1.87]:
		room._box(Vector3(x, 0.45, counter.z - 0.285), Vector3(0.023, 0.62, 0.028), walnut)
	room._box(Vector3(1.39, 0.885, counter.z - 0.283), Vector3(1.96, 0.038, 0.04), anodized)
	room._box(Vector3(1.72, 0.9, counter.z - 0.305), Vector3(0.51, 0.012, 0.003), copper)
	room._box(Vector3(0.88, 0.532, counter.z - 0.286), Vector3(0.53, 0.21, 0.022), painted)
	room._box(Vector3(0.88, 0.522, counter.z - 0.300), Vector3(0.45, 0.137, 0.014), grille)
	for x: float in [0.74, 0.83, 0.92, 1.01]:
		room._box(Vector3(x, 0.537, counter.z - 0.317), Vector3(0.043, 0.052, 0.034), anodized)
		room._box(Vector3(x, 0.537, counter.z - 0.335), Vector3(0.023, 0.030, 0.012), grille)
	room._room_cable([
		Vector3(0.83, 0.537, 5.457), Vector3(0.83, 0.505, 5.440),
		Vector3(0.855, 0.467, 5.44), Vector3(0.912, 0.444, 5.44),
		Vector3(0.960, 0.469, 5.44), Vector3(0.965, 0.509, 5.44),
		Vector3(0.92, 0.537, 5.457)], 0.006, jacket)
	var docket: Material = room._finish(Color("b9ad90"), 0.94)
	room._box(Vector3(1.18, 1.011, 5.742), Vector3(0.24, 0.015, 0.20), jacket)
	room._box(Vector3(1.18, 1.022, 5.735), Vector3(0.18, 0.006, 0.144), docket)
	room._box(Vector3(1.17, 1.028, 5.799), Vector3(0.07, 0.007, 0.024), anodized)
	for n in range(4):
		room._box(Vector3(1.176, 1.027, 5.699 + n * 0.014), Vector3(0.122 - (n % 2)*0.019, 0.001, 0.0025), grille)
	# Rear wall relief: use the already licensed herringbone face and reveal the
	# panel joints. The existing leading strip disguises the ceiling seam.
	for x: float in [0.23, 0.91, 1.59, 2.27]:
		room._box(Vector3(x, 0.99, z_back - 0.03), Vector3(0.64, 0.96, 0.06), wool)
	room._box(Vector3(1.21, 1.53, z_back - 0.057), Vector3(2.69, 0.027, 0.09), anodized)
	room._box(Vector3(1.22, 1.581, z_back - 0.096), Vector3(2.13, 0.011, 0.014), amber)
	# Existing practical remains the only real interior light. Louvres change
	# the silhouette but don't add a shadow caster or alter the pool anchor.
	for x: float in [-0.54, -0.36, -0.18, 0.0, 0.18, 0.36, 0.54]:
		room._box(Vector3(x, lens_y - 0.014, lens_z), Vector3(0.010, 0.027, 0.205), anodized)
