extends SceneTree
const Bank = preload("res://scripts/character_bank.gd")
const Rig = preload("res://scripts/pedestrian_rig_visual.gd")
const Pool = preload("res://scripts/pedestrian_pool.gd")
const Human = preload("res://scripts/humanoid_visual.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var require := "--require-bank" in OS.get_cmdline_user_args()
	if Bank.ids().size() != 24:
		push_error("Character bank inventory drift")
		quit(1)
		return
	for role in ["PLAYER", "CLINIC", "FIRE"]:
		if not Bank.venue_host_id(role, 0).is_empty():
			push_error("Incompatible role selected for creator bank: " + role)
			quit(1)
			return
	for role in ["ARCADE", "GROCERY", "STALL", "CAFE", "BAR", "CLUB", "DISPATCH"]:
		if Bank.venue_host_id(role, 0) == Bank.venue_host_id(role, 1):
			push_error("Role variants are not distinct: " + role)
			quit(1)
			return
	if not Bank.available():
		if require or FileAccess.file_exists(Bank.ROOT + "bank.json"):
			push_error("Complete creator character bank required")
			quit(1)
			return
		print("CHARACTER_BANK PASS: optional bank absent in clean checkout")
		quit()
		return
	var seen := {}
	for id in Bank.ids():
		if seen.has(id):
			push_error("Duplicate character identity: " + str(id))
			quit(1)
			return
		seen[id] = true
		var rig := Rig.new()
		rig.set_pedestrian_model(Bank.model(id))
		root.add_child(rig)
		if not rig.is_pedestrian_visual_ready():
			push_error("Imported rig failed: " + str(id))
			quit(1)
			return
		root.remove_child(rig)
		rig.free()
	if Bank.street_models().size() != 12:
		push_error("Street pool must contain twelve candidate models")
		quit(1)
		return
	var pool := Pool.new()
	root.add_child(pool)
	var visual := load("res://scenes/pedestrian_visual.tscn") as PackedScene
	if not pool.build(visual, 12, Bank.street_models()) or pool.capacity() != 12:
		push_error("Creator street pool failed")
		quit(1)
		return
	for style in range(6):
		if pool.free_style_count(style) != 2:
			push_error("Creator pool style capacity mismatch")
			quit(1)
			return
	root.remove_child(pool)
	pool.free()
	if "--creator-character-bank" in OS.get_cmdline_user_args():
		for role in ["ARCADE", "GROCERY", "STALL", "CAFE", "BAR", "CLUB", "DISPATCH"]:
			for variant in range(2):
				var actor := Human.new()
				actor.configure(variant, role)
				actor.position = Vector3(2, 1.02, -7)
				root.add_child(actor)
				var visual_host := actor.get_node_or_null("CharacterBankVisual")
				if visual_host == null or not visual_host.call("is_pedestrian_visual_ready") or visual_host.get_meta("character_bank_id") != Bank.venue_host_id(role, variant) or actor.get_child_count() != 1 or actor.position != Vector3(2, 1.02, -7):
					push_error("Imported host identity, fallback duplication or anchor failed: " + role)
					quit(1)
					return
				root.remove_child(actor)
				actor.free()
		print("CHARACTER_BANK HOSTS PASS: 14 role/variant cases")
	print("CHARACTER_BANK PASS: all 24 imported rigs and 12-slot street pool")
	quit()
