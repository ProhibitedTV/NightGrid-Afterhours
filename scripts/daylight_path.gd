extends RefCounted
## Positions are offsets in world axes. A take either pins its origin at
## playback start or translates it with the subject, independent of heading.
const FILE = "user://daylight.json"
const LIMIT = 16.0
const KEYS = [KEY_O, KEY_I, KEY_U]
const LABELS = ["Breakwater", "Crosswind", "Beacon", "Jetty", "Sundown", "Salt", "Glass", "Ember"]
var marks: Array = []
var seconds := 12.0
var smooth := true
var follow := true
var shortcut := 0

func mark(label: String, offset: Vector3, basis: Basis, fov: float) -> bool:
	if marks.size() >= 8 or offset.length() > LIMIT or not offset.is_finite():
		return false
	var q := basis.orthonormalized().get_rotation_quaternion()
	marks.append({"name": label, "p": [offset.x, offset.y, offset.z],
		"q": [q.x, q.y, q.z, q.w], "fov": fov})
	return true

func foundry() -> void:
	marks.clear()
	seconds = 12.0
	smooth = true
	follow = true
	# Track along the south edge of the eastbound PumpStrip. Start low
	# on the wheels, lift past the shoulder, open up toward the street.
	for step in [["Push", Vector3(-2.8, .12, 1.65), .05, 50.0],
			["Cross", Vector3(-2.0, .95, 2.9), .35, 57.0],
			["Daylight", Vector3(-1.2, 1.78, 4.15), .65, 64.0]]:
		var offset: Vector3 = step[1]
		mark(step[0], offset, Basis.looking_at(Vector3(1, step[2], 0) - offset), step[3])

func position_at(index: int) -> Vector3:
	var p: Array = marks[index].p
	return Vector3(p[0], p[1], p[2])

func rotation_at(index: int) -> Quaternion:
	var q: Array = marks[index].q
	return Quaternion(q[0], q[1], q[2], q[3]).normalized()

func sample(t: float, origin: Vector3, camera: Camera3D) -> void:
	var u := clampf(t / seconds, 0.0, 1.0)
	if smooth:
		u = smoothstep(0.0, 1.0, u)
	var frame := u * (marks.size() - 1)
	var i := mini(floori(frame), marks.size() - 2)
	var f := frame - i
	var q := rotation_at(i).slerp(rotation_at(i + 1), f)
	camera.global_transform = Transform3D(Basis(q), origin + position_at(i).lerp(position_at(i + 1), f))
	camera.fov = lerpf(marks[i].fov, marks[i + 1].fov, f)

static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= low and value <= high

static func _vector(data: Variant, count: int) -> bool:
	if not data is Array or data.size() != count:
		return false
	for n in data:
		if not _number(n, -LIMIT, LIMIT):
			return false
	return true

func decode(data: Variant) -> bool:
	if not data is Dictionary or not _number(data.get("version"), 1, 1) or not data.get("marks") is Array:
		return false
	if data.marks.size() > 8 or not _number(data.get("seconds"), 2, 30):
		return false
	if not data.get("smooth") is bool or not data.get("follow") is bool:
		return false
	if not _number(data.get("shortcut"), 0, KEYS.size() - 1) or int(data.shortcut) != data.shortcut:
		return false
	var names := {}
	for m in data.marks:
		if not m is Dictionary or not m.get("name") is String or m.name.strip_edges().is_empty() or m.name.length() > 24 or names.has(m.name):
			return false
		names[m.name] = true
		if not _number(m.get("fov"), 20, 105) or not _vector(m.get("p"), 3) or not _vector(m.get("q"), 4):
			return false
		if Vector3(m.p[0], m.p[1], m.p[2]).length() > LIMIT:
			return false
		if not Quaternion(m.q[0], m.q[1], m.q[2], m.q[3]).is_normalized():
			return false
	marks = data.marks.duplicate(true)
	seconds = data.seconds
	smooth = data.smooth
	follow = data.follow
	shortcut = int(data.shortcut)
	return true

func read_file(path := FILE) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 16384:
		return false
	var json := JSON.new()
	return json.parse(file.get_as_text()) == OK and decode(json.data)

func save_file(path := FILE) -> bool:
	var dir := DirAccess.open(path.get_base_dir())
	if not dir or dir.get_space_left() < 1048576:
		return false
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	var payload := JSON.stringify({"version": 1, "marks": marks, "seconds": seconds,
		"smooth": smooth, "follow": follow, "shortcut": shortcut}, "", true, true)
	if not file.store_string(payload):
		return false
	file.flush()
	if file.get_error() != OK or file.get_length() != payload.to_utf8_buffer().size():
		return false
	file.close()
	var absolute := ProjectSettings.globalize_path(path)
	return DirAccess.rename_absolute(absolute + ".tmp", absolute) == OK
