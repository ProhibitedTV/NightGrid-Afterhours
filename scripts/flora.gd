extends Node3D
## Morrow Bay's planted city. Imported plants share spatial near/far batches.
## Street trees, protected plazas and courtyards are authored placements; only
## species, canopy variation, small shrubs and flower groups use fixed authored placement rules.
const WorldPlan = preload("res://scripts/world_plan.gd")
const SynaxisForecourt = preload("res://scripts/synaxis_forecourt.gd")
const HorizonFern = preload("res://scripts/horizon_fern_hero.gd")
const RenderBatchOwner = preload("res://scripts/render_batch_owner.gd")
const Botanical = preload("res://scripts/botanical_bank.gd")
var imported_botanicals := false
var legacy_flora := false
var regional_canopy: Mesh
# Opt-in district trial, separate from the full-city botanical bank.
var glassline_landscape := false
var synaxis_campus_preview := false
var _botanical_meshes: Dictionary = {}
var _botanical_batches: Dictionary = {}
var _foundry_center := WorldPlan.landmark_center("FOUNDRY COMMONS")
const SEED = 4201337
const GRID_RADIUS = WorldPlan.GRID_RADIUS
const CELL = 58.0
const FLORA_BATCH_CELL = 116.0
const QUAY_MARKET_POTTED_FALLBACK_SEAT_M = 0.095
const PINE = "PINE"
const GINKGO = "GINKGO"
const PLUM = "PLUM"
const FICUS = "FICUS"

var _rng := RandomNumberGenerator.new()
var _batches: Dictionary = {}
var _meshes: Dictionary = {}
var _materials: Dictionary = {}
var _stats := {"street_trees": 0, "landmark_trees": 0, "shrubs": 0, "flowers": 0, "planter_pots": 0, "vegetation_instances": 0, "scanned_hero_ferns": 0, "imported_trees": 0, "imported_shrubs": 0, "imported_groundcover": 0}
var _initialized := false
# Native A/B only until GPU culling and draw submission tradeoff is measured.
var spatial_batches := false
var world_seed: int:
	get:
		return 834726
	set(_ignored):
		pass # Retained only for legacy diagnostics.

func set_world_seed(_value: int) -> void:
	assert(not _initialized) # Fixed scenery; no session seed input.

func generate() -> void:
	if _initialized:
		return
	_initialized = true
	spatial_batches = spatial_batches or "--flora-spatial-batches" in OS.get_cmdline_user_args()
	glassline_landscape = glassline_landscape or "--glassline-landscape" in OS.get_cmdline_user_args()
	legacy_flora = legacy_flora or "--legacy-flora" in OS.get_cmdline_user_args()
	imported_botanicals = imported_botanicals or "--botanical-bank" in OS.get_cmdline_user_args() or regional_canopy != null or (not legacy_flora and not glassline_landscape)
	_rng.seed = int(SEED) ^ world_seed
	_prepare_resources()
	if regional_canopy != null:
		_botanical_meshes["regional"] = [regional_canopy,regional_canopy]
	elif imported_botanicals:
		var library := preload("res://scripts/cascadia_habitat.gd").new()
		var crown := library.plaza_canopy()
		_botanical_meshes["plaza_tree"] = [crown, crown]
		library.free()
	for ix in range(-GRID_RADIUS, GRID_RADIUS):
		for iz in range(-GRID_RADIUS, GRID_RADIUS):
			var center := Vector3((float(ix) + 0.5) * CELL, 0.0, (float(iz) + 0.5) * CELL)
			var district: String = WorldPlan.district_at(center)
			var landmark: String = WorldPlan.landmark_for_block(ix, iz)
			# Road-facing curbs with deliberate free space for driving and missions.
			for side in [-1.0, 1.0]:
				var tree_point := center + Vector3(side * 19.65, 0.15, 12.50)
				# Existing east tree would stand inside the continuous annex walk.
				# Retain species, RNG draws and counts; move to north forecourt.
				if synaxis_campus_preview and Vector2i(ix,iz)==SynaxisForecourt.BLOCK and side>0:
					tree_point=center+Vector3(18.5,.15,-17.5)
				_tree(tree_point, _street_species(district), 0.76 + _rng.randf_range(0.0, 0.27), true)
			if district == "GLASSLINE" or district == "HORIZON GARDENS":
				var west_pots := SynaxisForecourt.NEIGHBOR_POTS_OFFSET if Vector2i(ix,iz) == SynaxisForecourt.BLOCK else Vector3(-14.1, 0.17, -18.5)
				_potted_group(center + west_pots, "AQUA")
				_potted_group(center + Vector3(14.1, 0.17, -18.5), "AQUA")
			elif district == "BRICKWATER" or district == "WEST DOCKS" or district == "SOUTHWORKS":
				_wildflower_patch(center + Vector3(-19.35, 0.15, -14.6), 5)
				_wildflower_patch(center + Vector3(19.35, 0.15, -14.6), 5)
			elif district == "AFTERHOURS":
				_potted_group(center + Vector3(-14.3, 0.15, -18.4), "PURPLE")
			else:
				var shrub_seat := QUAY_MARKET_POTTED_FALLBACK_SEAT_M if landmark == "NORTH QUAY EXCHANGE" else 0.0
				_potted_group(center + Vector3(14.3, 0.15, -18.4), "GOLD", shrub_seat)
			if not landmark.is_empty():
				_landmark_garden(center, landmark)
	_flush()

