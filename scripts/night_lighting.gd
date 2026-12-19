extends Node3D
## Night-time practical lights stay anchored to their ACTUAL visible geometry.
## Reuse eight shadow-free OmniLight3D nodes, not hundreds of per-building
## light nodes. The former placement grid had no relationship to the authored
## streetlamp meshes, leaving illuminated "bulbs" with dark pavement.
const WorldPlan = preload("res://scripts/world_plan.gd")
const Street = preload("res://scripts/high_street.gd")
const Dock9Room = preload("res://scripts/central_dock_9_provisions_room.gd")
const BlueHourRoom = preload("res://scripts/central_blue_hour_public_room.gd")
const FIXTURE_GRID = 58.0
const MAX_LOCAL_LIGHTS = 8
const STREET_SLOTS = 4
const MAX_DISTANCE = 75.0
# A Central Exchange walk-in light is borrowed from one of the EXISTING four
# shop slots, never added to the eight-light pool. Its short-radius,
# non-shadowed falloff originates immediately below one of the actual
# imported glTF's two warm recessed ceiling lenses.
const PORTAL_ACTIVATION_METRES = 23.0
const MAX_PORTAL_SLOTS = 2
const PORTAL_RANGE = 6.2
const PORTAL_ENERGY = 1.55
const PORTAL_LENS_LOCAL_Z = 1.08
const PORTAL_LENS_LOCAL_Y = 3.07
const PORTAL_LAMP_OFFSET_Y = -0.16
var _fixtures: Array[Dictionary] = []
# Fixed authored fixtures are indexed once; values retain original list indices.
var _fixture_cells: Dictionary = {}
var _pool: Array[OmniLight3D] = []
var _focus := Vector3.ZERO
var _night := 0.0
# The day/night clock already refreshes us every 0.20s. Selection depends
# only on horizontal focus; dusk energy changes need no fixture re-sort.
var _selected_focus := Vector2.INF
var _selected_poles: Array[Dictionary] = []
var _selected_retail: Array[Dictionary] = []
var _selection_refreshes := 0
var _last_pool_writes := 0
var _last_applied_night := -1.0
var _active_street := 0
var _active_shop := 0
var _active_portals := 0

func _ready() -> void:
	# CityDetails._build_intersections() only draws a physical light at
	# even-parity intersections. The light-emitting cap in _lamp() is at
	# pole_origin + (-1.58, 6.76, 0); match it exactly.
	for ix in range(-WorldPlan.GRID_RADIUS, WorldPlan.GRID_RADIUS + 1):
		for iz in range(-WorldPlan.GRID_RADIUS, WorldPlan.GRID_RADIUS + 1):
			if (ix + iz) % 2 != 0:
				continue
			var point := Vector3(float(ix) * FIXTURE_GRID - 9.98,
				6.76, float(iz) * FIXTURE_GRID - 8.6)
			_fixtures.append({
				"position": point, "color": Color("ffd4a0"),
				"kind": "street", "key": "pole_%d_%d" % [ix, iz]
			})
	# The existing city has an emissive retail sign on each normal lot.
	# Illuminate the sidewalk immediately below the actual canopy/sign;
	# do not generate "invisible lights" at landmark-only blocks.
	for ix in range(-WorldPlan.GRID_RADIUS, WorldPlan.GRID_RADIUS):
		for iz in range(-WorldPlan.GRID_RADIUS, WorldPlan.GRID_RADIUS):
			if not WorldPlan.landmark_for_block(ix, iz).is_empty():
				continue
			var center := Vector3((float(ix) + 0.5) * FIXTURE_GRID,
				0.0, (float(iz) + 0.5) * FIXTURE_GRID)
			var color := _shop_temperature(WorldPlan.district_at(center))
			for lot in range(2):
				var x := center.x + (-10.5 if lot == 0 else 10.5)
				_fixtures.append({
					"position": Vector3(x, 3.55,
						center.z - WorldPlan.PUBLIC_FACADE_SETBACK - 1.15),
					"color": color, "kind": "shop",
					"key": "shop_%d_%d_%d" % [ix, iz, lot]
				})
	# Exactly two source-verified, fixed Central Exchange walk-in shops.
	# Both existing photo-PBR glTFs contain a 1.08m-deep warm ceiling lens.
	# Keep all other storefront and civic lighting mapped to the original
	# public street/parcel anchors. No hidden lights in other districts.
	for portal in [
		{"ix": -1, "iz": 0, "lot": 1, "color": Color("ffe0b8")},
		{"ix": 0, "iz": 0, "lot": 0, "color": Color("ffe5c8")}
	]:
		var x := (float(portal["ix"]) + 0.5) * FIXTURE_GRID + (
			-10.5 if int(portal["lot"]) == 0 else 10.5)
		var preview := (BlueHourRoom.enabled() and int(portal["ix"]) == 0) or (Dock9Room.dock_enabled() and int(portal["ix"]) == -1)
		var z := (float(portal["iz"]) + 0.5) * FIXTURE_GRID - (
			WorldPlan.PUBLIC_FACADE_SETBACK) + (BlueHourRoom.LENS_Z if preview else PORTAL_LENS_LOCAL_Z)
		var lens_y := BlueHourRoom.LENS_Y if preview else PORTAL_LENS_LOCAL_Y
		_fixtures.append({
			"position": Vector3(x, 0.15 + lens_y + PORTAL_LAMP_OFFSET_Y, z),
			"color": portal["color"], "kind": "portal",
			"key": "portal_%d_%d_%d" % [portal["ix"], portal["iz"], portal["lot"]]
		})
	_index_fixtures()
	for i in range(MAX_LOCAL_LIGHTS):
		var lamp := OmniLight3D.new()
		lamp.name = "PooledStreetLight_%02d" % i
		lamp.omni_range = 14.5
		lamp.light_energy = 0.0
		lamp.shadow_enabled = false
		lamp.visible = false
		add_child(lamp)
		_pool.append(lamp)

