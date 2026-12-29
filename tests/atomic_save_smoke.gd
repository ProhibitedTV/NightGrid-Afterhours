extends SceneTree
const Path = "user://saves/atomic_regression_slot.json"
const Session = preload("res://scripts/game_session.gd")
func _initialize() -> void:
	call_deferred("_verify")
func check(ok: bool,reason: String) -> bool:
	if not ok:
		push_error("ATOMIC_SAVE: "+reason)
		quit(1)
	return ok
func _verify() -> void:
	var session := root.get_node("GameSession")
	if not check(Session.save_path_for_args(PackedStringArray()) == Session.SAVE_PATH and Session.save_path_for_args(PackedStringArray(["--creator-qa-save"])) == Session.CREATOR_QA_SAVE_PATH and Session.CREATOR_QA_SAVE_PATH != Session.SAVE_PATH, "creator QA uses a separate opt-in slot"):
		return
	if not check(Session.save_path_for_args(PackedStringArray(["--creator-qa-save=wrong"])) == Session.SAVE_PATH, "only exact QA flag selects test slot"):
		return
	var absolute := ProjectSettings.globalize_path(Path)
	DirAccess.remove_absolute(absolute)
	DirAccess.remove_absolute(absolute+".tmp")
	var state := {"player_position":[0,1,0],"cash":100,"health":100,"deliveries":0,"carrying":false,"hour":19.25,"cars":[],"traffic":{},"rail":{}}
	# A fresh game must retain the exact layout, even after an old seed is set.
	var baseline: Dictionary = session.call("get_world_manifest")
	session.set("world_seed", 12345)
	session.call("start_new_game")
	if not check(session.call("get_world_manifest") == baseline and session.get("world_seed") == 834726, "new game keeps canonical layout"):
		return
	session.call("start_new_game",111)
	var first: Dictionary = session.call("make_snapshot",state)
	session.call("start_new_game",222)
	var second: Dictionary = session.call("make_snapshot",state)
	if not check(first.simulation_seed == 111 and second.simulation_seed == 222 and first.layout_digest == second.layout_digest and session.call("get_world_manifest")==baseline,"independent simulation seeds and one layout"):
		return
	var previous := first.duplicate(true)
	previous.erase("simulation_seed")
	previous.erase("layout_digest")
	if not check(session.call("is_valid_snapshot",previous),"previous v2 save remains readable"):
		return
	for invalid in [{"simulation_seed":0},{"simulation_seed":2.5},{"simulation_seed":2147483648},{"layout_digest":"stale"},{"open_doors":{"9,1:0":true}},{"open_doors":{"-2,1:0":true}},{"open_doors":{"-2,-3:0":true}},{"open_doors":{"3,1:0":1}},{"open_doors":{"3,1:0":false}},{"open_doors":[]},{"open_doors":{"-2,-2:1":true}}]:
		var malformed := first.duplicate(true)
		malformed.merge(invalid,true)
		if not check(not session.call("is_valid_snapshot",malformed),"reject malformed stamps or doors "+str(invalid)):
			return
	var incompatible: Dictionary = session.call("make_snapshot", state)
	incompatible["seed"] = 12345
	if not check(not session.call("is_valid_snapshot", incompatible), "reject variable-layout legacy save"):
		return
	incompatible = session.call("make_snapshot", state)
	incompatible["world_manifest"] = baseline
	if not check(not session.call("is_valid_snapshot", incompatible), "reject changed saved architecture"):
		return
	var old: Dictionary = session.call("make_snapshot", state)
	old["version"] = 1
	old["seed"] = 834726
	var file := FileAccess.open(Path, FileAccess.WRITE)
	if file == null:
		DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
		file = FileAccess.open(Path, FileAccess.WRITE)
	if not check(file != null, "open isolated old slot"):
		return
	file.store_string(JSON.stringify(old))
	file.close()
	var old_bytes := FileAccess.get_file_as_string(Path)
	if not check((session.call("read_snapshot_from", Path) as Dictionary).is_empty(), "reject actual v1 disk slot"):
		return
	session.call("start_new_game")
	if not check(FileAccess.get_file_as_string(Path) == old_bytes, "new game does not delete old slot"):
		return
	var wrong_layout: Dictionary = session.call("make_snapshot", state)
	wrong_layout["layout_id"] = "other-city"
	if not check(not session.call("is_valid_snapshot", wrong_layout), "reject wrong city"):
		return
	wrong_layout["layout_id"] = "morrow-bay"
	wrong_layout["layout_revision"] = -1
	if not check(not session.call("is_valid_snapshot", wrong_layout), "reject wrong layout revision"):
		return
	if not check(session.call("save_snapshot_to",state,Path),"first write"):
		return
	state["cash"]=250
	if not check(session.call("save_snapshot_to",state,Path) and session.call("read_snapshot_from",Path).get("cash")==250,"replace existing slot"):
		return
	var original := FileAccess.get_file_as_string(Path)
	state["cash"]=-1
	if not check(not session.call("save_snapshot_to",state,Path) and FileAccess.get_file_as_string(Path)==original,"invalid data retains original bytes"):
		return
	state["cash"]=300
	# A directory at the staging pathname simulates a failed opening without
	# permissions assumptions or touching the user's real slot.
	DirAccess.make_dir_absolute(absolute+".tmp")
	if not check(not session.call("save_snapshot_to",state,Path) and FileAccess.get_file_as_string(Path)==original,"staging failure retains prior save"):
		return
	DirAccess.remove_absolute(absolute+".tmp")
	var malformed: Dictionary = session.call("make_snapshot",state)
	malformed["version"]="2"
	if not check(not session.call("is_valid_snapshot",malformed),"reject coerced version"):
		return
	malformed["version"]=2
	malformed["player_position"]=["0",1,0]
	if not check(not session.call("is_valid_snapshot",malformed),"reject coerced coordinates"):
		return
	malformed["player_position"]=[0,1,0]
	malformed["progression"]={"version":1,"receipts":["story:night_shift_contact"],"home_supplies":1}
	if not check(not session.call("is_valid_snapshot",malformed),"reject orphan home entitlement"):
		return
	# Require a real driver slot and use identical damage rules for the
	# original street cars and later campaign fleet.
	for patch in [{"occupied_car":0}, {"camera_yaw":NAN}, {"heat":"0"}, {"signal_elapsed":[]},
			{"cars":[{"position":[1,1,1],"damage":[0,0,0,1.1]}]},
			{"cars":[{"position":[1,1,1],"damage":[0,0,0]}]},
			{"cars":[{"position":[1,1,1],"claimed":"false"}]},
			{"cars":[{"position":[1,1,1],"condition":101}]},
			{"cars":[{"position":[1,1,1]}],"occupied_car":0,"transit_kind":"TRAIN"}]:
		var broken := state.duplicate(true)
		broken.merge(patch,true)
		if not check(not session.save_snapshot_to(broken,Path) and FileAccess.get_file_as_string(Path)==original, "invalid vehicle or simulation state leaves the good slot intact"):
			return
	var minimal := state.duplicate(true)
	minimal["cars"] = [{"position":[1,1,1]}]
	minimal["occupied_car"] = 0
	if not check(session.is_valid_snapshot(session.make_snapshot(minimal)), "optional historical street car fields"):
		return
	# The indoor return anchor is a real world coordinate, not arbitrary JSON.
	for room in [
		{"group":"VENUE","id":"lantern_cup","outside":["0",1,0]},
		{"group":"VENUE","id":"lantern_cup","outside":[0,NAN,0]},
		{"group":"CIVIC","id":"dock_watch","outside":[0,1,INF]},
		{"group":"VENUE","id":"lantern_cup","outside":[10001,1,0]},
		{"group":"VENUE","id":123,"outside":[0,1,0]}]:
		var invalid_room:Dictionary=state.duplicate(true)
		invalid_room["interior"]=room
		if not check(not session.call("is_valid_snapshot",session.call("make_snapshot",invalid_room)) and not session.call("save_snapshot_to",invalid_room,Path) and FileAccess.get_file_as_string(Path)==original,"invalid indoor anchor preserves existing slot"):
			return
	var valid_room:Dictionary=state.duplicate(true)
	valid_room["interior"]={"group":"VENUE","id":"lantern_cup","outside":[-12.5,1.15,30.0]}
	if not check(session.call("is_valid_snapshot",session.call("make_snapshot",valid_room)),"valid indoor anchor remains supported"):
		return
	if not check(session.call("save_snapshot_to",state,Path) and session.call("read_snapshot_from",Path).get("cash")==300 and not FileAccess.file_exists(Path+".tmp"),"retry commits and cleans staging"):
		return
	DirAccess.remove_absolute(absolute)
	print("ATOMIC_SAVE PASS: replacement, rollback, staging failure, bounded validation")
	quit(0)
