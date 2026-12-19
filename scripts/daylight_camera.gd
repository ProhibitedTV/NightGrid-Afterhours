extends CanvasLayer
## Temporary campaign camera. Gameplay still owns its camera and all actors.
const Take = preload("res://scripts/daylight_path.gd")
const View = preload("res://scripts/daylight_view.gd")
const Controls = preload("res://scripts/game_input.gd")
const SPEEDS = [0.5, 1.0, 3.0, 6.0, 12.0]
const Director = preload("res://scripts/cinematic_drive.gd")
signal drive_view_changed
enum State { CLOSED, EDIT, PREVIEW, LIVE, STILL, DRIVE }
var drive_hull: CollisionShape3D
var director: Director
var waiting_drive := false
var state := State.CLOSED
var take: Take
var drone := Camera3D.new()
var view := View.new()
var subject: Node3D
var original: Camera3D
var menu: CanvasLayer
var layers := {}
var focus: Control
var was_paused := false
var mouse_mode: Input.MouseMode
var orbit := false
var locked := false
var collision := true
var speed := 2
var roll := 0.0
var aim := Vector2.ZERO
var lens: CameraAttributesPractical
var exposure := 0.0
var distance_m := 0.0
var origin := Vector3.ZERO
var elapsed := 0.0
var query := PhysicsShapeQueryParameters3D.new()
var chosen := 0
var label_index := 0
var waiting_live := false
var recenter := false
var beacons: Array[Node3D] = []
var shutter_time := 0

func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50
	process_physics_priority = 50
	set_physics_process(false)
	add_child(drone)
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE

func begin(actor: Node3D, camera: Camera3D, campaign_menu: CanvasLayer, path: Take, title: String, hull: CollisionShape3D = null) -> bool:
	if not is_inside_tree() or not is_instance_valid(actor) or not actor.is_inside_tree() or not is_instance_valid(camera) or not is_instance_valid(campaign_menu):
		return false
	if state != State.CLOSED or path == null or camera != get_viewport().get_camera_3d() or camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return false
	if camera.global_position.distance_to(actor.global_position) > Take.LIMIT:
		return false
	subject = actor
	drive_hull = hull
	original = camera
	menu = campaign_menu
	take = path
	view.subject = title
	was_paused = get_tree().paused
	mouse_mode = Input.mouse_mode
	focus = get_viewport().gui_get_focus_owner()
	for id in ["DeliveryBeacon", "DrivingTrialBeacon"]:
		var beacon := get_parent().get_node_or_null(id) as Node3D
		if beacon:
			beacons.append(beacon)
			layers[beacon] = beacon.visible
			beacon.hide()
	for child in get_parent().get_children():
		if child is CanvasLayer and child != self:
			layers[child] = child.visible
			child.hide()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	drone.global_transform = original.global_transform
	drone.set_perspective(original.fov, original.near, original.far)
	drone.keep_aspect = original.keep_aspect
	drone.cull_mask = original.cull_mask
	drone.h_offset = original.h_offset
	drone.v_offset = original.v_offset
	drone.environment = original.environment
	drone.attributes = original.attributes
	drone.compositor = original.compositor
	drone.make_current()
	roll = rad_to_deg(drone.global_rotation.z)
	var sphere := SphereShape3D.new()
	sphere.radius = .18
	query.shape = sphere
	query.margin = .015
	if actor is CollisionObject3D:
		query.exclude = [actor.get_rid()]
	state = State.EDIT
	_refresh()
	return true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		finish()

func _exit_tree() -> void:
	_restore()

func finish() -> void:
	if state == State.CLOSED:
		return
	_restore()
	hide()
	queue_free()

func _restore() -> void:
	if state == State.CLOSED:
		return
	var was_driving := state == State.DRIVE
	var external_pause := was_driving and get_tree().paused
	state = State.CLOSED
	set_physics_process(false)
	if was_driving:
		drive_view_changed.emit()
	if is_instance_valid(original) and original.is_inside_tree():
		original.make_current()
	for item in layers:
		if is_instance_valid(item) and not (external_pause and item == menu and item.visible):
			item.visible = layers[item]
	if is_instance_valid(focus) and focus.is_inside_tree() and focus.is_visible_in_tree():
		focus.grab_focus()
	get_tree().paused = was_paused or external_pause
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if external_pause and is_instance_valid(menu) and menu.visible else mouse_mode

