extends Control
## The campaign directory can only set waypoints. Assembly also supports
## a clearance-checked loan exchange on the next physics tick.
const Cars = preload("res://scripts/road_car_catalog.gd")
const ICE = Color("7cf4d8")
const PAPER = Color("f2f1e9")
const DIM = Color("9eb1c4")
const GOLD = Color("ffba67")
var world: Node3D
var index := 0
var pending := ""
var studio: SubViewport
var preview: Node3D
var lens: Camera3D
var angle := 0.0
var pool := {}
var directory := false
var _marked: CharacterBody3D
var _pin := Vector2.ZERO

func setup(city: Node3D) -> void:
	world = city
	directory = not city.assembly
	if directory:
		pool = city.city_fleet
	for car in world.cars:
		if car.has_meta("loan"):
			pool[car.get_meta("loan")] = car
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	set_process(false)
	set_physics_process(false)

func open_directory() -> void:
	if not directory or visible or get_tree().paused or world.game_menu.is_open() or is_instance_valid(world._opening_office):
		return
	if world.venue_panel.visible or world.equipment_wheel.visible or world.current_transit != null:
		return
	if world._taxi.active or world._freight.active or world._driving_trial.active or world._vehicle_job_waypoint_owner!="":
		world._notify("Finish the current vehicle job before routing to a car.")
		return
	get_tree().paused = true
	show()
	_build_studio()
	_present()
	set_process(true)

func _route_to_car() -> void:
	var id: String = Cars.POOL.keys()[index]
	var car: CharacterBody3D = pool[id]
	_close()
	if car==world.current_car:
		world._notify("Already driving the "+car.display_name()+".")
		return
	var point := car.global_position
	_marked = car
	_pin = world.set_navigation_waypoint(Vector2(point.x,point.z),false)
	world._notify(car.display_name()+" marked on your map. Approach on foot to enter.")

func arrived(car: CharacterBody3D) -> void:
	if _marked==car:
		if world.navigation_waypoint==_pin and world._vehicle_job_waypoint_owner.is_empty():
			world.clear_navigation_waypoint()
		_marked = null

func _can_change() -> bool:
	var driver: CharacterBody3D = world.current_car
	return driver != null and driver.is_on_floor() and absf(driver.get("speed")) < .15 \
		and (driver == world.cars[0] or driver.has_meta("loan")) \
		and driver.get("condition") > 18 and world.heat <= .01 and not world._taxi.active \
		and not world._freight.active and not world._driving_trial.active and not world.game_menu.is_open()

func _input(event: InputEvent) -> void:
	var hotkey: bool = (event is InputEventKey and event.keycode == KEY_F1 and event.pressed and not event.echo) \
		or (not directory and event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_STICK and event.pressed)
	if not visible:
		if directory:
			if hotkey and not get_tree().paused:
				get_viewport().set_input_as_handled()
				open_directory()
			return
		if not hotkey or get_tree().paused or get_parent().opened or world.current_car == null:
			return
		get_viewport().set_input_as_handled()
		if not _can_change():
			world._notify("Stop in the starter or a loaner, clear of jobs and pursuits.")
			return
		index = maxi(0,Cars.POOL.keys().find(world.current_car.get_meta("loan","")))
		get_tree().paused = true
		show()
		_build_studio()
		_present()
		set_process(true)
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel") or hotkey or event.is_action_pressed("game_pause"):
		_close()
	elif not directory and event.is_action_pressed("interact"):
		pending = "starter"
		_close()
		set_physics_process(true)
	elif event.is_action_pressed("ui_accept"):
		if directory:
			_route_to_car()
			return
		pending = Cars.POOL.keys()[index]
		_close()
		set_physics_process(true)
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		index = posmod(index+(1 if event.is_action_pressed("ui_down") else -1),pool.size())
		_present()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		angle += .55 if event.is_action_pressed("ui_right") else -.55

func _close() -> void:
	hide()
	set_process(false)
	studio.queue_free()
	studio = null
	preview = null
	get_tree().paused = false

func _fits(donor: CharacterBody3D, target: CharacterBody3D) -> bool:
	# Check both the new envelope and wheel support. Never move the parked
	# car into scenery, traffic, the air, or off the edge of an approach.
	var space := world.get_world_3d().direct_space_state
	var body: Vector3 = donor.get("specification").get("body",Vector3(2.35,1.65,4.7))
	var shape := BoxShape3D.new()
	shape.size = body+Vector3(.19,-.25,.18)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.exclude = [donor.get_rid(),target.get_rid()]
	query.transform = target.global_transform.translated_local(Vector3.UP*(body.y*.5-.68))
	if not space.intersect_shape(query,1).is_empty():
		return false
	for side in [-1,1]:
		for end in [-1,1]:
			var wheel := target.to_global(Vector3(side*(body.x*.5-.16),-.825,end*body.z*.316))
			var ray := PhysicsRayQueryParameters3D.create(wheel+Vector3.UP*.21,wheel-Vector3.UP*.27,1,query.exclude)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y < .91:
				return false
	return true

