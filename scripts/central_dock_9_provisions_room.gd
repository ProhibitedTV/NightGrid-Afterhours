extends "res://scripts/central_blue_hour_public_room.gd"
## Dock 9 is an after-shift provisions and reusable crate counter.
## Shared shell dimensions and clearance come from the authored facade fixture.
const DOCK_FLAG = "--dock-9-provisions-room"
const CHECKOUT = Vector3(-1.19, 0.49, 5.98)
const CHECKOUT_SIZE = Vector3(2.22, 0.98, 0.65)
const STOCK_RUN = Vector3(2.26, 0.83, 5.08)
const STOCK_SIZE = Vector3(0.64, 1.66, 1.80)
const CHECKOUT_NOTE = "DOCK 9 / RETURNS: clean crates go here. Ask for a stamped return chit."
const STOCK_NOTE = "DOCK 9 / PROVISIONS: coffee, work gloves and pantry tins. After-shift orders at the counter."

static func dock_enabled() -> bool:
	return OS.get_cmdline_user_args().has(DOCK_FLAG)

static func dock_occupancy_boxes(width: float, height: float, depth: float) -> Array:
	var boxes := occupancy_boxes(width, height, depth)
	boxes[6] = [CHECKOUT, CHECKOUT_SIZE]
	boxes[7] = [STOCK_RUN, STOCK_SIZE]
	for x: float in [-2.06, -1.37]:
		boxes.append([Vector3(x, 0.18, 6.47), Vector3(0.59, 0.36, 0.45)])
	return boxes

func _room_node_name() -> String:
	return "Dock9ProvisionsRoom"

func read_near(at: Vector3) -> String:
	var p := to_local(at)
	if absf(p.x) >= ROOM_HALF or p.y < 0.15 or p.y > 2.25 or p.z <= FOYER_END or p.z >= ROOM_END:
		return ""
	if p.x < -0.34 and p.z > 4.70 and p.z < 5.63:
		return CHECKOUT_NOTE
	if p.x > 0.94 and p.z > 4.16 and p.z < 5.98:
		return STOCK_NOTE
	return "DOCK 9: browse the provisions shelf or approach the crate-return counter."

func _compose(photo_floor: Material, photo_steel: Material) -> void:
	var plaster := _finish(Color("4c655f"), 0.92)
	var sage := _finish(Color("879184"), 0.81)
	var oak := _finish(Color("82664b"), 0.74)
	var charcoal := _finish(Color("232d28"), 0.80)
	var warning := _finish(Color("bd9360"), 0.76)
	var lens := _finish(Color("f1d0a5"), 0.41)
	lens.emission_enabled = true
	lens.emission = Color("edba87")
	lens.emission_energy_multiplier = 0.55
	var length := ROOM_END - FOYER_END
	var mid := (ROOM_END + FOYER_END) * 0.5
	_box(Vector3(0, -0.135, mid), Vector3(ROOM_HALF * 2.0, 0.10, length), photo_floor)
	_box(Vector3(0, CLEAR_HEIGHT + 0.04, mid), Vector3(ROOM_HALF * 2.0, 0.10, length), sage)
	_box(Vector3(0, 1.585, ROOM_END + 0.035), Vector3(ROOM_HALF * 2.0, CLEAR_HEIGHT, 0.07), plaster)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * (ROOM_HALF + 0.035), 1.585, mid), Vector3(0.07, CLEAR_HEIGHT, length), plaster)
		_box(Vector3(side * (FRONT_HALF + ROOM_HALF) * 0.5, 1.585, FOYER_END + 0.005),
			Vector3(ROOM_HALF - FRONT_HALF, CLEAR_HEIGHT, 0.04), photo_steel)
		_box(Vector3(side * (ROOM_HALF - 0.015), 0.41, mid), Vector3(0.045, 0.82, length), sage)
	# Slatted crate-return counter; customer standing room in front, with
	# a writable counter edge and tangible returnables instead of generic clutter.
	_box(CHECKOUT, CHECKOUT_SIZE - Vector3(0.04, 0.04, 0.04), charcoal)
	_box(CHECKOUT + Vector3(0, 0.476, 0), Vector3(CHECKOUT_SIZE.x, 0.035, CHECKOUT_SIZE.z), oak)
	for row in range(3):
		_box(CHECKOUT + Vector3(0, -0.22 + row * 0.164, -0.319), Vector3(2.0, 0.112, 0.028), oak)
	_box(CHECKOUT + Vector3(-0.62, 0.51, 0.02), Vector3(0.31, 0.039, 0.23), warning)
	_crate(Vector3(-2.06, 0.01, 6.47), oak, charcoal)
	_crate(Vector3(-1.37, 0.01, 6.47), oak, charcoal)
	# Solid retail rack; stock in small groups with a readable shelf edge.
	for dz: float in [-0.87, 0.87]:
		_box(STOCK_RUN + Vector3(0, 0.0, dz), Vector3(0.62, 1.66, 0.05), charcoal)
	for y: float in [0.20, 0.67, 1.12, 1.57]:
		_box(Vector3(STOCK_RUN.x, y, STOCK_RUN.z), Vector3(0.62, 0.05, 1.75), oak)
		_box(Vector3(STOCK_RUN.x - 0.309, y, STOCK_RUN.z), Vector3(0.017, 0.044, 1.75), warning)
	for pair in [[0.34, 4.46], [0.34, 4.74], [0.81, 4.51], [0.81, 5.38], [0.81, 5.62], [1.25, 4.64], [1.25, 5.41]]:
		_box(Vector3(2.20, pair[0], pair[1]), Vector3(0.28, 0.24, 0.20), sage)
		_box(Vector3(2.054, pair[0] + 0.018, pair[1]), Vector3(0.019, 0.082, 0.131), warning)
	_box(Vector3(-1.13, 2.24, ROOM_END - 0.039), Vector3(2.17, 1.12, 0.065), charcoal)
	_box(Vector3(0, LENS_Y + 0.038, LENS_Z), Vector3(1.34, 0.07, 0.31), photo_steel)
	_box(Vector3(0, LENS_Y, LENS_Z), Vector3(1.21, 0.015, 0.23), lens)
	_flush()
	_label("DOCK 9", Vector3(-1.13, 2.53, ROOM_END - 0.082), 49, Color("f5d2a2"))
	_label("PROVISIONS  /  CRATE RETURN", Vector3(-1.13, 2.21, ROOM_END - 0.082), 24, Color("dbe4d4"))
	_label("RETURN EMPTY  ·  GET A CHIT", Vector3(-1.13, 1.95, ROOM_END - 0.082), 23, Color("e8bf8b"))

func _crate(at: Vector3, oak: Material, steel: Material) -> void:
	_box(at + Vector3(0, 0.04, 0), Vector3(0.57, 0.09, 0.43), steel)
	for x: float in [-0.27, 0.27]:
		for z: float in [-0.19, 0.19]:
			_box(at + Vector3(x, 0.18, z), Vector3(0.047, 0.35, 0.047), steel)
	for y: float in [0.123, 0.22, 0.31]:
		for x: float in [-0.27, 0.27]:
			_box(at + Vector3(x, y, 0), Vector3(0.043, 0.065, 0.42), oak)
		for z: float in [-0.19, 0.19]:
			_box(at + Vector3(0, y, z), Vector3(0.54, 0.065, 0.043), oak)
