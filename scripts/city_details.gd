extends Node3D
const StreetArt = preload("res://scripts/anubis_street_furniture.gd")
const WorldPlan = preload("res://scripts/world_plan.gd")
const Materials = preload("res://scripts/material_library.gd")
const PhotoMasonry = preload("res://scripts/photo_masonry.gd")
const CentralFrontage = preload("res://scripts/central_exchange_frontages.gd")
const Dock9Room = preload("res://scripts/central_dock_9_provisions_room.gd")
const BlueHourRoom = preload("res://scripts/central_blue_hour_public_room.gd")
const WestDocksService = preload("res://scripts/west_docks_service_frontage.gd")
const CraneGearWarehouse = preload("res://scripts/crane_gear_warehouse.gd")
const RenderBatchOwner = preload("res://scripts/render_batch_owner.gd")
const VesperWindows = preload("res://scripts/vesper_window_assembly.gd")
const BrickwaterAlley = preload("res://scripts/brickwater_alley.gd")
const ServiceAlley = preload("res://scenes/brickwater_service_alley.tscn")
const BrickwaterArchitecture = preload("res://scripts/brickwater_alley_architecture.gd")
const BrickwaterEnvelope = preload("res://scripts/brickwater_envelope.gd")
const BrickwaterRepair = preload("res://scripts/brickwater_storefront.gd")
const BrickwaterSigns = preload("res://scripts/brickwater_business_frontage.gd")
const StreamProfile = preload("res://scripts/streaming_profile.gd")
const MarketCarton = preload("res://scripts/market_carton.gd")
const HorizonGarden = preload("res://scripts/horizon_commons_garden.gd")
const MarketCounter = preload("res://scripts/market_counter.gd")
const WalkInLot = preload("res://scripts/walk_in_lot.gd")
const ShopRow = preload("res://scripts/shop_row.gd")
const WorldMode = preload("res://scripts/cascadia_mode.gd")
const HighStreet = preload("res://scripts/high_street.gd")
const Fitted = preload("res://scripts/anubis_fitted_dressing.gd")
const Returns = preload("res://scripts/brickwater_service_props.gd")
const Venues = preload("res://scripts/venue_system.gd")
const Civic = preload("res://scripts/civic_services.gd")
var _row := ShopRow.new()
var _motion_print := preload("res://scripts/motion_print.gd").new()
var _public_signs := {}
const ArmsDealer = preload("res://scripts/arms_dealer.gd")
const ClothingStore = preload("res://scripts/clothing_store.gd")
const StarterHome = preload("res://scripts/starter_home.gd")
const FoundryCourtDetails = preload("res://scripts/foundry_court_details.gd")
const LanternCourtPilot = preload("res://scripts/lantern_court_pilot.gd")
const StarterGarage = preload("res://scripts/starter_garage.gd")
const SynaxisHQ = preload("res://scripts/synaxis_office.gd")
const SynaxisForecourt = preload("res://scripts/synaxis_forecourt.gd")
## Fixed city dressing. Static shell collisions + batched decorative geometry.
## The four neighborhoods deliberately share road geometry but not street character.

const CELL = 58.0
const GRID_RADIUS = WorldPlan.GRID_RADIUS
const SEED = 834726
const DISTRICTS = ["VESPER MARKET", "GLASSLINE", "BRICKWATER", "AFTERHOURS", "NORTH QUAY", "WEST DOCKS", "HORIZON GARDENS", "SOUTHWORKS"]
const SHOPS = {
	"VESPER MARKET": ["MOON NOODLES", "VESPER MART", "SILK ROAD", "PAPER TIGER", "NOVA DELI", "INK & TONIC"],
	"GLASSLINE": ["HELIX DATA", "ASTER FINANCE", "NEON EXCHANGE", "VECTOR SYSTEMS", "MONO TOWER"],
	"BRICKWATER": ["RUSTWORKS", "LOADING BAY", "DOCK 9", "HARBOR RADIO", "BOLT SUPPLY", "LAST SHIFT"],
	"AFTERHOURS": ["BLUE HOUR", "SABLE CLUB", "24H ARCADE", "STATIC ROOM", "GHOST FM", "VOLT RAMEN"],
	"NORTH QUAY": ["QUAY FRESH", "MARINER DINER", "SEAWALL SUPPLY", "TIDELINE DELI", "HARBOR COFFEE"],
	"WEST DOCKS": ["PIER STORAGE", "CRANE & GEAR", "NINE LOGISTICS", "SHIFT HOUSE", "COLD CHAIN"],
	"HORIZON GARDENS": ["GARDEN MARKET", "HORIZON HEALTH", "COMMONS LIBRARY", "ORCHARD MART", "EASTSIDE FIRE"],
	"SOUTHWORKS": ["MUNICIPAL WORKS", "CITY RECORDS", "DEPOT 11", "WORKER CO-OP", "SUBSTATION 4"]
}
const ACCENT = {
	"VESPER MARKET": Color("ffc46b"),
	"GLASSLINE": Color("61cbff"),
	"BRICKWATER": Color("f68b59"),
	"AFTERHOURS": Color("ef68ce"),
	"NORTH QUAY": Color("79d6cb"),
	"WEST DOCKS": Color("d3a175"),
	"HORIZON GARDENS": Color("91d69c"),
	"SOUTHWORKS": Color("e0b275")
}
const BRICK = Color("713e48")
const METAL = Color("38465a")
const CONCRETE = Color("505865")
const ROAD_PAINT = Color("b9b8aa")
const DARK_GLASS = Color("1d3449")

var _rng := RandomNumberGenerator.new()
var _detail_unit_mesh := BoxMesh.new()
# Opt-in native A/B; keep the baseline until construction timing and visuals agree.
var _bulk_instance_upload := "--bulk-city-instances" in OS.get_cmdline_user_args()
# City-owned immutable resources. Bound retained shapes/meshes even if future
# authored lots introduce continuously varying dimensions.
const STATIC_PRIMITIVE_CACHE_LIMIT = 128
var _static_box_shapes: Dictionary = {}
var _static_box_meshes: Dictionary = {}
var _batches: Dictionary = {}
var _palette: Dictionary = {}
var _emissive_materials: Array[StandardMaterial3D] = []
var _emissive_brightness := 0.0
var _emissive_updates := 0
var _statistics := {"buildings": 0, "storefronts": 0, "street_props": 0, "batched_details": 0, "districts": 8, "landmarks": 0, "authored_lots": 0, "variant_lots": 0}
var _initialized := false
var world_seed: int:
	get:
		return 834726
	set(_ignored):
		pass # Legacy diagnostics cannot change authored scenery.
var world_manifest: Dictionary = {}
# City-local immutable lot descriptors, independent of streamed node lifetime.
var _lot_profile_cache: Dictionary = {}
# Only a standalone review harness may supply a validated candidate.
var _campus_review: PackedScene

func configure_campus_review(candidate: PackedScene) -> void:
	assert(not _initialized and candidate!=null)
	_campus_review=candidate

func _campus_review_block(block: Vector2i) -> bool:
	return _campus_review!=null and block==SynaxisHQ.BLOCK
const STREAM_RADIUS = 2
const UNLOAD_RADIUS = 3
# Preload the approach before a car crosses the next block boundary. A single
# heavy collision/facade block may still cost a frame; never build a full 5x5
# batch on the moving player's render loop.
const PREFETCH_SECONDS = 1.25
# Only the isolated Brickwater replay may set this. Not saved or exposed as
# a game setting; collision priming, stream staging and eviction are unchanged.
var diagnostic_zero_prefetch_lead := false
var diagnostic_narrow_prefetch_corridor := false
var diagnostic_retain_resident_hq := false
const DIAGNOSTIC_HQ_RETENTION_RADIUS = UNLOAD_RADIUS + 1
const STREAM_STAGES_PER_FRAME = 1
const STREAM_BATCHES_PER_STAGE = 6
# queue_free tears down scene nodes and server RIDs at frame end. Never
# schedule a whole obsolete district in a single traversal frame.
const STREAM_EVICTIONS_PER_FRAME = 1
## Optional live sidewalk agents can hold at most twelve fully loaded parcels.
const MAX_PEDESTRIAN_RESERVATIONS = 12
var _pedestrian_reservations: Dictionary = {}
var _prune_due := false
var _loaded: Dictionary = {}
# At most one detached exterior. The chunk still owns its batches and
# forecourt. Nothing in this subtree stays in the physics or render world.
var _idle_office: SynaxisHQ
var _brickwater_night := 0.0
var _staging: Dictionary = {}
# Quay Coffee replaces the visuals on one walk-in lot, not gameplay geometry.
const QUAY_COFFEE_BLOCK = Vector2i(2, -2)
const QUAY_COFFEE_LOT = 0
const QUAY_COFFEE_ART = preload("res://assets/models/glassline/quay_coffee.glb")
const QUAY_DOOR_ART = preload("res://assets/models/glassline/quay_pivot_door.glb")
const QUAY_WALL_ART = preload("res://assets/models/glassline/quay_street_wall.glb")
var _quay_coffee_pilot := "--glassline-quay-pilot" in OS.get_cmdline_user_args()

var _active_chunk: Node3D
var _lit_walk_in: Node3D
var _current_block := Vector2i(999, 999)
var _loads := 0
var _unloads := 0
var _stream_locked := false
var _requested_cell := Vector2i(999, 999)
var _prefetch_cell := Vector2i(999, 999)
var _pending: Array[Vector2i] = []
var _last_stream_build_usec := 0
var _peak_stream_build_usec := 0
var _queue_replans := 0
var _stream_steps := 0
var _total_build_usec := 0
var _occupied_collision_fallback_stages := 0
var _server_visual_batches_created := 0
var _server_detail_instances_created := 0

func set_world_seed(_value: int) -> void:
	assert(not _initialized) # Legacy callers cannot change the city.

func set_world_manifest(_value: Dictionary) -> void:
	assert(not _initialized)
	world_manifest = WorldPlan.build_manifest(0)

func _ready() -> void:
	# Called from world.gd after attaching this node; never regenerate on reload.
	pass

func generate() -> void:
	if _initialized:
		return
	_initialized = true
	# Public sites own their opening-hours placards and identity. Never
	# superimpose the ordinary lot name over a registered business.
	for catalog: Array in [Venues.VENUES, Civic.SITES]:
		for site: Dictionary in catalog:
			_public_signs[Vector3i(site.ix,site.iz,site.side)] = site.id
	world_manifest = WorldPlan.build_manifest(0)
	_rng.seed = int(SEED) ^ world_seed
	_detail_unit_mesh.size = Vector3.ONE
	# Roads, intersection controls and skyline are global; occupied blocks
	# allocate collisions and facade MultiMeshes only when nearby.
	_build_road_language()
	_build_intersections()
	# The old silhouette ring sits on the bay crossing at X=360.
	if not WorldMode.regional:
		_build_far_skyline()
	_flush_instances()
	set_focus(Vector3.ZERO)

func fit_platform_signs(line: Node3D, region: Node3D) -> void:
	_motion_print.install_concourse(line)
	if region:
		_motion_print.install_roofs(region.get("media_roofs"))

func get_city_stats() -> Dictionary:
	# The atlas counts all authored lots; streaming metrics count only live nodes.
	var result := _statistics.duplicate()
	result["buildings"] = GRID_RADIUS * GRID_RADIUS * 8 - WorldPlan.LANDMARK_BLOCKS.size() * 2
	if _campus_review!=null:
		result["buildings"]-=1
	result["authored_lots"] = result["buildings"]
	result["storefronts"] = result["buildings"]
	result["landmarks"] = WorldPlan.LANDMARK_BLOCKS.size()
	result["loaded_blocks"] = _loaded.size()
	result["loaded_buildings"] = _count_loaded_buildings()
	return result

func get_frame_streaming_stats() -> Dictionary:
	# Frame recorder and playtest logger need only these live counters.
	# Do not scan loaded landmarks/buildings on every rendered frame.
	return {
		"loaded_blocks": _loaded.size(), "loads": _loads,
		"pending_blocks": _pending.size(), "staging_blocks": _staging.size(),
		"stage_steps": _stream_steps, "total_build_usec": _total_build_usec,
		"last_build_usec": _last_stream_build_usec, "peak_build_usec": _peak_stream_build_usec,
		"occupied_collision_fallback_stages": _occupied_collision_fallback_stages
	}

func get_prefetch_probe_frame(at: Vector3, forward: Vector3) -> Dictionary:
	# Only a few dictionary lookups from the opt-in replay; batch inventory is
	# deliberately sampled outside the measured interval.
	var row := get_frame_streaming_stats()
	var occupied := _grid_cell(at)
	var forward_step := forward.normalized() * CELL
	row["occupied_complete"] = _loaded.has(occupied)
	row["one_ahead_complete"] = _loaded.has(_grid_cell(at + forward_step))
	row["two_ahead_complete"] = _loaded.has(_grid_cell(at + 2.0 * forward_step))
	row["occupied"] = [occupied.x, occupied.y]
	row["forecast"] = [_prefetch_cell.x, _prefetch_cell.y]
	var hq := synaxis_headquarters()
	row["hq_instance"] = str(hq.get_instance_id()) if is_instance_valid(hq) else ""
	row["hq_block_complete"] = _loaded.has(SynaxisHQ.BLOCK)
	return row

