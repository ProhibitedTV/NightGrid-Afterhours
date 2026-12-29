extends RefCounted
## Morrow Bay has one permanent layout; procedural placement is deterministic.
## Block keys are fixed map coordinates and must not depend on the random generator.
const CITY_NAME = "MORROW BAY"
const LAYOUT_ID = "morrow-bay"
const GRID_RADIUS = 4
const WORLD_LAYOUT_VERSION = 2
const LEGACY_RADIUS = 3
const LANDMARK_BLOCKS = {
	"-2,-2": "LANTERN COURT",
	"0,-2": "HELIX TERMINAL",
	"-2,0": "FOUNDRY COMMONS",
	"1,1": "SABLE SQUARE",
	"-1,-4": "NORTH QUAY EXCHANGE",
	"-4,0": "PIER NINE DEPOT",
	"3,0": "HORIZON COMMONS",
	"0,3": "SOUTHWORKS HALL"
}
const LANDMARK_SUMMARIES = {
	"LANTERN COURT": "A night market run by independent vendors.",
	"HELIX TERMINAL": "The elevated transit node dividing the corporate city.",
	"FOUNDRY COMMONS": "An industrial lot reclaimed by the community.",
	"SABLE SQUARE": "The city's unofficial late-night performance plaza.",
	"NORTH QUAY EXCHANGE": "A sheltered food-and-produce market at the coastal tramline.",
	"PIER NINE DEPOT": "A working freight transfer yard at the western docks.",
	"HORIZON COMMONS": "A public health and community courtyard.",
	"SOUTHWORKS HALL": "Municipal records, fire response and night-shift assistance."
}
const BLOCK_SIZE = 58.0
# Center-to-public-frontage plane shared by anchored businesses and all parcel
# building shells. Prior arbitrary offset_z set fronts several metres behind
# fake storefront signs, visibly separating the signs from the buildings.
const PUBLIC_FACADE_SETBACK = 14.88

const LOT_PROFILES = {
	"V1": {"height": 18.0, "width": 16.0, "depth": 23.0, "offset_z": -1.2, "wall": "766070", "material": "BRICK"},
	"V2": {"height": 24.0, "width": 14.5, "depth": 21.0, "offset_z": 0.8, "wall": "665e6c", "material": "CONCRETE"},
	"V3": {"height": 14.0, "width": 16.8, "depth": 25.0, "offset_z": 0.1, "wall": "745f58", "material": "BRICK"},
	"V4": {"height": 21.0, "width": 15.2, "depth": 22.0, "offset_z": -2.0, "wall": "536276", "material": "CONCRETE"},
	"G1": {"height": 67.0, "width": 16.7, "depth": 24.0, "offset_z": 0.4, "wall": "42596d", "material": "GLASS"},
	"G2": {"height": 48.0, "width": 14.9, "depth": 23.0, "offset_z": -1.2, "wall": "40556a", "material": "GLASS"},
	"G3": {"height": 38.0, "width": 16.0, "depth": 21.0, "offset_z": 0.1, "wall": "4b5f6f", "material": "METAL"},
	"G4": {"height": 60.0, "width": 15.5, "depth": 25.0, "offset_z": -0.4, "wall": "344b60", "material": "GLASS"},
	"B1": {"height": 14.0, "width": 16.8, "depth": 24.0, "offset_z": -0.8, "wall": "794c52", "material": "BRICK"},
	"B2": {"height": 20.0, "width": 14.9, "depth": 22.0, "offset_z": 0.0, "wall": "70625c", "material": "BRICK"},
	"B3": {"height": 27.0, "width": 15.7, "depth": 25.0, "offset_z": 0.8, "wall": "5d6065", "material": "METAL"},
	"B4": {"height": 17.0, "width": 16.2, "depth": 21.0, "offset_z": -1.2, "wall": "845e54", "material": "BRICK"},
	"A1": {"height": 41.0, "width": 16.5, "depth": 25.0, "offset_z": -0.5, "wall": "514563", "material": "CONCRETE"},
	"A2": {"height": 27.0, "width": 15.0, "depth": 23.0, "offset_z": 0.4, "wall": "4a425b", "material": "BRICK"},
	"A3": {"height": 46.0, "width": 16.0, "depth": 24.0, "offset_z": -1.0, "wall": "344258", "material": "METAL"},
	"A4": {"height": 32.0, "width": 15.5, "depth": 22.0, "offset_z": 1.0, "wall": "624d66", "material": "CONCRETE"}
}

