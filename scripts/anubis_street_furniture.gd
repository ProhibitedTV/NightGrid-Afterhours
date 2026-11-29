extends RefCounted
## Replaces the existing cosmetic street props at their original chunk-owned sites.
## No new collision in visual streaming stages; Southworks physical props stay intact.
const Baked = preload("res://scripts/anubis_fitted_dressing.gd")
const BIN = [preload("res://assets/art/anubis/street_furniture/bin-1.glb")]
const PLANTER = [preload("res://assets/art/anubis/street_furniture/planter-2.glb")]
const BOLLARD = [preload("res://assets/art/anubis/street_furniture/bollard-1.glb"), preload("res://assets/art/anubis/street_furniture/bollard-2.glb")]
# Rejected or unresolved variants stay in the catalog, not in live streets.
const CATALOG = {"bin":BIN,"planter":PLANTER,"bollard":BOLLARD}
const IDS = {"bin":["bin-1"],"planter":["planter-2"],"bollard":["bollard-1","bollard-2"]}

static func place(chunk: Node3D, kind: String, bottom: Vector3, envelope: Vector3, variant: int) -> bool:
	if chunk == null or not CATALOG.has(kind):
		return false
	var choices: Array = CATALOG[kind]
	var index: int = posmod(variant,choices.size())
	var id: String = IDS[kind][index]
	var owner := chunk.get_node_or_null("AnubisStreetFurniture") as Node3D
	if owner == null:
		owner = Node3D.new()
		owner.name = "AnubisStreetFurniture"
		chunk.add_child(owner)
	var view := Baked.place(owner,kind+"_"+str(owner.get_child_count()),choices[index],id,envelope,bottom)
	if view == null:
		if owner.get_child_count() == 0:
			chunk.remove_child(owner)
			owner.free()
		return false
	# These props are small. Preserve the existing chunk lifecycle and cull
	# small details at distance without adding script processing.
	view.visibility_range_end = 110.0
	view.visibility_range_end_margin = 10.0
	return true
