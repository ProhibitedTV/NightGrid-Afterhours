extends SceneTree
const Mode = preload("res://scripts/daylight_camera.gd")
const Director = Mode.Director

class TestCar extends CharacterBody3D:
	var occupied := true

var rig := Node3D.new()
var car := TestCar.new()
var hull := CollisionShape3D.new()
var original := Camera3D.new()
var hud := CanvasLayer.new()
var menu := CanvasLayer.new()
var errors := 0

func check(valid: bool, message: String) -> void:
	if not valid:
		push_error(message)
		errors += 1

func _initialize() -> void:
	call_deferred("_run")

func open() -> Mode:
	var mode := Mode.new()
	rig.add_child(mode)
	check(mode.begin(car,original,menu,Mode.Take.new(),"CAR",hull),"entry")
	mode.view.selected = 1
	mode._change(1,true)
	mode._process(0)
	check(mode.state == Mode.State.DRIVE and not paused and not hud.visible,"live clean view")
	return mode

func key(mode: Mode, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	mode._input(event)

func _run() -> void:
	Mode.Controls.install()
	root.add_child(rig)
	for child in [car, original, hud, menu]:
		rig.add_child(child)
	car.add_child(hull)
	hull.shape = BoxShape3D.new()
	menu.hide()
	original.make_current()
	var mouse := Input.mouse_mode
	var small_distance := 0.0
	for dimensions: Vector3 in [Vector3(1.79,1.445,3.86),Vector3(2.054,2.358,5.512)]:
		hull.shape.size = dimensions
		var mode := open()
		var director := mode.director
		var hero_distance := mode.drone.position.distance_to(car.position)
		check(hero_distance > small_distance and director.shot == Director.Shot.HERO,"size-aware hero")
		small_distance = hero_distance
		key(mode,KEY_BRACKETLEFT)
		mode._process(8)
		check(director.held and director.shot == Director.Shot.HERO,"hold through dwell")
		key(mode,KEY_BRACKETRIGHT)
		mode._process(.01)
		check(director.shot == Director.Shot.SIDE and mode.drone.position.x < 0,"skip while held")
		car.position.z -= 1
		director.sample(car.global_transform,1.0 / 60)
		director.frame(car,mode.drone,0,.25)
		var early := mode.drone.position
		director.frame(car,mode.drone,0,.75)
		check(mode.drone.position.is_equal_approx(early + Vector3.FORWARD * .5),"two render samples within one physics interval")
		key(mode,KEY_BRACKETLEFT)
		director.turn_rate = .5
		mode._process(2.1)
		check(director.shot == Director.Shot.REAR and mode.drone.position.z > 0,"turn to rear")
		director.skip = true
		check(director.next_shot(7) != Director.Shot.REAR,"manual skip can leave a turning rear view")
		director.skip = false
		director.turn_rate = 0
		car.velocity = Vector3.FORWARD * 7
		mode._process(3)
		check(director.shot == Director.Shot.PASS,"straight moving pass")
		var anchor := mode.drone.global_transform
		car.position.z -= 7
		director.sample(car.global_transform,1)
		check(director.frame(car,mode.drone,1,.4) and mode.drone.global_transform == anchor,"fixed tripod")
		mode._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		check(original.current and not paused and hud.visible and Input.mouse_mode == mouse,"focus restore")
		car.position = Vector3.ZERO
		await process_frame
	var mode := open()
	var wall := StaticBody3D.new()
	var barrier := CollisionShape3D.new()
	barrier.shape = BoxShape3D.new()
	barrier.shape.size = Vector3(.8,4,6)
	rig.add_child(wall)
	wall.add_child(barrier)
	wall.position = Vector3(2,0,-2.2)
	await physics_frame
	await physics_frame
	mode._process(.01)
	check(mode.director.fallback and mode.director.shot == Director.Shot.REAR,"blocked sightline")
	var safe := mode.drone.global_transform
	wall.queue_free()
	await process_frame
	mode._process(.5)
	check(mode.director.fallback and mode.drone.global_transform == safe,"stable fallback")
	car.occupied = false
	mode._process(.01)
	check(mode.state == Mode.State.CLOSED and original.current and hud.visible,"lost occupancy")
	await process_frame
	car.occupied = true
	mode = open()
	paused = true
	menu.show()
	mode._process(.01)
	check(paused and menu.visible and original.current and hud.visible,"external pause survives teardown")
	await process_frame
	paused = true
	menu.show()
	mode = open()
	key(mode,KEY_ESCAPE)
	check(paused and menu.visible and hud.visible and original.current,"return to Pause")
	paused = false
	rig.free()
	if not errors:
		print("CINEMATIC DRIVE PASS")
	quit(int(errors != 0))
