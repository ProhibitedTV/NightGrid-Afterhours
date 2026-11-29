extends SceneTree
const Props = preload("res://scripts/brickwater_service_props.gd")
const Workshop = preload("res://scripts/brickwater_storefront.gd")
const Candidates = preload("res://scripts/anubis_creator_props.gd")
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var alley := Props.new()
	alley.configure(-2.65, 2.65, 0.14)
	root.add_child(alley)
	var shop := Workshop.new()
	root.add_child(shop)
	shop.install_art()
	var expected := {"DeliveryCarton/AuthoredMesh":"carton-a", "ReturnCarton/AuthoredMesh":"carton-b",
		"AnubisBottle":"bottle", "AnubisInsulatedPipe":"pipe", "AnubisTiePlateA":"tie-plate",
		"AnubisTiePlateB":"tie-plate", "AnubisHoseStation":"hose-station"}
	var count := 0
	for path in expected:
		var view := alley.get_node_or_null(path) as MeshInstance3D
		var actual: bool = view != null and view.get_meta("anubis_candidate_slot", "") == expected[path]
		if actual != Candidates.placement_enabled(expected[path]):
			push_error("Unexpected creator asset state: " + path)
			quit(1)
			return
		if actual:
			count += 1
	var workshop_slots := {"AnubisPunchClock":"clock","AnubisPartsDrawer":"drawer","AnubisDrillPress":"drill"}
	for path in workshop_slots:
		var view := shop.get_node_or_null(path) as MeshInstance3D
		var actual: bool = view != null and view.get_meta("anubis_candidate_slot", "") == workshop_slots[path]
		if actual != Candidates.placement_enabled(workshop_slots[path]):
			push_error("Unexpected workshop asset state: " + path)
			quit(1)
			return
		if actual:
			count += 1
	var args := OS.get_cmdline_user_args()
	var required := 0
	if Candidates.enabled():
		required = 10 if Candidates.REVIEW_FLAG in args else 4
	if not Candidates.placement_enabled("drill") and shop.has_node("WorkshopEnclosure/AnubisDrillPress"):
		push_error("Quarantined drill retained invisible collider")
		quit(1)
		return
	if count != required:
		push_error("Expected %d creator prop placements; got %d" % [required,count])
		quit(1)
		return
	print("CREATOR_PROPS PASS: ", count, " real scene placements")
	quit()
