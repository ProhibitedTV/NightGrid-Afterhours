extends RefCounted
## Private creator assets are ordinary imported scenes, cached once per identity.
## No runtime inference, GLTF parsing, network or per-frame file reads.
const Rig = preload("res://scripts/pedestrian_rig_visual.gd")
const ROOT = "res://assets/creator_character_bank/"
const NAMED = {
	"dev": "dev_rao", "rina": "rina_vale", "people_ops": "dana_mercer",
	"jetson_wang": "jetson_wang", "mika": "mika_torres", "eli": "eli_brooks",
	"security": "owen_pike", "reception": "nina_bell",
}
const STREET = [
	"brickwater_resident_01", "brickwater_night_worker_01",
	"vesper_market_visitor_01", "afterhours_patron_01", "dock_worker_01",
	"horizon_visitor_01", "brickwater_resident_02", "brickwater_night_worker_02",
	"vesper_market_visitor_02", "afterhours_patron_02", "dock_worker_02",
	"horizon_visitor_02",
]
const SECURITY = ["security_base_01", "security_base_02"]
const SERVICE = ["service_staff_01", "service_staff_02"]
const OFFICE = ["mika_torres", "eli_brooks", "nina_bell", "rina_vale", "dev_rao", "dana_mercer", "jetson_wang"]
static var _scenes: Dictionary = {}
static var _checked := false
static var _available := false

static func ids() -> Array:
	return NAMED.values() + STREET + SECURITY + SERVICE

static func available() -> bool:
	if _checked:
		return _available
	_checked = true
	if not FileAccess.file_exists(ROOT + "bank.json"):
		return false
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "bank.json"))
	if not manifest is Dictionary or manifest.get("schema") != 1:
		return false
	var records = manifest.get("actors", {})
	if not records is Dictionary or records.size() != ids().size():
		return false
	for id in ids():
		if not records.has(id) or not ResourceLoader.exists(ROOT + str(id) + ".glb", "PackedScene"):
			return false
	_available = true
	return true

static func model(id: String) -> PackedScene:
	if not available() or not ids().has(id):
		return null
	if not _scenes.has(id):
		_scenes[id] = load(ROOT + id + ".glb") as PackedScene
	return _scenes[id] as PackedScene

static func street_models() -> Array[PackedScene]:
	var models: Array[PackedScene] = []
	if available():
		for id in STREET:
			var scene := model(id)
			if scene == null:
				models.clear()
				break
			models.append(scene)
	return models

## Only standing generic roles with compatible clothing; medical, fire,
## player and named cinematic actors keep their authored identity/props.
static func venue_host_id(role: String, variant: int) -> String:
	if role == "DISPATCH":
		return SECURITY[posmod(variant, SECURITY.size())]
	if role in ["ARCADE", "GROCERY", "STALL", "CAFE", "BAR", "CLUB"]:
		return SERVICE[posmod(variant, SERVICE.size())]
	return ""

static func install_standing_host(parent: Node3D, role: String, variant: int) -> Node3D:
	if not "--creator-character-bank" in OS.get_cmdline_user_args():
		return null
	var id := venue_host_id(role, variant)
	if id.is_empty():
		return null
	var packed := model(id)
	if packed == null:
		return null
	var rig := Rig.new()
	rig.name = "CharacterBankVisual"
	rig.set_pedestrian_model(packed)
	parent.add_child(rig)
	if not rig.is_pedestrian_visual_ready():
		parent.remove_child(rig)
		rig.free()
		return null
	rig.set_meta("character_bank_id", id)
	return rig

## Explicit local headless diagnostic; check all 24 imported resources,
## not the presence of filenames in the source checkout.
static func verify_imported_bank(parent: Node) -> bool:
	if not available():
		push_error("CHARACTER_BANK FAIL: incomplete bank")
		return false
	for id in ids():
		var packed := model(id)
		if packed == null:
			push_error("CHARACTER_BANK FAIL: missing imported model " + str(id))
			return false
		var rig := Rig.new()
		rig.set_pedestrian_model(packed)
		parent.add_child(rig)
		var valid := rig.is_pedestrian_visual_ready()
		parent.remove_child(rig)
		rig.free()
		if not valid:
			push_error("CHARACTER_BANK FAIL: invalid imported rig " + str(id))
			return false
	print("CHARACTER_BANK PASS: all 24 imported rigs")
	return true
