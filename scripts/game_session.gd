extends Node
## One canonical city for every new game. Saves hold mutable gameplay only.
const SAVE_VERSION = 2
const SAVE_PATH = "user://saves/afterhours_slot_1.json"
const CREATOR_QA_SAVE_PATH = "user://saves/afterhours_creator_qa_slot.json"
const CREATOR_QA_SAVE_FLAG = "--creator-qa-save"
const DEFAULT_SEED = 834726 # Fixed diagnostic/scenery key and original v2 simulation default.
var simulation_seed: int = DEFAULT_SEED
const MAX_SAVE_BYTES = 16 * 1024 * 1024

var world_seed: int:
	get:
		return DEFAULT_SEED
	set(_ignored):
		pass # Legacy capture/test callers cannot alter the permanent layout.
var pending_restore: Dictionary = {}
const WorldMode = preload("res://scripts/cascadia_mode.gd")
var assembly_slot: bool = WorldMode.preview
const AssemblyGraph = preload("res://scripts/cascadia_graph.gd")
# Transient per-launch flag: reloading a saved/new game should enter the world,
# not force a second title screen after a deliberate menu choice.
var boot_menu_shown := false
var opening_pending := false
# Preview never reads or overwrites the canonical slot or creator QA slot.
var campus_preview_active := false
var world_manifest: Dictionary = {}
const WorldPlan = preload("res://scripts/world_plan.gd")
const ProgressionLedger = preload("res://scripts/progression_ledger.gd")
const CourierMission = preload("res://scripts/courier_mission.gd")
const StoryMission = preload("res://scripts/story_mission.gd")
const PayrollCase = preload("res://scripts/payroll_case.gd")
const Cars = preload("res://scripts/road_car_catalog.gd")
const IndependentInvestigation = preload("res://scripts/independent_investigation.gd")
const ArcadeScores = preload("res://scripts/arcade_scores.gd")
const Arsenal = preload("res://scripts/arsenal.gd")

func start_new_game(replay_seed: int = 0) -> int:
	# Replay tools may supply a seed. The player never chooses a city.
	simulation_seed = replay_seed if replay_seed > 0 and replay_seed <= 2147483647 else randi_range(1,2147483647)
	pending_restore.clear()
	opening_pending = true
	world_manifest.clear()
	return world_seed

func get_world_manifest() -> Dictionary:
	if world_manifest.is_empty():
		world_manifest = WorldPlan.build_manifest(DEFAULT_SEED)
	return world_manifest.duplicate(true)

func make_snapshot(state: Dictionary) -> Dictionary:
	var data := state.duplicate(true)
	if assembly_slot:
		data["assembly_revision"] = AssemblyGraph.layout_key()
	data["version"] = SAVE_VERSION
	data.erase("seed")
	data.erase("world_manifest")
	data["layout_id"] = WorldPlan.LAYOUT_ID
	data["layout_digest"] = WorldPlan.LAYOUT_DIGEST
	data["simulation_seed"] = simulation_seed
	data["layout_revision"] = WorldPlan.WORLD_LAYOUT_VERSION
	return data

