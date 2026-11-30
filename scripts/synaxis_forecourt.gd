extends Node3D
## Dedicated Synaxis street frontage. Keep the existing street grid and HQ
## entrance for this pilot; the parcel can become a future campus anchor.
const Materials = preload("res://scripts/material_library.gd")
const Baked = preload("res://scripts/anubis_fitted_dressing.gd")
const PLANTER = preload("res://assets/art/anubis/street_furniture/planter-2.glb")
const BOLLARD = preload("res://assets/art/anubis/street_furniture/bollard-1.glb")
const BLOCK = Vector2i(1,-1)
const ORIGIN = Vector3(76.5,.15,-33.88)
const FRONTAGE = Rect2(-8.5,-15.52,17.0,5.40)
const CLEAR_HALF_WIDTH = 2.6
const GROUND = -.01 # World sidewalk top is .14 m.
const PLANTER_ENVELOPE = Vector3(1.9,1.78,1.1)
const BOLLARD_ENVELOPE = Vector3(.59,1.215,.59)
const PLANTERS = [Vector3(-5.9,GROUND,-11.65),Vector3(5.9,GROUND,-11.65)]
const BOLLARDS = [Vector3(-6.7,GROUND,-14.9),Vector3(-3.3,GROUND,-14.9),Vector3(3.3,GROUND,-14.9),Vector3(6.7,GROUND,-14.9)]
# Relocate the generic west frontage potted group to the adjacent lot.
# Same count and RNG calls, no changes to other parcels' placement sequence.
const NEIGHBOR_POTS_OFFSET = Vector3(5.5,.14,-18.5)

func _ready() -> void:
	var surface := PlaneMesh.new()
	surface.size = FRONTAGE.size
	var paving := MeshInstance3D.new()
	paving.name = "ForecourtPaving"
	paving.mesh = surface
	paving.position = Vector3(FRONTAGE.get_center().x,GROUND+.005,FRONTAGE.get_center().y)
	paving.material_override = Materials.surface("PHOTO_SIDEWALK",Color("a4a6a4"))
	paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(paving)
	# Use already imported, orientation-reviewed glTF, not new primitive
	# substitutes. Fit to metric envelopes and back visible props with collision.
	for i in PLANTERS.size():
		Baked.place(self,"ForecourtPlanter%d" % i,PLANTER,"planter-2",PLANTER_ENVELOPE,PLANTERS[i],true)
	for i in BOLLARDS.size():
		Baked.place(self,"ForecourtBollard%d" % i,BOLLARD,"bollard-1",BOLLARD_ENVELOPE,BOLLARDS[i],true)