func get_stats() -> Dictionary:
	return _stats.duplicate()

func _street_species(district: String) -> String:
	match district:
		"VESPER MARKET":
			return GINKGO
		"GLASSLINE":
			return "DATE_PALM" if _botanical_meshes.has("date_palm") else FICUS
		"BRICKWATER", "WEST DOCKS", "SOUTHWORKS":
			return PINE
		"NORTH QUAY":
			return "FAN_PALM" if _botanical_meshes.has("fan_palm") else GINKGO
		"HORIZON GARDENS":
			return FICUS
		_:
			return PLUM

func _prepare_resources() -> void:
	if imported_botanicals or glassline_landscape:
		for species in Botanical.SPECIES:
			if not imported_botanicals and species not in ["date_palm","coast_oak","shrub","agave","grass"]:
				continue
			var near := Botanical.mesh_for(species, 0)
			var far := Botanical.mesh_for(species, 1)
			if near != null and far != null:
				_botanical_meshes[species] = [near, far]
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.35
	trunk.bottom_radius = 0.48
	trunk.height = 1.0
	trunk.radial_segments = 6
	_meshes["TRUNK"] = trunk
	var canopy := SphereMesh.new()
	canopy.radius = 0.5
	canopy.height = 1.0
	canopy.radial_segments = 8
	canopy.rings = 4
	_meshes["CANOPY"] = canopy
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 8
	_meshes["CONE"] = cone
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_meshes["BOX"] = box
	var colors := {
		"BARK": Color("443f4b"),
		"GINKGO_1": Color("dfb66d"),
		"GINKGO_2": Color("eecc86"),
		"FICUS_1": Color("447e75"),
		"FICUS_2": Color("76b29a"),
		"PLUM_1": Color("a95c8b"),
		"PLUM_2": Color("df8cad"),
		"PINE_1": Color("2e525c"),
		"PINE_2": Color("497a72"),
		"SHRUB": Color("417268"),
		"SHRUB_LIGHT": Color("65a38b"),
		"FLOWER_GOLD": Color("ebbf6d"),
		"FLOWER_PINK": Color("e28ca8"),
		"FLOWER_CYAN": Color("65b7bc"),
		"POT": Color("303c4d"),
		"SOIL": Color("403b39"),
		"GRATE": Color("6c7d7c")
	}
	for name in colors:
		var material := StandardMaterial3D.new()
		material.albedo_color = colors[name]
		material.roughness = 0.9
		_materials[name] = material

func _push(mesh_kind: String, tint: String, at: Vector3, scale: Vector3, yaw: float = 0.0) -> void:
	var key := mesh_kind + ":" + tint
	if spatial_batches:
		# Partition only the visual batch; RNG, geometry and collision stay put.
		key += ":%d:%d" % [floori(at.x / FLORA_BATCH_CELL), floori(at.z / FLORA_BATCH_CELL)]
	if not _batches.has(key):
		_batches[key] = []
	var poses: Array = _batches[key]
	poses.append(Transform3D(Basis(Vector3.UP, yaw).scaled(scale), at))
	_stats["vegetation_instances"] += 1