func is_valid_snapshot(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	if not Arsenal.valid_practice(data.get("weapons")):
		return false
	if assembly_slot and data.get("assembly_revision") != AssemblyGraph.layout_key():
		return false
	if not assembly_slot and data.has("assembly_revision"):
		return false
	var version: Variant = data.get("version")
	if not _whole_number(version, SAVE_VERSION, SAVE_VERSION):
		return false
	# Prior v2 slots have neither field. Reject partial or malformed stamps.
	if data.has("simulation_seed") != data.has("layout_digest"):
		return false
	if not data.get("layout_digest","") is String or data.get("layout_digest",WorldPlan.LAYOUT_DIGEST) != WorldPlan.LAYOUT_DIGEST or not _whole_number(data.get("simulation_seed",DEFAULT_SEED),1,2147483647):
		return false
	if not WorldPlan.valid_open_doors(data.get("open_doors",{})):
		return false
	if data.has("seed") or data.has("world_manifest") or data.get("layout_id") != WorldPlan.LAYOUT_ID or not _whole_number(data.get("layout_revision"), WorldPlan.WORLD_LAYOUT_VERSION, WorldPlan.WORLD_LAYOUT_VERSION):
		return false
	for key in ["player_position", "cash", "health", "deliveries", "carrying", "hour", "cars", "traffic", "rail"]:
		if not data.has(key):
			return false
	if not _valid_position(data["player_position"]):
		return false
	if not data["cars"] is Array or not data["traffic"] is Dictionary or not data["rail"] is Dictionary:
		return false
	if data.has("city_fleet") or data.has("city_driver"):
		var models: Dictionary = preload("res://scripts/road_car_catalog.gd").CITY_BAYS
		if assembly_slot or not data.get("city_fleet") is Dictionary:
			return false
		var street: Dictionary = data.city_fleet
		if street.size()!=models.size():
			return false
		for model in street:
			var car: Variant = street[model]
			if not models.has(model) or not _valid_car(car, true):
				return false
		if data.has("city_driver") and (not street.has(data.city_driver) or data.get("occupied_car")!=-1 or data.get("transit_kind","")!=""):
			return false
	if data.has("motor_pool") or data.has("driving_loan"):
		if not assembly_slot or not data.get("motor_pool") is Dictionary:
			return false
		var stock: Dictionary = preload("res://scripts/road_car_catalog.gd").POOL
		var loans: Dictionary = data.motor_pool
		for id in loans:
			var item: Variant = loans[id]
			if not stock.has(id) or not _valid_car(item, false) or not item.has("yaw") or not item.has("condition"):
				return false
		if data.has("driving_loan") and (not loans.has(data.driving_loan) or data.get("occupied_car") != -1):
			return false
	if data["cars"].size() > 12:
		return false
	for car in data["cars"]:
		if not _valid_car(car, false):
			return false
	if not _whole_number(data.get("occupied_car",-1), -1, data.cars.size() - 1):
		return false
	if data.get("occupied_car", -1) >= 0 and data.get("transit_kind", "") != "":
		return false
	if not _finite_number(data.get("heat", 0.0)) or not _finite_number(data.get("camera_yaw", 0.0)) or not _finite_number(data.get("signal_elapsed", 0.0)):
		return false
	if not _finite_number(data["health"]) or not _finite_number(data["hour"]):
		return false
	var day:Variant=data.get("day_index",0)
	if not _finite_number(day) or float(day)<0 or float(day)>1000000 or floor(float(day))!=float(day):
		return false
	if not data["carrying"] is bool or not CourierMission.valid_run_count(data["deliveries"]):
		return false
	if not data.get("order_route",false) is bool:
		return false
	var duty: Variant = data.get("courier_on_duty",true)
	if not duty is bool or (data["carrying"] and not duty):
		return false
	if not _whole_number(data.get("courier_offer_offset",0),0,CourierMission.GIG_ORDERS.size()-1):
		return false
	if not ProgressionLedger.valid_cash(data["cash"]):
		return false
	if data.has("progression") and not ProgressionLedger.valid_snapshot(data["progression"]):
		return false
	for id in data.get("progression",{}).get("impounded",[]):
		var index := Cars.PARKED_IDS.find(id)
		if index < 0 or index >= data.cars.size() or index == data.get("occupied_car",-1):
			return false
	if data.has("vehicle_job") and not _valid_vehicle_job(data):
		return false
	if not preload("res://scripts/turf_ledger.gd").valid(data):
		return false
	if not preload("res://scripts/road_car_catalog.gd").valid_charges(data.get("ev_charges",{})):
		return false
	if not preload("res://scripts/slip_basin.gd").valid(data.get("north_slip",{})):
		return false
	if data.has("skate"):
		var board: Variant=data.skate
		if not board is Dictionary or not _whole_number(board.get("cleared"),0,3) or not board.get("equipped") is bool:
			return false
		if board.equipped and board.cleared!=3:
			return false
		if not _whole_number(board.get("best_line",0),0,9999999):
			return false
		if board.cleared==3 and data.get("progression",{}).get("street_activity_runs",{}).get("skate_session",0)<1:
			return false
	var paid: Array = data.get("progression", {}).get("receipts", [])
	if not data.get("home_door_open",false) is bool or not data.get("night_shift_door_open",false) is bool:
		return false
	if data.get("home_door_open",false) and not data.get("progression",{}).get("home_tenancy_paid",false):
		return false
	var case_stage: Variant = data.get("investigation_stage",0)
	if not _whole_number(case_stage,0,IndependentInvestigation.STAGES.size()):
		return false
	if (int(case_stage) == IndependentInvestigation.STAGES.size()) != paid.has(IndependentInvestigation.ID):
		return false
	if int(case_stage) > 0 and not (paid.has("technical:crane_interlock") or paid.has("technical:grid_telemetry")):
		return false
	if data.has("story_mission"):
		if not StoryMission.valid_snapshot(data["story_mission"]):
			return false
		if (data["story_mission"]["status"] == "complete") != paid.has(StoryMission.ID):
			return false
	elif paid.has(StoryMission.ID):
		return false
	var payroll: Variant = data.get("payroll_case",{"version":1,"step":"offer","partner":"","guided":false})
	if not PayrollCase.valid(payroll,paid,paid.has(StoryMission.ID)):
		return false
	if payroll.guided and (data.get("order_route",false) or data.get("navigation_waypoint",[]) != [] or
			(data.has("vehicle_job") and data.vehicle_job is Dictionary and data.vehicle_job.get("guided",false))):
		return false
	if not ArcadeScores.valid(data.get("arcade_best", {})):
		return false
	if data.has("interior"):
		if not data["interior"] is Dictionary:
			return false
		var room: Dictionary = data["interior"]
		if not room.is_empty():
			if not (str(room.get("group", "")) == "CIVIC" or str(room.get("group", "")) == "VENUE"):
				return false
			if not ProgressionLedger.valid_id(room.get("id")):
				return false
			if not _valid_position(room.get("outside")):
				return false
	return true

static func _valid_car(car: Variant, require_full_record: bool) -> bool:
	if not car is Dictionary or not _valid_position(car.get("position")):
		return false
	if require_full_record and not car.has_all(["yaw", "condition", "claimed"]):
		return false
	if not _finite_number(car.get("yaw", 0.0)) or not car.get("claimed", false) is bool:
		return false
	var condition: Variant = car.get("condition", 100.0)
	if not _finite_number(condition) or condition < 18 or condition > 100:
		return false
	if car.has("damage"):
		if not car.damage is Array or car.damage.size() != 4:
			return false
		for zone in car.damage:
			if not _finite_number(zone) or zone < 0 or zone > 1:
				return false
	return true

# Optional checkpoint, bound to a specific parked car and the next unpaid
# catalog entry. The file never supplies a payout, route or runtime node ID.
func _valid_vehicle_job(data: Dictionary) -> bool:
	const Taxi = preload("res://scripts/taxi_job.gd")
	const Freight = preload("res://scripts/freight_job.gd")
	var job: Variant = data.vehicle_job
	if assembly_slot or not job is Dictionary or job.get("kind") not in ["taxi", "freight"]:
		return false
	if not _whole_number(job.get("version"), 1, 1) or not job.get("guided") is bool:
		return false
	if not _finite_number(data.get("heat")) or data.heat < 0 or data.heat > .01:
		return false
	if data.get("transit_kind", "") != "" or data.get("interior", {}) != {}:
		return false
	if job.guided and (data.get("navigation_waypoint", []) != [] or data.get("order_route", false)):
		return false
	var index := int(data.get("occupied_car", -1))
	if index < 0 or index >= data.cars.size() or index in Cars.R9_PAID_PARKING_SLOTS:
		return false
	if job.get("vehicle") != Cars.PARKED_IDS[index]:
		return false
	var car: Dictionary = data.cars[index]
	var at := Vector2(car.position[0], car.position[2])
	var taxi: bool = job.kind == "taxi"
	if maxf(absf(at.x), absf(at.y)) > 245.0 or not _finite_number(car.get("condition")) or car.condition > 100:
		return false
	if not (Taxi.roadworthy(car.condition, 0) if taxi else Freight.roadworthy(car.condition, 0)):
		return false
	var completed := int(data.get("progression", {}).get(job.kind + "_runs", 0))
	var offer := Taxi.offer(completed) if taxi else Freight.offer(completed)
	if offer.is_empty() or not _whole_number(job.get("sequence"), completed + 1, completed + 1):
		return false
	if not _finite_number(job.get("meters")) or job.meters < 0 or job.meters > 10000000:
		return false
	var radius := Taxi.RADIUS if taxi else Freight.RADIUS
	if at.distance_to(offer.pickup) > job.meters + radius + 2.0:
		return false
	if not _finite_number(job.get("elapsed")):
		return false
	return (job.elapsed >= 0 and job.elapsed < Taxi.LIMIT) if taxi else job.elapsed == 0

static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _whole_number(value: Variant, low: int, high: int) -> bool:
	return _finite_number(value) and float(value) >= low and float(value) <= high and floor(float(value)) == float(value)

static func _valid_position(value: Variant) -> bool:
	if not value is Array or value.size() != 3:
		return false
	for axis in value:
		if not _finite_number(axis) or absf(float(axis)) > 10000.0:
			return false
	return true

## Opt-in slot selection is process-local. Normal launches never use the QA slot.
static func save_path_for_args(args: PackedStringArray) -> String:
	if not WorldMode.connected and (OS.has_feature("cascadia_assembly") or "--cascadia-assembly" in args):
		return "user://saves/cascadia_assembly_01.json"
	if "--tideway-pilot" in args:
		return "user://saves/tideway_pilot.json"
	return CREATOR_QA_SAVE_PATH if CREATOR_QA_SAVE_FLAG in args else SAVE_PATH

func active_save_path() -> String:
	return save_path_for_args(OS.get_cmdline_user_args())

func is_creator_qa_save() -> bool:
	return active_save_path() == CREATOR_QA_SAVE_PATH

func save_snapshot(state: Dictionary) -> bool:
	if campus_preview_active:
		return false
	return save_snapshot_to(state, active_save_path())

func save_snapshot_to(state: Dictionary, path: String) -> bool:
	var snapshot := make_snapshot(state)
	if not is_valid_snapshot(snapshot):
		return false
	var directory := ProjectSettings.globalize_path(path.get_base_dir())
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return false
	# Never truncate the existing slot. Write and validate a sibling staging
	# file, close it, then replace by rename on the same filesystem.
	var temporary := path + ".tmp"
	var bytes := JSON.stringify(snapshot, "  ").to_utf8_buffer()
	if bytes.size() > MAX_SAVE_BYTES:
		return false
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.flush()
	var wrote := file.get_error() == OK
	file.close()
	var absolute_temp := ProjectSettings.globalize_path(temporary)
	if not wrote or read_snapshot_from(temporary).is_empty():
		DirAccess.remove_absolute(absolute_temp)
		return false
	var result := DirAccess.rename_absolute(absolute_temp, ProjectSettings.globalize_path(path))
	if result != OK:
		DirAccess.remove_absolute(absolute_temp)
		return false
	return true

func read_snapshot() -> Dictionary:
	if campus_preview_active:
		return {}
	return read_snapshot_from(active_save_path())

func read_snapshot_from(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	if file.get_length() > MAX_SAVE_BYTES:
		return {}
	var decoded = JSON.parse_string(file.get_as_text())
	if not is_valid_snapshot(decoded):
		return {}
	return (decoded as Dictionary).duplicate(true)

func prepare_load() -> bool:
	var decoded := read_snapshot()
	if decoded.is_empty():
		return false
	world_manifest = WorldPlan.build_manifest(DEFAULT_SEED)
	simulation_seed = int(decoded.get("simulation_seed",DEFAULT_SEED))
	pending_restore = decoded
	return true

func take_pending_restore() -> Dictionary:
	if campus_preview_active:
		pending_restore.clear()
		return {}
	var snapshot := pending_restore.duplicate(true)
	pending_restore.clear()
	return snapshot