func get_streaming_stats() -> Dictionary:
	return {
		"loaded_blocks": _loaded.size(),
		"total_blocks": GRID_RADIUS * GRID_RADIUS * 4,
		"loaded_buildings": _count_loaded_buildings(),
		"loads": _loads, "unloads": _unloads,
		"radius": STREAM_RADIUS, "unload_radius": UNLOAD_RADIUS,
		"pending_blocks": _pending.size(), "staging_blocks": _staging.size(),
		"pedestrian_reservations": _pedestrian_reservations.size(),
		"prune_due": _prune_due,
		"stage_steps": _stream_steps, "total_build_usec": _total_build_usec,
		"queue_replans": _queue_replans,
		"last_build_usec": _last_stream_build_usec,
		"peak_build_usec": _peak_stream_build_usec,
		"prefetch_seconds": PREFETCH_SECONDS,
		"occupied_collision_fallback_stages": _occupied_collision_fallback_stages,
		"render_batch_backend": "RenderingServer",
		"render_batches_created": _server_visual_batches_created,
		"visual_instances_created": _server_detail_instances_created
	}

func get_render_batch_stats() -> Dictionary:
	# Snapshot only for F10 evidence and QA; never traverse the SceneTree for
	# every video frame. Includes both complete and partially staged chunks.
	var owners := 0
	var batches := 0
	var details := 0
	var global_owner := get_node_or_null("GlobalVisualBatches")
	if global_owner != null:
		var global_stats: Dictionary = global_owner.call("get_batch_stats")
		owners += 1
		batches += int(global_stats["batches"])
		details += int(global_stats["instances"])
	for grid in _loaded:
		var chunk: Node3D = _loaded[grid]
		var owner := chunk.get_node_or_null("VisualBatches")
		if owner != null:
			var stats: Dictionary = owner.call("get_batch_stats")
			owners += 1
			batches += int(stats["batches"])
			details += int(stats["instances"])
	for grid in _staging:
		var partial: Node3D = (_staging[grid] as Dictionary)["node"]
		var owner := partial.get_node_or_null("VisualBatches")
		if owner != null:
			var stats: Dictionary = owner.call("get_batch_stats")
			owners += 1
			batches += int(stats["batches"])
			details += int(stats["instances"])
	return {
		"renderer": "RenderingServer",
		"owner_nodes": owners,
		"live_batches": batches,
		"live_detail_instances": details,
		"avoided_scene_nodes": batches,
		"ever_created_batches": _server_visual_batches_created
	}

func get_loaded_blocks() -> Array[Vector2i]:
	var blocks: Array[Vector2i] = []
	for key in _loaded:
		blocks.append(key)
	blocks.sort()
	return blocks

func is_spawn_area_ready(at: Vector3, radius: float) -> bool:
	# New optional NPCs require complete nearby parcels, not just the first
	# collision-shell stage. Never force synchronous construction for them.
	if not _initialized or not at.is_finite() or not is_finite(radius) or radius < 0.0 or radius > 20.0:
		return false
	var min_x := floori((at.x-radius)/CELL)
	var max_x := floori((at.x+radius)/CELL)
	var min_z := floori((at.z-radius)/CELL)
	var max_z := floori((at.z+radius)/CELL)
	if min_x < -GRID_RADIUS or min_z < -GRID_RADIUS or max_x >= GRID_RADIUS or max_z >= GRID_RADIUS:
		return false
	for ix in range(min_x,max_x+1):
		for iz in range(min_z,max_z+1):
			var node: Variant = _loaded.get(Vector2i(ix,iz))
			if not is_instance_valid(node) or node.is_queued_for_deletion():
				return false
	return true

## Reserve the whole straight, single-parcel sidewalk link BEFORE making its
## actor live. No preloading or synchronous construction on this path.
func reserve_pedestrian_parcel(id: String, start: Vector3, end: Vector3) -> bool:
	if id.is_empty() or id.length()>64 or not start.is_finite() or not end.is_finite():
		return false
	if start.distance_to(end)<1.0 or start.distance_to(end)>30.0:
		return false
	var cell := Vector2i(floori(start.x/CELL),floori(start.z/CELL))
	if cell!=Vector2i(floori(end.x/CELL),floori(end.z/CELL)):
		return false
	if not is_spawn_area_ready(start,0.65) or not is_spawn_area_ready(end,0.65):
		return false
	# Both endpoints and their expanded bounds must lie inside this parcel.
	var minimum := Vector2(cell)*CELL+Vector2.ONE*0.65
	var maximum := Vector2(cell+Vector2i.ONE)*CELL-Vector2.ONE*0.65
	for p in [start,end]:
		if p.x<minimum.x or p.x>maximum.x or p.z<minimum.y or p.z>maximum.y:
			return false
	if _pedestrian_reservations.has(id):
		return _pedestrian_reservations[id]==cell
	if _pedestrian_reservations.size()>=MAX_PEDESTRIAN_RESERVATIONS:
		return false
	_pedestrian_reservations[id] = cell
	return true

## Only release after the physical actor has been disabled or safely recycled.
func release_pedestrian_parcel(id: String) -> bool:
	if not _pedestrian_reservations.erase(id):
		return false
	_prune_due = true
	return true

func _count_loaded_buildings() -> int:
	var count := 0
	for key in _loaded:
		var grid: Vector2i = key
		if WorldPlan.landmark_for_block(grid.x, grid.y).is_empty():
			count += 1 if _campus_review_block(grid) else 2
	return count

func set_streaming_enabled(value: bool) -> void:
	_stream_locked = not value
	if _stream_locked:
		_pending.clear()
		_discard_unrequested_stages()
		# On resume, an unchanged actor cell must still rebuild the missing
		# predictive queue. Pausing streaming must not permanently lose work.
		_requested_cell = Vector2i(999, 999)
		_prefetch_cell = Vector2i(999, 999)

func _grid_cell(at: Vector3) -> Vector2i:
	return Vector2i(
		clampi(floori(at.x / CELL), -GRID_RADIUS, GRID_RADIUS - 1),
		clampi(floori(at.z / CELL), -GRID_RADIUS, GRID_RADIUS - 1))

func _candidate_priority(block: Vector2i, focus: Vector2i, forecast: Vector2i) -> int:
	# Safety-critical, currently occupied geometry precedes speculative blocks.
	var immediate := maxi(absi(block.x - focus.x), absi(block.y - focus.y))
	var future := maxi(absi(block.x - forecast.x), absi(block.y - forecast.y))
	return mini(immediate * 10, future * 10 + 5)

func _required_blocks(focus: Vector2i, forecast: Vector2i) -> Array[Vector2i]:
	var wanted := {}
	for center in [focus, forecast]:
		for x in range(maxi(-GRID_RADIUS, center.x - STREAM_RADIUS),
				mini(GRID_RADIUS, center.x + STREAM_RADIUS + 1)):
			for z in range(maxi(-GRID_RADIUS, center.y - STREAM_RADIUS),
					mini(GRID_RADIUS, center.y + STREAM_RADIUS + 1)):
				var block := Vector2i(x, z)
				if diagnostic_narrow_prefetch_corridor and center != focus and not wanted.has(block):
					# Keep the whole occupied ring. Apply the corridor only to
					# forecast-only full visual builds, not occupied collision.
					var direction := Vector2(forecast - focus).normalized()
					if absf(direction.cross(Vector2(block - focus))) > 1.0:
						continue
				wanted[block] = true
	var result: Array[Vector2i] = []
	for key in wanted:
		var block: Vector2i = key
		if not _loaded.has(block):
			result.append(block)
	result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var rank_a := _candidate_priority(a, focus, forecast)
		var rank_b := _candidate_priority(b, focus, forecast)
		if rank_a != rank_b:
			return rank_a < rank_b
		return a.x < b.x if a.x != b.x else a.y < b.y)
	return result

func request_focus(at: Vector3, velocity: Vector3 = Vector3.ZERO) -> void:
	# Gameplay traversal uses this nonblocking path. The player can move while
	# blocks are prepared; earlier loaded geometry remains until replacement is
	# ready. Prediction is clamped to the immutable authored city boundary.
	if not _initialized or _stream_locked:
		return
	var current := _grid_cell(at)
	var lead := 0.0 if diagnostic_zero_prefetch_lead else PREFETCH_SECONDS
	var forecast := _grid_cell(at + Vector3(velocity.x, 0.0, velocity.z) * lead)
	if current == _requested_cell and forecast == _prefetch_cell:
		return
	_requested_cell = current
	_prefetch_cell = forecast
	_current_block = current
	# A fast arrival must never finish an entire partially staged city chunk
	# in the physics callback. Prime only the collision-bearing stage(s);
	# decorative parcels and material batches remain queued for render frames.
	if not _loaded.has(current):
		_ensure_occupied_collision(current)
	_pending = _required_blocks(current, forecast)
	_discard_unrequested_stages()
	_queue_replans += 1
	# Defer eviction to an idle streaming frame; never tear down on the
	# focus producer's callback or alongside the last construction stage.
	_prune_due = true

func _process(_delta: float) -> void:
	if not _initialized or _stream_locked or _requested_cell == Vector2i(999, 999):
		return
	if _pending.is_empty():
		if _prune_due:
			_prune_distant(_requested_cell, _prefetch_cell, STREAM_EVICTIONS_PER_FRAME)
		return
	# One bounded build stage per rendered frame. A parcel collider is
	# present before either high-detail building frontage is authored.
	var block: Vector2i = _pending[0]
	if _run_build_stage(block):
		_pending.pop_front()
	if _pending.is_empty():
		_prune_due = true

func _prune_distant(focus: Vector2i, forecast: Vector2i, max_evictions: int = -1) -> void:
	var profile_started := StreamProfile.begin()
	_prune_due = false
	var pinned := {}
	for cell in _pedestrian_reservations.values():
		pinned[cell] = true
	var obsolete: Array[Vector2i] = []
	for key in _loaded:
		var block: Vector2i = key
		var focus_distance := maxi(absi(block.x - focus.x), absi(block.y - focus.y))
		var forecast_distance := maxi(absi(block.x - forecast.x), absi(block.y - forecast.y))
		if focus_distance > UNLOAD_RADIUS and forecast_distance > UNLOAD_RADIUS and not pinned.has(block):
			# Diagnostic only: an already-resident authored HQ may survive the
			# immediate benchmark turnaround. No extra load is issued, exactly
			# one block is eligible, and it is never pinned beyond four cells.
			if diagnostic_retain_resident_hq and block == SynaxisHQ.BLOCK and focus_distance <= DIAGNOSTIC_HQ_RETENTION_RADIUS:
				continue
			obsolete.append(block)
	# Recompute against the latest focus and leases every time. A reversal
	# or new reservation can therefore rescue a block before deletion.
	var count := obsolete.size() if max_evictions < 0 else mini(max_evictions, obsolete.size())
	_prune_due = count < obsolete.size()
	for index in range(count):
		var block: Vector2i = obsolete[index]
		var node: Node3D = _loaded[block]
		_loaded.erase(block)
		_retire_chunk(block,node)
		_unloads += 1
	if StreamProfile.enabled and count > 0:
		StreamProfile.end(profile_started, "queue_chunk_evictions", count)

func set_focus(at: Vector3) -> void:
	# Teleport, save restore and explicit tests need an immediately solid ring.
	# Preserve this behavior and cancel speculative work on that transition.
	if not _initialized or _stream_locked:
		return
	var cell := _grid_cell(at)
	if cell == _current_block and cell == _requested_cell and cell == _prefetch_cell and _pending.is_empty() and not _prune_due:
		return
	_current_block = cell
	_requested_cell = cell
	_prefetch_cell = cell
	_pending.clear()
	for block in _required_blocks(cell, cell):
		_load_block(block)
	_discard_unrequested_stages()
	_prune_distant(cell, cell)

func _ensure_occupied_collision(block: Vector2i) -> void:
	if _loaded.has(block):
		return
	# The initial build stage creates both parcel collision shells. If that
	# stage is already staged, do not finish its visual work on actor arrival.
	if not _staging.has(block):
		_run_build_stage(block)
		_occupied_collision_fallback_stages += 1
	# Landmarks build their physical structures in phase 1 rather than the
	# normal parcel-shell phase 0. Complete only that collision-bearing stage.
	if not WorldPlan.landmark_for_block(block.x, block.y).is_empty() and _staging.has(block):
		var work: Dictionary = _staging[block]
		if int(work["phase"]) == 1:
			_run_build_stage(block)
			_occupied_collision_fallback_stages += 1

func _load_block(block: Vector2i) -> void:
	# Explicit teleport, interior exit, save restore and initial spawn need a
	# completely solid destination ring. This path is intentionally blocking.
	while not _loaded.has(block):
		_run_build_stage(block)

