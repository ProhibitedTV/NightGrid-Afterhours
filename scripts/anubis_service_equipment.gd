extends RefCounted
## Repair equipment stays inside the transient service room. Only floor props
## receive fitted collision; bench-top equipment sits above existing solids.
const Baked = preload("res://scripts/anubis_fitted_dressing.gd")
const JACK = preload("res://assets/art/anubis/service_interiors/jack.glb")
const COMPRESSOR = preload("res://assets/art/anubis/service_interiors/compressor.glb")
const WELDER = preload("res://assets/art/anubis/service_interiors/welder.glb")
const CHEST = preload("res://assets/art/anubis/service_interiors/chest.glb")
const TIRES = preload("res://assets/art/anubis/service_interiors/tires.glb")
const CABINET = preload("res://assets/art/anubis/service_interiors/cabinet.glb")
const JUNCTION = preload("res://assets/art/anubis/service_interiors/junction.glb")

static func dress(room: Node3D, kind: String) -> void:
	if kind != "GARAGE" and kind != "UTILITY":
		return
	var group := Node3D.new()
	group.name = "AnubisServiceEquipment"
	room.add_child(group)
	if kind == "GARAGE":
		# Rear side bays, outside the central aisle and existing vehicle-lift strips.
		Baked.place(group,"Jack",JACK,"jack",Vector3(.58,.26,1.08),Vector3(-6.65,0,-7.25),true)
		Baked.place(group,"Compressor",COMPRESSOR,"compressor",Vector3(.95,.88,.65),Vector3(-5.2,0,-7.75),true)
		Baked.place(group,"Chest",CHEST,"chest",Vector3(.95,1.13,.65),Vector3(5.2,0,-7.75),true)
		Baked.place(group,"Tires",TIRES,"tires",Vector3(.78,.93,.78),Vector3(6.65,0,-7.25),true)
		# Existing service workbench has a top at y=1.805.
		Baked.place(group,"Welder",WELDER,"welder",Vector3(.52,.48,.42),Vector3(-5.3,1.805,-4.6))
	else:
		Baked.place(group,"Cabinet",CABINET,"cabinet",Vector3(.96,1.85,.55),Vector3(-5.3,0,-7.75),true)
		Baked.place(group,"Junction",JUNCTION,"junction",Vector3(.45,.56,.24),Vector3(5.3,1.805,-4.6))
