extends SceneTree
const Mode = preload("res://scripts/daylight_camera.gd")
const Plan = preload("res://scripts/world_plan.gd")
const Controls = preload("res://scripts/game_input.gd")
var rig := Node3D.new()
var actor := CharacterBody3D.new()
var original := Camera3D.new()
var hud := CanvasLayer.new()
var menu := CanvasLayer.new()
var hidden := CanvasLayer.new()
var take := Mode.Take.new()
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failures += 1

func _open(title: String) -> Mode:
	var mode := Mode.new()
	rig.add_child(mode)
	check(mode.begin(actor, original, menu, take, title), "entry")
	check(paused and mode.drone.current and not hud.visible and not menu.visible and not hidden.visible, "clean paused camera")
	return mode

func _strip() -> void:
	# Load only the source GLB, even on machines without an editor import.
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	check(doc.append_from_file("res://assets/models/nightgrid/foundry/switchback.glb", state) == OK, "Foundry GLB")
	var model := doc.generate_scene(state)
	var strip: Mesh = model.get_node("PumpStrip").mesh
	var body := StaticBody3D.new()
	rig.add_child(body)
	body.position = Plan.landmark_center("FOUNDRY COMMONS") + Vector3.BACK * 7
	var shape := CollisionShape3D.new()
	shape.shape = strip.create_trimesh_shape()
	body.add_child(shape)
	model.free()
	actor.position = body.position + Vector3(-14, 1.27, 0)
	original.position = actor.position + Vector3(-4, 2, 2)