func _discard_unrequested_stages() -> void:
	var old: Array[Vector2i] = []
	for key in _staging:
		var block: Vector2i = key
		if not _pending.has(block):
			old.append(block)
	for block in old:
		var work: Dictionary = _staging[block]
		var partial: Node3D = work["node"]
		_staging.erase(block)
		_retire_chunk(block,partial)

func _retire_chunk(block: Vector2i, chunk: Node3D) -> void:
	if block == SynaxisHQ.BLOCK and not _campus_review_block(block):
		var office := chunk.get_node_or_null("SynaxisHeadquarters") as SynaxisHQ
		if office != null and office.can_reuse_exterior():
			office.update_public_light(Vector3.INF)
			chunk.remove_child(office)
			_idle_office = office
	chunk.queue_free()

func _exit_tree() -> void:
	if is_instance_valid(_idle_office):
		_idle_office.free()
		_idle_office = null

func _run_build_stage(block: Vector2i) -> bool:
	var started := Time.get_ticks_usec()
	var profiled := StreamProfile.enabled
	if not _staging.has(block):
		var activation_started := StreamProfile.begin()
		var node := Node3D.new()
		node.name = "Block_%d_%d" % [block.x, block.y]
		add_child(node)
		var seeded := RandomNumberGenerator.new()
		seeded.seed = int(world_seed) ^ int(SEED) ^ (
			(block.x + GRID_RADIUS + 1) * 156553 + (block.y + GRID_RADIUS + 1) * 933847)
		_staging[block] = {
			"node": node, "phase": 0, "rng_state": seeded.state,
			"batches": {}, "flush_keys": [], "flush_cursor": 0
		}
		if profiled:
			StreamProfile.end(activation_started, "chunk_root_activation", str(block))
	var work: Dictionary = _staging[block]
	_active_chunk = work["node"]
	_batches = work["batches"]
	_rng.state = int(work["rng_state"])
	var phase: int = int(work["phase"])
	var landmark: String = WorldPlan.landmark_for_block(block.x, block.y)
	var finished := false
	match phase:
		0:
			_build_block_base(block.x, block.y)
			if landmark.is_empty():
				var collision_started := StreamProfile.begin()
				_build_block_shells(block.x, block.y)
				var street_prop_started := StreamProfile.begin()
				# Furniture collision belongs to the same initial physical stage.
				var furniture_center:=Vector3((float(block.x)+.5)*CELL,0,(float(block.y)+.5)*CELL)
				var bench_offset:=_bench_offset(get_district_at(furniture_center))
				if bench_offset.is_finite():
					_install_bench_collision(furniture_center+bench_offset)
				if _has_foundry_court(block):
					var court := LanternCourtPilot.new()
					court.name = "LanternCourtPilot"
					court.position = LanternCourtPilot.ORIGIN
					_active_chunk.add_child(court)
				if block == BrickwaterAlley.PILOT_BLOCK:
					_build_brickwater_alley(block.x, block.y)
				elif not _campus_review_block(block):
					var left_lot := _block_lot_profile(block.x, block.y, 0)
					# Dock the dumpster alongside the lot, leaving a single
					# continuous pedestrian lane through even the narrow parcels.
					var dock_offset := -10.5 + float(left_lot["width"]) * 0.5 + DUMPSTER_LID.x * 0.5 + 0.08
					var service_dock := Vector3((float(block.x) + 0.5) * CELL + dock_offset, 0.15,
						(float(block.y) + 0.5) * CELL + 10.0)
					_build_dumpster(service_dock,ShopRow.LANES.has(block), _has_foundry_court(block))
				if profiled:
					StreamProfile.end(street_prop_started, "shell_street_prop_activation", {"block": [block.x, block.y]})
					StreamProfile.end(collision_started, "shell_creation_and_registration", str(block))
			work["phase"] = 1
		1:
			if landmark.is_empty():
				_build_block_lot(block.x, block.y, 0)
				if block == BrickwaterAlley.PILOT_BLOCK:
					_active_chunk.get_node("BrickwaterServiceAlley").install_repair_workshop()
					_active_chunk.get_node("BrickwaterServiceAlley").install_ground_dressing()
				work["phase"] = 2
			else:
				var center := Vector3((float(block.x) + 0.5) * CELL,
					0.0, (float(block.y) + 0.5) * CELL)
				_build_landmark(center, landmark)
				_statistics["landmarks"] += 1
				work["phase"] = 4
		2:
			_build_block_lot(block.x, block.y, 1)
			if block == BrickwaterAlley.PILOT_BLOCK:
				_active_chunk.get_node("BrickwaterServiceAlley").install_upper_dressing()
			work["phase"] = 3
		3:
			# Service anchors and collision have been present since phase 0.
			# Construct the clerk before publishing the completed chunk.
			for which in 2:
				var store := _active_chunk.get_node_or_null("WalkInLot_%d"%which) as WalkInLot
				if store and not store.clothing_store_id.is_empty():
					store.install_clerk()
			_build_block_street(block.x, block.y)
			if block == BrickwaterAlley.PILOT_BLOCK:
				var alley := _active_chunk.get_node("BrickwaterServiceAlley")
				alley.install_lighting_and_signage()
				alley.set_night_factor(_brickwater_night)
			if block == BrickwaterArchitecture.NEIGHBOR_BLOCK:
				_build_brickwater_neighbor(block.x, block.y)
			work["phase"] = 4
		4:
			var keys: Array = work["flush_keys"]
			if keys.is_empty():
				keys = _batches.keys()
				keys.sort()
				work["flush_keys"] = keys
			var cursor: int = int(work["flush_cursor"])
			var end: int = mini(cursor + STREAM_BATCHES_PER_STAGE, keys.size())
			for index in range(cursor, end):
				_flush_instance_key(str(keys[index]))
			work["flush_cursor"] = end
			finished = end >= keys.size()
	_active_chunk = null
	work["batches"] = _batches
	work["rng_state"] = _rng.state
	_batches = {}
	var cost: int = Time.get_ticks_usec() - started
	if profiled:
		StreamProfile.end(started, "chunk_stage", {"block": [block.x, block.y], "phase": phase, "landmark": landmark})
	_last_stream_build_usec = cost
	_peak_stream_build_usec = maxi(_peak_stream_build_usec, cost)
	_total_build_usec += cost
	_stream_steps += 1
	if finished:
		_loaded[block] = work["node"]
		_staging.erase(block)
		_loads += 1
	else:
		_staging[block] = work
	return finished

func get_district_at(position: Vector3) -> String:
	return WorldPlan.district_at(position)

func get_nearby_landmark(position: Vector3) -> String:
	return WorldPlan.nearby_landmark(position)

func set_night_factor(value: float) -> void:
	_brickwater_night = clampf(value, 0.0, 1.0)
	BrickwaterArchitecture.set_window_night_factor(value)
	BrickwaterSigns.set_night_factor(value)
	var alley_chunk: Node3D = _loaded.get(BrickwaterAlley.PILOT_BLOCK)
	if alley_chunk == null and _staging.has(BrickwaterAlley.PILOT_BLOCK):
		alley_chunk = _staging[BrickwaterAlley.PILOT_BLOCK]["node"]
	if alley_chunk != null:
		var alley := alley_chunk.get_node_or_null("BrickwaterServiceAlley")
		if alley != null:
			alley.set_night_factor(value)
	# Static shared emissive materials change with the time controller.
	var brightness := 2.35 * smoothstep(0.42, 0.78, clampf(value, 0.0, 1.0))
	if brightness != _emissive_brightness:
		_emissive_brightness = brightness
		_row.set_night(brightness/2.35)
		_motion_print.set_night(brightness / 2.35)
		_emissive_updates += 1
		for material in _emissive_materials:
			material.emission_energy_multiplier = brightness

func _material(color: Color, emissive: bool = false, surface_kind: String = "") -> StandardMaterial3D:
	var key := color.to_html(false) + ("_glow" if emissive else "_matte")
	if not surface_kind.is_empty():
		key += "_surface_" + surface_kind
	if _palette.has(key):
		return _palette[key]
	var material: StandardMaterial3D
	if not surface_kind.is_empty():
		material = Materials.surface(surface_kind, color)
	else:
		material = StandardMaterial3D.new()
		material.albedo_color = color
		material.metallic = 0.13
		material.roughness = 0.74
		if emissive:
			material.emission_enabled = true
			material.emission = color
			# Newly streamed shop signs/window lights inherit the current clock
			# immediately, rather than flashing on until the next 5Hz tick.
			material.emission_energy_multiplier = _emissive_brightness
			_emissive_materials.append(material)
	_palette[key] = material
	return material

func _detail(at: Vector3, size: Vector3, color: Color, glow: bool = false, surface_kind: String = "") -> void:
	# MultiMesh keeps tens of thousands of architectural parts to a few draw calls.
	var material_key := color.to_html(false) + ("_glow" if glow else "_matte")
	if not surface_kind.is_empty():
		material_key += "_surface_" + surface_kind
	var key := "%s|%d,%d" % [material_key, floori(at.x / (CELL * 2.0)), floori(at.z / (CELL * 2.0))]
	if not _batches.has(key):
		_batches[key] = []
		_material(color, glow, surface_kind)
	var transforms: Array = _batches[key]
	transforms.append(Transform3D(Basis().scaled(size), at))
	_statistics["batched_details"] += 1

func _static_box_shape(size: Vector3) -> BoxShape3D:
	if _static_box_shapes.has(size):
		return _static_box_shapes[size]
	var shape := BoxShape3D.new()
	shape.size = size
	if _static_box_shapes.size() < STATIC_PRIMITIVE_CACHE_LIMIT:
		_static_box_shapes[size] = shape
	return shape

func _static_box_mesh(size: Vector3) -> BoxMesh:
	if _static_box_meshes.has(size):
		return _static_box_meshes[size]
	var mesh := BoxMesh.new()
	mesh.size = size
	if _static_box_meshes.size() < STATIC_PRIMITIVE_CACHE_LIMIT:
		_static_box_meshes[size] = mesh
	return mesh

func _solid(at: Vector3, size: Vector3, color: Color, surface_kind: String = "CONCRETE") -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	shape.shape = _static_box_shape(size)
	body.add_child(shape)
	var visual := MeshInstance3D.new()
	visual.mesh = _static_box_mesh(size)
	visual.material_override = PhotoMasonry.surface(color) if surface_kind == "PHOTO_BRICK" else Materials.surface(surface_kind, color)
	body.add_child(visual)
	(_active_chunk if _active_chunk != null else self).add_child(body)

func _flush_instance_key(key: String) -> void:
	var transforms: Array = _batches.get(key, [])
	if transforms.is_empty():
		_batches.erase(key)
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _detail_unit_mesh
	multimesh.instance_count = transforms.size()
	if _bulk_instance_upload:
		var upload_started := StreamProfile.begin()
		multimesh.buffer = RenderBatchOwner.pack_transforms(transforms)
		StreamProfile.end(upload_started, "bulk_instance_upload", transforms.size())
	else:
		for index in range(transforms.size()):
			multimesh.set_instance_transform(index, transforms[index])
	# One owner per chunk (or global road paint) replaces dozens of
	# MultiMeshInstance3D children; all batches still render through the
	# existing material-keyed, spatially grouped MultiMesh assets.
	var parent: Node3D = _active_chunk if _active_chunk != null else self
	var owner_name := "VisualBatches" if _active_chunk != null else "GlobalVisualBatches"
	var owner: Node3D = parent.get_node_or_null(owner_name)
	if owner == null:
		owner = RenderBatchOwner.new()
		owner.name = owner_name
		parent.add_child(owner)
	owner.call("add_batch", multimesh, _palette[str(key).split("|")[0]])
	_server_visual_batches_created += 1
	_server_detail_instances_created += transforms.size()
	_batches.erase(key)

func _flush_instances() -> void:
	for key in _batches.keys():
		_flush_instance_key(str(key))

func _build_road_language() -> void:
	for road_index in range(-GRID_RADIUS, GRID_RADIUS + 1):
		var axis := float(road_index) * CELL
		# Dash lines only between intersections, with narrow shoulder paint.
		for segment in range(-GRID_RADIUS, GRID_RADIUS):
			var middle := (float(segment) + 0.5) * CELL
			for lane_mark in range(-3, 4):
				var along := middle + float(lane_mark) * 6.2
				_detail(Vector3(axis, 0.018, along), Vector3(0.16, 0.026, 2.3), ROAD_PAINT)
				_detail(Vector3(along, 0.018, axis), Vector3(2.3, 0.026, 0.16), ROAD_PAINT)
			# Cracked asphalt repairs, not an identical repeating texture.
			if _rng.randf() > 0.30:
				var patch := middle + _rng.randf_range(-14.0, 14.0)
				_detail(Vector3(axis + 3.4, 0.011, patch), Vector3(1.6, 0.015, 3.8), Color("2d313b"))
		# Solid edge markings give the player a reliable read on lanes.
		for side in [-1.0, 1.0]:
			_detail(Vector3(axis + side * 6.65, 0.016, 0.0), Vector3(0.10, 0.025, 490.0), Color("707b88"))
			_detail(Vector3(0.0, 0.016, axis + side * 6.65), Vector3(490.0, 0.025, 0.10), Color("707b88"))

