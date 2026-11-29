extends RefCounted
## Versioned Anubis development art. Missing payload retains authored fallback.
const ROOT = "res://assets/creator_playtest_props/"
const FLAG = "--creator-props"
const DISABLE_FLAG = "--no-anubis-props"
const IDS = ["carton-a", "carton-b", "bottle", "pipe", "clock", "drawer", "drill", "tie-plate", "hose-station"]
# Actual 10-site render run 46295502614: bounds alone did not establish usable art.
# Retain exact source payloads, but gate failed assets behind an explicit QA flag.
const REVIEW_FLAG = "--review-rejected-anubis-props"
const QUARANTINED = ["carton-a", "carton-b", "bottle", "pipe", "drill", "hose-station"]
static var _checked := false
static var _entries: Dictionary = {}
static var _cache: Dictionary = {}

static func enabled() -> bool:
	var args := OS.get_cmdline_user_args()
	return DISABLE_FLAG not in args and (FLAG in args or FileAccess.file_exists(ROOT + "manifest.json"))

static func _manifest() -> Dictionary:
	if _checked:
		return _entries
	_checked = true
	if not enabled():
		return _entries
	var path := ROOT + "manifest.json"
	if not FileAccess.file_exists(path):
		push_warning("Creator prop manifest missing; retaining authored art")
		return _entries
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("schema") != 1 or data.get("status") != "private-candidate-not-approved":
		return _entries
	var rows: Variant = data.get("entries")
	if not rows is Dictionary or rows.size() != IDS.size():
		return _entries
	for id: String in IDS:
		if not rows.has(id) or not rows[id] is Dictionary:
			return _entries
		# Ordinary exported packages omit the six rejected sources. Validate
		# every enabled payload, preserving strict all-ten source review.
		if not placement_enabled(id):
			continue
		var entry: Dictionary = rows[id]
		var file: String = ROOT + id + ".bin"
		if not FileAccess.file_exists(file) or FileAccess.get_sha256(file) != entry.get("sha256"):
			push_warning("Creator prop payload missing or mismatched: " + id)
			return _entries
	_entries = rows
	return _entries

static func placement_enabled(id: String) -> bool:
	return enabled() and (id not in QUARANTINED or (REVIEW_FLAG in OS.get_cmdline_user_args() and FileAccess.file_exists(ROOT + id + ".bin")))

static func _mesh(id: String) -> Dictionary:
	if not placement_enabled(id) or not _manifest().has(id):
		return {}
	if _cache.has(id):
		return _cache[id]
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	if gltf.append_from_buffer(FileAccess.get_file_as_bytes(ROOT + id + ".bin"), "", state) != OK:
		return {}
	var model := gltf.generate_scene(state)
	if model == null:
		return {}
	var views := model.find_children("*", "MeshInstance3D", true, false)
	if views.size() != 1:
		model.free()
		return {}
	var imported := views[0] as MeshInstance3D
	var transform := imported.transform
	var parent := imported.get_parent() as Node3D
	while parent != null:
		transform = parent.transform * transform
		parent = parent.get_parent() as Node3D
	var mesh := imported.mesh
	if mesh != null:
		var bounds: AABB = transform * mesh.get_aabb()
		if bounds.size.is_finite() and bounds.size[bounds.size.min_axis_index()] > 0.00001:
			_cache[id] = {"mesh": mesh, "transform": transform, "bounds": bounds}
	model.free()
	return _cache.get(id, {})

static func fit(target: MeshInstance3D, id: String, envelope: Vector3, bottom: Vector3) -> bool:
	var entry := _mesh(id)
	if entry.is_empty():
		return false
	var bounds: AABB = entry["bounds"]
	var ratios := envelope / bounds.size
	var scale_factor := minf(ratios.x, minf(ratios.y, ratios.z))
	if not is_finite(scale_factor) or scale_factor <= 0.0:
		return false
	var center := bounds.get_center()
	var anchor := Vector3(center.x, bounds.position.y, center.z)
	target.mesh = entry["mesh"] as Mesh
	target.material_override = null
	target.transform = Transform3D(Basis.from_scale(Vector3.ONE * scale_factor), bottom - anchor * scale_factor) * (entry["transform"] as Transform3D)
	target.set_meta("anubis_candidate_slot", id)
	return true

static func place(parent: Node3D, label: String, id: String, envelope: Vector3, bottom: Vector3) -> void:
	if not enabled():
		return
	var view := MeshInstance3D.new()
	if fit(view, id, envelope, bottom):
		view.name = label
		parent.add_child(view)
	else:
		view.free()

## Mount the fitted bounds against the actual masonry plane, not the source pivot.
static func place_wall(parent: Node3D, label: String, id: String, envelope: Vector3, wall_x: float, bottom_y: float, z: float, inward: float) -> void:
	var view := MeshInstance3D.new()
	if not fit(view, id, envelope, Vector3(wall_x, bottom_y, z)):
		view.free()
		return
	var bounds: AABB = view.transform * view.mesh.get_aabb()
	var edge: float = bounds.position.x if inward > 0.0 else bounds.end.x
	view.position.x += wall_x - edge + inward * 0.002
	view.name = label
	parent.add_child(view)