func _refresh(message := "") -> void:
	if message:
		view.status = message
	var count := take.marks.size()
	chosen = clampi(chosen, 0, maxi(0, count - 1))
	view.rows = [
		["Shutter", "PNG"],
		["Rig", "Orbit" if orbit else "Drone"],
		["Framing", "Locked" if locked else "Free"],
		["Speed", "%.1f m/s" % SPEEDS[speed]],
		["Camera collision", "On" if collision else "Off • 16 m cap"],
		["Roll", "%.0f°" % roll],
		["Lens", "%.0f°" % drone.fov],
		["Focus", "%.1f m" % distance_m if distance_m else "DOF off"],
		["Exposure", "%+.2f EV" % exposure],
		["Guide only", View.GUIDES[view.guide]],
		["Thirds", "On" if view.grid else "Off"],
		["Add mark   %d/8" % count, Take.LABELS[label_index]],
		["Go to mark", take.marks[chosen].name if count else "—"],
		["Undo last", take.marks[-1].name if count else "—"],
		["Duration", "%.0f s" % take.seconds],
		["Ease", "Smooth" if take.smooth else "Linear"],
		["Path origin", "Follow" if take.follow else "Fixed"],
		["Preview", "Frozen world"],
		["Live take", "Play • no REC"],
		["Foundry preset", "Replace marks"],
		["Shortcut", OS.get_keycode_string(Take.KEYS[take.shortcut])],
		["Save path + key", "Local"],
		["Reload path", "Local"]]
	if drive_hull != null:
		view.rows.insert(1, ["Cinematic Drive", "Auto cuts"])
	view.queue_redraw()

func _input(event: InputEvent) -> void:
	if state == State.CLOSED:
		return
	if not is_instance_valid(subject) or not is_instance_valid(drone):
		finish()
		return
	# Consume event-driven actions. Live movement, skating and vehicle
	# pedals remain polled by their usual fixed-step owners.
	if state == State.DRIVE:
		for action in ["car_toggle", "radio_toggle", "radio_next", "record_frame_trace"]:
			if event.is_action_pressed(action):
				return
		if event.is_action_pressed("cinematic_hold"):
			director.held = not director.held
		elif event.is_action_pressed("cinematic_skip"):
			director.skip = true
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("game_pause") or event.is_action_pressed("photo_mode"):
		finish()
		return
	if state in [State.LIVE, State.STILL, State.DRIVE]:
		return
	if event.is_action_pressed("game_back"):
		finish()
		return
	if state == State.PREVIEW:
		if event.is_action_pressed("ui_accept"):
			_edit("Preview stopped")
		return
	if event is InputEventJoypadMotion:
		return # The sticks fly and pan. Only the D-pad navigates the inspector.
	if event is InputEventMouseMotion:
		aim += event.relative * .002
		return
	if event.is_action_pressed("journal_open") or (event is InputEventJoypadButton and event.is_action_pressed("car_toggle")):
		view.compact = not view.compact
		view.queue_redraw()
		return
	if waiting_live or waiting_drive:
		return
	if view.compact:
		if event.is_action_pressed("ui_accept"):
			_shutter()
		return
	if event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		view.selected = posmod(view.selected + (1 if event.is_action_pressed("ui_down", true) else -1), view.rows.size())
		view.queue_redraw()
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		_change(1 if event.is_action_pressed("ui_right", true) else -1, false)
	elif event.is_action_pressed("ui_accept"):
		_change(1, true)

