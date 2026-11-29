extends RefCounted
## Actual venue furnishings, fitted to existing table and counter tops.
## Shared imported mesh cache; the room owns all instances and no new physics/process callbacks.
const Baked = preload("res://scripts/anubis_fitted_dressing.gd")
const TAPS = preload("res://assets/art/anubis/hospitality/taps.glb")
const SHAKER = preload("res://assets/art/anubis/hospitality/shaker.glb")
const CUP = preload("res://assets/art/anubis/hospitality/cup.glb")
const ESPRESSO = preload("res://assets/art/anubis/hospitality/espresso.glb")
const GRINDER = preload("res://assets/art/anubis/hospitality/grinder.glb")
const PLATES = preload("res://assets/art/anubis/hospitality/plates.glb")

static func dress(room: Node3D, kind: String) -> void:
	if kind != "CAFE" and kind != "BAR":
		return
	var group := Node3D.new()
	group.name = "AnubisHospitality"
	room.add_child(group)
	# Existing counter top: y=1.885, 4.45 x 1.40 m. Keep the central host sightline clear.
	if kind == "CAFE":
		Baked.place(group,"Espresso",ESPRESSO,"espresso",Vector3(.78,.53,.58),Vector3(-1.45,1.885,-5.72))
		Baked.place(group,"Grinder",GRINDER,"grinder",Vector3(.31,.52,.37),Vector3(1.45,1.885,-5.72))
		# Existing table tops: y=.915. Six tables, separated cups and plate stacks.
		var i := 0
		for x in [-5.1,5.1]:
			for z in [-4.1,.5,4.5]:
				Baked.place(group,"Cup%d"%i,CUP,"cup",Vector3(.19,.14,.19),Vector3(x-.36,.915,z))
				Baked.place(group,"Plates%d"%i,PLATES,"plates",Vector3(.28,.20,.28),Vector3(x+.36,.915,z))
				i += 1
	else:
		Baked.place(group,"Taps",TAPS,"taps",Vector3(.62,.48,.38),Vector3(-1.45,1.885,-5.72))
		Baked.place(group,"Shaker",SHAKER,"shaker",Vector3(.12,.28,.12),Vector3(1.45,1.885,-5.72))

## Actual physical Helix lot. Reuse its six authored support surfaces, not the
## remote-room coordinates. Appliances and cups never add new obstacles.
static func dress_physical_cafe(lot: Node3D, tops: Array[Vector3]) -> void:
	if tops.size() != 6 or lot.has_node("AnubisHospitality"):
		return
	var group := Node3D.new()
	group.name = "AnubisHospitality"
	lot.add_child(group)
	var service := tops[0]
	Baked.place(group,"Espresso",ESPRESSO,"espresso",Vector3(.78,.53,.58),service+Vector3(0,0,-.53))
	Baked.place(group,"Grinder",GRINDER,"grinder",Vector3(.31,.52,.37),service+Vector3(0,0,.53))
	for i in tops.size():
		var at: Vector3 = tops[i]
		Baked.place(group,"Cup%d"%i,CUP,"cup",Vector3(.19,.14,.19),at+Vector3(-.52,0,-.23))
		Baked.place(group,"Plates%d"%i,PLATES,"plates",Vector3(.28,.20,.28),at+Vector3(.52,0,.23))
