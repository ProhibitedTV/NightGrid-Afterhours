extends SceneTree
const Props = preload("res://scripts/brickwater_service_props.gd")
const Workshop = preload("res://scripts/brickwater_storefront.gd")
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
		if view != null and view.get_meta("anubis_candidate_slot", "") == expected[path]:
			count += 1
	for path in ["AnubisPunchClock", "AnubisPartsDrawer", "AnubisDrillPress"]:
		var view := shop.get_node_or_null(path) as MeshInstance3D
		if view != null and view.has_meta("anubis_candidate_slot"):
			count += 1
	var args := OS.get_cmdline_user_args()
	var required := 10 if "--no-anubis-props" not in args and ("--creator-props" in args or FileAccess.file_exists("res://assets/creator_playtest_props/manifest.json")) else 0
	if count != required:
		push_error("Expected %d creator prop placements; got %d" % [required,count])
		quit(1)
		return
	print("CREATOR_PROPS PASS: ", count, " real scene placements")
	quit()
