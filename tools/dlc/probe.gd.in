extends SceneTree
# Test-only: synthetic first-party data, no game startup or actual entitlement.
const BASE_PATH := "res://sentinel/base.txt"
const OPTIONAL_PATH := "res://dlc/nightgrid.fixture.side_job/room.tscn"

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error(message)
	quit(1)

func _put(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(contents)
	file.close()
	return true

func _pack(path: String, files: Dictionary) -> bool:
	var packer := PCKPacker.new()
	if packer.pck_start(path) != OK:
		return false
	for target in files:
		if packer.add_file(target, files[target]) != OK:
			return false
	return packer.flush() == OK

func _mount_if_digest(path: String, digest: String) -> bool:
	if digest.length() != 64 or not FileAccess.file_exists(path):
		return false
	if FileAccess.get_sha256(path) != digest:
		return false
	return ProjectSettings.load_resource_pack(path, false)

func _run() -> void:
	var folder := ProjectSettings.globalize_path("res://")
	var base_source := folder.path_join("base-source.txt")
	var other_source := folder.path_join("other-source.txt")
	var room_source := folder.path_join("room-source.txt")
	var base_pack := folder.path_join("base.pck")
	var optional_pack := folder.path_join("optional.pck")
	if not _put(base_source, "BASE") or not _put(other_source, "DO NOT REPLACE") or not _put(room_source, "[gd_scene format=3]\n\n[node name=\"OptionalRoom\" type=\"Node3D\"]\n"):
		_fail("Cannot write synthetic input")
		return
	if not _pack(base_pack, {BASE_PATH: base_source}) or not _pack(optional_pack, {BASE_PATH: other_source, OPTIONAL_PATH: room_source}):
		_fail("Cannot build synthetic packs")
		return
	if not ProjectSettings.load_resource_pack(base_pack, false):
		_fail("Base pack mount failed")
		return
	if FileAccess.get_file_as_string(BASE_PATH) != "BASE" or ResourceLoader.exists(OPTIONAL_PATH):
		_fail("Base-only resource contract failed")
		return
	# Deliberately colliding test pack exercises the engine defense. Production
	# catalog/inventory validation must additionally reject such a pack entirely.
	var expected := FileAccess.get_sha256(optional_pack)
	if _mount_if_digest(optional_pack, "0".repeat(64)) or _mount_if_digest(folder.path_join("missing.pck"), expected) or ResourceLoader.exists(OPTIONAL_PATH):
		_fail("Rejected pack made content visible")
		return
	if not _mount_if_digest(optional_pack, expected):
		_fail("Approved synthetic pack did not mount")
		return
	if FileAccess.get_file_as_string(BASE_PATH) != "BASE":
		_fail("Base pack was overwritten")
		return
	var room := ResourceLoader.load(OPTIONAL_PATH, "PackedScene") as PackedScene
	if room == null:
		_fail("Optional scene could not be loaded by its explicit path")
		return
	var node := room.instantiate()
	if node == null or node.name != &"OptionalRoom":
		if node != null:
			node.free()
		_fail("Optional scene did not instantiate")
		return
	node.free()
	print("DLC_PCK_PROBE PASS")
	quit(0)