func _build_intersections() -> void:
	var fixtures := {}
	for ix in range(-GRID_RADIUS, GRID_RADIUS + 1):
		for iz in range(-GRID_RADIUS, GRID_RADIUS + 1):
			var x := float(ix) * CELL
			var z := float(iz) * CELL
			# Four clear zebra crossings and stop bars per intersection.
			for stripe in range(-4, 5):
				var offset := float(stripe) * 1.30
				for side in [-1.0, 1.0]:
					_detail(Vector3(x + offset, 0.030, z + side * 10.3), Vector3(0.80, 0.026, 3.15), ROAD_PAINT)
					_detail(Vector3(x + side * 10.3, 0.030, z + offset), Vector3(3.15, 0.026, 0.80), ROAD_PAINT)
			for side in [-1.0, 1.0]:
				_detail(Vector3(x, 0.028, z + side * 13.0), Vector3(12.5, 0.025, 0.23), Color("e9dfd2"))
				_detail(Vector3(x + side * 13.0, 0.028, z), Vector3(0.23, 0.025, 12.5), Color("e9dfd2"))
			# Signal units sit beyond the asphalt, on the sidewalk corner.
			# Signal heads are now driven by traffic_signals.gd, not static decorations.
			if (ix + iz) % 2 == 0:
				_fixture(fixtures,Vector3(x - 8.4, 0.0, z - 8.6),1)
			if ix % 2 == 0 and iz % 2 == 0:
				_fixture(fixtures,Vector3(x + 9.3, 0.0, z - 9.2),0)
	_row.utilities(self,fixtures)

func _build_block_base(ix: int, iz: int) -> void:
	var center := Vector3((float(ix) + 0.5) * CELL, 0.0, (float(iz) + 0.5) * CELL)
	var district := get_district_at(center)
	var accent: Color = ACCENT[district]
	# Sidewalk slabs, tactile strips, curbs and grates around the perimeter.
	for side in [-1.0, 1.0]:
		# The four parcels surrounding Central Exchange leave a 6m gap at
		# the inner end of each curb. Sloped crossing approaches built by the
		# hero junction occupy that space instead of overlapping raised curbs.
		var inside_corner: bool = absf(center.x) == CELL * 0.5 and absf(center.z) == CELL * 0.5
		var inner_x_edge: bool = inside_corner and (side < 0.0 if center.x > 0.0 else side > 0.0)
		var inner_z_edge: bool = inside_corner and (side < 0.0 if center.z > 0.0 else side > 0.0)
		# The eight generic 36m inner grey boxes formerly sat exactly at
		# x/z = +/-8.2 and longitudinal +/-32m. The permanent hero origin now
		# owns ONE authored photographed glTF replacement per such edge; do not
		# double-render the old BoxMesh underneath the true beveled curb.
		# Other 248 neighborhood edges retain their original stage/collider
		# behavior and are not affected by this one-block pilot.
		if not inner_x_edge:
			_detail(center + Vector3(side * 20.8, 0.18, 0.0),
				Vector3(0.48, 0.24, 42.0), Color("bfc0bd"), false, "PHOTO_CURB")
		var garage_edge: bool = side<0 and Vector2i(ix,iz)==StarterGarage.BLOCK
		if garage_edge:
			var cut := StarterGarage.Driveway.HALF_WIDTH+StarterGarage.Driveway.FLARE
			for end: float in [-1.,1.]:
				var edge: float = StarterGarage.Driveway.LOT_X+end*cut
				var length := 21.0-end*edge
				_detail(center+Vector3(edge+end*length*.5,.18,-20.8),Vector3(length,.24,.48),Color("bfc0bd"),false,"PHOTO_CURB")
		elif side<0 and Vector2i(ix,iz) in [Vector2i(-4,0),Vector2i(0,3)] and not WorldMode.regional:
			# Match the two Relay apron mouths. Keep the rest of the curb.
			for end in [-1.,1.]:
				_detail(center+Vector3(end*13.325,.18,-20.8),Vector3(15.35,.24,.48),Color("bfc0bd"),false,"PHOTO_CURB")
		elif not inner_z_edge:
			_detail(center + Vector3(0.0, 0.18, side * 20.8),
				Vector3(42.0, 0.24, 0.48), Color("bfc0bd"), false, "PHOTO_CURB")
		for slab in range(-4, 5):
			var offset := float(slab) * 4.2
			_detail(center + Vector3(side * 19.3, 0.151, offset), Vector3(0.065, 0.018, 3.3), Color("747c81"))
			# Dedicated HQ forecourt replaces generic joints within its paving.
			var joint_at := center + Vector3(offset, 0.151, side * 19.3)
			if garage_edge and absf(offset-StarterGarage.Driveway.LOT_X)<StarterGarage.Driveway.HALF_WIDTH+StarterGarage.Driveway.FLARE+1.65:
				continue
			var local_x := joint_at.x - SynaxisForecourt.ORIGIN.x
			var local_z := joint_at.z - SynaxisForecourt.ORIGIN.z
			if Vector2i(ix,iz) != SynaxisForecourt.BLOCK or not SynaxisForecourt.FRONTAGE.grow(1.65).has_point(Vector2(local_x,local_z)):
				_detail(joint_at, Vector3(3.3, 0.018, 0.065), Color("747c81"))

func _block_lot_profile(ix: int, iz: int, which: int) -> Dictionary:
	assert(WorldPlan.is_valid_block(ix, iz) and (which == 0 or which == 1))
	var key := Vector3i(ix, iz, which)
	if _lot_profile_cache.has(key):
		return _lot_profile_cache[key]
	# The canonical atlas is authoritative, even for legacy diagnostic callers.
	var profile := WorldPlan.lot_profile(ix, iz, which)
	profile.make_read_only()
	_lot_profile_cache[key] = profile
	return profile

func _build_block_shells(ix: int, iz: int) -> void:
	# The first stage places BOTH original, save-stable building collision
	# shells before any high-cost façade generation. This avoids a temporary
	# hole in vehicle collision while preparing the rest of the street.
	var center := Vector3((float(ix) + 0.5) * CELL, 0.0, (float(iz) + 0.5) * CELL)
	var district := get_district_at(center)
	for which in range(2):
		var profile := _block_lot_profile(ix, iz, which)
		var at := WorldPlan.parcel_center(center,which,profile.depth)
		var started := StreamProfile.begin()
		_build_building(at, profile, district, ix, iz, which, true)
		if started != 0:
			StreamProfile.end(started, "parcel_shell_build_and_attach", {"block": [ix, iz], "lot": which})

func _build_block_lot(ix: int, iz: int, which: int) -> void:
	if _campus_review_block(Vector2i(ix,iz)) and which!=SynaxisHQ.LOT:
		return
	var lot := _active_chunk.get_node_or_null("WalkInLot_%d"%which) as WalkInLot
	if lot and not lot.clothing_store_id.is_empty():
		lot.finish_displays()
	if lot and lot.physical_venue_id == "helix_espresso":
		lot.finish_displays()
		_row.fit_cafe(lot)
	var center := Vector3((float(ix) + 0.5) * CELL, 0.0, (float(iz) + 0.5) * CELL)
	var profile := _block_lot_profile(ix, iz, which)
	if (not WorldPlan.is_core_block(ix, iz)) or WorldPlan.lot_variant_index(ix, iz, world_seed) > 0:
		_statistics["variant_lots"] += 1
	var at := WorldPlan.parcel_center(center,which,profile.depth)
	_build_building(at, profile, get_district_at(center), ix, iz, which, false, true)
	_motion_print.install(_active_chunk, Vector3i(ix, iz, which))
	_statistics["authored_lots"] += 1

# Changes belong to this city instance. No polling and no references
# keeping a streamed-out room, its lights or its audio alive.
var _open_doors := {}
var _door_refs := {}

func _remember_door(open: bool, key: String) -> void:
	if open:
		_open_doors[key] = true
	else:
		_open_doors.erase(key)

func _bind_door(key: String, door: Node) -> void:
	_door_refs[key] = weakref(door)
	door.connect("requested", _remember_door.bind(key))
	if _open_doors.has(key):
		door.call("restore_open",true)

func capture_doors(state: Dictionary, owns_home: bool) -> void:
	var ordinary := _open_doors.duplicate()
	if ordinary.erase(WorldPlan.HOME_DOOR) and owns_home:
		state["home_door_open"] = true
	if ordinary.erase(WorldPlan.REPAIR_DOOR):
		state["night_shift_door_open"] = true
	if not ordinary.is_empty():
		state["open_doors"] = ordinary

func restore_doors(state: Dictionary) -> void:
	_open_doors = state.get("open_doors",{}).duplicate()
	_remember_door(state.get("home_door_open",false),WorldPlan.HOME_DOOR)
	_remember_door(state.get("night_shift_door_open",false),WorldPlan.REPAIR_DOOR)
	# Restore already staged collision shells too, including an in-place
	# load that switches back to a save with no door changes.
	for key in _door_refs:
		var door: Node = _door_refs[key].get_ref()
		if is_instance_valid(door) and door.is_inside_tree():
			door.call("restore_open", _open_doors.has(key))

func _build_brickwater_alley(ix: int, iz: int) -> void:
	var left := _block_lot_profile(ix,iz,0)
	var right := _block_lot_profile(ix,iz,1)
	var alley := ServiceAlley.instantiate() as BrickwaterAlley
	alley.configure(-WorldPlan.LOT_OFFSET+float(left["width"])*0.5,WorldPlan.LOT_OFFSET-float(right["width"])*0.5)
	_active_chunk.add_child(alley)
	_bind_door(WorldPlan.REPAIR_DOOR,alley.get_node("NightShiftRepairs").get("door"))

func synaxis_headquarters() -> Node3D:
	var chunk: Node3D = _loaded.get(SynaxisHQ.BLOCK)
	if chunk == null and _staging.has(SynaxisHQ.BLOCK):
		chunk = _staging[SynaxisHQ.BLOCK]["node"]
	return chunk.get_node_or_null("SynaxisHeadquarters") if is_instance_valid(chunk) else null

func starter_garage(at: Vector3) -> Node3D:
	if not at.is_finite() or _grid_cell(at) != StarterGarage.BLOCK:
		return null
	var chunk: Node3D = _loaded.get(StarterGarage.BLOCK)
	if chunk == null and _staging.has(StarterGarage.BLOCK):
		chunk = _staging[StarterGarage.BLOCK]["node"]
	return chunk.get_node_or_null("StarterGarage") if is_instance_valid(chunk) else null

func nearby_walk_in(at: Vector3) -> Node3D:
	if not at.is_finite():
		return null
	var block := _grid_cell(at)
	var chunk: Node3D = _loaded.get(block)
	if chunk == null and _staging.has(block):
		chunk = _staging[block]["node"]
	if not is_instance_valid(chunk):
		return null
	for which in range(2):
		var lot := chunk.get_node_or_null("WalkInLot_%d" % which) as Node3D
		if lot != null and (lot.call("doorway_reachable",at) or lot.call("contains",at)):
			return lot
	return null

func update_walk_in_light(at: Vector3) -> void:
	var next := nearby_walk_in(at)
	if next != _lit_walk_in:
		if is_instance_valid(_lit_walk_in):
			_lit_walk_in.call("set_local_light",false)
		_lit_walk_in = next
	if is_instance_valid(next):
		next.call("set_local_light",true,at)

func blue_hour_notice_at(at: Vector3) -> String:
	if not BlueHourRoom.enabled() or not at.is_finite() or _grid_cell(at) != Vector2i.ZERO:
		return ""
	var chunk: Node3D = _loaded.get(Vector2i.ZERO)
	if not is_instance_valid(chunk) and _staging.has(Vector2i.ZERO):
		chunk = _staging[Vector2i.ZERO]["node"]
	if not is_instance_valid(chunk):
		return ""
	var room := chunk.get_node_or_null("PhotorealFrontage_0_0_0/BlueHourPublicRoom") as BlueHourRoom
	return room.read_near(at) if is_instance_valid(room) else ""

func dock_9_notice_at(at: Vector3) -> String:
	if not Dock9Room.dock_enabled() or not at.is_finite() or _grid_cell(at) != Vector2i(-1, 0):
		return ""
	var cell := Vector2i(-1, 0)
	var chunk: Node3D = _loaded.get(cell)
	if not is_instance_valid(chunk) and _staging.has(cell):
		chunk = _staging[cell]["node"]
	if not is_instance_valid(chunk):
		return ""
	var room := chunk.get_node_or_null("PhotorealFrontage_-1_0_1/Dock9ProvisionsRoom") as Dock9Room
	return room.read_near(at) if is_instance_valid(room) else ""

