extends SceneTree
const Bank = preload("res://scripts/character_bank.gd")
const Rig = preload("res://scripts/pedestrian_rig_visual.gd")
const Pool = preload("res://scripts/pedestrian_pool.gd")
const Human = preload("res://scripts/humanoid_visual.gd")
const Interior = preload("res://scripts/interior_system.gd")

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
		var interior := Interior.new()
		root.add_child(interior)
		var outside := Vector3(10, 1, 20)
		for kind in ["ARCADE", "GROCERY", "STALL", "CAFE", "BAR", "CLUB"]:
			var site := {"id":"creator_host_fixture", "kind":kind, "name":"Creator host QA"}
			interior.enter(site, "VENUE", outside)
			var room := interior.get_node("Interior_creator_host_fixture")
			var host := room.get_node_or_null("ContactHumanoid") as Node3D
			if host == null or not host.has_node("CharacterBankVisual") or not is_equal_approx(host.position.y,.58) or not interior.counter_reachable(interior.get_counter_point()):
				push_error("Actual venue host anchor or counter failed: " + kind)
				quit(1)
				return
			if kind != "CLUB":
				var riser := room.get_node_or_null("CreatorHostRiser/Solid") as StaticBody3D
				if riser == null or not is_equal_approx(riser.position.y + (riser.get_node("CollisionShape3D").shape as BoxShape3D).size.y*.5,host.position.y):
					push_error("Missing fitted host riser: " + kind)
					quit(1)
					return
			if interior.leave() != outside:
				push_error("Venue return anchor changed")
				quit(1)
				return
			await process_frame
			if is_instance_valid(room):
				push_error("Venue host room was not freed")
				quit(1)
				return
		interior.enter({"id":"creator_dispatch_fixture","kind":"CIVIC","name":"Dispatch QA","station_id":"fixture"}, "CIVIC", outside)
		var dispatch := interior.get_node("Interior_creator_dispatch_fixture")
		for side in [-1,1]:
			var operator := dispatch.get_node_or_null("RadioOperator_%d" % side) as Node3D
			if operator == null or not operator.has_node("CharacterBankVisual") or not is_zero_approx(operator.position.y):
				push_error("Actual dispatch operator missing or off floor")
				quit(1)
				return
		interior.leave()
		await process_frame
		root.remove_child(interior)
		interior.free()
		print("CHARACTER_BANK HOSTS PASS: 14 role/variant cases and 7 room lifecycles")
	print("CHARACTER_BANK PASS: all 24 imported rigs and 12-slot street pool")
	quit()