func _change(step: int, accept: bool) -> void:
	var action: String = view.rows[view.selected][0]
	var message := ""
	match action:
		"Rig":
			orbit = not orbit
			recenter = orbit
		"Framing": locked = not locked
		"Speed": speed = posmod(speed + step, SPEEDS.size())
		"Camera collision":
			collision = not collision
			if collision and not _safe(drone.global_position, drone.global_position):
				collision = false
				message = "Move out of the obstacle before enabling collision"
		"Roll":
			if not locked:
				roll = wrapf(roll + step, -180, 180)
			else:
				message = "Unlock framing to roll"
		"Lens": drone.fov = clampf(drone.fov + step, 20, 105)
		"Focus", "Exposure":
			if RenderingServer.get_current_rendering_method() == "gl_compatibility" and action == "Focus":
				message = "Depth of field requires Forward+"
			else:
				if action == "Focus":
					distance_m = clampf(distance_m + step * .5, 0, 50)
				else:
					exposure = clampf(exposure + step * .25, -3, 3)
				_optics()
		"Guide only": view.guide = posmod(view.guide + step, View.GUIDES.size())
		"Thirds": view.grid = not view.grid
		"Duration": take.seconds = clampf(take.seconds + step, 2, 30)
		"Ease": take.smooth = not take.smooth
		"Path origin": take.follow = not take.follow
		"Shortcut": take.shortcut = posmod(take.shortcut + step, Take.KEYS.size())
		"Go to mark":
			if not take.marks.is_empty():
				if accept:
					var p := subject.global_position + take.position_at(chosen)
					if _safe(drone.global_position, p):
						drone.global_transform = Transform3D(Basis(take.rotation_at(chosen)), p)
						drone.fov = take.marks[chosen].fov
						roll = rad_to_deg(drone.global_rotation.z)
						orbit = false
					else:
						message = "Mark obstructed"
				else:
					chosen = posmod(chosen + step, take.marks.size())
		_:
			if action.begins_with("Add mark"):
				if not accept:
					label_index = posmod(label_index + step, Take.LABELS.size())
				elif take.marks.any(func(m): return m.name == Take.LABELS[label_index]):
					message = "Choose another name with left or right"
				elif take.mark(Take.LABELS[label_index], drone.global_position - subject.global_position, drone.global_basis, drone.fov):
					chosen = take.marks.size() - 1
					label_index = (label_index + 1) % Take.LABELS.size()
					message = "Mark added • Save path to keep it"
				else:
					message = "Eight marks maximum"
			elif accept:
				match action:
					"Shutter": _shutter()
					"Cinematic Drive":
						waiting_drive = true
						message = "Release to drive   •   [ / LB hold   •   ] / RB skip   •   Esc / Start exit"
					"Undo last": take.marks.pop_back()
					"Preview": play(false)
					"Live take":
						waiting_live = true
						message = "Release A / Enter to start • Esc / Start exits"
					"Foundry preset":
						take.foundry()
						chosen = 0
						message = "Foundry • Push  /  Cross  /  Daylight"
					"Save path + key":
						if take.save_file():
							Controls.bind_photo(take.shortcut)
							message = "Saved  /  " + Take.FILE
						else:
							message = "Could not save path"
					"Reload path":
						message = "Path loaded" if take.read_file() else "No valid saved path"
	_refresh(message)

func _optics() -> void:
	if distance_m == 0 and exposure == 0:
		drone.attributes = original.attributes
		lens = null
		return
	if not lens:
		lens = CameraAttributesPractical.new()
		drone.attributes = lens
	lens.exposure_multiplier = pow(2.0, exposure)
	lens.dof_blur_amount = .12
	lens.dof_blur_near_enabled = distance_m > 0
	lens.dof_blur_far_enabled = distance_m > 0
	lens.dof_blur_near_distance = maxf(.05, distance_m - .35)
	lens.dof_blur_far_distance = distance_m + .35
	lens.dof_blur_near_transition = 1.0
	lens.dof_blur_far_transition = 2.0

func _safe(start: Vector3, end: Vector3) -> bool:
	if not end.is_finite() or end.distance_to(subject.global_position) > Take.LIMIT:
		return false
	if not collision:
		return true
	var space := subject.get_world_3d().direct_space_state
	query.motion = Vector3.ZERO
	query.transform = Transform3D(Basis.IDENTITY, end)
	if not space.intersect_shape(query, 1).is_empty():
		return false
	if start.is_equal_approx(end):
		return true
	query.transform = Transform3D(Basis.IDENTITY, start)
	query.motion = end - start
	var fractions := space.cast_motion(query)
	return fractions.size() == 2 and fractions[0] >= 1.0

func _fly(delta: float) -> void:
	var look := aim + Controls.look_vector() * delta * 1.8
	aim = Vector2.ZERO
	if locked:
		return
	var stick := Controls.walk_vector()
	var lift := Input.get_axis("photo_down", "photo_up")
	if look == Vector2.ZERO and stick == Vector2.ZERO and lift == 0 and is_equal_approx(rad_to_deg(drone.global_rotation.z), roll) and not recenter:
		return
	recenter = false
	var stride: float = SPEEDS[speed] * delta * (.16 if Input.is_action_pressed("sprint") else 1.0)
	var pos := drone.global_position
	var pivot := subject.global_position + Vector3.UP * .35
	var angles := drone.global_rotation
	if orbit and (pivot - pos).normalized().cross(Vector3.UP).length_squared() < .00001:
		pos.z += .05
	if orbit:
		if pos.distance_to(pivot) < .25:
			pos = pivot + drone.global_basis.z * .45
		angles = Basis.looking_at((pivot - pos).normalized()).get_euler()
	var basis := Basis.from_euler(Vector3(clampf(angles.x - look.y, -1.52, 1.52), angles.y - look.x, deg_to_rad(roll)))
	if orbit:
		pos = pivot + basis.z * maxf(.45, pos.distance_to(pivot) + stick.y * stride)
		pos += (basis.x * stick.x + Vector3.UP * lift) * stride
	else:
		pos += (basis * Vector3(stick.x, 0, stick.y) + Vector3.UP * lift) * stride
	if _safe(drone.global_position, pos):
		drone.global_position = pos
	if orbit:
		basis = Basis.looking_at((pivot - drone.global_position).normalized()) * Basis(Vector3.BACK, deg_to_rad(roll))
	drone.global_basis = basis