func repair_storefront() -> Node3D:
	var block := BrickwaterAlley.PILOT_BLOCK
	var chunk: Node3D = _loaded.get(block)
	if chunk == null and _staging.has(block):
		chunk = _staging[block]["node"]
	return chunk.get_node_or_null("BrickwaterServiceAlley/NightShiftRepairs") if chunk != null else null

func _repair_parcel_around_room(volume: StaticBody3D, size: Vector3) -> void:
	var half := size * 0.5
	var west := half.x + BrickwaterRepair.BACK
	var entrance := BrickwaterRepair.DOOR_Z + WorldPlan.PUBLIC_FACADE_SETBACK - half.z
	var south := entrance + BrickwaterRepair.Z_MIN
	var north := entrance + BrickwaterRepair.Z_MAX
	var ceiling := -half.y + BrickwaterRepair.CEILING - 0.01
	_parcel_section(volume, "UnchangedParcelWest", -half, Vector3(west, half.y, half.z))
	_parcel_section(volume, "UnchangedParcelSouth", Vector3(west, -half.y, -half.z), Vector3(half.x, half.y, south))
	_parcel_section(volume, "UnchangedParcelNorth", Vector3(west, -half.y, north), half)
	_parcel_section(volume, "UpperFloors", Vector3(west, ceiling, south), Vector3(half.x, half.y, north))

func _parcel_section(volume: StaticBody3D, label: String, low: Vector3, high: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.name = label
	collider.shape = _static_box_shape(high - low)
	collider.position = (low + high) * 0.5
	volume.add_child(collider)

func _build_brickwater_neighbor(ix: int, iz: int) -> void:
	var left := _block_lot_profile(ix, iz, 0)
	var right := _block_lot_profile(ix, iz, 1)
	var facade := BrickwaterArchitecture.new()
	facade.name = "BrickwaterNeighborArchitecture"
	facade.position = Vector3((float(ix)+0.5)*CELL,0.0,(float(iz)+0.5)*CELL)
	facade.configure(-10.5 + float(left["width"]) * 0.5, 10.5 - float(right["width"]) * 0.5, true)
	_active_chunk.add_child(facade)

func _build_block_street(ix: int, iz: int) -> void:
	var center := Vector3((float(ix) + 0.5) * CELL, 0.0, (float(iz) + 0.5) * CELL)
	var district := get_district_at(center)
	# The pilot replaces the old raised decorative slab and ghost dumpster.
	if ShopRow.LANES.has(Vector2i(ix,iz)):
		_row.passage(_active_chunk,Vector2i(ix,iz),center)
	elif Vector2i(ix,iz) != BrickwaterAlley.PILOT_BLOCK and not _campus_review_block(Vector2i(ix,iz)):
		_detail(center + Vector3(0.0, 0.155, 3.0), Vector3(3.8, 0.035, 25.0), Color("353e48"))
		for mark in range(4):
			_detail(center + Vector3(0.0, 0.175, -6.0 + float(mark) * 6.0), Vector3(3.4, 0.02, 0.10), Color("62686e"))
	_furniture(center, district)
	if Vector2i(ix,iz) in [Vector2i(-3,-2),Vector2i(0,-4)]:
		_market_lights(center,district=="NORTH QUAY")
	_statistics["street_props"] += 1

func _market_lights(center:Vector3,quay:bool)->void:
	# Reuse the existing formed copper pendant, centred on each stall ridge.
	# The scaled rose meets the underside of the 2.891 m top rail.
	var pair := MultiMesh.new()
	pair.transform_format=MultiMesh.TRANSFORM_3D
	pair.mesh=HighStreet.mesh_for("Pendant",1 if quay else 0)
	pair.instance_count=2
	var rig := MultiMeshInstance3D.new()
	rig.name="MarketPendants"
	rig.multimesh=pair
	rig.position=center+Vector3(0,.14,-18.6)
	rig.visibility_range_end=42.
	rig.visibility_range_end_margin=4.
	_active_chunk.add_child(rig)
	const SCALE := .405
	for i in 2:
		var mount := Vector3(-5.+10.*i,2.85,0.)
		pair.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*SCALE),mount-Vector3.UP*5.07*SCALE))
		var spot := SpotLight3D.new()
		spot.position=mount-Vector3.UP*(1.94*SCALE+.043)
		spot.rotation.x=-PI*.5
		spot.light_color=HighStreet.TONES[1 if quay else 0]
		spot.light_energy=2.45
		spot.light_specular=.27
		spot.spot_range=3.46
		spot.spot_angle=64.
		spot.distance_fade_enabled=true
		spot.distance_fade_begin=12.
		spot.distance_fade_length=7.
		rig.add_child(spot)


func _build_landmark(center: Vector3, name: String) -> void:
	# Permanent city anchors. Open pedestrian space remains for later story scenes.
	var label_color := Color("ffe0a2")
	match name:
		"LANTERN COURT":
			label_color = Color("f4ba67")
			# Low market pavilion; open arcade with lantern-like light bars.
			_solid(center + Vector3(0.0, 2.20, 15.0), Vector3(18.0, 4.1, 5.0), Color("564759"))
			_detail(center + Vector3(0.0, 4.55, 15.0), Vector3(19.4, 0.35, 6.1), Color("e8a77b"))
			for x in [-8.0, -2.7, 2.7, 8.0]:
				_detail(center + Vector3(x, 3.1, 12.35), Vector3(0.20, 2.2, 0.20), Color("ffbf77"), true)
			for x in [-8.0, 8.0]:
				for z in [-4.0, 4.0]:
					_detail(center + Vector3(x, 2.6, z), Vector3(0.34, 5.0, 0.34), Color("75677c"))
				_detail(center + Vector3(x, 5.20, 0.0), Vector3(0.4, 0.23, 11.0), Color("d29364"), true)
			_label("LANTERN COURT", center + Vector3(0.0, 3.35, 12.494), label_color, 38, PI, false)
		"HELIX TERMINAL":
			label_color = Color("6de5ee")
			# Civic rail canopy, structural ribs and turquoise station indicator.
			_solid(center + Vector3(0.0, 0.48, 0.0), Vector3(22.0, 0.82, 12.0), Color("4f6971"))
			_detail(center + Vector3(0.0, 0.93, 0.0), Vector3(21.3, 0.11, 11.4), Color("9aadb0"))
			for x in [-10.2, 10.2]:
				for z in [-4.8, 4.8]:
					_solid(center + Vector3(x, 4.4, z), Vector3(0.56, 7.4, 0.56), Color("506c7c"))
			_detail(center + Vector3(0.0, 8.25, 0.0), Vector3(25.5, 0.42, 16.0), Color("263c55"))
			for x in [-9.0, -3.0, 3.0, 9.0]:
				_detail(center + Vector3(x, 8.0, -7.8), Vector3(0.25, 0.33, 0.22), label_color, true)
			_detail(center + Vector3(0.0, 5.30, -8.2), Vector3(13.5, 1.85, 0.20), Color("19273c"))
			_label("HELIX TERMINAL", center + Vector3(0.0, 5.3, -8.306), label_color, 60, PI, false)
		"FOUNDRY COMMONS":
			# Keep the plinth and its exact collision. The plaza now supplies
			# the continuous walk and bevels across the former cross paths.
			_solid(center + Vector3(0.0, 1.08, -6.0), Vector3(4.7, 1.7, 4.7), Color("5c666c"))
			var kit := preload("res://assets/models/nightgrid/foundry/switchback.glb").instantiate()
			var sculpture := kit.get_node("Crucible") as MeshInstance3D
			sculpture.owner = null
			kit.remove_child(sculpture)
			sculpture.position = center + Vector3.BACK*7
			_active_chunk.add_child(sculpture)
			kit.free()
		"NORTH QUAY EXCHANGE":
			label_color = Color("81dace")
			# Walk-through covered market and public board, not a solid facade.
			for x in [-13.0, 13.0]:
				for z in [-10.0, 10.0]:
					_solid(center + Vector3(x, 3.20, z), Vector3(0.58, 6.3, 0.58), Color("738d91"), "METAL")
			_solid(center + Vector3(0.0, 6.55, 0.0), Vector3(31.0, 0.42, 24.0), Color("365c65"), "METAL")
			_detail(center + Vector3(0.0, 6.85, -12.0), Vector3(30.0, 0.18, 0.18), label_color, true)
			for row in [-6.0, 6.0]:
				for x in [-9.0, -3.0, 3.0, 9.0]:
					var counter := MarketCounter.new()
					counter.name = "MarketCounter_%d_%d" % [int(x),int(row)]
					counter.stock_variant = posmod(roundi(x / 6.0) + (1 if row > 0 else 0), 3)
					counter.position = center + Vector3(x,.15,row)
					_active_chunk.add_child(counter)
			for x in [-6.0, -1.85, 4.8, 10.6]:
				var carton := MarketCarton.new()
				carton.name = "DeliveryCarton_%d" % roundi(x * 100.0)
				carton.delivery_variant = 0 if x < 0.0 else 1
				carton.position = center + Vector3(x, 0.15, -11.55)
				carton.rotation.y = x * 0.12
				_active_chunk.add_child(carton)
			_north_quay_market_sign(center, label_color)
		"PIER NINE DEPOT":
			label_color = Color("e2ac76")
			# Open loading lanes, freight stacks and a signal gantry.
			for x in [-16.0, 16.0]:
				_detail(center + Vector3(x, 0.22, 0.0), Vector3(0.28, 0.16, 36.0), Color("d6ad70"))
			for row in [-11.0, 11.0]:
				for x in [-12.0, 12.0]:
					_solid(center + Vector3(x, 2.3, row), Vector3(7.5, 4.15, 7.0), Color("6b777c"), "METAL")
					_detail(center + Vector3(x, 4.50, row), Vector3(8.0, 0.24, 7.5), Color("dc9e64"))
			_detail(center + Vector3(0.0, 7.4, 16.5), Vector3(28.0, 0.46, 0.55), label_color)
			for x in [-14.0, 14.0]:
				_detail(center + Vector3(x, 3.95, 16.5), Vector3(0.56, 7.5, 0.56), Color("7e9298"))
			_label("PIER NINE DEPOT", center + Vector3(0.0, 7.4, 16.219), Color("162439"), 27, PI, false)
		"HORIZON COMMONS":
			label_color = Color("a8dfa6")
			# Public green and walk-through health pavilion.
			_detail(center + Vector3(0.0, 0.19, 0.0), Vector3(36.0, 0.11, 5.0), Color("dbd8c9"), false, "GARDEN_PATH")
			for side in [-1.,1.]:
				_detail(center+Vector3(0,.19,side*10.25),Vector3(5.,.11,15.5),Color("dbd8c9"),false,"GARDEN_PATH")
			var garden := HorizonGarden.new()
			garden.name = "HorizonCommonsGarden"
			garden.position = center
			_active_chunk.add_child(garden)
			for x in [-13.0, 13.0]:
				for z in [-12.0, 12.0]:
					_detail(center + Vector3(x, 0.19, z), Vector3(5.5, 0.13, 5.4), Color("4d8068"))
			for x in [-8.0, 8.0]:
				_solid(center + Vector3(x, 2.70, 11.0), Vector3(0.40, 5.0, 0.40), Color("729d9a"))
			_solid(center + Vector3(0.0, 5.4, 11.0), Vector3(22.0, 0.45, 8.5), Color("4b7176"), "METAL")
			_detail(center + Vector3(0.0, 5.12, 7.05), Vector3(4.08, 0.13, 0.22),
				Color("415355"), false, "METAL")
			_detail(center + Vector3(0.0, 5.035, 7.05), Vector3(4.0, 0.045, 0.15), Color("e4fae2"), true)
			_label("HORIZON COMMONS", center + Vector3(0.0, 5.4, 6.744), label_color, 25, PI, false)
		"SOUTHWORKS HALL":
			label_color = Color("ebc38c")
			# Municipal service counter, bell canopy, public benches.
			_solid(center + Vector3(0.0, 2.7, 12.0), Vector3(22.0, 4.6, 6.5), Color("5d606b"))
			_detail(center + Vector3(0.0, 5.25, 12.0), Vector3(23.2, 0.46, 7.2), Color("9b8978"))
			for x in [-9.0, -3.0, 3.0, 9.0]:
				_detail(center + Vector3(x, 2.4, 8.5), Vector3(0.36, 4.1, 0.40), Color("c5ac8d"))
			for x in [-12.0, 12.0]:
				for z in [-7.0, 2.0]:
					_detail(center + Vector3(x, 0.65, z), Vector3(3.2, 1.0, 1.4), Color("798084"))
			_detail(center + Vector3(0.0, 6.0, 9.0), Vector3(6.0, 0.14, 0.18), label_color, true)
			_label("SOUTHWORKS HALL", center + Vector3(0.0, 5.25, 8.394), label_color, 27, PI, false)
		"SABLE SQUARE":
			label_color = Color("fc7fcb")
			# Permanent community stage, public plaza and overhanging marquee.
			_solid(center + Vector3(0.0, 1.0, 11.0), Vector3(19.0, 1.6, 9.5), Color("384057"))
			_solid(center + Vector3(0.0, 5.75, 15.5), Vector3(22.0, 0.55, 1.1), Color("28273e"))
			for x in [-10.4, 10.4]:
				_detail(center + Vector3(x, 4.6, 15.5), Vector3(0.44, 8.8, 0.44), Color("9b6190"))
			for stripe in range(-5, 6):
				_detail(center + Vector3(float(stripe) * 1.77, 2.25, 6.0), Vector3(1.0, 0.17, 0.25), label_color, true)
			_label("SABLE SQUARE", center + Vector3(0.0, 5.75, 14.944), label_color, 32, PI, false)
	_statistics["street_props"] += 1

