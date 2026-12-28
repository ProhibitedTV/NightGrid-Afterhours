extends RefCounted
## Fictional, arcade-balanced equipment state. All quantities are game units.
const IDS = ["holstered", "pulse", "arc"]
const SPECS = {
	"pulse": {"name": "VANTA P8", "capacity": 8, "reserve_max": 64, "damage": 18.0, "delay": 0.38, "reload": 1.25, "reach": 58.0},
	"arc": {"name": "COILBREAK R4", "capacity": 4, "reserve_max": 32, "damage": 32.0, "delay": 0.76, "reload": 1.65, "reach": 34.0},
	"rook": {"name": "ROOK S16", "capacity": 16, "reserve_max": 96, "damage": 13.0, "delay": 0.20, "reload": 1.45, "reach": 42.0},
	"breaker": {"name": "BREAKER D2", "capacity": 2, "reserve_max": 24, "damage": 54.0, "delay": 0.54, "reload": 1.85, "reach": 22.0},
}
var equipped := "holstered"
var ammo := {"pulse": 8, "arc": 4}
var reserve := {"pulse": 32, "arc": 16}
var cooldown := 0.0
var reload_left := 0.0

const STARTING_RESERVE = {"rook": 32, "breaker": 12}
const RETAIL = ["rook", "breaker"]
var owned: Array = []
const HANDLING_CAP = 3
var _practiced: Array[String] = []

func handling_rank() -> int:
	return _practiced.size()

func handling_text() -> String:
	var rank := handling_rank()
	var next := "MAX RANK" if rank == HANDLING_CAP else "Finish a reload with a new model"
	return "HANDLING  %d/%d  |  %d%% less reload time  |  %s" % [rank, HANDLING_CAP, rank * 5, next]

static func valid_practice(data: Variant) -> bool:
	if not data is Dictionary or not data.has("practiced"):
		return true
	var ids: Variant = data.practiced
	if not ids is Array or ids.size() > HANDLING_CAP:
		return false
	var available := slots_from(data.get("owned"))
	for id in ids:
		if not id is String or id == "holstered" or id not in available or ids.count(id) != 1:
			return false
	return true

static func slots_from(purchases: Variant) -> Array:
	var slots := IDS.duplicate()
	if purchases is Array:
		for id in RETAIL:
			if id in purchases:
				slots.append(id)
	return slots

func acquire(id: String) -> bool:
	if id not in RETAIL or id in owned:
		return false
	owned.append(id)
	ammo[id] = SPECS[id].capacity
	reserve[id] = STARTING_RESERVE[id]
	return true

func cycle() -> void:
	var slots := slots_from(owned)
	equip(slots[(slots.find(equipped) + 1) % slots.size()])

func equip(id: String) -> bool:
	if not IDS.has(id) and not owned.has(id):
		return false
	if equipped != id:
		equipped = id
		reload_left = 0.0
	return true

func holster() -> void:
	equipped = "holstered"
	reload_left = 0.0

func spec() -> Dictionary:
	return SPECS.get(equipped, {})

func reload() -> bool:
	var s := spec()
	if s.is_empty() or reload_left > 0.0 or cooldown > 0.0:
		return false
	if int(ammo[equipped]) >= int(s["capacity"]) or int(reserve[equipped]) <= 0:
		return false
	reload_left = float(s["reload"]) * (1.0 - .05 * handling_rank())
	return true

func tick(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if reload_left <= 0.0:
		return
	reload_left = maxf(0.0, reload_left - delta)
	if reload_left <= 0.0 and not spec().is_empty():
		var transfer := mini(int(spec()["capacity"]) - int(ammo[equipped]), int(reserve[equipped]))
		ammo[equipped] = int(ammo[equipped]) + transfer
		reserve[equipped] = int(reserve[equipped]) - transfer
		if transfer > 0 and handling_rank() < HANDLING_CAP and equipped not in _practiced:
			_practiced.append(equipped)

func discharge() -> bool:
	var s := spec()
	if s.is_empty() or cooldown > 0.0 or reload_left > 0.0 or int(ammo[equipped]) <= 0:
		return false
	ammo[equipped] = int(ammo[equipped]) - 1
	cooldown = float(s["delay"])
	return true

func status_text() -> String:
	if equipped == "holstered":
		return "HOLSTERED"
	return "%s\n%d / %d  •  %s" % [str(spec()["name"]), int(ammo[equipped]), int(reserve[equipped]),
		"RELOADING %.1fs" % reload_left if reload_left > 0.0 else ("EMPTY" if int(ammo[equipped]) == 0 else "READY")]

func inventory_text() -> String:
	var entries := PackedStringArray()
	for id in slots_from(owned):
		if id != "holstered":
			entries.append("%s  %d / %d" % [SPECS[id].name, ammo[id], reserve[id]])
	return "   |   ".join(entries)

func snapshot() -> Dictionary:
	var data := {"equipped": equipped, "owned": owned.duplicate(), "ammo": ammo.duplicate(), "reserve": reserve.duplicate()}
	if not _practiced.is_empty():
		data["practiced"] = _practiced.duplicate()
	return data

func restore(value: Variant) -> void:
	owned.clear()
	_practiced.clear()
	equipped = "holstered"
	ammo = {"pulse": 8, "arc": 4}
	reserve = {"pulse": 32, "arc": 16}
	cooldown = 0.0
	reload_left = 0.0
	if not value is Dictionary:
		return
	# Always load holstered. Optional version-1 payload defaults for old saves.
	for id in slots_from(value.get("owned")):
		if id in RETAIL:
			acquire(id)
	if valid_practice(value):
		_practiced.assign(value.get("practiced", []))
	for id in ammo:
		for key in ["ammo", "reserve"]:
			var group: Variant = value.get(key, {})
			if not group is Dictionary:
				continue
			var amount: Variant = group.get(id)
			if not (amount is int or amount is float) or not is_finite(float(amount)):
				continue
			if key == "ammo":
				ammo[id] = int(clampf(float(amount), 0.0, float(SPECS[id]["capacity"])))
			else:
				reserve[id] = int(clampf(float(amount), 0.0, float(SPECS[id]["reserve_max"])))
