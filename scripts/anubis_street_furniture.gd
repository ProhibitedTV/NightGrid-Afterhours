extends RefCounted
## Replaces the existing cosmetic street props at their original chunk-owned sites.
## No new collision in visual streaming stages; Southworks physical props stay intact.
const Baked = preload("res://scripts/anubis_fitted_dressing.gd")
const BIN = [preload("res://assets/art/anubis/street_furniture/bin-1.glb"), preload("res://assets/art/anubis/street_furniture/bin-2.glb")]
const BENCH = [preload("res://assets/art/anubis/street_furniture/bench-1.glb"), preload("res://assets/art/anubis/street_furniture/bench-2.glb")]
const PLANTER = [preload("res://assets/art/anubis/street_furniture/planter-1.glb"), preload("res://assets/art/anubis/street_furniture/planter-2.glb")]
const BOLLARD = [preload("res://assets/art/anubis/street_furniture/bollard-1.glb"), preload("res://assets/art/anubis/street_furniture/bollard-2.glb")]
const GRATE = [preload("res://assets/art/anubis/street_furniture/grate-1.glb"), preload("res://assets/art/anubis/street_furniture/grate-2.glb")]
const CATALOG = {"bin":BIN,"bench":BENCH,"planter":PLANTER,"bollard":BOLLARD,"grate":GRATE}

static func place(chunk: Node3D, kind: String, bottom: Vector3, envelope: Vector3, variant: int) -> bool:
	if chunk == null:
		return false
	var choices: Array = CATALOG[kind]
	var index: int = posmod(variant,choices.size())
	var id: String = kind+"-"+str(index+1)
	var owner := chunk.get_node_or_null("AnubisStreetFurniture") as Node3D
	if owner == null:
		owner = Node3D.new()
		owner.name = "AnubisStreetFurniture"
		chunk.add_child(owner)
	var minimum := Vector3(.55,0,.55) if kind == "grate" else Vector3.ZERO
	var view := Baked.place(owner,kind+"_"+str(owner.get_child_count()),choices[index],id,envelope,bottom,false,minimum)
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