func play(live: bool) -> void:
	if take.marks.size() < 2:
		_refresh("Add 2–8 marks or load the Foundry preset")
		return
	origin = subject.global_position
	if not _safe(drone.global_position, origin + take.position_at(0)):
		_refresh("Move closer • first mark obstructed")
		return
	elapsed = 0
	aim = Vector2.ZERO
	state = State.LIVE if live else State.PREVIEW
	view.hide()
	take.sample(0, origin, drone)
	if live:
		get_tree().paused = false

func _edit(message: String) -> void:
	state = State.EDIT
	roll = rad_to_deg(drone.global_rotation.z)
	orbit = false
	view.show()
	_refresh(message)

func _start_drive() -> void:
	if not is_instance_valid(drive_hull) or not drive_hull.shape is BoxShape3D or not subject is CharacterBody3D or not subject.get("occupied"):
		finish()
		return
	director = Director.new()
	director.begin(subject, drive_hull)
	state = State.DRIVE
	drone.attributes = original.attributes
	drone.near = .08
	view.hide()
	get_tree().paused = false
	set_physics_process(true)
	drive_view_changed.emit()
	if not director.frame(subject, drone, 0, 1):
		finish()

func _physics_process(delta: float) -> void:
	if state == State.DRIVE and is_instance_valid(subject):
		director.sample(subject.global_transform, delta)

func _process(delta: float) -> void:
	if state == State.CLOSED:
		return
	if (not is_instance_valid(view) or not is_instance_valid(subject) or not subject.is_inside_tree()
			or not is_instance_valid(original) or not original.is_inside_tree()
			or not is_instance_valid(menu) or menu.visible
			or not is_instance_valid(drone) or not drone.current):
		finish()
		return
	match state:
		State.EDIT:
			if waiting_drive:
				if not Input.is_action_pressed("ui_accept"):
					waiting_drive = false
					_start_drive()
			elif waiting_live:
				if not Input.is_action_pressed("ui_accept"):
					waiting_live = false
					play(true)
			else:
				_fly(delta)
		State.DRIVE:
			if get_tree().paused or not subject.get("occupied") or not director.frame(subject, drone, delta, Engine.get_physics_interpolation_fraction()):
				finish()
				return
			for beacon in beacons:
				if is_instance_valid(beacon) and beacon.visible:
					beacon.hide()
		State.PREVIEW, State.LIVE:
			var start := drone.global_position
			elapsed = minf(elapsed + delta, take.seconds)
			take.sample(elapsed, subject.global_position if take.follow else origin, drone)
			for beacon in beacons:
				if is_instance_valid(beacon) and beacon.visible:
					beacon.hide()
			if not _safe(start, drone.global_position):
				finish()
			elif elapsed >= take.seconds:
				if state == State.LIVE:
					finish()
				else:
					_edit("Preview complete")
		State.STILL:
			if Time.get_ticks_msec() - shutter_time > 4000:
				finish()

static func space_ok(size: Vector2i, available: int) -> bool:
	var pixels := size.x * size.y
	return size.x > 0 and size.y > 0 and pixels <= 33554432 and available >= 536870912 + pixels * 8

func _shutter() -> void:
	view.compact = false
	var dir := DirAccess.open("user://")
	if DisplayServer.get_name() == "headless" or not dir or not space_ok(get_viewport().get_texture().get_size(), dir.get_space_left()):
		_refresh("PNG unavailable • check renderer, resolution and free space")
		return
	state = State.STILL
	shutter_time = Time.get_ticks_msec()
	view.hide()
	await get_tree().process_frame
	if state != State.STILL:
		return
	await RenderingServer.frame_post_draw
	if state != State.STILL:
		return
	var image := get_viewport().get_texture().get_image()
	if not image or image.is_empty() or not space_ok(image.get_size(), dir.get_space_left()):
		_edit("PNG readback unavailable")
		return
	_edit(write_png(image, "user://Daylight-%d-%d.png" % [Time.get_unix_time_from_system(), shutter_time]))

static func write_png(image: Image, path: String) -> String:
	if FileAccess.file_exists(path) or image.save_png(path) != OK:
		return "PNG write failed"
	return "Saved %d × %d  /  %s" % [image.get_width(), image.get_height(), path]