func _queue_botanical(species: String, at: Vector3, size: float) -> bool:
	if not _botanical_meshes.has(species):
		return false
	if not imported_botanicals and (not glassline_landscape or WorldPlan.district_at(at) != "GLASSLINE"):
		return false
	var key := "%s:%d:%d" % [species, floori(at.x / FLORA_BATCH_CELL), floori(at.z / FLORA_BATCH_CELL)]
	if not _botanical_batches.has(key):
		_botanical_batches[key] = []
	var yaw := float(posmod(hash(at), 6283)) / 1000.0
	_botanical_batches[key].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at))
	_stats["vegetation_instances"] += 1
	return true

func _flush_botanical() -> void:
	for key: String in _botanical_batches:
		var poses: Array = _botanical_batches[key]
		var species := key.get_slice(":", 0)
		var meshes: Array = _botanical_meshes[species]
		var near: Mesh = meshes[0]
		var far: Mesh = meshes[1]
		var local_bounds := near.get_aabb().merge(far.get_aabb())
		var bounds: AABB = poses[0] * local_bounds
		for pose: Transform3D in poses:
			bounds = bounds.merge(pose * local_bounds)
		var buffer := RenderBatchOwner.pack_transforms(poses)
		for lod in ([0] if near==far else [0,1]):
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = meshes[lod]
			batch.instance_count = poses.size()
			batch.buffer = buffer
			batch.custom_aabb = bounds
			var view := MultiMeshInstance3D.new()
			view.name = "Botanical_%s_L%d" % [key.replace(":", "_"), lod]
			view.multimesh = batch
			if near==far:
				view.visibility_range_end = 485.0
			elif lod == 0:
				view.visibility_range_end = 95.0
			else:
				view.visibility_range_begin = 95.0
			add_child(view)
	_botanical_batches.clear()

func _flush() -> void:
	_flush_botanical()
	for key in _batches:
		var parts: PackedStringArray = key.split(":")
		var poses: Array = _batches[key]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = _meshes[parts[0]]
		multimesh.instance_count = poses.size()
		# Same layout as the streamed city batches; one bulk submission per
		# mesh/material/cell instead of a rendering API call per plant part.
		multimesh.buffer = RenderBatchOwner.pack_transforms(poses)
		var node := MultiMeshInstance3D.new()
		node.name = "Flora_%s" % key
		node.multimesh = multimesh
		node.material_override = _materials[parts[1]]
		add_child(node)
	_batches.clear()

func _trunk_collision(at: Vector3, height: float) -> void:
	var body := StaticBody3D.new()
	body.position = at + Vector3.UP * (height * 0.5)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.30
	shape.height = height
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _tree(at: Vector3, species: String, size_factor: float, street: bool = false) -> void:
	var trunk_height := 3.2 * size_factor
	var model: String = {"DATE_PALM": "date_palm", "FAN_PALM": "fan_palm", PINE: "cypress", GINKGO: "coast_oak", PLUM: "coast_oak", FICUS: "coast_oak"}.get(species, "coast_oak")
	if _botanical_meshes.has("plaza_tree") and model in ["coast_oak","cypress"] and at.distance_squared_to(_foundry_center)<32.*32.:
		model = "plaza_tree"
	elif street and regional_canopy != null and model in ["coast_oak","cypress"]:
		model = "regional"
	var imported := _queue_botanical(model, at, size_factor)
	if not imported:
		_push("TRUNK", "BARK", at + Vector3.UP * trunk_height * 0.5, Vector3(size_factor, trunk_height, size_factor))
	if street:
		_trunk_collision(at, trunk_height)
		_push("BOX", "GRATE", at + Vector3.UP * 0.06, Vector3(2.0, 0.12, 2.0))
		_push("BOX", "SOIL", at + Vector3.UP * 0.13, Vector3(1.35, 0.04, 1.35))
		_stats["street_trees"] += 1
	else:
		_stats["landmark_trees"] += 1
	if imported:
		_stats["imported_trees"] += 1
		if species != PINE:
			_rng.randf_range(-0.4, 0.4)
		return
	if species == PINE:
		for level in range(3):
			var width := (3.8 - float(level) * 0.74) * size_factor
			var height := (2.4 + float(level) * 0.25) * size_factor
			_push("CONE", "PINE_1" if level % 2 == 0 else "PINE_2",
				at + Vector3.UP * (trunk_height + float(level) * 1.0 * size_factor),
				Vector3(width, height, width))
	else:
		var palette := species + "_"
		var canopy_y := trunk_height + 0.8 * size_factor
		_push("CANOPY", palette + "1", at + Vector3.UP * canopy_y,
			Vector3(3.7, 2.9, 3.5) * size_factor, _rng.randf_range(-0.4, 0.4))
		_push("CANOPY", palette + "2", at + Vector3(-0.8, canopy_y + 0.6, 0.4) * size_factor,
			Vector3(2.45, 2.0, 2.55) * size_factor, 0.4)
		_push("CANOPY", palette + "1", at + Vector3(0.7, canopy_y + 0.3, -0.6) * size_factor,
			Vector3(2.5, 2.2, 2.4) * size_factor, -0.35)