# Four authored archetype families fill the expanded edge neighborhoods. These
# are curated building models, not arbitrary height/geometry noise.
const OUTER_PROFILES = {
	"N1": {"height": 22.0, "width": 15.2, "depth": 23.0, "offset_z": -1.0, "wall": "617684", "material": "CONCRETE"},
	"N2": {"height": 13.0, "width": 16.4, "depth": 25.0, "offset_z": 0.2, "wall": "698184", "material": "METAL"},
	"N3": {"height": 29.0, "width": 14.9, "depth": 22.5, "offset_z": 0.6, "wall": "547783", "material": "GLASS"},
	"N4": {"height": 18.0, "width": 16.2, "depth": 24.0, "offset_z": -1.6, "wall": "7a6c66", "material": "BRICK"},
	"W1": {"height": 13.0, "width": 16.7, "depth": 25.4, "offset_z": -0.8, "wall": "765c59", "material": "BRICK"},
	"W2": {"height": 20.0, "width": 16.1, "depth": 23.0, "offset_z": 0.0, "wall": "626971", "material": "METAL"},
	"W3": {"height": 16.0, "width": 14.8, "depth": 24.5, "offset_z": 0.8, "wall": "8b7864", "material": "CONCRETE"},
	"W4": {"height": 26.0, "width": 15.4, "depth": 23.2, "offset_z": -1.1, "wall": "6a6463", "material": "BRICK"},
	"H1": {"height": 23.0, "width": 15.8, "depth": 22.0, "offset_z": -1.4, "wall": "667b70", "material": "BRICK"},
	"H2": {"height": 33.0, "width": 14.8, "depth": 24.0, "offset_z": 0.3, "wall": "60827a", "material": "GLASS"},
	"H3": {"height": 19.0, "width": 16.6, "depth": 24.5, "offset_z": -0.3, "wall": "6d7a68", "material": "CONCRETE"},
	"H4": {"height": 27.0, "width": 15.3, "depth": 21.8, "offset_z": 1.0, "wall": "59776d", "material": "METAL"},
	"S1": {"height": 14.0, "width": 16.4, "depth": 25.0, "offset_z": -0.8, "wall": "886454", "material": "BRICK"},
	"S2": {"height": 22.0, "width": 15.0, "depth": 24.4, "offset_z": 0.0, "wall": "655f60", "material": "METAL"},
	"S3": {"height": 31.0, "width": 16.0, "depth": 22.0, "offset_z": 0.6, "wall": "78655b", "material": "CONCRETE"},
	"S4": {"height": 18.0, "width": 16.2, "depth": 25.0, "offset_z": -1.1, "wall": "877563", "material": "BRICK"}
}
# West and east slots for every 58 m cell. Landmark slots are reserved
# for compatibility with geometry queries, never streamed as shop rows.
const PARCEL_CODES = {
	"-4,-4": ["N3", "N4"],
	"-3,-4": ["N4", "N1"],
	"-2,-4": ["N1", "N2"],
	"-1,-4": ["N2", "N3"],
	"0,-4": ["N3", "N4"],
	"1,-4": ["N4", "N1"],
	"2,-4": ["N1", "N2"],
	"3,-4": ["N2", "N3"],
	"-4,-3": ["W4", "W1"],
	"-3,-3": ["V1", "V3"],
	"-2,-3": ["V2", "V4"],
	"-1,-3": ["V3", "V1"],
	"0,-3": ["G1", "G2"],
	"1,-3": ["G3", "G1"],
	"2,-3": ["G2", "G1"],
	"3,-3": ["H3", "H4"],
	"-4,-2": ["W1", "W2"],
	"-3,-2": ["V4", "V2"],
	"-2,-2": ["V1", "V2"],
	"-1,-2": ["V2", "V3"],
	"0,-2": ["G3", "G4"],
	"1,-2": ["G1", "G3"],
	"2,-2": ["G4", "G2"],
	"3,-2": ["H4", "H1"],
	"-4,-1": ["W2", "W3"],
	"-3,-1": ["V2", "V1"],
	"-2,-1": ["V3", "V4"],
	"-1,-1": ["V4", "V1"],
	"0,-1": ["G2", "G3"],
	"1,-1": ["G3", "G1"],
	"2,-1": ["G2", "G4"],
	"3,-1": ["H1", "H2"],
	"-4,0": ["W3", "W4"],
	"-3,0": ["B1", "B2"],
	"-2,0": ["B4", "B3"],
	"-1,0": ["B3", "B1"],
	"0,0": ["A2", "A1"],
	"1,0": ["A4", "A3"],
	"2,0": ["A1", "A3"],
	"3,0": ["H2", "H3"],
	"-4,1": ["W4", "W1"],
	"-3,1": ["B4", "B1"],
	"-2,1": ["B3", "B2"],
	"-1,1": ["B1", "B4"],
	"0,1": ["A4", "A2"],
	"1,1": ["A1", "A4"],
	"2,1": ["A3", "A2"],
	"3,1": ["H3", "H4"],
	"-4,2": ["W1", "W2"],
	"-3,2": ["B4", "B1"],
	"-2,2": ["B2", "B3"],
	"-1,2": ["B2", "B4"],
	"0,2": ["A3", "A1"],
	"1,2": ["A2", "A4"],
	"2,2": ["A4", "A1"],
	"3,2": ["H4", "H1"],
	"-4,3": ["S2", "S3"],
	"-3,3": ["S3", "S4"],
	"-2,3": ["S4", "S1"],
	"-1,3": ["S1", "S2"],
	"0,3": ["S2", "S3"],
	"1,3": ["S3", "S4"],
	"2,3": ["S4", "S1"],
	"3,3": ["S1", "S2"]
}
const LAYOUT_DIGEST = "3dab235f315fbe1e77cf55ed72bb55efc6fe3cd4196c13bc76ec417a1e0c9525"
const LOT_OFFSET = 10.5
const BRICKWATER = Vector2i(-2,1)
# The two historical flags have dedicated wire keys. All other swing
# doors are keyed by parcel ID. CI joins this list to the live atlas.
const HOME_DOOR = "-2,-3:0"
const REPAIR_DOOR = "-2,1:0"
const NO_WALK_IN = ["-4,-2:1", "-4,-1:0", "-4,-1:1", "-2,1:0", "-2,1:1", "-1,-3:0", "-1,0:1", "-1,1:0", "-1,1:1", "0,0:0", "1,-1:0"]
const DOCK_WATCH = Vector3i(-4,-1,0)
const DOCK_SERVICE = Vector3i(-4,-1,1)
const CRANE_GEAR = Vector3i(-4,-2,1)
const EXCHANGE_SHOPS = [Vector3i(-1,0,1),Vector3i(0,0,0)]