func _build_building(center: Vector3, profile: Dictionary, district: String, ix: int, iz: int, which: int,
		shell_only: bool = false, shell_prebuilt: bool = false) -> void:
	var height: float = profile["height"]
	var width: float = profile["width"]
	var depth: float = profile["depth"]
	var wall := Color(str(profile["wall"]))
	var surface_kind: String = profile["material"]
	var front := center.z - depth / 2.0
	if _campus_review_block(Vector2i(ix,iz)) and which!=SynaxisHQ.LOT:
		return
	if Vector2i(ix,iz) == SynaxisHQ.BLOCK and which == SynaxisHQ.LOT:
		if not shell_prebuilt:
			var headquarters := _idle_office if _idle_office != null else SynaxisHQ.new()
			_idle_office = null
			headquarters.name = "SynaxisHeadquarters"
			headquarters.position = SynaxisHQ.ORIGIN
			if _campus_review_block(Vector2i(ix,iz)):
				headquarters.set_meta("retained_campus_review",true)
			var attach_started := StreamProfile.begin()
			_active_chunk.add_child(headquarters)
			if attach_started != 0:
				StreamProfile.end(attach_started, "synaxis_hq_scene_attach", {"block": [ix, iz], "lot": which})
			if _campus_review_block(Vector2i(ix,iz)):
				preload("res://scripts/synaxis_campus_review.gd").install(headquarters,_campus_review)
			var forecourt := SynaxisForecourt.new()
			forecourt.name = "SynaxisForecourt"
			forecourt.position = SynaxisForecourt.ORIGIN
			attach_started = StreamProfile.begin()
			_active_chunk.add_child(forecourt)
			if attach_started != 0:
				StreamProfile.end(attach_started, "synaxis_forecourt_scene_attach", {"block": [ix, iz], "lot": which})
		if not shell_only:
			_statistics["buildings"] += 1
			_statistics["storefronts"] += 1
		return
	if Vector2i(ix,iz) == StarterGarage.BLOCK and which == StarterGarage.LOT:
		if not shell_prebuilt:
			var garage := StarterGarage.new()
			garage.name = "StarterGarage"
			garage.position = Vector3(center.x,.15,front)
			garage.configure(width,height,depth,wall,surface_kind)
			_active_chunk.add_child(garage)
		if not shell_only:
			_statistics["buildings"] += 1
			_statistics["storefronts"] += 1
		return
	var quay_coffee := _quay_coffee_pilot and Vector2i(ix, iz) == QUAY_COFFEE_BLOCK \
			and which == QUAY_COFFEE_LOT

	var back := center.z + depth / 2.0
	var left := center.x - width / 2.0
	var right := center.x + width / 2.0
	# Preserve the save-stable collider but do not render an opaque block
	# behind the recessed photo-material architecture. West Docks Dock Watch
	# is the real civic storefront at (-4,-1), left (west) lot.
	var address := Vector3i(ix,iz,which)
	var dock_watch_exposure := address == WorldPlan.DOCK_WATCH
	var dock_service_exposure := address == WorldPlan.DOCK_SERVICE
	var crane_gear_exposure := address == WorldPlan.CRANE_GEAR
	var exchange_walk_in: bool = address in WorldPlan.EXCHANGE_SHOPS
	var blue_hour_preview: bool = exchange_walk_in and ix == 0 and BlueHourRoom.enabled() and BlueHourRoom.accommodates(width, height, depth)
	var dock_9_preview: bool = exchange_walk_in and ix == -1 and Dock9Room.dock_enabled() and BlueHourRoom.accommodates(width, height, depth)
	var brickwater_exposure := Vector2i(ix, iz) in [BrickwaterAlley.PILOT_BLOCK, BrickwaterArchitecture.NEIGHBOR_BLOCK]
	var brickwater_repair := Vector2i(ix, iz) == BrickwaterAlley.PILOT_BLOCK and which == 0
	var authored_exposure: bool = dock_watch_exposure or dock_service_exposure or crane_gear_exposure or exchange_walk_in or brickwater_exposure
	# Preserve the Vesper window pilot and the private starter apartment.
	var retrofit := not quay_coffee and not authored_exposure and Vector2i(ix,iz) != Vector2i(-3,-3) and not (
		Vector2i(ix,iz) == StarterHome.BLOCK and which == StarterHome.LOT)
	var shell_at := Vector3(center.x, height / 2.0 + 0.15, center.z)
	var shell_size := Vector3(width, height, depth)
	if not shell_prebuilt:
		if authored_exposure:
			var volume := StaticBody3D.new()
			volume.name = "PreservedBuildingCollision"
			volume.position = shell_at
			if brickwater_repair:
				_repair_parcel_around_room(volume, shell_size)
			elif blue_hour_preview or dock_9_preview:
				var datum := Vector3(0.0, -height * 0.5, -depth * 0.5)
				var boxes := Dock9Room.dock_occupancy_boxes(width, height, depth) if dock_9_preview else BlueHourRoom.occupancy_boxes(width, height, depth)
				for entry in boxes:
					var solid := CollisionShape3D.new()
					solid.name = ("%sStageZeroSolid_%d" % ["Dock9" if dock_9_preview else "BlueHour", volume.get_child_count()])
					solid.position = datum + (entry[0] as Vector3)
					solid.shape = _static_box_shape(entry[1])
					volume.add_child(solid)
			elif exchange_walk_in:
				# Replace JUST the two fixed Central Exchange whole-volume boxes
				# with a tightly partitioned four-Box collision envelope. The
				# previously solid center is now a 2.84m x 3.35m pedestrian
				# vestibule ending in a real back wall, not a collision trap.
				# This is constructed in stage 0 before the expensive visual art,
				# so nobody ever loses the surrounding building's street collider.
				var portal_half: float = 1.42
				var portal_depth: float = 3.35
				var portal_height: float = 3.17
				var flank_width: float = (width * 0.5 - portal_half)
				for side in [-1.0, 1.0]:
					var flank := CollisionShape3D.new()
					flank.name = "BuildingColliderFlank_%d" % int(side)
					flank.shape = _static_box_shape(Vector3(flank_width, height, depth))
					flank.position = Vector3(side * (width * 0.5 + portal_half) * 0.5, 0.0, 0.0)
					volume.add_child(flank)
				var rear := CollisionShape3D.new()
				rear.name = "BuildingColliderVestibuleRear"
				rear.shape = _static_box_shape(Vector3(portal_half * 2.0, height, depth - portal_depth))
				rear.position = Vector3(0.0, 0.0, portal_depth * 0.5)
				volume.add_child(rear)
				var header := CollisionShape3D.new()
				header.name = "BuildingColliderVestibuleHeader"
				header.shape = _static_box_shape(Vector3(portal_half * 2.0, height - portal_height, portal_depth))
				header.position = Vector3(0.0, portal_height * 0.5, -(depth - portal_depth) * 0.5)
				volume.add_child(header)
			else:
				# Source-owned West Docks warehouse and civic façades retain the
				# complete original single-Box save-stable collision as before.
				var collision := CollisionShape3D.new()
				collision.name = "BuildingCollider"
				collision.shape = _static_box_shape(shell_size)
				volume.add_child(collision)
			(_active_chunk if _active_chunk != null else self).add_child(volume)
		else:
			# Physical ground-floor room: collision and visible shell are ready
			# in the first streaming stage, before decorative façade batches.
			var lot := WalkInLot.new()
			lot.name = "WalkInLot_%d" % which
			lot.position = Vector3(center.x, .15, front)
			lot.configure(width, height, depth, wall, surface_kind, _row if retrofit else null, district)
			# Furniture has physical collision and must exist before the lot is
			# walkable. Never create new obstacles inside an occupied room.
			if Vector2i(ix,iz) == StarterHome.BLOCK and which == StarterHome.LOT:
				lot.call("dress_home", StarterHome.ID)
			elif not ClothingStore.for_lot(Vector2i(ix,iz),which).is_empty():
				var store_id := ClothingStore.for_lot(Vector2i(ix,iz),which)
				if shell_only:
					lot.prepare_clothing_store(store_id)
				else:
					lot.dress_clothing_store(store_id)
			else:
				var dealer := ArmsDealer.for_lot(Vector2i(ix,iz),which)
				if not dealer.is_empty():
					lot.fit_dealer(dealer)
				lot.call("dress",district,ACCENT[district],abs(ix * 11 + iz * 17 + which * 3),ix==0 and iz == -3 and which==1)
			if ix == 0 and iz == -3 and which == 1:
				lot.bind_physical_venue("helix_espresso",shell_only)
				if not shell_only:
					_row.fit_cafe(lot)
			(_active_chunk if _active_chunk != null else self).add_child(lot)
			_bind_door(WorldPlan.parcel_id(Vector2i(ix,iz),which),lot.door)
	if shell_only:
		return
	var mill_return := Vector2i(ix,iz)==BrickwaterArchitecture.NEIGHBOR_BLOCK and which==1
	if brickwater_exposure:
		var envelope := BrickwaterEnvelope.new()
		envelope.name = "BrickwaterEnvelope_%d" % which
		envelope.position = Vector3(center.x, 0.15, center.z)
		_active_chunk.add_child(envelope)
		envelope.install(Vector3(width, height, depth), which, wall, surface_kind,
			Vector2i(ix, iz) == BrickwaterArchitecture.NEIGHBOR_BLOCK)
		if mill_return:
			_row.mill_flank(envelope,shell_size)
	_statistics["buildings"] += 1
	# Replace fake-window blockout with contiguous UV-mapped wall surfaces
	# around actual 3D openings. Keep collision, seeds and public door anchors.
	if dock_service_exposure:
		# Neighbor of the fixed Dock Watch civic shop. An official CC0
		# photogrammetric glTF gives real shutter geometry/PBR on a cohesive
		# UV-authored building shell, with the SAME invisible save collider.
		var service := WestDocksService.new()
		service.name = "WestDocksServiceFrontage"
		service.configure(width, height, depth)
		service.position = Vector3(center.x, 0.15, center.z)
		_active_chunk.add_child(service)
		_statistics["storefronts"] += 1
		return
	if crane_gear_exposure:
		# Actual UV-authored 3D building replacing the old opaque window-sticker
		# block. Same original save-stable parcel collider, public shop address,
		# roads/sidewalks and streaming lifetime.
		var crane_gear := CraneGearWarehouse.new()
		crane_gear.name = "OriginalCraneGearWarehouse"
		crane_gear.configure(width, height, depth)
		crane_gear.position = Vector3(center.x, 0.15, center.z)
		_active_chunk.add_child(crane_gear)
		_statistics["storefronts"] += 1
		return
	if authored_exposure and not brickwater_exposure:
		var names: Array = SHOPS[district]
		var stable_name: String = "DOCK WATCH DESK" if dock_watch_exposure else names[abs(ix * 11 + iz * 17 + which * 3) % names.size()]
		var facade := CentralFrontage.new()
		facade.name = "PhotorealFrontage_%d_%d_%d" % [ix, iz, which]
		facade.configure(width, height, depth, district, stable_name, exchange_walk_in)
		facade.position = Vector3(center.x, 0.15, front)
		_active_chunk.add_child(facade)
		if exchange_walk_in:
			_row.exchange_back(facade,shell_size,district=="BRICKWATER")
		if blue_hour_preview or dock_9_preview:
			var imported := facade.get_node_or_null("Original3DWalkInRetailVestibule/SourceAuthoredPhotoGLTF") as Node3D
			var room: BlueHourRoom = Dock9Room.new() if dock_9_preview else BlueHourRoom.new()
			if imported != null and room.build_from(imported):
				facade.add_child(room)
			else:
				room.free()
				push_error("Public room preview could not preserve the authored frontage: " + stable_name)
		_statistics["storefronts"] += 1
		return

	if retrofit:
		var shop := _active_chunk.get_node("WalkInLot_%d" % which) as Node3D
		_row.complete(shop,district,shell_size,WalkInLot.UPPER_HEIGHT,surface_kind)
		if (ix in [-1,0] and iz in [-2,-1,0,1] and ((ix==-1 and which==1) or (ix==0 and which==0))) or Vector3i(ix,iz,which) in [Vector3i(-3,1,1),Vector3i(0,-3,1),Vector3i(0,-4,0)]:
			_row.service_return(shop,shell_size,district,-1. if which==0 else 1.)
		var site := str(_public_signs.get(Vector3i(ix,iz,which),""))
		if site == "east_fire":
			_row.fit_rescue(shop)
		if site.is_empty():
			var businesses: Array = SHOPS[district]
			var title: String = businesses[abs(ix * 11 + iz * 17 + which * 3) % businesses.size()]
			var retailer := ClothingStore.for_lot(Vector2i(ix,iz),which)
			var arms := ArmsDealer.for_lot(Vector2i(ix,iz),which)
			if not arms.is_empty():
				title = ArmsDealer.STORES[arms].name.to_upper()
			elif not retailer.is_empty():
				var tenant: Dictionary = ClothingStore.STORES[retailer]
				title = str(tenant.name) + " / " + str(tenant.style)
			_label(title,Vector3(0,3.797,-1.942),ACCENT[district],39,PI,false,shop)
		_statistics["storefronts"] += 1
		return
	# Split the street-level plinth at the walk-through opening.
	if not authored_exposure and not quay_coffee:
		var panel_width := (width + .20 - WalkInLot.DOOR_WIDTH) * .5
		for side in [-1.0, 1.0]:
			_detail(Vector3(center.x + side * (WalkInLot.DOOR_WIDTH + panel_width) * .5, .47, front - .15), Vector3(panel_width, .80, .22), Color("313743"))
	elif authored_exposure:
		_detail(Vector3(center.x, 0.47, front - 0.15), Vector3(width + 0.20, 0.80, 0.22), Color("313743"))
	_detail(Vector3(center.x, height + 0.30, center.z), Vector3(width + 0.72, 0.54, depth + 0.72), Color("1b2634"))
	_detail(Vector3(center.x, height + 1.26, center.z + 1.4), Vector3(width * 0.34, 1.65, depth * 0.31), Color("36404b"))
	for vent in range(3):
		var vx := center.x + (float(vent) - 1.0) * width * 0.25
		_detail(Vector3(vx, height + 2.35, center.z + depth * 0.17), Vector3(1.35, 0.65, 1.1), METAL)
		_detail(Vector3(vx, height + 2.72, center.z + depth * 0.17), Vector3(1.52, 0.10, 1.25), Color("9cabb2"))
	if district == "BRICKWATER" or district == "WEST DOCKS":
		# Rooftop water tank and a vertical fire escape.
		_detail(Vector3(center.x + 3.8, height + 3.2, center.z), Vector3(3.6, 4.4, 3.6), Color("4f6570"))
		_detail(Vector3(center.x + 3.8, height + 5.5, center.z), Vector3(4.0, 0.22, 4.0), Color("a0a2a0"))
		if not mill_return and not (brickwater_exposure and which == 0):
			for floor_step in range(2, int(height / 3.4)):
				var step_y := float(floor_step) * 3.4
				_detail(Vector3(right + 0.28, step_y, center.z + 0.5), Vector3(0.65, 0.17, 5.4), Color("65757c"))
				_detail(Vector3(right + 0.54, step_y + 0.9, center.z + 0.5), Vector3(0.09, 1.70, 5.3), Color("819198"))
	# Replace front window stickers on the Moon Noodles parcel with an
	# original continuous frame/reveal/glazing assembly; retain RNG draws.
	var court_windows := _has_foundry_court(Vector2i(ix, iz))
	var pilot_windows := ix == -3 and iz == -3
	var window_specs: Array[Dictionary] = []
	# Carefully varied windows. Lit and dark windows avoid checkerboard monotony.
	for floor_index in range(2, int(height / 3.3)):
		var fy := float(floor_index) * 3.3 + 0.10
		for window_index in range(4):
			var wx := center.x + (float(window_index) - 1.5) * width * 0.205
			var lit := _rng.randf() > (0.52 if district == "BRICKWATER" else 0.30)
			var glass := Color("b7d7cf") if lit else DARK_GLASS
			var glowing := lit and _rng.randf() > 0.72
			if pilot_windows:
				window_specs.append({"x":wx-center.x,"y":fy,"width":width*0.135,"lit":lit,"glowing":glowing})
			else:
				_detail(Vector3(wx, fy, front - 0.095), Vector3(width * 0.135, 1.48, 0.09), glass, glowing, "GLASS" if not lit else "")
				_detail(Vector3(wx, fy - 0.81, front - 0.12), Vector3(width * 0.145, 0.12, 0.13), Color("101e2b"))
			if not court_windows:
				_detail(Vector3(wx, fy, back + 0.095), Vector3(width * 0.135, 1.48, 0.09), glass, false, "GLASS")
		# Floor banding gives each building a perceived internal structure.
		_detail(Vector3(center.x, fy - 1.55, front - 0.055), Vector3(width, 0.11, 0.13), Color("252d3d"))
		for side in [-1.0, 1.0]:
			for side_window in range(2):
				var wz := center.z + (float(side_window) - 0.5) * depth * 0.38
				# Keep the replacement wall and its recesses free of legacy glazing.
				var alley_side: bool = (which == 0 and side > 0.0) or (which == 1 and side < 0.0)
				if mill_return or ((brickwater_exposure or court_windows) and alley_side):
					continue
				_detail(Vector3(center.x + side * (width / 2.0 + 0.07), fy, wz), Vector3(0.11, 1.45, 2.0), Color("426178"), false, "GLASS")

	if pilot_windows and not window_specs.is_empty():
		var windows := VesperWindows.build(window_specs)
		windows.name = "VesperWindowAssembly_%d" % which
		windows.position = Vector3(center.x,0.0,front)
		_active_chunk.add_child(windows)

	# Street-level fascia must not cover the new physical passage.
	var sign_color: Color = ACCENT[district]
	if not authored_exposure:
		if not quay_coffee:
			var fascia_width := (width * .84 - WalkInLot.DOOR_WIDTH) * .5
			for side in [-1.0, 1.0]:
				_detail(Vector3(center.x + side * (WalkInLot.DOOR_WIDTH + fascia_width) * .5, 2.0, front - .12), Vector3(fascia_width, 2.75, .14), Color("182637"))
				_detail(Vector3(center.x + side * (WalkInLot.DOOR_WIDTH * .5 + .08), 1.64, front - .20), Vector3(.16, 3.08, .19), Color("647e8d"))
		if quay_coffee:
			var street_wall := QUAY_WALL_ART.instantiate() as Node3D
			street_wall.name = "GlasslineQuayStreetWall"
			street_wall.position = Vector3(center.x, .15, front)
			var masonry := street_wall.get_node("Masonry") as MeshInstance3D
			masonry.material_override = PhotoMasonry.surface(Color("bc795f"))
			_active_chunk.add_child(street_wall)
			var frontage := QUAY_COFFEE_ART.instantiate() as Node3D
			frontage.name = "GlasslineQuayCoffee"
			frontage.position = Vector3(center.x, .15, front)
			_active_chunk.add_child(frontage)
			for side in [-1.0, 1.0]:
				_detail(Vector3(center.x + side * 1.46, 1.68, front - .065),
					Vector3(.10, 3.05, .13), Color("343b37"))
			_detail(Vector3(center.x, 3.26, front - .07), Vector3(3.02, .12, .14), Color("343b37"))
		else:
			_detail(Vector3(center.x, 3.20, front - .20), Vector3(WalkInLot.DOOR_WIDTH + .3, .23, .19), sign_color)
		var lot := _active_chunk.get_node("WalkInLot_%d" % which)
		# Interior furniture and its collision were already built in stage zero.
		assert(lot.has_method("get_interior_batch_stats"))
		if quay_coffee:
			lot.call("install_fitted_entry_art", QUAY_DOOR_ART)
	else:
		_detail(Vector3(center.x, 2.0, front - 0.12), Vector3(width * 0.84, 2.75, 0.14), Color("182637"))
		_detail(Vector3(center.x, 2.0, front - 0.22), Vector3(2.10, 2.55, 0.08), Color("647e8d"), false, "GLASS")
		_detail(Vector3(center.x + 1.0, 2.0, front - 0.24), Vector3(0.07, 2.55, 0.12), Color("121b28"))
	_statistics["storefronts"] += 1
	if not quay_coffee:
		_detail(Vector3(center.x, 4.0, front - 0.24), Vector3(width * 0.86, 0.75, 0.22), Color("1b2636"))
		_detail(Vector3(center.x, 4.45, front - 0.27), Vector3(width * 0.88, 0.12, 0.19), sign_color, true)
		_detail(Vector3(center.x, 3.70, front - 0.27), Vector3(width * 0.88, 0.11, 0.19), sign_color, true)
		var names: Array = SHOPS[district]
		var label_text: String = "HELIX ESPRESSO" if ix == 0 and iz == -3 and which == 1 else names[abs(ix * 11 + iz * 17 + which * 3) % names.size()]
		if Vector2i(ix,iz) == StarterHome.BLOCK and which == StarterHome.LOT:
			label_text = StarterHome.NAME
		elif not ArmsDealer.for_lot(Vector2i(ix,iz),which).is_empty():
			label_text = ArmsDealer.STORES[ArmsDealer.for_lot(Vector2i(ix,iz),which)].name.to_upper()
		elif not ClothingStore.for_lot(Vector2i(ix,iz),which).is_empty():
			var store:Dictionary=ClothingStore.STORES[ClothingStore.for_lot(Vector2i(ix,iz),which)]
			label_text=str(store["name"])+" / "+str(store["style"])
		_label(label_text, Vector3(center.x, 4.08, front - 0.356), sign_color, 42, PI, false)
		for awning in range(4):
			var awning_x := center.x + (float(awning) - 1.5) * width * 0.19
			var color := sign_color if awning % 2 == 0 else Color("232c3c")
			_detail(Vector3(awning_x, 3.15, front - 1.08), Vector3(width * 0.19, 0.12, 1.75), color)
	# Corner rain pipes and electric conduit remain visible up close.
	_detail(Vector3(left + 0.35, height * 0.48, front - 0.20), Vector3(0.16, height * 0.90, 0.20), Color("87949d"))
	_detail(Vector3(right - 0.35, height * 0.48, front - 0.20), Vector3(0.16, height * 0.90, 0.20), Color("87949d"))
	_detail(Vector3(right - 0.6, 1.25, front - 0.30), Vector3(0.77, 1.05, 0.32), Color("89929d"))