func _shrub(at: Vector3, size_factor: float = 1.0) -> void:
	var spread := 1.0 * size_factor
	if _queue_botanical("shrub", at, size_factor):
		_rng.randf_range(-0.3, 0.3)
		_stats["shrubs"] += 1
		_stats["imported_shrubs"] += 1
		return
	_push("CANOPY", "SHRUB", at + Vector3.UP * (spread * 0.56),
		Vector3(spread * 1.5, spread, spread * 1.2), _rng.randf_range(-0.3, 0.3))
	_push("CANOPY", "SHRUB_LIGHT", at + Vector3(0.32, spread * 0.7, -0.2),
		Vector3(spread * 0.95, spread * 0.75, spread * 0.94))
	_stats["shrubs"] += 1

func _potted_group(at: Vector3, palette: String, fallback_seat: float = 0.0) -> void:
	# North Quay's three curb pots had a 68.4 mm air gap. Bury the low-poly
	# crown by 26.6 mm, carrying the flower with it. Leave imported plants
	# on their own authored datum and do not change counts, yaw or sidewalks.
	var seat := fallback_seat if not imported_botanicals or not _botanical_meshes.has("shrub") else 0.0
	for index in range(3):
		var p := at + Vector3((float(index) - 1.0) * 2.0, 0.0, _rng.randf_range(-0.35, 0.35))
		_push("BOX", "POT", p + Vector3.UP * 0.36, Vector3(1.18, 0.72, 1.18))
		_push("BOX", "SOIL", p + Vector3.UP * 0.74, Vector3(1.1, 0.06, 1.1))
		var plant := "agave" if index == 1 else "grass"
		var planted := _queue_botanical(plant if palette=="AQUA" else "shrub", p + Vector3.UP * .755, 1.0 if palette=="AQUA" else .86)
		if planted:
			_rng.randf_range(-0.3, 0.3)
			_stats["shrubs"] += 1
			_stats["imported_shrubs"] += 1
		else:
			_shrub(p + Vector3.UP * (0.80 - seat), 0.64)
		_stats["planter_pots"] += 1
		if palette != "AQUA":
			if _queue_botanical("grass",p+Vector3(.31,.755,.26),.63):
				_stats["imported_groundcover"] += 1
			else:
				_push("CANOPY", "FLOWER_PINK" if palette == "PURPLE" else "FLOWER_GOLD",
					p + Vector3.UP * (1.50 - seat), Vector3(0.40, 0.34, 0.40))
			_stats["flowers"] += 1

