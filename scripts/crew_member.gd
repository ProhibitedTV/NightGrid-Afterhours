extends CharacterBody3D
## A weapon-only target. The crew never joins civilian, police or traffic lists.
const Rig = preload("res://scripts/pedestrian_rig_visual.gd")
const Cast = preload("res://scripts/resident_cast.gd")
const Gear = preload("res://scripts/arcade_equipment.gd")
const TARGET = 1 << 18
enum { TRADER, GUARD, LOOKOUT, RESPONDER }
const ROLES = ["Trader", "Guard", "Lookout", "Responder"]
const POSTS = {
	"union":[0.0,-3.5,-8.0,7.5], "choir":[0.0,-2.7,-8.9,5.5], "relay":[0.0,-4.4,-8.7,6.8]
}
signal struck(member: CharacterBody3D, amount: float)
var role: int
var crew_id: String
var rig := Rig.new()
var tag := Label3D.new()
var gear: Node3D
var resolve := 36.0
var yielding := false
var shot_in := 0.0
var post: Vector3
var axis: Vector3
var patrol := 1.0
var mark: String
var tint: Color
var _walking := false

func setup(id: String, crew: Dictionary, index: int, center: Vector3, along: Vector3, spawn: Vector3) -> void:
	crew_id = id
	role = index
	mark = crew.mark
	tint = crew.color
	name = ROLES[index]
	axis = along
	post = center + axis * POSTS[id][index]
	global_position = spawn
	collision_layer = TARGET
	collision_mask = 1
	var shape := CapsuleShape3D.new()
	shape.height = 1.76
	shape.radius = .37
	var volume := CollisionShape3D.new()
	volume.position.y = .9
	volume.shape = shape
	add_child(volume)
	rig.set_pedestrian_model(Cast.MODELS[crew.cast[index]])
	add_child(rig)
	rig.rotation.y = PI*.5*axis.z
	rig.set_activity("ALERT" if role == LOOKOUT else "IDLE")
	rig.set_crew_finish(tint,crew.trim)
	if armed():
		gear = Gear.attach(rig._skeleton)
		gear.get_node("Pulse").visible = role == GUARD
		gear.get_node("Arc").visible = role == RESPONDER
		gear.show()
	tag.position.y = 2.12
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = .0032
	tag.font_size = 54
	tag.outline_size = 12
	tag.visibility_range_end = 25.0
	tag.visibility_range_end_margin = 2.0
	add_child(tag)
	tell(ROLES[role])

func armed() -> bool:
	return role == GUARD or role == RESPONDER

func tell(action: String, warning := false) -> void:
	var text := mark+"  "+action
	if tag.text != text:
		tag.text = text
		tag.modulate = Color("ff6757") if warning else tint

func take_arcade_damage(amount: float) -> void:
	if not yielding and amount > 0.0:
		struck.emit(self,amount)

func surrender() -> void:
	yielding = true
	collision_layer = 0
	if gear:
		gear.hide()
	tell("Surrender" if armed() else "Fleeing")
	rig.set_activity("YIELD")

func stand_down() -> void:
	yielding = false
	resolve = 36.0
	collision_layer = TARGET
	if gear:
		gear.show()
	tell(ROLES[role])
	rig.set_activity("ALERT" if role == LOOKOUT else "IDLE")

func advance(goal: Vector3, speed: float, delta: float, face: Vector3) -> void:
	var motion := global_position.move_toward(goal,speed*delta)-global_position
	var walking := motion.length_squared() > .000001 and not test_move(global_transform,motion)
	var heading := rig.rotation.y
	if walking:
		global_position += motion
		heading = atan2(motion.x,motion.z)
	elif global_position.distance_squared_to(face) < 225.0:
		heading = atan2(face.x-global_position.x,face.z-global_position.z)
	if not is_equal_approx(rig.rotation.y,heading):
		rig.rotation.y = heading
	if walking != _walking:
		rig.set_locomotion(speed if walking else 0.0)
		_walking = walking

func idle(delta: float, at: Vector3, drawn: bool) -> void:
	var goal := post
	if role == LOOKOUT:
		var alert := drawn and global_position.distance_squared_to(at) < 196.0
		if alert:
			if tag.modulate == tint:
				tell("Weapon! Stand back",true)
		else:
			if tag.modulate != tint:
				tell(ROLES[role])
			goal += axis*patrol*1.7
			if global_position.distance_squared_to(goal) < .01:
				patrol *= -1.0
	advance(goal,1.25,delta,at)
