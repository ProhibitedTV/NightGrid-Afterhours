extends RefCounted
## Fictional gameplay points. Only the world's fixed step advances recovery.
enum Stage { SOBER, BUZZED, DRUNK, VERY_DRUNK, BLACKOUT }
const NAMES = ["Sober", "Buzzed", "Drunk", "Very drunk", "Blackout"]
const DRINKS = [
	{"name": "Low Tide", "cost": 8, "points": 1.0},
	{"name": "Sounding", "cost": 14, "points": 1.75},
]
const RECOVERY := 1.0 / 100.0
const LIMIT := 3.5
const FADE := 0.65
const HOURS := 3.0
# Public sidewalk corners of the permanent central blocks. Road edges are
# 8 m from each grid axis. Stay on the street side of the building setbacks.
const SPOTS = [
	["Central Exchange NW", Vector3(-10, 0, -10)],
	["Central Exchange SE", Vector3(10, 0, 10)],
	["Foundry east walk", Vector3(-68, 0, 10)],
	["Sable west walk", Vector3(76, 0, 68)],
]
const FALLBACK := Vector3(18, 0, -10)
var points := 0.0
var stage := Stage.SOBER
var phase := 0.0
var fade_time := 0.0
var used := 0
var last := -1
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.randomize()

func _grade() -> void:
	if points >= LIMIT:
		stage = Stage.BLACKOUT
	elif points >= 2.5:
		stage = Stage.VERY_DRUNK
	elif points >= 1.5:
		stage = Stage.DRUNK
	elif points > 0:
		stage = Stage.BUZZED
	else:
		stage = Stage.SOBER
		phase = 0.0

func order(index: int, wallet: RefCounted) -> bool:
	if fade_time > 0 or stage == Stage.BLACKOUT or index < 0 or index >= DRINKS.size():
		return false
	var drink: Dictionary = DRINKS[index]
	if not wallet.spend(drink.cost):
		return false
	points += drink.points
	_grade()
	return true

func tick(delta: float) -> void:
	if stage in [Stage.SOBER, Stage.BLACKOUT]:
		return
	points = maxf(0, points - delta * RECOVERY)
	phase = fmod(phase + delta * 2.8, TAU * 2)
	_grade()

func walking_input(direction: Vector3) -> Vector3:
	# The live gait follows actual velocity. A short, uneven check in stride
	# accompanies each weight transfer without moving an idle player.
	var lean := sin(phase) * .062 + sin(phase * 1.5) * .025
	var check := pow(maxf(0, sin(phase * 2.5)), 4)
	return direction.rotated(Vector3.UP, lean * stage) * (1.0 - stage * (.04 + .104 * check))

func steering(axis: float) -> float:
	return axis * (1.0 - .12 * stage * (1.5 - .5 * absf(axis)))

func candidates() -> Array[int]:
	var order: Array[int] = []
	for i in SPOTS.size():
		order.insert(rng.randi_range(0, order.size()), i)
	var result: Array[int] = []
	for i in order:
		if not used & (1 << i):
			result.append(i)
	for i in order:
		if used & (1 << i) and i != last:
			result.append(i)
	if last >= 0:
		result.append(last)
	return result

func wake(index: int) -> void:
	if index >= 0:
		if used & (1 << index):
			used = 0
		used |= 1 << index
		last = index
	points = 0.0
	_grade()

func snapshot() -> Dictionary:
	# Save desks are locked throughout the fade. Never serialize a pending event.
	return {"points": points if stage != Stage.BLACKOUT else 0.0, "used": used, "last": last}

func restore(value: Variant) -> void:
	var data: Dictionary = value if value is Dictionary else {}
	var n: Variant = data.get("points")
	points = float(n) if _number(n) and n > 0 and n < LIMIT else 0.0
	var mask: Variant = data.get("used")
	var previous: Variant = data.get("last")
	used = int(mask) if _number(mask) and mask >= 0 and mask < (1 << SPOTS.size()) else 0
	last = int(previous) if _number(previous) and previous >= 0 and previous < SPOTS.size() else -1
	if last >= 0 and not used & (1 << last):
		last = -1
	fade_time = 0.0
	phase = 0.0
	_grade()

static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)