func _run() -> void:
	Controls.install()
	for key in Mode.Take.KEYS:
		for action in Controls.ACTIONS:
			if action != "photo_mode":
				for event in InputMap.action_get_events(action):
					check(not event is InputEventKey or event.physical_keycode != key, "shortcut conflict")
	Controls.bind_photo(2)
	check(InputMap.action_get_events("photo_mode")[0].physical_keycode == KEY_U, "shortcut remap")
	root.add_child(rig)
	for child in [actor, original, hud, menu, hidden]:
		rig.add_child(child)
	hidden.hide()
	menu.hide()
	original.make_current()
	_strip()
	await physics_frame
	await physics_frame
	var start := actor.position
	var base := original.global_transform
	var mouse := Input.mouse_mode
	var bad := Mode.new()
	rig.add_child(bad)
	check(not bad.begin(null, original, menu, take, ""), "missing actor")
	bad.free()
	check(not paused and original.current, "missing node remains playable")
	var mode := _open("ON FOOT")
	var panel := InputEventJoypadButton.new()
	panel.button_index = JOY_BUTTON_Y
	panel.pressed = true
	mode._input(panel)
	check(mode.view.compact, "pad hides inspector")
	mode._input(panel)
	panel.button_index = JOY_BUTTON_DPAD_DOWN
	mode._input(panel)
	check(mode.view.selected == 1, "pad navigation")
	for i in mode.view.rows.size():
		mode.view.selected = i
		var title: String = mode.view.rows[i][0]
		if title == "Lens" or title == "Exposure":
			mode._change(1, false)
			mode._change(-1, false)
		if title.begins_with("Add mark"):
			mode._change(1, true)
			check(take.marks.size() == 1, "add named mark")
		if title == "Undo last":
			mode._change(1, true)
			check(take.marks.is_empty(), "undo mark")
	check(mode.drone.fov == original.fov and mode.drone.attributes == original.attributes, "reset lens")
	mode.view.selected = 0
	mode._change(1, true)
	check(mode.state == Mode.State.EDIT and mode.view.visible, "headless shutter refuses")
	check(not Mode.space_ok(Vector2i(1920,1080), 20000000) and Mode.space_ok(Vector2i(1920,1080), 1000000000), "space reserve")
	check(not Mode.space_ok(Vector2i(9000,9000), 10000000000), "large readback")
	var png := "user://daylight-codec-%d.png" % OS.get_process_id()
	var pixels := Image.create(17, 9, false, Image.FORMAT_RGB8)
	pixels.fill(Color.RED)
	check(Mode.write_png(pixels, png).contains("17 × 9"), "PNG dimensions")
	check(Mode.write_png(pixels, png).contains("failed"), "no overwrite")
	var decoded := Image.load_from_file(png)
	check(decoded.get_size() == pixels.get_size() and decoded.get_pixel(2,2) == Color.RED, "PNG codec")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(png))
	mode.view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	mode.view.size = Vector2(1920,1080)
	for i in range(1, 4):
		mode.view.guide = i
		var frame := mode.view.frame()
		check(is_equal_approx(frame.size.aspect(), Mode.View.RATIOS[i]) and frame.get_center().is_equal_approx(mode.view.size * .5), "guide")
	check(not mode._safe(start, start - Vector3.UP * 2), "paused sweep through actual strip")
	mode.collision = false
	check(mode._safe(start, start - Vector3.UP * 2) and not mode._safe(start, start + Vector3.RIGHT * 17), "bounded camera bypass")
	mode.collision = true
	mode.orbit = true
	mode.aim = Vector2(.5, .1)
	mode._fly(.02)
	check(mode.drone.global_transform != base and original.global_transform == base, "orbit isolation")
	mode.distance_m = 4
	mode._optics()
	check(mode.drone.attributes != original.attributes and mode.lens.dof_blur_far_enabled, "private optics")
	mode._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not paused and original.current and hud.visible and not hidden.visible and Input.mouse_mode == mouse, "focus restore")
	await process_frame
	take.foundry()
	var path := "user://daylight-test-%d.json" % OS.get_process_id()
	take.shortcut = 1
	check(take.save_file(path) and take.save_file(path), "save and replace preset")
	var saved := Mode.Take.new()
	check(saved.read_file(path) and saved.marks.size() == 3 and saved.shortcut == 1 and saved.marks[1].name == "Cross", "reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var data := {"version": 1, "marks": take.marks.duplicate(true), "smooth": true, "follow": true, "seconds": 12, "shortcut": 0}
	for invalid in [{"version": 2}, {"marks": [null]}, {"seconds": INF}, {"shortcut": -1}]:
		var corrupt := data.duplicate(true)
		corrupt.merge(invalid, true)
		check(not saved.decode(corrupt), "invalid path")
	data.marks[0].q = [0,0,0,0]
	check(not saved.decode(data) and saved.marks.size() == 3, "bad quaternion")
	original.near = .032
	original.fov = 67
	menu.show()
	paused = true
	var button := Button.new()
	menu.add_child(button)
	button.grab_focus()
	mode = _open("CAR")
	mode.play(false)
	mode._process(6.0)
	check(paused and not mode.view.visible and mode.state == Mode.State.PREVIEW, "paused preview")
	var middle := mode.drone.global_transform
	var cancel := InputEventJoypadButton.new()
	cancel.button_index = JOY_BUTTON_B
	cancel.pressed = true
	mode._input(cancel)
	check(paused and menu.visible and root.gui_get_focus_owner() == button and original.current and original.global_transform == base and is_equal_approx(original.near,.032) and original.fov == 67, "cancel to occupied pause")
	await process_frame
	menu.hide()
	paused = false
	mode = _open("FOUNDRY")
	mode.play(true)
	check(not paused and not mode.view.visible and not hud.visible, "clean live")
	for i in 720:
		# Synthetic eastbound subject, never applied to a campaign save.
		actor.position = start + Vector3.RIGHT * 26.0 * (i + 1) / 720.0
		mode._process(1.0 / 60)
		if i == 359:
			check(mode.drone.global_transform.translated(start - actor.position).is_equal_approx(middle), "identical relative preview and live midpoint")
		if i < 719 and mode.state != Mode.State.LIVE:
			check(false, "strip obstructed at %d" % i)
			break
	mode._process(.001)
	check(mode.state == Mode.State.CLOSED and not paused and hud.visible and original.current, "live completion")
	await process_frame
	actor.position = start
	mode = _open("ON FOOT")
	take.follow = false
	mode.play(true)
	mode._process(2)
	var fixed_pose := mode.drone.global_transform
	actor.position += Vector3.RIGHT
	mode._process(0)
	check(mode.drone.global_transform == fixed_pose, "fixed path remains in world space")
	actor.position = start
	take.follow = true
	mode.free()
	check(not paused and hud.visible and original.current and Input.mouse_mode == mouse, "scene removal")
	mode = _open("ON FOOT")
	mode.play(true)
	var escape := InputEventJoypadButton.new()
	escape.button_index = JOY_BUTTON_START
	escape.pressed = true
	mode._input(escape)
	check(not paused and original.current and mode.state == Mode.State.CLOSED, "live Start abort")
	await process_frame
	mode = _open("ON FOOT")
	actor.free()
	mode._process(.01)
	check(not paused and original.current and hud.visible, "missing subject restore")
	rig.free()
	if failures == 0:
		print("DAYLIGHT PASS  /  720 Foundry collision samples, camera restore, guides, local path, live and preview")
	quit(int(failures > 0))