func _north_quay_market_sign(center: Vector3, color: Color) -> void:
	# The canopy's existing underside is 6.34 m. Seat the top of this thin
	# sign cabinet into it by 20 mm, at the same north entrance as the old text.
	# This adds a render surface and shadow only, not another physics body.
	var panel := MeshInstance3D.new()
	panel.name = "NorthQuayCanopySign"
	panel.position = center + Vector3(0.0, 5.89, -11.95)
	panel.mesh = _static_box_mesh(Vector3(7.4, 0.94, 0.18))
	panel.material_override = Materials.surface("METAL", Color("243e43"))
	_active_chunk.add_child(panel)
	_label("NORTH QUAY EXCHANGE", Vector3(0.0, -0.03, -0.102), color, 46, PI, false, panel)
	_label("NORTH QUAY EXCHANGE", Vector3(0.0, -0.03, 0.102), color, 46, 0.0, false, panel)


func _label(value: String, at: Vector3, color: Color, point_size: int = 48,
		yaw: float = PI, double_sided: bool = true, sign_parent: Node3D = null) -> void:
	var sign := Label3D.new()
	sign.text = value
	sign.font_size = point_size
	sign.pixel_size = 0.011
	sign.modulate = color
	sign.outline_modulate = Color("070e1b")
	sign.outline_size = 8
	sign.position = at
	sign.rotation.y = yaw
	sign.double_sided = double_sided
	var host: Node3D = sign_parent if sign_parent != null else (_active_chunk if _active_chunk != null else self)
	host.add_child(sign)