func _shop_temperature(district: String) -> Color:
	match district:
		"VESPER MARKET":
			return Color("ffcca0")
		"BRICKWATER", "WEST DOCKS":
			return Color("ffd7ab")
		"GLASSLINE":
			return Color("b6dbf3")
		"AFTERHOURS":
			return Color("efb8de")
		"NORTH QUAY":
			return Color("aedfd2")
		"HORIZON GARDENS":
			return Color("c8dfb2")
		"SOUTHWORKS":
			return Color("e6c19e")
	return Color("ffd1a4")

func set_focus(at: Vector3) -> void:
	_focus = at

func set_night_factor(value: float) -> void:
	_night = smoothstep(0.42, 0.77, clampf(value, 0.0, 1.0))
	Street.set_window_level(_night)
	_refresh()

func active_light_count() -> int:
	var count := 0
	for light in _pool:
		if light.visible:
			count += 1
	return count

func get_practical_light_stats() -> Dictionary:
	var poles := 0
	var storefronts := 0
	var portals := 0
	for fixture in _fixtures:
		match str(fixture["kind"]):
			"street":
				poles += 1
			"shop":
				storefronts += 1
			"portal":
				portals += 1
	return {
		"pool_capacity": MAX_LOCAL_LIGHTS,
		"available_poles": poles,
		"available_storefronts": storefronts,
		"available_walk_in_portals": portals,
		"active_poles": _active_street,
		"active_storefronts": _active_shop,
		"active_walk_in_portals": _active_portals,
		"active": active_light_count(),
		"shadow_casting": 0,
		"selection_refreshes": _selection_refreshes,
		"last_pool_writes": _last_pool_writes
	}

func _index_fixtures() -> void:
	_fixture_cells.clear()
	for index in range(_fixtures.size()):
		var point: Vector3 = _fixtures[index]["position"]
		var cell := Vector2i(floori(point.x / FIXTURE_GRID), floori(point.z / FIXTURE_GRID))
		if not _fixture_cells.has(cell):
			_fixture_cells[cell] = []
		_fixture_cells[cell].append(index)

func _local_fixture_indices() -> Array[int]:
	var result: Array[int] = []
	# A bounding square contains the original circular distance test.
	# Include boundary cells and negative coordinates using floor, not truncation.
	var lo := Vector2i(floori((_focus.x - MAX_DISTANCE) / FIXTURE_GRID), floori((_focus.z - MAX_DISTANCE) / FIXTURE_GRID))
	var hi := Vector2i(floori((_focus.x + MAX_DISTANCE) / FIXTURE_GRID), floori((_focus.z + MAX_DISTANCE) / FIXTURE_GRID))
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			for index in _fixture_cells.get(Vector2i(x,z), []):
				result.append(index)
	# Preserve original insertion order before the existing approximate-distance
	# comparator; a different initial order could otherwise alter near ties.
	result.sort()
	return result