func _wildflower_patch(center: Vector3, count: int) -> void:
	for i in range(count):
		var point := center + Vector3(_rng.randf_range(-1.3, 1.3), 0.0, _rng.randf_range(-1.2, 1.2))
		if _queue_botanical("agave" if i%3==0 else "grass",point, .78+.09*(i%4)):
			_stats["imported_groundcover"] += 1
			_stats["flowers"] += 1
			continue
		_push("CONE", "SHRUB", point + Vector3.UP * 0.30, Vector3(0.2, 0.65, 0.2))
		var flower := "FLOWER_CYAN" if i % 3 == 0 else ("FLOWER_GOLD" if i % 3 == 1 else "FLOWER_PINK")
		_push("CANOPY", flower, point + Vector3.UP * 0.66, Vector3(0.30, 0.30, 0.30))
		_stats["flowers"] += 1

func _horizon_fern(at: Vector3) -> void:
	# One fixed authored park spot, stable for every seed/save/load. The 2K
	# scanned model is instantiated once at startup; it is NOT batched across
	# the city and never receives a physics body or per-frame updater.
	var fern := HorizonFern.new()
	fern.name = "HorizonCommonsHeroFern"
	fern.position = at
	add_child(fern)
	_stats["scanned_hero_ferns"] += 1
	_stats["vegetation_instances"] += 1

func _landmark_garden(center: Vector3, landmark: String) -> void:
	match landmark:
		"LANTERN COURT":
			for x in [-13.0, 13.0]:
				for z in [-11.0, 11.0]:
					_tree(center + Vector3(x, 0.20, z), GINKGO, 0.87)
			for x in [-7.5, 7.5]:
				_potted_group(center + Vector3(x, 0.20, 3.5), "GOLD")
		"HELIX TERMINAL":
			for x in [-14.0, 14.0]:
				for z in [-13.0, 13.0]:
					_tree(center + Vector3(x, 0.20, z), FICUS, 0.90)
			for x in [-7.5, 7.5]:
				_potted_group(center + Vector3(x, 0.20, 10.0), "AQUA")
		"FOUNDRY COMMONS":
			for x in [-13.0, -5.0, 5.0, 13.0]:
				for z in [-13.7, 16.2]:
					_tree(center + Vector3(x, 0.14, z), PINE if x < 0.0 else GINKGO, 1.15+.07*cos(x+z))
			# Same number and order of RNG draws. Keep the plaza and paths clear.
			for bed in [Vector2(-13,16.2),Vector2(-5,16.2),Vector2(5,16.2),Vector2(13,16.2),Vector2(-5,-13.7)]:
				_wildflower_patch(center + Vector3(bed.x, 0.14, bed.y), 6)
		"SABLE SQUARE":
			for x in [-14.0, 14.0]:
				for z in [-13.0, 13.0]:
					_tree(center + Vector3(x, 0.20, z), PLUM, 0.92)
			for x in [-10.0, 10.0]:
				_potted_group(center + Vector3(x, 0.20, 8.0), "PURPLE")
		"NORTH QUAY EXCHANGE":
			for x in [-15.0, 15.0]:
				for z in [-12.0, 12.0]:
					_tree(center + Vector3(x, 0.20, z), GINKGO, 0.79)
			for x in [-7.0, 7.0]:
				_potted_group(center + Vector3(x, 0.20, 15.5), "AQUA")
		"PIER NINE DEPOT":
			for x in [-19.2, 19.2]:
				for z in [-15.0, 15.0]:
					_shrub(center + Vector3(x, 0.21, z), 0.66)
			_wildflower_patch(center + Vector3(0.0, 0.21, -18.0), 8)
		"HORIZON COMMONS":
			for x in [-13.0, -6.0, 6.0, 13.0]:
				for z in [-14.0, 14.0]:
					_tree(center + Vector3(x, 0.20, z), FICUS if x > 0.0 else PLUM, 0.78)
			# Replace ONE sphere/cone flower patch with source-photographed
			# fern geometry; keep the right-side wildflower patch intact.
			_horizon_fern(center + Vector3(-15.5, 0.20, 0.0))
			_wildflower_patch(center + Vector3(15.5, 0.20, 0.0), 14)
		"SOUTHWORKS HALL":
			for x in [-15.0, 15.0]:
				for z in [-12.5, 12.5]:
					_tree(center + Vector3(x, 0.20, z), GINKGO, 0.86)
			for x in [-6.0, 6.0]:
				_potted_group(center + Vector3(x, 0.20, -11.0), "GOLD")