func _furniture(center: Vector3, district: String) -> void:
	var color: Color = ACCENT[district]
	# Furnishing faces the road, stays on the sidewalks, not in traffic lanes.
	for side in [-1.0, 1.0]:
		_bin(center + Vector3(side * 19.5, 0.0, -12.8), district == "SOUTHWORKS")
		var grate_at := center + Vector3(side * 19.8, 0.1525, -3.5)
		if district == "SOUTHWORKS" or not StreetArt.place(_active_chunk,"grate",grate_at,Vector3(.54,.035,1.22),_street_variant(grate_at)):
			_detail(center + Vector3(side * 19.8, 0.17, -3.5), Vector3(0.54, 0.035, 1.22), Color("232d39"))
	if district == "VESPER MARKET" or district == "NORTH QUAY":
		_vendor(center + Vector3(-5.0, 0.14, -18.6), 1 if district == "NORTH QUAY" else 0)
		_vendor(center + Vector3(5.0, 0.14, -18.6), 2)
		if district == "NORTH QUAY":
			for bollard in [-14.0, 0.0, 14.0]:
				var post_at := center + Vector3(bollard,0.0,19.4)
				if not StreetArt.place(_active_chunk,"bollard",post_at,Vector3(.59,1.215,.59),_street_variant(post_at)):
					_detail(center + Vector3(bollard, 0.55, 19.4), Vector3(0.38, 1.1, 0.40), Color("80a9a8"))
					_detail(center + Vector3(bollard, 1.14, 19.4), Vector3(0.59, 0.15, 0.59), color)
	elif district == "BRICKWATER" or district == "WEST DOCKS" or district == "SOUTHWORKS":
		_crates(center + Vector3(-2.0, 0.0, -18.5), district == "SOUTHWORKS")
		_crates(center + Vector3(6.0, 0.0, -18.5), district == "SOUTHWORKS")
		if district == "WEST DOCKS":
			for x in [-7.0, 7.0]:
				_detail(center + Vector3(x, 0.25, 9.0), Vector3(2.6, 0.25, 5.4), Color("bd925b"))
				_detail(center + Vector3(x, 1.10, 9.0), Vector3(2.4, 1.4, 2.7), Color("657582"))
		elif district == "SOUTHWORKS":
			_detail(center + Vector3(0.0, 0.25, -14.0), Vector3(12.0, 0.04, 0.55), Color("d9b67d"))
			for x in [-9.0, 9.0]:
				_solid(center + Vector3(x, 1.20, -17.5), Vector3(0.30, 2.3, 0.30), Color("b5aa91"), "METAL")
	elif district == "GLASSLINE" or district == "HORIZON GARDENS":
		if Vector2i(floori(center.x / CELL),floori(center.z / CELL)) != SynaxisForecourt.BLOCK:
			_planter(center + Vector3(-4.0, 0.0, -18.4))
			_planter(center + Vector3(4.0, 0.0, -18.4))
		if district == "HORIZON GARDENS":
			_bench(center + _bench_offset(district))
			for flower in [-10.0, -6.0, 6.0, 10.0]:
				_detail(center + Vector3(flower, 0.60, 17.5), Vector3(1.20, 0.9, 1.10), Color("5d9879"))
				_detail(center + Vector3(flower, 1.12, 17.5), Vector3(0.42, 0.32, 0.42), Color("e6bd9f"))
	else:
		_vending(center + Vector3(-3.4, 0.0, -18.2), color)
		_bench(center + _bench_offset(district))
	# Retire the raised rectangular grime blocks. Ground art belongs in the
	# shared photographic materials, not floating solid-looking cuboids.

func _street_variant(at: Vector3) -> int:
	return posmod(roundi(at.x*0.5)+roundi(at.z*0.5),2)

func _bin(at: Vector3, physical: bool = false) -> void:
	if not physical and StreetArt.place(_active_chunk,"bin",at,Vector3(.92,.99,.92),_street_variant(at)):
		_statistics["street_props"] += 1
		return
	# Solid-looking waist-high street furniture must have an accurately
	# matched collision body at South Bus Works. Keep its thin lid cosmetic:
	# colliding both parts would introduce a seam/step at vehicle bumper level.
	if physical:
		_solid(at + Vector3.UP * 0.45, Vector3(0.8, 0.9, 0.8), Color("253e48"), "METAL")
	else:
		_detail(at + Vector3.UP * 0.45, Vector3(0.8, 0.9, 0.8), Color("253e48"))
	_detail(at + Vector3.UP * 0.94, Vector3(0.92, 0.10, 0.92), Color("728088"))
	_statistics["street_props"] += 1

const DUMPSTER_BODY = Vector3(2.35, 1.30, 1.80)
const DUMPSTER_LID = Vector3(2.48, 0.14, 1.90)
const DUMPSTER_BODY_Y = 0.65
const DUMPSTER_LID_Y = 1.37

func _has_foundry_court(block: Vector2i) -> bool:
	return block == LanternCourtPilot.BLOCK and "--lantern-court-pilot" in OS.get_cmdline_user_args()

func _build_dumpster(at: Vector3, fitted := false, foundry_finish := false) -> void:
	var props := Node3D.new()
	props.name = "StreetPropCollision"
	_active_chunk.add_child(props)
	var body := StaticBody3D.new()
	body.name = "AlleyDumpster"
	body.position = at
	for part in [[DUMPSTER_BODY_Y, DUMPSTER_BODY, Color("28666a")],
			[DUMPSTER_LID_Y, DUMPSTER_LID, Color("1b353d")]]:
		var shape := CollisionShape3D.new()
		shape.shape = _static_box_shape(part[1])
		shape.position.y = part[0]
		body.add_child(shape)
		if not fitted and not foundry_finish:
			_dumpster_surface(body, Vector3.UP * float(part[0]), part[1], part[2])
	if foundry_finish:
		FoundryCourtDetails.dress_dumpster(body)
	elif fitted:
		_row.collection_bin(body)
	else:
		_dumpster_surface(body, Vector3(-0.70, 0.5, -0.94), Vector3(0.5, 0.25, 0.1), Color("e7c56e"))
	props.add_child(body)

func _dumpster_surface(body: StaticBody3D, at: Vector3, size: Vector3, color: Color) -> void:
	var surface := MeshInstance3D.new()
	surface.mesh = _detail_unit_mesh
	surface.scale = size
	surface.position = at
	surface.material_override = _material(color)
	body.add_child(surface)

func _vendor(at: Vector3, variant: int) -> void:
	# Reuse the open High Street stall inside the existing 3.7 x 2.05 m
	# envelope. Retain the sidewalk's original non-solid prop contract.
	var view := MeshInstance3D.new()
	view.mesh = HighStreet.mesh_for("Stall",variant)
	view.position = at
	view.rotation.y = PI
	view.visibility_range_end = 110.
	view.visibility_range_end_margin = 8.
	_active_chunk.add_child(view)
	_statistics["street_props"] += 1

func _planter(at: Vector3) -> void:
	if StreetArt.place(_active_chunk,"planter",at,Vector3(1.9,1.78,1.1),_street_variant(at)):
		_statistics["street_props"] += 1
		return
	_detail(at + Vector3.UP * 0.42, Vector3(1.9, 0.84, 1.1), Color("7a8a91"))
	for stem in [-0.50, 0.0, 0.50]:
		_detail(at + Vector3(stem, 1.23, 0.0), Vector3(0.50, 1.10, 0.62), Color("42816e"))
	_statistics["street_props"] += 1

func _crates(at: Vector3, physical: bool = false) -> void:
	if not physical:
		# At pedestrian scale the old 2.2 m stack filled the shop window.
		# Keep the dock and garage contact volumes in Southworks unchanged.
		var base := at + Vector3.UP*.14
		var box := Fitted.place(_active_chunk,"PackingCase",Returns.BOX,"cardboard_box_01",
			Vector3(.68,.57,.65),base)
		var crate := Fitted.place(_active_chunk,"ReturnCrate",Returns.CRATE,"plastic_crate_01",
			Vector3(.76,.53,.58),base+Vector3.RIGHT*.85)
		for view: MeshInstance3D in [box,crate]:
			if view != null:
				view.visibility_range_end = 56.
				view.visibility_range_end_margin = 6.
		_statistics["street_props"] += 1
		return
	for index in range(3):
		var ix := float(index % 2)
		var iy := float(index / 2)
		var position := at + Vector3(ix * 1.2, 0.52 + iy * 1.02, 0.0)
		_solid(position, Vector3(1.0, 1.0, 1.0), Color("8e7759"), "WOOD")
		_detail(at + Vector3(ix * 1.2, 0.52 + iy * 1.02, -0.55), Vector3(0.76, 0.13, 0.07), Color("dac4a4"))
	_statistics["street_props"] += 1

const VendingMachine = preload("res://scripts/vending_machine.gd")

func _vending(at: Vector3, accent: Color) -> void:
	var machine := VendingMachine.new()
	machine.name = "VendingMachine"
	machine.position = at
	var cell := _grid_cell(at)
	machine.configure(posmod(cell.x+cell.y,2),accent)
	var props := _active_chunk.get_node_or_null("VendingProps")
	if props == null:
		props = Node3D.new()
		props.name = "VendingProps"
		_active_chunk.add_child(props)
	props.add_child(machine)
	_statistics["street_props"] += 1

func horizon_trail_stop(at:Vector3)->int:
	if not at.is_finite() or _grid_cell(at)!=Vector2i(3,0):
		return -1
	var chunk:Node3D=_loaded.get(Vector2i(3,0))
	if not is_instance_valid(chunk):
		return -1
	var garden:=chunk.get_node_or_null("HorizonCommonsGarden")
	return int(garden.call("trail_stop",at)) if is_instance_valid(garden) else -1

func nearby_vending(at: Vector3) -> Node3D:
	if not at.is_finite():
		return null
	var cell := _grid_cell(at)
	var chunk: Node3D = _loaded.get(cell)
	if chunk == null and _staging.has(cell):
		chunk = _staging[cell]["node"]
	if not is_instance_valid(chunk):
		return null
	var machine := chunk.get_node_or_null("VendingProps/VendingMachine") as Node3D
	if machine == null:
		return null
	return machine if machine.call("reachable",at) else null

# One authoritative datum set for the approved primitive bench. Imported
# bench candidates remain quarantined until visual AND physical certification.
const BENCH_PARTS=[
	[Vector3(0,.65,0),Vector3(3.1,.17,.72),Color("866e5a")],
	[Vector3(0,1.15,.32),Vector3(3.1,.9,.16),Color("866e5a")],
	[Vector3(-1.25,.32,0),Vector3(.19,.61,.7),Color("384953")],
	[Vector3(1.25,.32,0),Vector3(.19,.61,.7),Color("384953")]
]

static func _bench_offset(district:String)->Vector3:
	if district=="HORIZON GARDENS":
		return Vector3(0,0,13.6)
	if district=="AFTERHOURS":
		return Vector3(5.4,0,-18.2)
	return Vector3.INF

func _install_bench_collision(at:Vector3)->void:
	var body:=StaticBody3D.new()
	body.name="StreetBenchCollision"
	body.position=at
	for part in BENCH_PARTS:
		var collider:=CollisionShape3D.new()
		collider.position=part[0]
		collider.shape=_static_box_shape(part[1])
		body.add_child(collider)
	_active_chunk.add_child(body)

func _bench(at: Vector3) -> void:
	for part in BENCH_PARTS:
		_detail(at+part[0],part[1],part[2])
	_statistics["street_props"] += 1

func _signal(at: Vector3, variant: int) -> void:
	_detail(at + Vector3.UP * 3.0, Vector3(0.25, 6.0, 0.25), Color("738395"))
	_detail(at + Vector3(-1.55, 5.95, 0.0), Vector3(3.0, 0.22, 0.23), Color("738395"))
	_detail(at + Vector3(-3.05, 5.4, 0.0), Vector3(0.60, 1.75, 0.68), Color("152435"))
	var green := variant % 2 == 0
	_detail(at + Vector3(-3.05, 5.9, -0.38), Vector3(0.36, 0.36, 0.06), Color("f0445e") if not green else Color("422b40"), not green)
	_detail(at + Vector3(-3.05, 5.4, -0.38), Vector3(0.36, 0.36, 0.06), Color("66573a"))
	_detail(at + Vector3(-3.05, 4.9, -0.38), Vector3(0.36, 0.36, 0.06), Color("48e1bc") if green else Color("25433e"), green)
	_statistics["street_props"] += 1

func _fixture(groups:Dictionary, at:Vector3, kind:int) -> void:
	var key := Vector3i(floori(at.x/(2*CELL)),kind,floori(at.z/(2*CELL)))
	if not groups.has(key):
		groups[key]=[]
	if absf(at.x)<GRID_RADIUS*CELL and absf(at.z)<GRID_RADIUS*CELL:
		at.y=.14
	groups[key].append(at)
	_statistics["street_props"] += 1

func _build_far_skyline() -> void:
	# Authored heights and silhouettes. No RNG decides skyline landmarks.
	var silhouettes := [
		18.0, 32.0, 47.0, 23.0, 56.0, 76.0, 34.0, 49.0,
		31.0, 64.0, 40.0, 82.0, 29.0, 43.0, 58.0, 28.0,
		36.0, 51.0, 88.0, 35.0, 60.0, 73.0, 31.0, 44.0,
		39.0, 68.0, 35.0, 61.0, 26.0, 45.0, 69.0, 39.0
	]
	for index in range(silhouettes.size()):
		var angle := TAU * float(index) / float(silhouettes.size())
		var radius := 360.0 + float(index % 4) * 7.5
		var height: float = silhouettes[index]
		var at := Vector3(cos(angle) * radius, height / 2.0, sin(angle) * radius)
		# The north arc of the legacy skyline ring is in the shipping channel.
		# Preserve the east/south inland outline and the actual crane piers.
		if at.z < -246.0 or at.x < -246.0:
			continue
		_detail(at, Vector3(14.0 + float(index % 3) * 3.0, height, 14.0 + float(index % 4) * 2.5), Color("172434"))
		if index % 3 == 0:
			_detail(at + Vector3(0.0, height / 2.0 + 0.25, 0.0), Vector3(13.0, 0.16, 12.0), Color("447d90"), true)