# Historical counters only. These indices no longer select any geometry.
const CANONICAL_CORE_VARIANTS = {
	"-3,-3": 0,
	"-1,-2": 0,
	"1,-3": 1,
	"2,-1": 1,
	"-3,1": 1,
	"-1,2": 1,
	"0,2": 2,
	"2,0": 2
}

static func is_core_block(ix: int, iz: int) -> bool:
	return ix >= -LEGACY_RADIUS and ix < LEGACY_RADIUS and iz >= -LEGACY_RADIUS and iz < LEGACY_RADIUS

static func is_valid_block(ix: int, iz: int) -> bool:
	return ix >= -GRID_RADIUS and ix < GRID_RADIUS and iz >= -GRID_RADIUS and iz < GRID_RADIUS

static func city_bounds() -> float:
	return float(GRID_RADIUS) * BLOCK_SIZE

static func outer_variant_code(ix: int, iz: int, which: int, _world_seed: int) -> String:
	assert(is_valid_block(ix, iz))
	assert(not is_core_block(ix, iz))
	return PARCEL_CODES["%d,%d" % [ix, iz]][which]

static func block_signature(ix: int, iz: int, world_seed: int) -> String:
	if not is_valid_block(ix, iz):
		return ""
	if not landmark_for_block(ix, iz).is_empty():
		return "LANDMARK:" + landmark_for_block(ix, iz)
	if is_core_block(ix, iz):
		return "CORE:%s:%s" % [str(lot_profile(ix, iz, 0, world_seed)), str(lot_profile(ix, iz, 1, world_seed))]
	return "OUTER:%s/%s" % [outer_variant_code(ix, iz, 0, world_seed), outer_variant_code(ix, iz, 1, world_seed)]

static func build_manifest(world_seed: int) -> Dictionary:
	# Compatibility manifest describes the same canonical lots for every game.
	var blocks := {}
	for ix in range(-GRID_RADIUS, GRID_RADIUS):
		for iz in range(-GRID_RADIUS, GRID_RADIUS):
			if not landmark_for_block(ix, iz).is_empty():
				continue
			blocks["%d,%d" % [ix, iz]] = [
				lot_profile(ix, iz, 0, world_seed),
				lot_profile(ix, iz, 1, world_seed)
			]
	return {"version": WORLD_LAYOUT_VERSION, "blocks": blocks}