func _physics_process(_dt: float) -> void:
	set_physics_process(false)
	var next: CharacterBody3D = world.cars[0] if pending=="starter" else pool[pending]
	pending = ""
	var old: CharacterBody3D = world.current_car
	if old == next or not _can_change():
		return
	if not next.is_on_floor() or absf(next.get("speed"))>.15 or next.get("condition")<=18 \
			or not _fits(next,old) or not _fits(old,next):
		world._notify("Exchange unavailable. Check condition and leave more space on level ground.")
		return
	var here := old.global_transform
	for vehicle in [old,next]:
		vehicle.velocity = Vector3.ZERO
		vehicle.speed = 0
		vehicle._rack = 0
		vehicle._yaw_rate = 0
		if vehicle.has_meta("loan"):
			vehicle.hero_visual.close_doors_immediate()
			vehicle.hero_visual.reset_suspension()
			vehicle.hero_visual.reset_body_pose()
	old.occupied = false
	old.global_transform = next.global_transform
	next.global_transform = here
	old.reset_physics_interpolation()
	next.reset_physics_interpolation()
	world.current_car = next
	next.occupied = true
	world._cinder_cockpit = false
	world.player.show_vehicle_rider(next,false)
	world.yaw = next.rotation.y
	world._snap_camera()
	var label := "Starter returned" if next==world.cars[0] else str(Cars.POOL[next.model_id][0])
	world._notify(next.display_name()+"   /   "+label)

func _build_studio() -> void:
	studio = SubViewport.new()
	studio.size = Vector2i(1152,592)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	add_child(studio)
	lens = Camera3D.new()
	lens.fov = 32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("35527b")
	sky.sky_horizon_color = Color("dbeeff")
	sky.ground_horizon_color = Color("97bfd1")
	sky.ground_bottom_color = Color("13243a")
	env.sky.sky_material = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	lens.environment = env
	studio.add_child(lens)
	for light in [[Vector3(-35,-32,0),Color("fff0d9"),1.8],[Vector3(-22,120,0),Color("77cdff"),2.0]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = light[0]
		lamp.light_color = light[1]
		lamp.light_energy = light[2]
		studio.add_child(lamp)

func _present() -> void:
	var id: String = Cars.POOL.keys()[index]
	if preview != null:
		preview.queue_free()
	preview = pool[id].hero_visual.get_script().new()
	var color := Color(Cars.POOL[id][1])
	if id == Cars.R9:
		preview.call("configure_title_display",color)
	else:
		preview.call("configure",id,color)
	studio.add_child(preview)
	load("res://scripts/fleet_finishes.gd").mount(preview,id)
	angle = -.81
	queue_redraw()

func _process(delta: float) -> void:
	angle += delta*.108
	var spec: Dictionary = Cars.DATA[Cars.POOL.keys()[index]]
	var distance := float(spec.body.z)*1.18+.59
	var focus: Vector3 = Vector3.UP*(spec.body.y*.48-.825)
	lens.position = focus+Vector3(sin(angle),.24,-cos(angle))*distance
	lens.look_at(focus)

func _text(at: Vector2,line: String,px: int,color: Color=PAPER) -> void:
	draw_string(ThemeDB.fallback_font,at,line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	if studio == null:
		return
	draw_set_transform(Vector2.ZERO,0,size/Vector2(1920,1080))
	draw_rect(Rect2(0,0,1920,1080),Color("06101bee"))
	draw_rect(Rect2(94,80,1732,920),Color("111f30"))
	draw_rect(Rect2(94,80,1732,5),ICE)
	_text(Vector2(152,162),"MORROW BAY    /    FIND A CAR" if directory else "CASCADIA    /    MOTOR POOL",35)
	_text(Vector2(1378,158),("STREET DIRECTORY      %02d / 07" if directory else "IRONHAVEN     •     TEST FLEET      %02d / 07") % (index+1),19,ICE)
	for i in pool.size():
		var key: String = Cars.POOL.keys()[i]
		var y := 222+i*92
		var selected := index==i
		draw_rect(Rect2(150,y,436,81),Color("254455" if selected else "162738"))
		draw_rect(Rect2(150,y,6,81),ICE if selected else Color(Cars.POOL[key][1]))
		_text(Vector2(178,y+35),Cars.DATA[key].name,25,ICE if selected else PAPER)
		_text(Vector2(178,y+63),str(Cars.POOL[key][0]).to_upper(),15,DIM)
		if pool[key] == world.current_car:
			_text(Vector2(493,y+49),"ACTIVE",15,GOLD)
	var id: String = Cars.POOL.keys()[index]
	var spec: Dictionary = Cars.DATA[id]
	draw_set_transform(Vector2(1178,650)*size/Vector2(1920,1080),0,Vector2(1,.184)*size/Vector2(1920,1080))
	for n in range(10,0,-1):
		draw_circle(Vector2.ZERO,n*41,Color("030b1426"))
	draw_set_transform(Vector2.ZERO,0,size/Vector2(1920,1080))
	draw_texture_rect(studio.get_texture(),Rect2(616,144,1152,592),false)
	_text(Vector2(670,739),Cars.POOL[id][4],25,PAPER)
	var values := ["%d km/h" % roundi(spec.top*3.6),"%.1f m/s²" % spec.accel,"%d kg" % int(spec.mass),"%.2f m" % spec.body.z,"%d%%" % int(pool[id].condition)]
	for i in values.size():
		_text(Vector2(670+i*220,798),["LIMIT","LAUNCH","MASS","LENGTH","CONDITION"][i],16,DIM)
		_text(Vector2(670+i*220,840),values[i],27,ICE)
	draw_line(Vector2(150,898),Vector2(1760,898),Color("3a5567"),2)
	if directory:
		var point: Vector3 = pool[id].global_position
		var at: Vector3 = world._actor().global_position
		var district: String = world.city_details.get_district_at(point)
		_text(Vector2(150,956),"↑ ↓   Choose       ← →   Rotate       ENTER / A   Set waypoint       ESC / B   Back",23)
		_text(Vector2(1230,954),"%s   /   %d m" % [district,roundi(at.distance_to(point))],21,GOLD)
		return
	_text(Vector2(150,956),"↑ ↓   Choose       ← →   Rotate       ENTER / A   Exchange vehicles       ESC / B   Back",23)
	_text(Vector2(1314,954),"G / X   Return to starter car",21,GOLD)