func _nearby(kind: String, indices: Array[int]) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for index in indices:
		var fixture: Dictionary = _fixtures[index]
		if str(fixture["kind"]) != kind:
			continue
		var point: Vector3 = fixture["position"]
		var distance := Vector2(point.x - _focus.x, point.z - _focus.z).length()
		if distance <= MAX_DISTANCE:
			candidates.append({
				"distance": distance, "position": point,
				"color": fixture["color"], "key": fixture["key"],
				"kind": fixture["kind"]
			})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["distance"]), float(b["distance"])):
			return float(a["distance"]) < float(b["distance"])
		return str(a["key"]) < str(b["key"]))
	return candidates

func _refresh() -> void:
	_last_pool_writes = 0
	if _pool.is_empty():
		return
	var horizontal := Vector2(_focus.x, _focus.z)
	if _night < 0.01:
		if _last_applied_night >= 0.0 and _last_applied_night < .01:
			return
		_active_street = 0
		_active_shop = 0
		_active_portals = 0
		for lamp in _pool:
			_apply_visibility(lamp, false)
			_apply_energy(lamp, 0.0)
		_last_applied_night = _night
		return
	var moved := horizontal != _selected_focus
	if moved:
		_rebuild_selection(horizontal)
	if not moved and _night == _last_applied_night:
		return
	_last_applied_night = _night
	_active_street = 0
	_active_shop = 0
	_active_portals = 0
	for i in range(MAX_LOCAL_LIGHTS):
		var use_pole := i < STREET_SLOTS
		var selection := _selected_poles if use_pole else _selected_retail
		var index := i if use_pole else i - STREET_SLOTS
		var lamp := _pool[i]
		var enabled := index < selection.size()
		_apply_visibility(lamp, enabled)
		if enabled:
			var fixture: Dictionary = selection[index]
			var in_portal := str(fixture["kind"]) == "portal"
			if moved:
				# The nearest-source selection may refresh on every movement,
				# while most slots still refer to the same authored fixtures.
				var target_position: Vector3 = fixture["position"]
				var target_color: Color = fixture["color"]
				var target_range := 18.0 if use_pole else (PORTAL_RANGE if in_portal else 11.5)
				if lamp.position != target_position:
					lamp.position = target_position
					_last_pool_writes += 1
				if not lamp.light_color.is_equal_approx(target_color):
					lamp.light_color = target_color
					_last_pool_writes += 1
				if not is_equal_approx(lamp.omni_range, target_range):
					lamp.omni_range = target_range
					_last_pool_writes += 1
			_apply_energy(lamp, (1.8 if use_pole else (
				PORTAL_ENERGY if in_portal else 1.2)) * _night)
			if use_pole:
				_active_street += 1
			elif in_portal:
				_active_portals += 1
			else:
				_active_shop += 1
		else:
			_apply_energy(lamp, 0.0)

func _apply_visibility(lamp: OmniLight3D, enabled: bool) -> void:
	if lamp.visible != enabled:
		lamp.visible = enabled
		_last_pool_writes += 1

func _apply_energy(lamp: OmniLight3D, energy: float) -> void:
	if not is_equal_approx(lamp.light_energy, energy):
		lamp.light_energy = energy
		_last_pool_writes += 1

func _rebuild_selection(horizontal: Vector2) -> void:
	_selected_focus = horizontal
	_selection_refreshes += 1
	# Dedicated allocation gives streetlights and shops both a real pool:
	# neither can displace every instance of the other in a dense district.
	var indices := _local_fixture_indices()
	var poles := _nearby("street", indices)
	var shops := _nearby("shop", indices)
	var walk_in := _nearby("portal", indices)
	# Each real source lens borrows a pre-existing sign-light slot only while
	# the player is within the protected two-storefront reference block. Two
	# remaining shop slots keep the wider district commercially readable.
	# When the player leaves, all four become ordinary storefront sources.
	var retail_targets: Array[Dictionary] = []
	for entry in walk_in:
		if float(entry["distance"]) > PORTAL_ACTIVATION_METRES:
			continue
		if retail_targets.size() >= MAX_PORTAL_SLOTS:
			break
		retail_targets.append(entry)
	for entry in shops:
		if retail_targets.size() >= MAX_LOCAL_LIGHTS - STREET_SLOTS:
			break
		retail_targets.append(entry)
	_selected_poles = poles
	_selected_retail = retail_targets