static func valid_manifest(manifest: Variant) -> bool:
	if not manifest is Dictionary:
		return false
	if manifest.get("version") != WORLD_LAYOUT_VERSION or not manifest.get("blocks") is Dictionary:
		return false
	var blocks: Dictionary = manifest["blocks"]
	if blocks.size() != PARCEL_CODES.size()-LANDMARK_BLOCKS.size():
		return false
	for ix in range(-GRID_RADIUS, GRID_RADIUS):
		for iz in range(-GRID_RADIUS, GRID_RADIUS):
			if not landmark_for_block(ix, iz).is_empty():
				continue
			var key := "%d,%d" % [ix, iz]
			if not blocks.has(key) or not blocks[key] is Array or blocks[key].size() != 2:
				return false
			for slot in 2:
				if blocks[key][slot] != lot_profile(ix,iz,slot):
					return false
	return true

static func manifest_signature(manifest: Dictionary) -> String:
	# Stable, compact debug fingerprint for save/load checks.
	var blocks: Dictionary = manifest.get("blocks", {})
	var lines: PackedStringArray = []
	var keys := blocks.keys()
	keys.sort()
	for key in keys:
		lines.append("%s:%s" % [str(key), str(blocks[key])])
	return str("|".join(lines).hash())

static func lot_variant_index(ix: int, iz: int, _world_seed: int) -> int:
	return int(CANONICAL_CORE_VARIANTS.get("%d,%d" % [ix, iz], 0))

static func lot_profile(ix: int, iz: int, building_index: int, _world_seed: int = 0) -> Dictionary:
	assert(is_valid_block(ix, iz))
	assert(building_index == 0 or building_index == 1)
	var code: String = PARCEL_CODES["%d,%d" % [ix, iz]][building_index]
	return (LOT_PROFILES if is_core_block(ix,iz) else OUTER_PROFILES)[code].duplicate()

static func parcel_id(block: Vector2i, slot: int) -> String:
	if slot not in [0,1] or not is_valid_block(block.x,block.y) or not landmark_for_block(block.x,block.y).is_empty():
		return ""
	return "%d,%d:%d" % [block.x,block.y,slot]

static func valid_open_doors(value: Variant) -> bool:
	if not value is Dictionary or value.size() > 100:
		return false
	for key in value:
		if not key is String or key == HOME_DOOR or key in NO_WALK_IN or not value[key] is bool or not value[key]:
			return false
		var parts: PackedStringArray = key.split(":")
		if parts.size() != 2 or parts[1] not in ["0","1"] or not PARCEL_CODES.has(parts[0]) or LANDMARK_BLOCKS.has(parts[0]):
			return false
	return true

static func parcel_center(center: Vector3, which: int, depth: float) -> Vector3:
	var x := center.x + (-LOT_OFFSET if which == 0 else LOT_OFFSET)
	return Vector3(x, 0.0, center.z - PUBLIC_FACADE_SETBACK + depth * 0.5)

static func landmark_for_block(ix: int, iz: int) -> String:
	return LANDMARK_BLOCKS.get("%d,%d" % [ix, iz], "")

static func landmark_center(name: String) -> Vector3:
	for key in LANDMARK_BLOCKS:
		if LANDMARK_BLOCKS[key] == name:
			var coords: PackedStringArray = key.split(",")
			return Vector3((float(int(coords[0])) + 0.5) * BLOCK_SIZE, 0.0, (float(int(coords[1])) + 0.5) * BLOCK_SIZE)
	return Vector3.ZERO

static func nearby_landmark(position: Vector3) -> String:
	for name in LANDMARK_SUMMARIES:
		var center := landmark_center(name)
		if Vector2(center.x - position.x, center.z - position.z).length() <= 31.0:
			return name
	return ""

static func district_at(position: Vector3) -> String:
	# Preserve original central neighborhood boundaries and every existing
	# destination. Edge strips have distinct permanent land use and character.
	var border := float(LEGACY_RADIUS) * BLOCK_SIZE
	if position.z < -border:
		return "NORTH QUAY"
	if position.z >= border:
		return "SOUTHWORKS"
	if position.x < -border:
		return "WEST DOCKS"
	if position.x >= border:
		return "HORIZON GARDENS"
	if position.x < 0.0:
		return "VESPER MARKET" if position.z < 0.0 else "BRICKWATER"
	return "GLASSLINE" if position.z < 0.0 else "AFTERHOURS"
