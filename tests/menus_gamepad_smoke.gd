extends SceneTree
## Headless UI/input contract test. Verifies action registration, menu state,
## controller-safe action context, settings and focusable shop actions.
func _initialize() -> void:
	create_timer(30.0, true, false, true).timeout.connect(func() -> void: _fail("Timed out before completing menu checks"))
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("MENU_GAMEPAD_SMOKE: " + message)
	paused = false
	quit(1)

func _has_pad_button(action: String, index: JoyButton) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and event.button_index == index:
			return true
	return false

func _has_pad_axis(action: String, index: JoyAxis, value: float) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion and event.axis == index and is_equal_approx(event.axis_value, value):
			return true
	return false

# Inspect authored transforms before flushing; the dummy renderer cannot
# reliably return MultiMesh transforms. This checks every actual facade bay.
func _verify_curtain_wall() -> bool:
	var kit = preload("res://scripts/synaxis_office_finish.gd").new()
	var floor_height: float = kit.Workfloor.FLOOR_HEIGHT
	var crown: int = kit.Executive.FLOOR
	kit.call("_facade")
	var groups: Dictionary = kit.get("_groups")
	var bays: Array[int] = []
	var spandrels: Array[int] = []
	bays.resize(crown+1)
	bays.fill(0)
	spandrels.resize(crown+1)
	spandrels.fill(0)
	var ok := true
	for key in groups:
		for pose: Transform3D in groups[key]:
			var size := pose.basis.get_scale()
			if str(key).begins_with("tower_glass"):
				var level := roundi((pose.origin.y-kit.CURTAIN_BAY_CENTER)/floor_height)
				if level<1 or level>crown:
					ok=false
					continue
				bays[level]+=1
				var base := level*floor_height
				ok=ok and is_equal_approx(pose.origin.y,base+kit.CURTAIN_BAY_CENTER)
				ok=ok and pose.origin.y-size.y*.5>base and pose.origin.y+size.y*.5<base+3.35
				ok=ok and not (level==crown and is_equal_approx(pose.origin.x,8.65))
			elif key=="tower_steel_box":
				var level := roundi((pose.origin.y+.15)/floor_height)
				if level<1 or level>crown:
					ok=false
					continue
				spandrels[level]+=1
				ok=ok and is_equal_approx(pose.origin.y,level*floor_height-.15)
				ok=ok and is_equal_approx(size.y,kit.CURTAIN_SPANDREL_HEIGHT)
			elif key=="tower_trim_box" and is_equal_approx(pose.origin.x,8.69):
				ok=ok and pose.origin.y+size.y*.5<=kit.Executive.BASE
	for level in range(1,crown+1):
		ok=ok and bays[level]==(22 if level==crown else 30)
		ok=ok and spandrels[level]==(3 if level==crown else 4)
	kit.free()
	return ok

func _verify() -> void:
	if not _verify_curtain_wall():
		_fail("Synaxis curtain wall must align with each structural floor and preserve real terrace glazing")
		return
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		_fail("Cannot load game scene")
		return
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	await process_frame
	var menu := world.get_node_or_null("GameMenus")
	var player: CharacterBody3D = world.get("player")
	if menu == null or player == null:
		_fail("Menu and player must be created with the game world")
		return
	var input_spec = load("res://scripts/game_input.gd")
	for action in input_spec.ACTIONS:
		if not InputMap.has_action(action):
			_fail("Missing shared action: " + action)
			return
	for required in [
		["move_forward", JOY_BUTTON_INVALID],
		["interact", JOY_BUTTON_X],
		["car_toggle", JOY_BUTTON_Y],
		["interior_toggle", JOY_BUTTON_LEFT_SHOULDER],
		["transit_toggle", JOY_BUTTON_RIGHT_SHOULDER],
		["jump", JOY_BUTTON_A],
		["service_one", JOY_BUTTON_A],
		["service_two", JOY_BUTTON_X],
		["game_back", JOY_BUTTON_B],
		["map_open", JOY_BUTTON_BACK],
		["game_pause", JOY_BUTTON_START]
	]:
		if required[1] != JOY_BUTTON_INVALID and not _has_pad_button(str(required[0]), required[1]):
			_fail("Missing expected gamepad action " + str(required[0]))
			return
	if not _has_pad_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0):
		_fail("Movement must use the left stick")
		return
	if not _has_pad_axis("look_right", JOY_AXIS_RIGHT_X, 1.0):
		_fail("Camera look must use the right stick")
		return
	if not _has_pad_axis("drive_accelerate", JOY_AXIS_TRIGGER_RIGHT, 1.0):
		_fail("Vehicle acceleration must use RT")
		return
	if not _has_pad_axis("drive_reverse", JOY_AXIS_TRIGGER_LEFT, 1.0):
		_fail("Vehicle reverse must use LT")
		return
	Input.action_press("move_forward", 1.0)
	var walk: Vector2 = input_spec.walk_vector()
	Input.action_release("move_forward")
	if walk.y > -0.95:
		_fail("Shared input axes do not translate to actual walking motion")
		return
	player.set("input_blocked", true)
	Input.action_press("move_forward", 1.0)
	player.call("_physics_process", 0.05)
	Input.action_release("move_forward")
	if player.velocity.length() > 0.01:
		_fail("Player continues moving while reading a business dialogue")
		return
	player.set("input_blocked", false)
	var saved_settings: Dictionary = menu.call("get_settings")
	var quality = preload("res://scripts/render_quality.gd")
	var legacy := {"ssr_enabled":false,"ao_enabled":false,"glow_enabled":true,"fog_enabled":false}
	quality.normalize(legacy,true)
	if legacy["render_quality"] != "high" or legacy["ssr_enabled"] or legacy["fog_enabled"] or legacy["ssil_enabled"]:
		_fail("Existing graphics switches must survive High profile migration")
		return
	menu.call("update_setting","render_quality","performance")
	var environment: Environment = world.get("world_environment").environment
	if environment.ssr_enabled or environment.ssao_enabled or not is_equal_approx(root.scaling_3d_scale,.90):
		_fail("Performance applies its scale and disabled expensive passes")
		return
	menu.call("update_setting","ssr_enabled",true)
	menu.call("update_setting","render_quality","cinematic")
	if not environment.ssil_enabled or environment.ssr_max_steps != 64 or not is_equal_approx(root.scaling_3d_scale,1.0):
		_fail("Cinematic explicitly opts into SSIL and preserves full render resolution")
		return
	menu.call("update_setting","render_quality","ultra")
	if environment.ssil_enabled or environment.ssr_max_steps != 48:
		_fail("Ultra reflection quality is independent of Cinematic lighting")
		return
	menu.call("update_setting","render_quality","performance")
	var graphics_disk := ConfigFile.new()
	if not environment.ssr_enabled or graphics_disk.load("user://settings.cfg") != OK or graphics_disk.get_value("player","render_overrides",{}).get("performance",{}).get("ssr_enabled") != true:
		_fail("Switching profiles must keep and persist the individual feature override")
		return
	var previous_hour: float = world.get("day_night").get("hour")
	world.get("day_night").call("set_hour",10.0)
	if not environment.ssr_enabled or environment.ssao_enabled:
		_fail("Day/night updates must preserve active rendering choices")
		return
	world.get("day_night").call("set_hour",previous_hour)
	menu.call("update_setting","render_overrides",saved_settings["render_overrides"])
	menu.call("update_setting","render_quality",saved_settings["render_quality"])
	menu.call("set_has_save", false)
	menu.call("update_setting", "title_motion", false)
	menu.call("open_title")
	var title_art: Control = menu.get_node_or_null("MenuRoot/TitleBackdrop")
	if title_art == null or title_art.mouse_filter != Control.MOUSE_FILTER_IGNORE or title_art.is_processing():
		_fail("Reduced-motion title backdrop must be static and ignore input")
		return
	menu.call("update_setting", "title_motion", true)
	menu.call("open_title")
	title_art = menu.get_node_or_null("MenuRoot/TitleBackdrop")
	if title_art == null or not title_art.is_processing():
		_fail("Title motion preference must activate the backdrop")
		return
	menu.call("hide_for_game")
	if title_art.is_processing():
		_fail("Hidden title backdrop must stop processing")
		return
	menu.call("update_setting", "title_motion", saved_settings.get("title_motion", true))
	menu.call("open_title")
	# Exercise the real title camera in headless mode without enabling volumetrics.
	var preview: Node = load("res://scripts/title_alley_view.gd").new()
	menu.add_child(preview)
	var old_camera := root.get_camera_3d()
	var title_original_position := player.global_position
	var clock: Node = world.get("day_night")
	var old_hour: float = clock.get("hour")
	var old_day: int = clock.get("day_index")
	var old_fog: bool = environment.volumetric_fog_enabled
	if not preview.call("begin", world, true, true):
		_fail("Live title could not focus the actual Brickwater alley")
		return
	var hero: Node3D = world.get_node_or_null("TitleCinderR9") as Node3D
	if hero == null or hero is CollisionObject3D or hero.get_node_or_null("Coachwork/FrontClip") == null or hero.get_node_or_null("Coachwork/LiveInstrumentCluster") != null or (world.get("cars") as Array).size() != 12:
		_fail("Title must stage the real R9 rig without adding a gameplay car or instruments")
		return
	# Check that the title optics are real per-rig material overrides, not
	# globally changed car paint or glass.
	var hero_finishes: Dictionary = hero.get("_title_finishes")
	if not hero_finishes.has("Paint") or not hero_finishes.has("Glazing"):
		_fail("Title car requires separate paint and glazing finishes")
		return
	var bound_title_finishes := {}
	for part in hero.get_node("Coachwork").get_children():
		if not part is MeshInstance3D:
			continue
		var mesh_part := part as MeshInstance3D
		for surface_index in range(mesh_part.mesh.get_surface_count()):
			var label := mesh_part.mesh.surface_get_material(surface_index).resource_name
			if label not in ["Paint", "Glazing"]:
				continue
			if mesh_part.get_surface_override_material(surface_index) != hero_finishes[label]:
				_fail("Visible title surface must bind its local optical material")
				return
			bound_title_finishes[label] = true
	if bound_title_finishes.size() != 2:
		_fail("Title coachwork must bind both optical materials")
		return
	var ordinary := load("res://scripts/road_car_visual.gd").new() as Node3D
	ordinary.call("configure", Color("9c2338"))
	world.add_child(ordinary)
	var verified_finishes := {}
	for part in ordinary.get_node("Coachwork").get_children():
		if not part is MeshInstance3D:
			continue
		var mesh_part := part as MeshInstance3D
		for surface_index in range(mesh_part.mesh.get_surface_count()):
			var label := mesh_part.mesh.surface_get_material(surface_index).resource_name
			if label not in ["Paint", "Glazing"]:
				continue
			var material := mesh_part.get_surface_override_material(surface_index) as ShaderMaterial
			var title_material := hero_finishes[label] as ShaderMaterial
			if material == null or title_material == null or title_material == material:
				_fail("Title and ordinary R9 must use distinct valid optical materials")
				return
			var title_softness: Variant = title_material.get_shader_parameter("title_reflection_softness")
			var ordinary_softness: Variant = material.get_shader_parameter("title_reflection_softness")
			if not title_softness is float or not ordinary_softness is float or not is_equal_approx(title_softness, 1.0) or not is_zero_approx(ordinary_softness):
				_fail("Title optical treatment must not change ordinary R9 material settings")
				return
			verified_finishes[label] = true
	world.remove_child(ordinary)
	ordinary.queue_free()
	if verified_finishes.size() != 2:
		_fail("Ordinary R9 paint and glazing must both be checked")
		return
	if hero.get_node_or_null("TitleRoadContactOcclusion") == null:
		_fail("Title R9 requires a grounded underbody shadow")
		return
	var alley: Node3D = world.get("city_details").find_child("BrickwaterServiceAlley", true, false) as Node3D
	var steam: CPUParticles3D = alley.get_node_or_null("StreetAtmosphere/DrainSteam") as CPUParticles3D
	if steam == null or steam.process_mode != Node.PROCESS_MODE_ALWAYS or not is_equal_approx(steam.speed_scale, 0.75):
		_fail("Live title must reuse the authored drain steam")
		return
	var shared_mist := alley.get_node_or_null("StreetAtmosphere/LocalDriftingMist") as Node3D
	if shared_mist == null or shared_mist.process_mode != Node.PROCESS_MODE_ALWAYS or not bool(shared_mist.get("animate")):
		_fail("Title must lease the shared mist motion owner")
		return
	# Independent smooth sign faults drive actual practicals and puddle reflection.
	var faults: RefCounted = preview.get("_neon")
	var pavement: MeshInstance3D = alley.get_node("PhotographicAlleyPavement")
	var repair_spill: OmniLight3D = alley.get_node("StreetAtmosphere/RepairSignSpill")
	var laundry_spill: OmniLight3D = alley.get_node("StreetAtmosphere/LaundrySignSpill")
	var neon_surfaces: Array = faults.get("_surfaces").duplicate()
	if neon_surfaces.is_empty():
		_fail("Title neon must bind the actual emissive tubes")
		return
	faults.call("apply", 9.825, 1.0, true)
	var sign_power: Vector2 = pavement.get_instance_shader_parameter("title_neon_power")
	if not is_equal_approx(sign_power.x, 0.44) or not is_equal_approx(sign_power.y, 1.0) or not is_equal_approx(repair_spill.light_energy, 1.55 * sign_power.x) or not is_equal_approx(laundry_spill.light_energy, 1.55):
		_fail("Neon fault must dim only the affected sign and its reflection")
		return
	for surface in neon_surfaces:
		var original: StandardMaterial3D = surface["base"]
		var local: StandardMaterial3D = surface["local"]
		if original == local or not is_equal_approx(local.emission_energy_multiplier, original.emission_energy_multiplier * sign_power[int(surface["index"])]):
			_fail("Neon tube intensity must use a private material and match the reflection")
			return
	# Identical visual state should produce no renderer-facing writes.
	for sample in range(8):
		if int(faults.call("apply", 9.825, 1.0, true)) != 0:
			_fail("Stable neon state performed redundant renderer writes")
			return
	# The normal day/night setter may restore full spill independently.
	repair_spill.light_energy = 1.55
	if int(faults.call("apply", 9.825, 1.0, true)) != 1 or not is_equal_approx(repair_spill.light_energy, 1.55 * sign_power.x):
		_fail("Neon deduplication must repair an externally restored light")
		return
	if int(faults.call("apply", 9.825, 1.0, false)) <= 0:
		_fail("Reduced motion must restore changed neon state")
		return
	if int(faults.call("apply", 9.825, 1.0, false)) != 0:
		_fail("Restored neon state must be stable without redundant writes")
		return
	if pavement.get_instance_shader_parameter("title_neon_power") != Vector2.ONE:
		_fail("Reduced motion must disable sign faults")
		return
	var lamp: SpotLight3D = hero.get_node("Coachwork/KeyLeftBeam")
	if not lamp.visible:
		_fail("Title R9 night headlights must use actual optics")
		return
	preview.call("_set_visual_hour", 12.0)
	if lamp.visible:
		_fail("Title R9 night lights must turn off in daylight")
		return
	preview.call("_set_visual_hour", 22.1)
	if root.get_camera_3d() == old_camera or not is_equal_approx(float(clock.get("hour")), 22.1):
		_fail("Live title did not install its camera and night view")
		return
	for tick in range(4):
		preview.call("_process", 0.1)
	if is_equal_approx(float(clock.get("hour")), 22.1) or not paused or player.global_position != title_original_position:
		_fail("Title clock must advance visually without running gameplay or moving the player")
		return
	# Refreshing the active title with reduced motion must not reconstruct
	# the actual alley camera or hero car, or leave environmental motion live.
	var title_camera := root.get_camera_3d()
	var frozen_pose := title_camera.global_transform
	var frozen_hour: float = clock.get("hour")
	var frozen_elapsed: float = preview.get("_elapsed")
	faults.call("apply", 9.825, 1.0, true)
	if not preview.call("begin", world, false, true) or preview.is_processing() or steam.speed_scale != 0.0 or pavement.get_instance_shader_parameter("title_neon_power") != Vector2.ONE:
		_fail("Refreshing active title must immediately honor reduced motion")
		return
	if bool(shared_mist.get("animate")) or shared_mist.is_processing():
		_fail("Reduced motion must stop the shared mist lease too")
		return
	preview.call("_process", 1.0)
	if title_camera != root.get_camera_3d() or title_camera.global_transform != frozen_pose or float(clock.get("hour")) != frozen_hour or float(preview.get("_elapsed")) != frozen_elapsed or world.get_node("TitleCinderR9") != hero:
		_fail("Reduced-motion refresh must freeze the same camera, time and hero")
		return
	if not preview.call("begin", world, true, true) or not preview.is_processing() or not is_equal_approx(steam.speed_scale, 0.75):
		_fail("Live title must resume existing environmental motion")
		return
	if not bool(shared_mist.get("animate")):
		_fail("Resuming title motion must also resume the shared mist preference")
		return
	var previous_mist_process: int = preview.get("_saved_mist_process")
	var previous_mist_active: bool = preview.get("_saved_mist_active")
	var previous_mist_motion: bool = preview.get("_saved_mist_animate")
	preview.call("_process", 0.1)
	if float(preview.get("_elapsed")) <= frozen_elapsed or root.get_camera_3d() != title_camera:
		_fail("Resuming title motion must continue the existing preview")
		return
	preview.call("finish")
	# Streaming may release the alley during focus restoration. If retained,
	# the owner must have exactly its pre-title state, not the menu lease.
	if is_instance_valid(shared_mist) and (shared_mist.process_mode != previous_mist_process or bool(shared_mist.get("active")) != previous_mist_active or bool(shared_mist.get("animate")) != previous_mist_motion):
		_fail("Title leaked shared mist state into gameplay")
		return
	for surface in neon_surfaces:
		if is_instance_valid(surface["mesh"]) and surface["mesh"].get_surface_override_material(surface["surface"]) != surface["base"]:
			_fail("Title neon material overrides leaked into gameplay")
			return
	if world.has_node("TitleCinderR9") or world.has_node("TitleAlleyCamera") or world.has_node("TitleAlleyMist"):
		_fail("Title vehicle leaked into gameplay")
		return
	preview.queue_free()
	if root.get_camera_3d() != old_camera or not is_equal_approx(float(clock.get("hour")), old_hour) or int(clock.get("day_index")) != old_day or environment.volumetric_fog_enabled != old_fog or player.global_position != title_original_position:
		_fail("Title preview must restore gameplay camera, clock, fog and player")
		return
	if not paused or not menu.call("is_open") or str(menu.get("screen")) != "title":
		_fail("Title screen must pause the world and remain interactive")
		return
	if not (menu.call("get_buttons") as Dictionary).has("continue"):
		_fail("Continue/Start/New Game navigation missing from title")
		return
	if not (menu.call("get_buttons") as Dictionary)["continue"].disabled:
		_fail("Continue should be unavailable when no save slot exists")
		return
	if (menu.call("get_buttons") as Dictionary)["new"].text != "NEW GAME":
		_fail("Title must say NEW GAME, not New World or seed")
		return
	var title_buttons: Dictionary = menu.call("get_buttons")
	if title_buttons.keys() != ["continue", "new", "settings", "controls", "quit"] or title_buttons["continue"].focus_mode != Control.FOCUS_NONE or menu.get("_first_focus") != title_buttons["new"]:
		_fail("Fresh boot must have five clear rows and focus New Game when Continue is unavailable")
		return
	var title_gradient := menu.get_node_or_null("MenuRoot/TitleReadabilityGradient") as TextureRect
	var title_panel := menu.find_child("MenuPanel", true, false) as PanelContainer
	var title_wordmark := menu.find_child("TitleWordmark", true, false) as Label
	if title_gradient == null or title_gradient.mouse_filter != Control.MOUSE_FILTER_IGNORE or title_wordmark == null or title_wordmark.text != "AFTERHOURS" or title_panel == null or (title_panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a > 0.01:
		_fail("Cinematic title requires an input-transparent gradient, actual wordmark and unboxed panel")
		return
	var focus_style := title_buttons["new"].get_theme_stylebox("focus") as StyleBoxFlat
	if focus_style.border_width_left != 3 or focus_style.border_width_right != 0:
		_fail("Title focus must use the minimal neon rail")
		return
	# Each button owns its focus rail but all title rows share immutable
	# styles; recreating the menu must retain the same gradient resource.
	var gradient_resource := title_gradient.texture
	for key in title_buttons:
		var row: Button = title_buttons[key]
		if row.get_theme_stylebox("focus") != focus_style or row.get_theme_stylebox("normal") != title_buttons["new"].get_theme_stylebox("normal"):
			_fail("Title rows must share immutable style resources")
			return
	# Reduced motion uses the exact same focus ownership with no tween.
	menu.get("settings")["title_motion"] = false
	menu.call("open_title")
	title_buttons = menu.call("get_buttons")
	var refreshed_gradient := menu.get_node("MenuRoot/TitleReadabilityGradient") as TextureRect
	if refreshed_gradient.texture != gradient_resource or title_buttons["new"].get_theme_stylebox("focus") != focus_style:
		_fail("Title refresh recreated immutable rendering resources")
		return
	if menu.find_child("TitleSignalInterference", true, false) != null:
		_fail("Reduced motion must omit the entire interference effect")
		return
	var title_rule := menu.find_child("TitleRevealRule", true, false) as ColorRect
	var new_rail := title_buttons["new"].get_node("TitleFocusRail") as ColorRect
	menu.call("_title_focus_entered", title_buttons["new"])
	if title_rule == null or title_rule.scale.x != 1.0 or not new_rail.visible or new_rail.scale.y != 1.0 or new_rail.has_meta("focus_tween"):
		_fail("Reduced-motion title reveal and focus rail must remain static")
		return
	menu.call("_title_focus_exited", title_buttons["new"])
	if new_rail.visible or new_rail.has_meta("focus_tween"):
		_fail("Title focus exit must immediately clear the accent")
		return
	menu.get("settings")["title_motion"] = true
	menu.call("open_title")
	title_buttons = menu.call("get_buttons")
	var signal_overlay := menu.find_child("TitleSignalInterference", true, false) as Control
	if signal_overlay == null or signal_overlay.mouse_filter != Control.MOUSE_FILTER_IGNORE or not signal_overlay.clip_contents:
		_fail("Interference must be a localized input-transparent overlay")
		return
	var signal_timer := signal_overlay.get_node("SignalTimer") as Timer
	if not signal_timer.one_shot or signal_timer.is_stopped():
		_fail("Title interference must use a sleeping one-shot timer")
		return
	menu.call("_pulse_title_interference", signal_overlay)
	if signal_timer.wait_time != 37.0 or not signal_overlay.has_meta("signal_tween"):
		_fail("Interference must schedule a bounded pulse and quiet interval")
		return
	menu.call("_clear_title_interference")
	if not signal_timer.is_stopped() or (signal_overlay.get_node("SignalStrip0") as ColorRect).modulate.a != 0.0:
		_fail("Leaving title must stop interference and hide its strips")
		return
	menu.call("_title_focus_entered", title_buttons["new"])
	menu.call("_title_focus_exited", title_buttons["new"])
	var settings_rail := title_buttons["settings"].get_node("TitleFocusRail") as ColorRect
	menu.call("_title_focus_entered", title_buttons["settings"])
	if not settings_rail.visible or not settings_rail.has_meta("focus_tween") or settings_rail.scale.y >= 1.0:
		_fail("Animated title focus must start one bounded accent tween")
		return
	menu.call("_title_focus_exited", title_buttons["settings"])
	if settings_rail.visible or settings_rail.has_meta("focus_tween"):
		_fail("Changing focus must cancel the old rail tween")
		return
	# Hide keeps the Control tree alive. Every title-owned animation must
	# be stopped before resuming gameplay, not just when nodes are freed.
	menu.call("_pulse_title_interference", signal_overlay)
	menu.call("_title_focus_entered", title_buttons["new"])
	var exit_rail := title_buttons["new"].get_node("TitleFocusRail") as ColorRect
	var entry_tweens: Array = menu.get("_title_entry_tweens").duplicate()
	if entry_tweens.size() != 2 or not exit_rail.has_meta("focus_tween"):
		_fail("Expected active title entry and focus animations")
		return
	menu.call("hide_for_game")
	if not signal_timer.is_stopped() or signal_overlay.has_meta("signal_tween") or exit_rail.visible or exit_rail.has_meta("focus_tween") or not menu.get("_title_entry_tweens").is_empty():
		_fail("Hidden title retained animation work")
		return
	for tween in entry_tweens:
		if tween.is_valid():
			_fail("Title entry tween survived gameplay transition")
			return
	menu.get("settings")["title_motion"] = saved_settings.get("title_motion", true)
	menu.call("set_has_save", true)
	menu.call("open_title")
	title_buttons = menu.call("get_buttons")
	if title_buttons["continue"].disabled or title_buttons.has("play") or menu.get("_first_focus") != title_buttons["continue"]:
		_fail("Existing save must make Continue the primary boot action")
		return
	menu.call("set_has_save", false)
	menu.call("open_pause")
	menu.call("_choice", "title")
	title_buttons = menu.call("get_buttons")
	if not title_buttons.has("play") or title_buttons["play"].text != "RESUME SESSION":
		_fail("Returning from pause must preserve the unsaved session")
		return
	menu.call("hide_for_game")
	menu.call("open_title")
	menu.call("_choice", "new")
	if menu.has_node("MenuRoot/TitleBackdrop"):
		_fail("Title backdrop leaked into the confirmation screen")
		return
	if str(menu.get("screen")) != "confirm_new":
		_fail("New Game must be a confirmed destructive transition")
		return
	var fresh_confirmation: Dictionary = menu.call("get_buttons")
	if menu.get("_first_focus") != fresh_confirmation["cancel"] or fresh_confirmation["cancel"].text != "BACK TO TITLE" or fresh_confirmation["confirm_new"].text != "BEGIN CHAPTER ONE":
		_fail("Fresh title confirmation must introduce Chapter One and retain safe Back focus")
		return
	menu.call("_choice", "cancel_new")
	menu.call("open_pause")
	menu.call("confirm_new_game")
	var session_confirmation: Dictionary = menu.call("get_buttons")
	if menu.get("_first_focus") != session_confirmation["cancel"] or session_confirmation["cancel"].text != "KEEP CURRENT SESSION" or session_confirmation["confirm_new"].text != "DISCARD SESSION / NEW GAME":
		_fail("Active session must retain explicit destructive confirmation and safe focus")
		return
	menu.call("_choice", "cancel_new")
	menu.call("hide_for_game")
	menu.call("open_title")
	if str(menu.get("screen")) != "title":
		_fail("Cancel did not return to original title screen")
		return
	menu.call("open_settings")
	if str(menu.get("screen")) != "settings":
		_fail("Graphics/audio/accessibility settings missing")
		return
	var scroll := menu.find_child("MenuScroll", true, false) as ScrollContainer
	if scroll == null or not scroll.follow_focus:
		_fail("Long settings must scroll with controller focus")
		return
	var values := menu.find_child("Value_master_volume", true, false) as Label
	if values == null or not values.text.ends_with("%"):
		_fail("Audio setting has no readable numerical percentage")
		return
	var focus: Array = menu.get("_focus_order")
	if focus.size() < 15 or focus[0].focus_neighbor_bottom.is_empty():
		_fail("Settings do not expose explicit vertical controller order")
		return
	menu.call("update_setting", "ssr_enabled", false)
	menu.call("update_setting", "glow_enabled", false)
	menu.call("update_setting", "ao_enabled", false)
	menu.call("update_setting", "fog_enabled", false)
	menu.call("update_setting", "mouse_sensitivity", 0.0060)
	menu.call("update_setting", "stick_sensitivity", 3.4)
	menu.call("update_setting", "show_fps", true)
	if world.get("world_environment").environment.ssr_enabled or world.get("world_environment").environment.glow_enabled:
		_fail("Performance controls did not update the actual render environment")
		return
	if world.get("world_environment").environment.ssao_enabled or world.get("world_environment").environment.fog_enabled:
		_fail("Contact shadow and distance haze toggles did not update the renderer")
		return
	if not bool(world.get("performance_overlay")) or absf(float(world.get("stick_sensitivity")) - 3.4) > 0.05:
		_fail("Gameplay did not receive changed accessibility settings")
		return
	var config := ConfigFile.new()
	if config.load("user://settings.cfg") != OK or not is_equal_approx(float(config.get_value("player", "mouse_sensitivity", 0.0)), 0.0060):
		_fail("Mouse/controller settings were not saved persistently")
		return
	for key in saved_settings:
		menu.call("update_setting", key, saved_settings[key])
	menu.call("open_controls")
	if str(menu.get("screen")) != "controls" or (menu.call("get_buttons") as Dictionary).is_empty():
		_fail("Discoverable keyboard/controller controls menu missing")
		return
	menu.call("_choice", "back")
	if str(menu.get("screen")) != "title":
		_fail("Back navigation is not consistent")
		return
	menu.call("open_pause")
	var journal_context: Dictionary = world.call("_journal_context")
	if journal_context.get("district", "") == "" or journal_context.get("layout_id") != "morrow-bay" or journal_context.has("seed"):
		_fail("Objective journal must use the canonical city without a seed")
		return
	menu.call("_choice", "map")
	var route_map: Dictionary = world.call("get_map_state")
	if (route_map.get("bus_stops", []) as Array).size() != 16 or (route_map.get("rail_stations", []) as Array).size() != 5:
		_fail("Full city map omitted the existing bus stops and M-Line stations")
		return
	if str(menu.get("screen")) != "map" or menu.find_child("WorldMapView", true, false) == null:
		_fail("The full-city map is missing or inaccessible from pause")
		return
	print("MENU_GAMEPAD_SMOKE: opening atlas")
	var atlas := menu.find_child("WorldMapView", true, false) as Control
	var old_mission: Vector3 = world.get("mission_position")
	if not bool(atlas.get("interactive")) or atlas.focus_mode != Control.FOCUS_ALL:
		_fail("City atlas must be keyboard/controller interactive")
		return
	# Real controller movement and A press, routed to the atlas GUI.
	atlas.set("cursor", Vector2.ZERO)
	print("MENU_GAMEPAD_SMOKE: testing D-pad")
	var right := InputEventJoypadButton.new()
	right.button_index = JOY_BUTTON_DPAD_RIGHT
	right.pressed = true
	atlas.call("_gui_input", right)
	if atlas.get("cursor") != Vector2(8, 0):
		_fail("D-pad did not move the real atlas targeting cursor")
		return
	print("MENU_GAMEPAD_SMOKE: testing placement")
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	accept.pressed = true
	atlas.call("_gui_input", accept)
	var selected: Dictionary = world.call("get_map_state")
	if not bool(selected["waypoint_active"]) or selected["waypoint"] != Vector2(8, 0):
		_fail("A did not set a real world-space map destination")
		return
	var first_route: Dictionary = selected["street_route"]
	if first_route.is_empty() or (first_route["points"] as Array).is_empty():
		_fail("The live atlas must receive actual road centreline points")
		return
	var old_pos := player.global_position
	player.global_position = Vector3(-116, old_pos.y, 0)
	var moved: Dictionary = world.call("get_map_state")
	var moved_route: Dictionary = moved["street_route"]
	if moved_route["entry"] != Vector2(-116, 0) or not is_equal_approx(float(moved_route["road_m"]), 124.0):
		_fail("Live route did not recalculate after player movement")
		return
	var route_again: Dictionary = world.call("get_map_state")
	if route_again["street_route"] != moved_route:
		_fail("Stationary player should receive the same navigation route")
		return
	player.global_position = old_pos
	if world.get("mission_position") != old_mission:
		_fail("Personal waypoint must never change courier objective")
		return
	print("MENU_GAMEPAD_SMOKE: testing save")
	var save: Dictionary = world.call("_capture_snapshot")
	if save["navigation_waypoint"] != [8.0, 0.0]:
		_fail("Waypoint not present in backward-compatible save payload")
		return
	var nav = load("res://scripts/navigation_waypoint.gd")
	if nav.decode(save["navigation_waypoint"]) != Vector2(8, 0) or nav.decode([999, 0]) != null or nav.decode(["8", 0]) != null or nav.decode([]) != null:
		_fail("Waypoint save decoder accepts malformed/old/outside coordinates")
		return
	if nav.bearing(Vector2.ZERO, Vector2(0, -20)) != "N" or nav.bearing(Vector2.ZERO, Vector2(20, 0)) != "E":
		_fail("World X/Z navigation bearings are reversed")
		return
	print("MENU_GAMEPAD_SMOKE: testing snap")
	var venues_node := world.get_node("SocialVenues")
	var cafe: Vector3 = venues_node.call("venue_position", "lantern_cup")
	var snapped: Vector2 = world.call("set_navigation_waypoint", Vector2(cafe.x + 2, cafe.z))
	if not snapped.is_equal_approx(Vector2(cafe.x, cafe.z)) or not str(world.call("navigation_text")).contains("LANTERN CUP"):
		_fail("Named destination did not snap to canonical café interaction point")
		return
	print("MENU_GAMEPAD_SMOKE: testing HUD")
	world.call("_update_hud")
	if not (world.get("hud_navigation") as Label).visible or not (world.get("hud_navigation") as Label).text.contains("m by street"):
		_fail("Active waypoint did not appear in the live HUD")
		return
	var cancel_pin := InputEventJoypadButton.new()
	cancel_pin.button_index = JOY_BUTTON_X
	cancel_pin.pressed = true
	atlas.call("_gui_input", cancel_pin)
	if bool((world.call("get_map_state") as Dictionary)["waypoint_active"]):
		_fail("X did not clear the waypoint")
		return
	menu.call("_choice", "back")
	if str(menu.get("screen")) != "pause":
		_fail("Map Back navigation did not return to pause")
		return
	menu.call("_choice", "journal")
	if str(menu.get("screen")) != "journal" or not (menu.get("_journal_data") as Dictionary).has("main_objective"):
		_fail("Live journal did not present player objective and inventory")
		return
	if not (menu.call("get_buttons") as Dictionary).has("inventory"):
		_fail("Journal must link to dedicated player inventory")
		return
	var previous_items: Dictionary = world.get("consumable_inventory").duplicate()
	world.set("consumable_inventory", {"water": 2, "protein": 1})
	menu.call("_choice", "inventory")
	var player_data: Dictionary = menu.get("_journal_data")
	var inventory_buttons: Dictionary = menu.call("get_buttons")
	if not paused or str(menu.get("screen")) != "inventory" or player_data.get("consumables") != {"water": 2, "protein": 1} or not is_equal_approx(float(player_data["stamina"]), float(player.get("stamina"))):
		_fail("Player inventory must read actual carried items and stamina")
		return
	var inventory_content := menu.find_child("MenuContent", true, false)
	if inventory_content.find_children("*", "TextureRect", true, false).size() != 2 or inventory_content.find_children("*", "ProgressBar", true, false).size() != 2:
		_fail("Player inventory must show owned item icons and independent vitals")
		return
	if not inventory_buttons.has("save_waypoint") or not inventory_buttons.has("journal") or inventory_buttons["journal"].focus_mode != Control.FOCUS_ALL:
		_fail("Inventory navigation and property actions must support controller")
		return
	menu.call("_choice", "journal")
	if str(menu.get("screen")) != "journal" or not (menu.call("get_buttons") as Dictionary).has("restart_courier"):
		_fail("Returning to journal must retain mission actions")
		return
	if world.get("consumable_inventory") != {"water": 2, "protein": 1}:
		_fail("Inventory browsing must not consume or change items")
		return
	world.set("consumable_inventory", previous_items)
	menu.call("_choice", "back")
	if str(menu.get("screen")) != "pause":
		_fail("Journal Back did not return to pause")
		return
	var resume: Button = (menu.call("get_buttons") as Dictionary)["resume"]
	if not resume.focus_mode == Control.FOCUS_ALL:
		_fail("Pause buttons must support standard controller focus navigation")
		return
	resume.pressed.emit()
	if paused or menu.call("is_open"):
		_fail("Resume button did not restore live player controls")
		return
	menu.call("update_setting", "show_control_hints", true)
	menu.call("update_setting", "show_hud_inventory", true)
	world.call("_update_hud")
	var status := world.get_node_or_null("HUD/PlayerStatus")
	var objective: Label = world.get("hud_objective")
	var prompt: Label = world.get("hud_prompt")
	var health_bar: ProgressBar = world.get("hud_health")
	if status == null or objective == null or prompt == null or health_bar == null or not world.get_node("HUD/QuestTracker").is_ancestor_of(objective):
		_fail("Status, objective, context help and health meter must be independently readable")
		return
	if not objective.text.contains("PACKAGE") or not prompt.text.contains("M Map") or not is_equal_approx(health_bar.value, float(world.get("health"))):
		_fail("New HUD did not reflect actual mission, input mode and player health")
		return
	world.set("gamepad_active", true)
	world.call("_update_hud")
	if not prompt.text.contains("View Map") or prompt.text.contains("M Map"):
		_fail("Gamepad HUD retained stale keyboard instructions")
		return
	world.set("gamepad_active", false)
	menu.call("update_setting", "show_control_hints", false)
	menu.call("update_setting", "show_hud_inventory", false)
	world.call("_update_hud")
	var vitals: Label = world.get("hud_label")
	if prompt.text.contains("M Map") or vitals.text.contains("snacks") or not objective.visible or not health_bar.visible:
		_fail("Reduced HUD must keep objectives and vitals without generic reminders or inventory clutter")
		return
	var reduced_settings := ConfigFile.new()
	if reduced_settings.load("user://settings.cfg") != OK or bool(reduced_settings.get_value("player", "show_control_hints", true)) or bool(reduced_settings.get_value("player", "show_hud_inventory", true)):
		_fail("Reduced HUD preferences must persist")
		return
	var b_event := InputEventJoypadButton.new()
	b_event.pressed = true
	b_event.button_index = JOY_BUTTON_B
	# Back must NOT pause while driving: B is the car's handbrake.
	var parked: Array = world.get("cars")
	var old_position: Vector3 = player.global_position
	player.global_position = parked[0].global_position + Vector3(2.0,0.0,0.0)
	world.call("_update_hud")
	if not prompt.text.contains("E Enter vehicle"):
		_fail("Reduced HUD hid a reachable vehicle action")
		return
	player.global_position = old_position
	world.set("current_car", parked[0])
	world.call("_update_hud")
	var drive_card: PanelContainer = world.get("hud_drive_card")
	var speed_label: Label = world.get("hud_drive_speed")
	if not drive_card.visible or not speed_label.text.ends_with("km/h") or not prompt.text.contains("E Exit vehicle") or (world.get("_weapon_card") as Control).visible:
		_fail("Driving HUD must show measured speed and exit action in the exclusive lower-right slot")
		return
	world.call("_unhandled_input", b_event)
	if paused or menu.call("is_open"):
		_fail("Gamepad B incorrectly opens pause instead of braking")
		return
	world.set("current_car", null)
	world.call("_update_hud")
	if drive_card.visible:
		_fail("Driving HUD remains visible on foot")
		return
	menu.call("update_setting", "show_control_hints", saved_settings["show_control_hints"])
	menu.call("update_setting", "show_hud_inventory", saved_settings["show_hud_inventory"])
	# Menu interaction should enable cursor, stop movement, and have three
	# focusable buttons suitable for both controller and mouse.
	var venues := world.get_node_or_null("SocialVenues")
	player.global_position = venues.call("venue_position", "moon_noodles")
	world.call("_toggle_venue")
	var panel: PanelContainer = world.get("venue_panel")
	if not panel.visible or not bool(player.get("input_blocked")):
		_fail("Business UI did not show or block gameplay movement")
		return
	for field in ["venue_service_button", "venue_job_button", "venue_close_button"]:
		var button: Button = world.get(field)
		if button == null or button.focus_mode != Control.FOCUS_ALL:
			_fail("Mouse/controller dialogue button missing: " + field)
			return
	world.call("_unhandled_input", b_event)
	if panel.visible or bool(player.get("input_blocked")):
		_fail("B back did not close the dialogue and release controls")
		return
	var start := InputEventJoypadButton.new()
	start.pressed = true
	start.button_index = JOY_BUTTON_START
	world.call("_unhandled_input", start)
	if not paused or str(menu.get("screen")) != "pause":
		_fail("Start did not open controller pause menu")
		return
	var compose_button: Button = menu.call("get_buttons").get("daylight")
	if not compose_button:
		_fail("Missing campaign photo action")
		return
	# The venue fixture teleports the player; synchronize the camera before composing.
	world.call("_snap_camera")
	compose_button.grab_focus()
	var before_photo: Dictionary = world.call("_capture_snapshot")
	compose_button.pressed.emit()
	var photo: Node = world.get("_daylight")
	if not photo or not paused or menu.visible or world.get_node("HUD").visible:
		_fail("Photo composition did not take over the paused viewport")
		return
	photo.call("finish")
	if not paused or not menu.visible or root.gui_get_focus_owner() != compose_button or world.call("_capture_snapshot") != before_photo:
		_fail("Photo exit lost menu focus or changed the game snapshot")
		return
	menu.call("hide_for_game")
	if paused or menu.call("is_open"):
		_fail("Game cannot resume from controller pause")
		return
	# The fresh opening contact is discoverable without knowing the city.
	menu.call("open_pause")
	menu.call("open_journal", world.call("_journal_context"))
	var contact: Button = menu.call("get_buttons").get("story_waypoint")
	if contact == null or contact.disabled or contact.focus_mode != Control.FOCUS_ALL:
		_fail("Opening contact waypoint is unavailable to controller")
		return
	menu.call("_choice","story_waypoint")
	if not str(world.call("navigation_text")).contains("LANTERN CUP"):
		_fail("Contact waypoint does not resolve to Mara’s real entrance")
		return
	menu.call("hide_for_game")
	# Exercise the actual world courier adapter and journal action.
	var director = world.get("courier_mission")
	var initial_cash: int = world.get("cash")
	var initial_runs: int = world.get("deliveries")
	player.global_position = director.target()
	world.call("_advance_mission")
	if not bool(world.get("carrying")):
		_fail("Real world pickup did not advance mission director")
		return
	var mid_route: Dictionary = world.call("_capture_snapshot")
	var dropoff: Vector3 = director.target()
	menu.call("open_pause")
	menu.call("open_journal", world.call("_journal_context"))
	var restart_button: Button = menu.call("get_buttons").get("restart_courier")
	if restart_button == null or restart_button.disabled:
		_fail("Journal did not expose controller-focusable restart")
		return
	menu.call("_choice", "restart_courier")
	if bool(world.get("carrying")) or int(world.get("cash")) != initial_cash or int(world.get("deliveries")) != initial_runs:
		_fail("Restart mutated wallet or run count")
		return
	world.call("_apply_snapshot", mid_route)
	if not bool(world.get("carrying")) or director.target() != dropoff:
		_fail("Mid-mission world restore did not restore objective")
		return
	player.global_position = dropoff
	world.call("_advance_mission")
	world.call("_advance_mission")
	if int(world.get("deliveries")) != initial_runs + 1 or int(world.get("cash")) != initial_cash + 250 + 50 * mini(initial_runs,8):
		_fail("Real mission reward was not paid exactly once")
		return
	var conditioned: Dictionary = world.call("_capture_snapshot")
	conditioned["deliveries"] = 10
	conditioned["carrying"] = false
	world.call("_apply_snapshot",conditioned)
	player.call("restore_stamina",100.0)
	player.call("tick_stamina",1.0,true,true,false)
	if not is_equal_approx(float(player.get("stamina")),88.1) or not str(world.call("_journal_context")["conditioning"]).contains("MAX RANK"):
		_fail("Restored courier milestones must apply real bounded sprint benefit and journal state")
		return
	menu.call("open_opening")
	var before_severance: int = world.get("cash")
	if not menu.call("is_open") or not (menu.call("get_buttons") as Dictionary).has("opening_inspect"):
		_fail("Opening ticket must be controller accessible")
		return
	menu.call("_choice","opening_accept")
	if not menu.call("is_open") or world.get("cash")!=before_severance:
		_fail("Cannot skip corporate investigation and collect severance early")
		return
	menu.call("_choice","opening_inspect")
	menu.call("_choice","opening_brief")
	menu.call("_choice","opening_phone")
	menu.call("_choice","opening_hangup")
	var opening = preload("res://scripts/opening_story.gd")
	if not opening.CALL_MANDARIN.contains("解放军") or not opening.CALL_SUBTITLES.contains("People's Liberation Army"):
		_fail("Mandarin phone call and English subtitles must identify the fictional military contact")
		return
	if not (menu.call("get_buttons") as Dictionary).has("opening_security") or not (menu.call("get_buttons") as Dictionary).has("opening_legal"):
		_fail("Executive confrontation must present both report choices")
		return
	menu.call("_choice","opening_legal")
	if menu.get("_opening_report")!="opening_legal" or not (menu.call("get_buttons") as Dictionary).has("opening_read_notice"):
		_fail("Legal escalation has its own response")
		return
	world.call("_start_opening_office")
	var office: Node3D = world.get("_opening_office")
	if not is_instance_valid(office) or office.find_children("*","CollisionShape3D",true,false).size()<10:
		_fail("Physical office must have real enclosed collision geometry")
		return
	var opening_visual: Node3D=player.get("visual")
	var opening_rig: Skeleton3D=opening_visual.get("skeleton")
	var opening_source=preload("res://scripts/opening_story.gd")
	if opening_source.ROLE!="Corporate IP Security Analyst" or not opening_source.AUDIT.contains("not proof of an affair"):
		_fail("Insider case must be based on unauthorized access, with the affair implied")
		return
	var suit_available := ResourceLoader.exists(opening_visual.call("corporate_model_path"),"PackedScene")
	if suit_available and not opening_visual.get("corporate_attire"):
		_fail("Generated formalwear must equip on the existing player rig")
		return
	if OS.get_environment("NIGHTGRID_REQUIRE_CORPORATE_SUIT")=="1" and not suit_available:
		_fail("Suit asset workflow must provide a real imported skinned suit")
		return
	var finish: Node3D = office.get_node_or_null("ArchitecturalFinish")
	if not is_instance_valid(finish) or finish.is_processing():
		_fail("Office finish must be a static authored environment")
		return
	var stone:=office.get_node("GroundEnvelope/Shell/Floor") as MeshInstance3D
	var stone_mat:=stone.material_override as StandardMaterial3D
	if stone_mat.albedo_texture==null or not stone_mat.normal_enabled or stone_mat.normal_texture==null or not stone_mat.uv1_triplanar:
		_fail("Ground floor must retain mapped stone finish at world scale")
		return
	var stone_source = preload("res://scripts/synaxis_architecture.gd")
	if stone_mat.albedo_texture!=stone_source.STONE_MAPS[0] or stone_mat.normal_scale>.076 or stone_mat==stone_source.surface("Stone"):
		_fail("Ground finish must reuse mapped architectural stone without mutating the shared material")
		return
	var downlights:=0
	var shadows:=0
	for child in office.get_children():
		if child is SpotLight3D:
			downlights+=1
			if child.light_specular>.301 or child.spot_angle>58.01:
				_fail("Ground-floor glare correction must keep directional highlights bounded")
				return
			if child.shadow_enabled:
				shadows+=1
	if downlights!=8 or shadows!=4:
		_fail("Office light pools must preserve the bounded eight-fixture/four-shadow budget")
		return
	var lens := office.get_node("GroundEnvelope/Shell/Practicals") as MeshInstance3D
	if (lens.material_override as StandardMaterial3D).emission_energy_multiplier>.851:
		_fail("Native ceiling diffuser glare bound")
		return
	var canopy := office.get_node_or_null("EntranceCanopyCollision") as StaticBody3D
	var entry_canopy := finish.get_node_or_null("EntryCanopy") as MultiMeshInstance3D
	var entry_glass := finish.get_node_or_null("entry_glass_dark_box") as MultiMeshInstance3D
	var finish_script = preload("res://scripts/synaxis_office_finish.gd")
	if canopy==null or entry_canopy==null or entry_glass==null or entry_glass.multimesh.instance_count!=6:
		_fail("Entrance must have an actual canopy and six grounded facade bays")
		return
	var canopy_shape := canopy.get_child(0) as CollisionShape3D
	if canopy.position!=finish_script.ENTRY_CANOPY_CENTER or (canopy_shape.shape as BoxShape3D).size!=finish_script.ENTRY_CANOPY_SIZE or canopy.position.y-finish_script.ENTRY_CANOPY_SIZE.y*.5<3.2:
		_fail("Canopy geometry and physical head clearance must agree")
		return
	var canopy_mesh := entry_canopy.multimesh.mesh as BoxMesh
	if canopy_mesh==null or entry_canopy.multimesh.instance_count!=1 or entry_canopy.position!=canopy.position or canopy_mesh.size!=(canopy_shape.shape as BoxShape3D).size or entry_canopy.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		_fail("Physical canopy must match the authored shadow-casting surface")
		return
	var scale_layout = preload("res://scripts/synaxis_ground_layout.gd")
	for entry in [["EmployeeCubicleCollision",scale_layout.DESK_04,scale_layout.DESK_04_CENTER],["WorkstationCollision",scale_layout.RECORDS_DESK,scale_layout.RECORDS_CENTER]]:
		var body := office.get_node_or_null(entry[0]) as StaticBody3D
		if body==null or not (body.get_child(0).shape as BoxShape3D).size.is_equal_approx(entry[1]) or not body.position.is_equal_approx(entry[2]+Vector3.UP*entry[1].y*.5):
			_fail("Human-scale workstation collision and datum must agree: "+str(entry[0]))
			return
	var folder := office.get("_folder_desk") as Node3D
	if folder==null or absf(folder.position.y-scale_layout.DESK_04.y-.006)>.001:
		_fail("Audit folder must rest on the resized desktop")
		return
	var detail_stats: Dictionary = finish.call("get_detail_stats")
	if int(detail_stats["parts"]) < 500 or int(detail_stats["batches"]) > 75:
		_fail("Office detail must use bounded static material batches")
		return
	for batch in finish.get_children():
		if batch.name=="TaskChairCollision":
			if not batch is StaticBody3D or batch.collision_layer!=1 or batch.get_child_count()!=3:
				_fail("Ground task-chair collision must cover the three previously unowned chairs")
				return
			for collider in batch.get_children():
				if not collider is CollisionShape3D or collider.disabled or not collider.shape is BoxShape3D:
					_fail("Ground chair body needs enabled fitted collision shapes")
					return
			continue
		if not batch is MultiMeshInstance3D or batch.multimesh.instance_count <= 0:
			_fail("Office finish requires populated shared geometry")
			return
		if batch.name=="AuthoredTaskChairs":
			if batch.multimesh.mesh.get_surface_count()!=4 or batch.multimesh.instance_count!=5 or batch.material_override!=null:
				_fail("Ground floor must use the original multi-material chair mesh")
				return
			for surface in range(batch.multimesh.mesh.get_surface_count()):
				if batch.multimesh.mesh.surface_get_material(surface)==null:
					_fail("Chair mesh requires imported PBR materials")
					return
		elif batch.material_override==null:
			_fail("Primitive finish batch needs its shared material")
			return
	if finish.get_node_or_null("AuthoredTaskChairs")==null or finish.get_node_or_null("TaskChairCollision")==null:
		_fail("Missing authored task chairs")
		return
	for id in ["WorkstationCollision","ExecutiveDeskCollision","HRDeskCollision","ReceptionDeskCollision","BreakroomTableCollision"]:
		if not is_instance_valid(office.get_node_or_null(id)):
			_fail("Furniture art replacement must preserve physical occupancy: "+id)
			return
	var propaganda: Node3D=office.get_node_or_null("CorporatePropaganda")
	if not is_instance_valid(propaganda) or propaganda.get_child_count()!=16:
		_fail("Sixteen physical corporate propaganda boards must be present")
		return
	for id in ["OfficeAttendance","Calibration","AIPledge","PTOFreeze","Meetings","SpeakUp","Equity","Water","Recruiting","LobbySurveillance"]:
		if not is_instance_valid(propaganda.get_node_or_null(id+"/Headline")):
			_fail("Missing environmental workplace satire: "+id)
			return
	for id in ["RecognitionAward","DeskTimeTracker","ExecutiveCoffeeMachine","CartonPriceCard"]:
		if not is_instance_valid(office.get_node_or_null(id)):
			_fail("Missing physical workplace storytelling prop: "+id)
			return
	for board in propaganda.get_children():
		var logo:=board.get_node_or_null("BrandLockup") as MeshInstance3D
		if logo==null or logo.material_override.albedo_texture==null:
			_fail("Every physical poster uses the shared original Synaxis logo texture")
			return
		var board_root := board as Node3D
		var print_view := board_root.get_node_or_null("Print") as MeshInstance3D
		if print_view==null or not print_view.mesh is QuadMesh:
			_fail("Physical print must remain a wall-mounted quad")
			return
		var face := (print_view.mesh as QuadMesh).size * Vector2(board_root.scale.x,board_root.scale.y)
		if face.x>1.81 or face.y>.91 or board_root.position.y>1.781 or not is_equal_approx(board_root.scale.z,1.0):
			_fail("Corporate artwork exceeds realistic print dimensions or changes mounting depth")
			return
	if not is_instance_valid(office.get_node_or_null("TowerBrandFront")) or not is_instance_valid(office.get_node_or_null("EntranceBrand")):
		_fail("Permanent corporate facade uses the original brand")
		return
	if not str(propaganda.get_node("QuarterlyRecord/Headline").text).contains("$14.8 BILLION") or not str(propaganda.get_node("HealthRenewal/Headline").text).contains("24%") or not str(propaganda.get_node("HealthRenewal/FinePrint").text).contains("$231"):
		_fail("Profit celebration and increased health premium must be actual in-world text")
		return
	var arrival_script=preload("res://scripts/synaxis_arrival.gd")
	var shots: Array=arrival_script.SHOTS
	for i in range(shots.size()):
		var shot: Dictionary=shots[i]
		if float(shot["duration"])<=0.0 or (i>0 and shot["from"]!=shots[i-1]["to"]):
			_fail("Arrival camera cuts must not teleport the player")
			return
		var shot_start: Vector3=shot["from"]
		var shot_end: Vector3=shot["to"]
		# Sample each route leg against the executive partition expanded by capsule clearance.
		for step in range(21):
			var route_sample := shot_start.lerp(shot_end,float(step)/20.0)
			if absf(route_sample.x)<.45 and route_sample.z>arrival_script.PARTITION_NEAR_Z-.36 and route_sample.z<arrival_script.PARTITION_FAR_Z+.36:
				_fail("Arrival must turn around the partition rather than walk through it")
				return
	# The production baked shell owns the partition art; collision retains the exact route boundary.
	var partition := office.get_node_or_null("ExecutivePartitionCollision") as StaticBody3D
	var shape_node := partition.get_child(0) as CollisionShape3D if partition != null and partition.get_child_count() > 0 else null
	var partition_shape := shape_node.shape as BoxShape3D if shape_node != null else null
	if partition_shape == null or not is_equal_approx(partition.position.z + shape_node.position.z - partition_shape.size.z * .5, arrival_script.PARTITION_NEAR_Z) or not is_equal_approx(partition.position.z + shape_node.position.z + partition_shape.size.z * .5, arrival_script.PARTITION_FAR_Z) or shots[-1]["to"]!=preload("res://scripts/synaxis_office.gd").CUBICLE_POINT:
		_fail("Arrival route must match the actual partition and playable cubicle")
		return
	var montage=arrival_script.new()
	if not montage.advance(4.8) or not bool(montage.sample()["gate_open"]) or montage.advance(30.0) or not montage.sample().is_empty():
		_fail("Arrival timeline opens the gate during crossing and terminates on a large frame delta")
		return
	if not office.call("arrival_active") or not player.get("input_blocked"):
		_fail("New game begins with a controlled arrival cinematic")
		return
	var skip_hint: Label = office.get("_arrival_skip")
	office.call("tick_arrival", 0.0, player, world.get("camera"), false)
	if skip_hint.text != "G / Esc  ·  Skip arrival":
		_fail("Arrival must show the actual keyboard skip actions")
		return
	office.call("tick_arrival", 0.0, player, world.get("camera"), true)
	if skip_hint.text != "X / Start  ·  Skip arrival" or not office.call("arrival_active"):
		_fail("Arrival must update its controller hint without advancing the shot")
		return
	var surveillance: Control = office.get("_arrival_surveillance")
	if surveillance.visible or not is_zero_approx(float(office.call("arrival_walk_speed"))):
		_fail("Conventional first shot starts from rest without surveillance treatment")
		return
	office.call("tick_arrival", .25, player, world.get("camera"), true)
	if surveillance.visible or float(office.call("arrival_walk_speed")) <= 0.0:
		_fail("Conventional first shot accelerates into walking without surveillance treatment")
		return
	office.call("tick_arrival", 4.55, player, world.get("camera"), true)
	if not surveillance.visible or float(office.call("arrival_walk_speed")) <= 0.0:
		_fail("Fixed ingress insert must enable the dedicated framing and retain motion")
		return
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.physical_keycode = KEY_ESCAPE
	world.call("_unhandled_input", escape)
	if paused or office.call("arrival_active") or player.get("input_blocked") or int(office.call("objective_stage",0))!=-2 or surveillance.visible or float(office.call("arrival_walk_speed")) != 0.0:
		_fail("Skipping arrival restores player movement at the cubicle")
		return
	var arrival_fade: ColorRect = office.get("_arrival_fade")
	var gameplay_reveal: ColorRect = office.get("_handoff_fade")
	if arrival_fade.visible or gameplay_reveal.visible:
		_fail("Skip must restore agency immediately, without a black overlay")
		return
	# Complete a second montage through the natural finish path. Large frame
	# deltas must still reveal gameplay and restore the exact same objective.
	office.call("start_arrival", player, world.get("camera"))
	if office.call("tick_arrival", 30.0, player, world.get("camera")) or player.get("input_blocked") or not gameplay_reveal.visible or gameplay_reveal.color.a != 1.0 or arrival_fade.visible:
		_fail("Natural arrival must cover the camera cut and restore control")
		return
	world.call("_snap_camera")
	office.call("_clear_arrival_handoff")
	if gameplay_reveal.visible or gameplay_reveal.color.a != 0.0:
		_fail("Handoff cleanup must release the transient overlay")
		return
	var bounds=preload("res://scripts/synaxis_office.gd")
	world.call("_unhandled_input", escape)
	var chapter_pause_buttons: Dictionary = menu.call("get_buttons")
	if not paused or menu.get("screen") != "pause" or menu.get("_pause_opening_goal") != bounds.TITLES[-2] or chapter_pause_buttons.has("save_waypoint") or not chapter_pause_buttons.has("settings"):
		_fail("Escape pauses Chapter One with its current task and no street save route")
		return
	menu.call("open_settings")
	menu.call("_unhandled_input", escape)
	if not paused or menu.get("screen") != "pause" or menu.get("_pause_opening_goal") != bounds.TITLES[-2]:
		_fail("Backing out of settings restores the Chapter One pause menu")
		return
	menu.call("_unhandled_input", escape)
	if paused or menu.call("is_open") or office.call("objective_stage", 0) != -2:
		_fail("Resuming Chapter One leaves the mission task intact")
		return
	for level in [-1,0,1,2,3,4,13]:
		var height:float=level*3.65+1.15
		if not bounds.within_chapter_bounds(Vector3(0,height,5),level,true,false):
			_fail("Valid lift landing rejected by chapter bounds")
			return
		for invalid in [Vector3(80,height,0),Vector3(0,height,-30),Vector3(0,height,40),Vector3(0,height-5,5),Vector3(0,height+5,5)]:
			if bounds.within_chapter_bounds(invalid,level,true,false):
				_fail("Chapter escaped active floor envelope: %s" % invalid)
				return
	if not bounds.within_chapter_bounds(Vector3(-9.14,1.15,5),0,true,false) or not bounds.within_chapter_bounds(Vector3(-6.55,1.15,18.55),0,true,false):
		_fail("Optional parking visit must remain available")
		return
	if bounds.within_chapter_bounds(Vector3(-6.55,1.15,18.55),0,false,false):
		_fail("Closed staff door must revoke parking access")
		return
	if bounds.within_chapter_bounds(Vector3(0,1.15,-12.32),0,true,false) or not bounds.within_chapter_bounds(Vector3(0,1.15,-12.32),0,false,true):
		_fail("Street exit is authorized only after final offboarding")
		return
	if not bounds.within_chapter_bounds(Vector3(10,13*3.65+1.15,-4),13,true,false) or bounds.within_chapter_bounds(Vector3(12,13*3.65+1.15,-4),13,true,false):
		_fail("Terrace must be accessible but bounded")
		return
	player.global_position=office.to_global(Vector3(-30,1.15,12))
	player.velocity=Vector3(4,0,3)
	world.call("_physics_process",0.016)
	if player.global_position.distance_to(office.to_global(bounds.CUBICLE_POINT))>.01 or player.velocity!=Vector3.ZERO or int(office.call("objective_stage",0))!=-2:
		_fail("Escaped player must recover without changing chapter progress")
		return
	player.global_position=office.to_global(Vector3(0,1.15,0))
	world.call("_opening_interact")
	if menu.call("is_open") or int(office.call("objective_stage",0))!=-2:
		_fail("Cannot interact with office workstation remotely")
		return
	var monitor_count:=0
	for key in ["desktopblue","desktopsignal","desktopamber"]:
		var screen:=finish.get_node_or_null("furniture_"+key+"_quad") as MultiMeshInstance3D
		if screen==null or not screen.multimesh.mesh is QuadMesh or screen.material_override.albedo_texture==null:
			_fail("Ground workstations require textured desktop artwork")
			return
		monitor_count+=screen.multimesh.instance_count
	if monitor_count!=8:
		_fail("Six original monitors plus two analyst screens must be present")
		return
	var ground_chairs:=finish.get_node("AuthoredTaskChairs") as MultiMeshInstance3D
	if ground_chairs.multimesh.instance_count!=5:
		_fail("Ground office must retain three original imported chairs plus two analyst seats")
		return
	var analyst_layout = preload("res://scripts/synaxis_ground_layout.gd")
	for i in analyst_layout.ANALYST_CENTERS.size():
		var center: Vector3 = analyst_layout.ANALYST_CENTERS[i]
		var desk_body := office.get_node_or_null("AnalystDesk%dCollision"%i) as StaticBody3D
		var chair_body := office.get_node_or_null("AnalystChair%dCollision"%i) as StaticBody3D
		if desk_body==null or chair_body==null:
			_fail("Analyst furniture must have real collision")
			return
		var desk_shape := (desk_body.get_child(0) as CollisionShape3D).shape as BoxShape3D
		var chair_shape := (chair_body.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if desk_shape.size!=analyst_layout.ANALYST_DESK or not desk_body.position.is_equal_approx(center+Vector3.UP*.375) or not chair_body.position.is_equal_approx(center+analyst_layout.ANALYST_CHAIR_OFFSET+Vector3.UP*.47):
			_fail("Analyst furniture dimensions and collision datums disagree")
			return
		# Main arrival lane ends at x=2.15 before the lateral desk approach.
		if desk_body.position.x-desk_shape.size.x*.5<3.50 or chair_body.position.x-chair_shape.size.x*.5<3.50 or chair_body.position.z+chair_shape.size.z*.5>-.9:
			_fail("Analyst furniture intrudes on the arrival or Desk 04 approach")
			return
	var divider := office.get_node_or_null("AnalystDividerCollision") as StaticBody3D
	if divider==null or divider.position!=analyst_layout.ANALYST_DIVIDER_CENTER or (divider.get_child(0).shape as BoxShape3D).size!=analyst_layout.ANALYST_DIVIDER_SIZE:
		_fail("Analyst acoustic partition lacks matching collision")
		return
	for deck in office.get("_workfloors"):
		var chairs:=deck.get_node_or_null("AuthoredTaskChairs") as MultiMeshInstance3D
		if chairs==null or chairs.multimesh.mesh!=ground_chairs.multimesh.mesh or chairs.multimesh.instance_count<28 or chairs.visible:
			_fail("Upper-floor chair batches must share one imported mesh and stay hidden outside the occupied floor")
			return
		var screen_count:=0
		for child in deck.get_children():
			if str(child.name).begins_with("desktop") and child is MultiMeshInstance3D:
				if child.visible or not child.multimesh.mesh is QuadMesh or child.material_override.albedo_texture==null:
					_fail("Unoccupied floor desktop batches must be textured and hidden")
					return
				screen_count+=child.multimesh.instance_count
		if screen_count<27:
			_fail("Upper office monitor bank incomplete")
			return
	var workfloor_script = preload("res://scripts/synaxis_workfloor.gd")
	var glass_script=preload("res://scripts/synaxis_meeting_glazing.gd")
	if not glass_script.schedule(1).is_empty() or not glass_script.collision_schedule(1).is_empty():
		_fail("Engineering robotics bay must not receive meeting partitions")
		return
	for level in [2,3,4]:
		var panels_glass: Array=glass_script.schedule(level)
		var walls_glass: Array=glass_script.collision_schedule(level)
		if panels_glass.size()<20 or walls_glass.size()!=4:
			_fail("Meeting suite needs physical framed glazing and open portal")
			return
		# 0.45 m player capsule at eye/centre height through the portal.
		var capsule_clear:=AABB(Vector3(6.50,.05,5.20),Vector3(.90,1.90,1.10))
		for wall_piece: Dictionary in walls_glass:
			var meeting_wall_bounds:=AABB(wall_piece["at"]-wall_piece["size"]*.5,wall_piece["size"])
			if meeting_wall_bounds.intersects(capsule_clear):
				_fail("Meeting portal obstructs human-scale access")
				return
		var actual_deck: Node3D=office.get("_workfloors")[level-1]
		var pane_batch:=actual_deck.get_node_or_null("meeting_glass_box") as MultiMeshInstance3D
		if pane_batch==null or pane_batch.multimesh.instance_count<4 or pane_batch.material_override.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA:
			_fail("Meeting glass must be transparent and batched in actual floor")
			return
	var ceiling_script=preload("res://scripts/synaxis_workfloor_ceiling.gd")
	var ceiling_rows: Array=ceiling_script.schedule()
	var panels:=0
	var ceiling_tiles:=0
	for piece: Dictionary in ceiling_rows:
		var at: Vector3=piece["at"]
		var dims: Vector3=piece["size"]
		if minf(dims.x,minf(dims.y,dims.z))<=0.0 or at.y-dims.y*.5<3.25 or at.y+dims.y*.5>3.35 or absf(at.x)+dims.x*.5>8.276 or absf(at.z)+dims.z*.5>9.826:
			_fail("Suspended ceiling remains inside the actual structural bay")
			return
		if piece["kind"]=="diffuser":
			panels+=1
		elif piece["kind"]=="tile":
			ceiling_tiles+=1
	if panels!=20 or ceiling_tiles!=412:
		_fail("Each authored workfloor needs twenty modular recessed panels and 412 acoustic tiles")
		return
	for deck in office.get("_workfloors"):
		var row_count := 0
		for child in deck.get_children():
			if child is StaticBody3D and child.get_child_count()==1 and child.get_child(0) is CollisionShape3D:
				var hit := child.get_child(0) as CollisionShape3D
				var shape := hit.shape as BoxShape3D
				if shape!=null and is_equal_approx(shape.size.x,13.65) and is_equal_approx(shape.size.z,.78):
					if not is_equal_approx(shape.size.y,workfloor_script.STATION_HEIGHT) or not is_equal_approx(child.position.y,workfloor_script.STATION_HEIGHT*.5):
						_fail("Upper-floor desk row collision must match seated worktop height")
						return
					row_count+=1
		if row_count!=4:
			_fail("Expected four human-scale desk rows per employee floor")
			return
	var office_decks: Array=office.call("workfloor_stats")
	var desk_total:=0
	if office_decks.size()!=4:
		_fail("Four real upper workplace floors exist")
		return
	for deck_stats in office_decks:
		desk_total+=int(deck_stats["desks"])
		if int(deck_stats["desks"])!=28 or int(deck_stats.get("raceways",0))!=28 or int(deck_stats["chairs"])<28 or int(deck_stats["plants"])<5 or int(deck_stats["colliders"])<10 or int(deck_stats["batches"])>40:
			_fail("Every workfloor must be fully furnished, collision backed and batched")
			return
	if desk_total<100:
		_fail("HQ needs at least 100 dedicated workstations")
		return
	for level in [1,2,3,4,13]:
		var previous:int=office.get("_active_floor")
		player.global_position=office.to_global(Vector3(-.9,previous*3.65+1.15,5))
		world.call("_opening_interact")
		if menu.get("screen")!="lift_selector" or not (menu.call("get_buttons") as Dictionary).has("lift_floor_%d"%level):
			_fail("Physical call opens accessible destination selection")
			return
		if level==1:
			menu.call("_choice","lift_floor_7")
			if menu.get("screen")!="lift_selector" or office.call("lift_active"):
				_fail("Unserved floor cannot be selected")
				return
			menu.call("_choice","lift_cancel")
			if menu.call("is_open") or office.call("lift_active") or int(office.get("_active_floor"))!=previous:
				_fail("Cancel leaves the player on the current floor")
				return
			world.call("_opening_interact")
		menu.call("_choice","lift_floor_%d"%level)
		if not office.call("lift_active") or not player.get("input_blocked") or int(office.get("_active_floor"))!=previous:
			_fail("Lift closes before moving and locks input during travel")
			return
		world.call("_opening_interact")
		office.call("tick_lift",.20,player)
		if int(office.get("_active_floor"))!=previous:
			_fail("Lift cannot relocate before the doors close")
			return
		if level == 1:
			world.call("_unhandled_input", start)
			if not paused or menu.get("screen") != "pause":
				_fail("Controller Start pauses the lift in Chapter One")
				return
			await create_timer(.5).timeout
			if not office.call("lift_active") or int(office.get("_active_floor")) != previous or not player.get("input_blocked"):
				_fail("A paused lift must hold its floor and keep movement locked")
				return
			menu.call("_unhandled_input", start)
			if paused or menu.call("is_open"):
				_fail("Controller Start resumes the lift in Chapter One")
				return
		if level==1:
			var arrival_chime:=office.get_node_or_null("lift_chime") as AudioStreamPlayer3D
			office.call("tick_lift",.25,player)
			if int(office.get("_active_floor"))!=level or (arrival_chime!=null and arrival_chime.playing):
				_fail("Hidden lift transfer must reach its floor without an early arrival chime")
				return
			office.call("tick_lift",.50,player)
			if not office.call("lift_active") or (arrival_chime!=null and not arrival_chime.playing):
				_fail("With a staged cue, lift arrival must chime as the doors start opening")
				return
		office.call("tick_lift",3.0,player)
		if office.call("lift_active") or player.get("input_blocked"):
			_fail("Lift opens and releases input at destination")
			return
		if int(office.get("_active_floor"))!=level or absf(office.to_local(player.global_position).y-(level*3.65+1.15))>.01:
			_fail("Lift travels to actual upper floor elevations")
			return
		if level<=4:
			var chair_batch:MultiMeshInstance3D=office.get("_workfloors")[level-1].get_node("AuthoredTaskChairs")
			if not chair_batch.visible:
				_fail("Occupied workfloor must display its chair batch")
				return
			var lift_arrival:Vector3=player.global_position
			var before_stage:int=menu.get("_opening_stage")
			player.global_position=office.to_global(Vector3(-6,level*3.65+1.15,-7.25))
			var interview:Dictionary=office.call("interview_at",player.global_position,-2)
			if interview.get("id","")!="worker_%d_0" % level or (interview["topics"] as Array).size()!=2:
				_fail("Each workfloor has a reachable named interview before the main errand")
				return
			var later:Dictionary=office.call("interview_at",player.global_position,2)
			if later["topics"][0]["reply"]==interview["topics"][0]["reply"]:
				_fail("Interview responses should change with story stage")
				return
			world.call("_opening_interact")
			if menu.get("screen")!="staff_interview" or not menu.call("get_buttons").has("interview_0"):
				_fail("Physical employee interaction opens topic choices")
				return
			menu.call("_choice","interview_0")
			if not menu.call("get_buttons").has("interview_back"):
				_fail("Employee reply and return option missing")
				return
			menu.call("_unhandled_input", b_event)
			if menu.get("screen")!="staff_interview" or int(menu.get("_interview_topic"))!=-1 or not menu.call("get_buttons").has("interview_0"):
				_fail("Controller Back from an employee reply must restore topics, not end the conversation")
				return
			menu.call("_choice","interview_0")
			if (menu.get("_investigation_notes") as Dictionary).size()!=level:
				_fail("Repeated interviews must not duplicate private notes")
				return
			menu.call("_choice","notes_open")
			if menu.get("screen")!="investigation_notes" or not menu.call("get_buttons").has("notes_back"):
				_fail("Interview notes can be reviewed from the conversation")
				return
			menu.call("_choice","notes_back")
			if menu.get("screen")!="staff_interview":
				_fail("Notebook returns to the originating conversation")
				return
			menu.call("_unhandled_input", escape)
			if menu.get("screen")!="staff_interview" or int(menu.get("_interview_topic"))!=-1:
				_fail("Escape from an employee reply must return to topics after the notebook closes")
				return
			menu.call("_unhandled_input", escape)
			if menu.call("is_open") or int(menu.get("_opening_stage"))!=before_stage or int(office.call("objective_stage",0))!=-2:
				_fail("Optional interviews cannot advance the mission or strand gameplay")
				return
			player.global_position=lift_arrival
	var ambient_count:=0
	for index in range(1,5):
		var floor_people:Node3D=office.get_node("Workfloor%d/DepartmentStaff" % index)
		var people_stats:Dictionary=floor_people.call("stats")
		ambient_count+=int(people_stats["people"])
		if int(people_stats["animated"])!=0 or int(people_stats["seated"])!=6:
			_fail("Off-floor office NPCs must be paused and have authored seat anchors")
			return
	if ambient_count!=32:
		_fail("Four departments have 32 additional background employees")
		return
	var engineering_deck:Node3D=office.get_node("Workfloor1")
	var robotics_lab:Node3D=engineering_deck.get_node("RoboticsLab")
	engineering_deck.call("set_occupied",true)
	var engineering_people:Node3D=engineering_deck.get_node("DepartmentStaff")
	if int(engineering_people.call("stats")["animated"])!=8 or not str(engineering_deck.call("observe_worker",engineering_deck.to_global(Vector3(-5.3,1.15,5.65)))).contains("Faye"):
		_fail("Occupied floor animates staff and provides incidental coworker conversation")
		return
	var trace_key:=InputEventAction.new()
	trace_key.action=&"record_frame_trace"
	trace_key.pressed=true
	var recorder=world.get("frame_time_recorder")
	world.call("_unhandled_input",trace_key)
	if not recorder.recording:
		_fail("Office prologue accepts the same F8 diagnostic action as street gameplay")
		return
	world.call("_process",.016)
	if recorder.captured_frames()<1:
		_fail("Office gameplay contributes render interval samples")
		return
	recorder.end_capture()
	var context:Dictionary=world.call("_opening_diagnostic_context")
	if context.get("site")!="synaxis_hq" or not context.has("floor") or not context.has("stage"):
		_fail("Chapter evidence includes floor and stage context")
		return
	var walker:Node3D=engineering_people.get("_people")[7]
	var start_walk:Vector3=walker.position
	engineering_people.call("observe",Vector3.INF)
	for tick in range(100):
		engineering_people.call("_process",.1)
	if float(engineering_people.call("stats")["walk_distance"])<.5 or walker.position.distance_to(start_walk)<.1 or not walker.has_node("ResidentVisual") or not walker.get_node("ResidentVisual").is_pedestrian_visual_ready():
		_fail("Standing coworker follows a bounded route with articulated legs")
		return
	engineering_people.call("observe",walker.global_position+Vector3.UP*1.15)
	var paused_at:=walker.position
	for tick in range(10):
		engineering_people.call("_process",.1)
	if walker.position.distance_to(paused_at)>.001 or bool(engineering_people.call("stats")["walking"]):
		_fail("Walking coworker yields to a nearby visitor")
		return
	engineering_people.call("observe",Vector3.INF)
	var services:Node3D=engineering_deck.get_node("OfficeServices")
	for tick in range(850):
		engineering_people.call("_process",.1)
		services.call("_process",.1)
	var npc_cycles:Dictionary=engineering_people.call("stats")
	# A full round has a bounded stand-up, alternating speakers and cleanup.
	var meeting_model=preload("res://scripts/synaxis_department_meeting.gd").new()
	meeting_model.begin()
	if meeting_model.speaker()!=6 or not meeting_model.line(1).contains("safety review"):
		_fail("Stand-up begins with the department-specific agenda")
		return
	meeting_model.tick(3.1)
	if meeting_model.speaker()!=7 or not meeting_model.line(1).contains("human override"):
		_fail("Stand-up alternates speakers")
		return
	meeting_model.tick(6.0)
	if meeting_model.active or meeting_model.completed!=1:
		_fail("Stand-up ends without leaving a conversation active")
		return
	if int(npc_cycles["print_visits"])<1 or int(npc_cycles["coffee_visits"])<1:
		_fail("Employee completes shared printer and coffee cycles")
		return
	for tick in range(500):
		engineering_people.call("_process",.1)
		services.call("_process",.1)
	if int(engineering_people.call("stats")["meetings_completed"])<1:
		_fail("Completed appliance round leads to a coordinated department stand-up")
		return
	meeting_model.begin(true)
	if not meeting_model.line(1).contains("access notice") or meeting_model.line(1).contains("safety review"):
		_fail("Late-shift stand-up reflects only public department notices")
		return
	meeting_model.reset()
	engineering_people.call("set_story_stage",4)
	var late_line:=str(engineering_people.call("observe",engineering_deck.to_global(Vector3(-5.3,1.15,5.65))))
	if not late_line.contains("internal matters") or not bool(engineering_people.call("stats")["offboarding"]):
		_fail("Employee remarks change when offboarding begins")
		return
	engineering_people.call("set_story_stage",-2)
	# Reset circulation before testing player-owned cycles independently.
	engineering_people.call("set_active",false)
	services.call("set_active",false)
	services.call("set_active",true)
	var counts:Dictionary=services.call("stats")
	var service_spec=preload("res://scripts/synaxis_office_services.gd")
	var print_at:Vector3=services.to_global(service_spec.PRINTER_USE)
	var coffee_at:Vector3=services.to_global(service_spec.COFFEE_USE)
	if not services.call("interact",print_at) or not services.call("interact",print_at):
		_fail("Office printer accepts local interaction and handles repeated input")
		return
	services.call("_process",3.1)
	if not str(services.call("prompt",print_at)).begins_with("Test page printed.") or services.call("prompt",coffee_at)!="Brew office coffee":
		_fail("Printed-page completion must not replace the coffee station's action")
		return
	if int(services.call("stats")["printed"])!=int(counts["printed"])+1 or not services.call("interact",coffee_at):
		_fail("Printer completes exactly one cycle; coffee station accepts local interaction")
		return
	services.call("_process",2.7)
	if int(services.call("stats")["brewed"])!=int(counts["brewed"])+1 or bool(services.call("stats")["stream"]):
		_fail("Coffee cycle finishes and stops the visible stream")
		return
	if not str(services.call("prompt",coffee_at)).begins_with("Coffee ready.") or services.call("prompt",print_at)!="Print test page":
		_fail("Coffee completion must not replace the printer's action")
		return
	services.call("_process",4.1)
	if services.call("prompt",coffee_at)!="Brew office coffee":
		_fail("Appliance completion copy must expire back to the local action")
		return
	engineering_people.call("set_active",true)
	var routine:Dictionary=engineering_people.call("stats")
	if int(routine["board_visits"])<1 or int(routine["chat_visits"])<1 or walker.get("_clipboard")==null:
		_fail("Department routine visits the task board and coworker with authored props")
		return
	var lab_stats:Dictionary=robotics_lab.call("lab_stats")
	var lab_static: Node3D=robotics_lab.call("static_bake_root")
	if lab_static==null or lab_static.get_child_count()<30 or int(lab_stats["articulated_elbows"])!=4:
		_fail("Robotics architecture must be separated from glazing and articulated units")
		return
	for prototype_id in ["CARETAKER_03","HARMONY_08"]:
		var robot: Node3D=robotics_lab.get_node_or_null(prototype_id)
		if robot==null or not robot.has_node("Torso/HeadGimbal") or not robot.has_node("Torso/ShoulderL/Elbow/Wrist") or not robot.has_node("HipR/Knee/Ankle"):
			_fail("Humanoid prototypes need independent articulated engineering pivots")
			return
		var robot_meshes:=robot.find_children("*","MeshInstance3D",true,false)
		if robot_meshes.size()<25 or robot_meshes.size()>90:
			_fail("Humanoid detail must remain bounded per rigid material group")
			return
		for robot_mesh: MeshInstance3D in robot_meshes:
			if robot_mesh.mesh==null or robot_mesh.gi_mode!=GeometryInstance3D.GI_MODE_DYNAMIC:
				_fail("Animated robot geometry must never be a static lightmap receiver")
				return
	if int(lab_stats["prototypes"])!=2 or int(lab_stats["barriers"])!=4 or not bool(lab_stats["active"]):
		_fail("Robotics lab has two articulated display prototypes and a closed collision bay")
		return
	var engineer_line:String=engineering_deck.call("observe_worker",engineering_deck.to_global(Vector3(3.8,1.15,4.45)))
	if not engineer_line.contains("Imani"):
		_fail("Robotics engineer has unmarked proximity dialogue")
		return
	engineering_deck.call("set_occupied",false)
	if bool(robotics_lab.call("lab_stats")["active"]):
		_fail("Robot demonstration stops when its floor is unoccupied")
		return
	var comic_deck:Node3D=office.get_node("Workfloor2")
	var cal:Node3D=comic_deck.get("_rage")
	comic_deck.call("set_occupied",true)
	cal.call("observe",comic_deck.to_global(Vector3(4,1.15,4)))
	cal.call("_process",1.8)
	var gag:Dictionary=cal.call("get_gag_state")
	if not gag["standing"] or not gag["keyboard"]:
		_fail("Office worker stands up and picks up keyboard")
		return
	cal.call("_process",.95)
	gag=cal.call("get_gag_state")
	if not gag["impact"] or absf(float(gag["monitor_tilt"]))<.2:
		_fail("Keyboard rage must visibly displace its own monitor")
		return
	cal.call("_process",3.0)
	cal.call("observe",comic_deck.to_global(Vector3(4,1.15,4)))
	if cal.call("get_gag_state")["performing"]:
		_fail("Office comedy is one-shot, not an endlessly looping distraction")
		return
	comic_deck.call("set_occupied",false)
	var procurement:Node3D=office.get_node("Workfloor4")
	var egg:Node3D=procurement.get_node("OfficeEasterEggs")
	procurement.call("set_occupied",true)
	var arthur_line:String=procurement.call("observe_worker",procurement.to_global(Vector3(-4,1.15,3.7)))
	if not arthur_line.contains("Arthur") or int(egg.call("get_egg_state")["prop_parts"])<6:
		_fail("Red stapler is a physical prop with nearby coworker dialogue")
		return
	procurement.call("observe_worker",procurement.to_global(Vector3(0,1.15,5)))
	var second_line:String=procurement.call("observe_worker",procurement.to_global(Vector3(-4,1.15,3.7)))
	if second_line==arthur_line or int(egg.call("get_egg_state")["visits"])!=2:
		_fail("Stapler dialogue changes on revisits, not every frame")
		return
	procurement.call("set_occupied",false)
	var leadership_stats: Dictionary=office.call("executive_floor_stats")
	if int(leadership_stats.get("executives",0))!=7 or not bool(leadership_stats.get("occupied",false)) or int(leadership_stats.get("colliders",0))<10:
		_fail("Executive level must have seven distinct staff and physical luxury furniture")
		return
	var leadership: Node3D=office.get_node("ExecutiveFloor")
	if float(leadership_stats["ceo_suite_area"])<=float(leadership_stats["other_office_area"]) or float(leadership_stats["balcony_area"])<19.0 or leadership.position.y<47.0 or office.get_node_or_null("CrownTerraceSlab")==null:
		_fail("Founder has largest private suite and collision-backed terrace at the tower crown")
		return
	var hr_line: String=leadership.call("staff_remark",leadership.to_global(Vector3(-5.6,1.15,3.65)),-2)
	if not hr_line.contains("Blaire Sterling") or not hr_line.contains("whole self") or leadership.call("staff_remark",leadership.to_global(Vector3(-5.6,1.15,3.65)),4)==hr_line:
		_fail("HR slogans vary with mission phase and actual proximity")
		return
	for level in [4,3,2,1,0]:
		var previous:int=office.get("_active_floor")
		player.global_position=office.to_global(Vector3(.9,previous*3.65+1.15,5))
		world.call("_opening_interact")
		menu.call("_choice","lift_floor_%d"%level)
		office.call("tick_lift",3.0,player)
		if int(office.get("_active_floor"))!=level:
			_fail("Lift returns to the ground-floor tutorial")
			return
	if bool(office.call("executive_floor_stats")["occupied"]):
		_fail("Executive actors and local lamps deactivate away from their floor")
		return
	if int(office.call("objective_stage",0))!=-2 or menu.call("is_open") or world.get("cash")!=before_severance:
		_fail("Office exploration does not advance the mission or alter the wallet")
		return
	var reserved:Node3D=office.get_node("FounderParking")
	var reserved_stats:Dictionary=reserved.call("stats")
	if not bool(reserved_stats["founder"]) or not bool(reserved_stats["static"]) or reserved_stats["plate"]!="SYNX1" or reserved.get_node_or_null("JetsonFounderR9/Coachwork/FrontClip")==null or reserved.get_node_or_null("FounderR9Collision")==null or world.get("cars").size()!=12:
		_fail("Founder R9 uses the authored vehicle and a physical bay without modifying save fleet indices")
		return
	if int(reserved_stats["staff_bays"])!=4 or int(reserved_stats["other_parked"])!=5 or not bool(reserved_stats["covered"]):
		_fail("Parking has covered leadership reserve and separate staff row without changing the active fleet")
		return
	for display in reserved.get("_parked"):
		if display.is_processing() or display.get_node_or_null("KestrelMonocoque")==null:
			_fail("Parked commuter displays must use authored models without runtime processing")
			return
	if not bool(office.get("_staff_exit_open")) or office.get_node("StaffExitDoor").visible or office.get_node_or_null("WorkfloorCapCollision")==null:
		_fail("Prologue opens a physical staff exit to the parking area and seals the fourth floor ceiling")
		return
	var guard_data=preload("res://scripts/synaxis_parking_dialogue.gd")
	var guard_position:Vector3=reserved.to_global(guard_data.ANCHOR+Vector3.UP*1.15)
	if not bool(reserved_stats["guard"]) or not bool(reserved_stats["booth"]) or office.call("parking_guard_reachable",office.to_global(Vector3(0,1.15,0))):
		_fail("Parking guard has local proximity and remains separate from lobby security")
		return
	player.global_position=guard_position
	world.call("_opening_interact")
	if not (menu.call("get_buttons") as Dictionary).has("guard_r9") or (menu.call("get_buttons") as Dictionary).has("guard_layoff"):
		_fail("Parking guard offers pre-dismissal topics without premature layoff dialogue")
		return
	menu.call("_choice","guard_r9")
	if menu.get("_guard_topic")!="guard_r9" or not (menu.call("get_buttons") as Dictionary).has("guard_back"):
		_fail("Guard answers selected question and supports returning to topic list")
		return
	menu.call("_unhandled_input", escape)
	if menu.get("screen")!="parking_guard" or not str(menu.get("_guard_topic")).is_empty() or not menu.call("get_buttons").has("guard_shift"):
		_fail("Escape from a parking guard reply must restore topics, not end the conversation")
		return
	menu.call("_choice","guard_shift")
	if world.get("progression").synaxis_contact!=1 or menu.get("_guard_contact")!=1:
		_fail("Talking about Marcus's history establishes a real persistent contact")
		return
	menu.call("_unhandled_input", b_event)
	if menu.get("screen")!="parking_guard" or not str(menu.get("_guard_topic")).is_empty() or (menu.call("get_buttons") as Dictionary).has("guard_followup"):
		_fail("Controller Back must restore guard topics without unlocking the post-dismissal check-in")
		return
	menu.call("_unhandled_input", b_event)
	if menu.call("is_open") or menu.get("_opening_stage")!=0 or world.get("cash")!=before_severance:
		_fail("Guard dialogue is optional and cannot advance the opening or change cash")
		return
	var staff: Dictionary=office.get("_staff")
	if staff.size()!=8 or not staff.has("reception"):
		_fail("HQ has eight authored staff plus the executive assistant")
		return
	for staff_id in staff:
		var employee: Node3D=staff[staff_id]
		var imported := bool(employee.call("imported_staff_ready"))
		var fallback_badge := employee.get_node_or_null("BreathingTorso/SynaxisEmployeeBadge")
		if (not imported and fallback_badge == null) or (imported and fallback_badge != null) or str(employee.get("display_name")).is_empty():
			_fail("Each employee has an identity and exactly one intended visual path")
			return
	var founder: Node3D=staff["jetson_wang"]
	var jacket: MeshInstance3D=founder.get_node_or_null("BreathingTorso/JacketSilhouette")
	if founder.get("outfit")!="executive_leather" or jacket==null or not jacket.material_override.normal_enabled or founder.get_node_or_null("BreathingTorso/MainZipperTrack")==null or founder.get_node_or_null("BreathingTorso/TieBlade")!=null:
		_fail("Jetson has signature textured leather outerwear, zipper details and no tie")
		return
	# Verify the lift display without moving the real mission or player.
	var display_probe=preload("res://scripts/synaxis_lift_transition.gd").new()
	root.add_child(display_probe)
	display_probe.call("begin",0,-1,"B1 IT","DROP OFF THE FOLDER")
	var floor_label:Label=display_probe.get("_floor_display")
	if floor_label.text!="↓  G":
		_fail("Descending from ground must show G and down arrow")
		return
	var car := display_probe.get_node_or_null("CabinPresentation") as TextureRect
	var car_view := car.get_child(0) as SubViewport if car != null else null
	var indicator: Label3D = car.get("_indicator") if car != null else null
	if car_view == null or indicator == null or indicator.text != floor_label.text or car.modulate.a > .01:
		_fail("Car view must prewarm behind the approaching doors with the physical indicator synchronized")
		return
	var ride_card: PanelContainer=display_probe.get_node("RideStatus")
	var ride_goal: Label=display_probe.get("_ride_goal")
	var ride_status: Label=display_probe.get("_ride_status")
	var ride_progress: ProgressBar=display_probe.get("_ride_progress")
	if car.get("_selected")!="B1" or not ride_goal.visible or not ride_goal.text.contains("DROP OFF THE FOLDER") or ride_card.get_index()<=car.get_index() or ride_status.text!="DOORS CLOSING" or ride_progress.value!=0.0:
		_fail("Selected destination lights the physical cabin legend and quest remains above the ride")
		return
	display_probe.call("advance",.42)
	if ride_status.text!="CAR IN TRANSIT":
		_fail("Lift reports transit only after closing")
		return
	if car.modulate.a < .99 or not display_probe.call("transfer_ready"):
		_fail("The authored car must mask the hidden floor transfer at full opacity")
		return
	display_probe.call("advance",3.0)
	if floor_label.text!="↓  B1" or indicator.text != floor_label.text or not display_probe.call("transfer_ready") or not display_probe.call("complete"):
		_fail("Lift display must reach B1 without changing staged transfer timing")
		return
	if ride_status.text!="DOORS OPENING" or not is_equal_approx(ride_progress.value,1.0):
		_fail("Arrival feedback reaches completed travel without altering transfer timing")
		return
	display_probe.call("reset")
	if car.visible or car_view.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		_fail("The inactive cabin must release viewport updates")
		return
	display_probe.call("begin",4,13,"14 / EXECUTIVE LEADERSHIP")
	if floor_label.text!="↑  5" or car.get("_selected")!="14" or ride_goal.visible:
		_fail("Display must use public floor numbering rather than internal indices")
		return
	display_probe.call("advance",3.0)
	if floor_label.text!="↑  14":
		_fail("Express ascent must show destination floor and up arrow")
		return
	display_probe.call("reset")
	display_probe.queue_free()
	var mika: Node3D=staff["mika"]
	var staff_line: String=office.call("update_staff_attention",-2,mika.global_position+Vector3.UP*1.15)
	if not staff_line.contains("Mika Torres") or not mika.call("get_staff_state")["attention"]:
		_fail("Nearby supervisor reacts without a modal menu")
		return
	if office.call("update_staff_attention",-2,office.to_global(Vector3(0,1.15,0)))!="" or mika.call("get_staff_state")["attention"]:
		_fail("Staff attention clears out of range")
		return
	var rooms=preload("res://scripts/synaxis_restrooms.gd")
	var washrooms=office.get_node_or_null("Restrooms")
	if not is_instance_valid(washrooms) or washrooms.find_children("*","CollisionShape3D",true,false).size()<10:
		_fail("Both washrooms must have physical walls and closed stalls")
		return
	var architecture = preload("res://scripts/synaxis_architecture.gd")
	var tiles := 0
	var plaster := 0
	for child in washrooms.get_children():
		if child is not MeshInstance3D:
			continue
		var view := child as MeshInstance3D
		if view.material_override==architecture.surface("Tile"):
			tiles+=1
			if absf(view.position.x)>2.30 or view.position.z<6.30 or view.position.z>9.71 or not is_equal_approx(view.position.y,.825):
				_fail("Washroom tile must stay on the interior face at wainscot height")
				return
		elif view.material_override==architecture.surface("Drywall"):
			plaster+=1
	if tiles!=9 or plaster!=8:
		_fail("Eight structural partitions and nine interior-only tile faces required")
		return
	if not str(office.call("restroom_encounter",office.to_global(Vector3(0,1.15,5.0)))).is_empty():
		_fail("Restroom encounters require crossing the entrance")
		return
	var correct_mat := Vector3(.90,1.15,5.0)
	var opposite_mat := Vector3(-.90,1.15,5.0)
	var correct_copy := str(office.call("_lift_hint",-1,correct_mat))
	var opposite_copy := str(office.call("_lift_hint",-1,opposite_mat))
	var above_copy := str(office.call("_lift_hint",-1,Vector3(0,4.80,5.0)))
	if not correct_copy.contains("Select B1 IT from this call mat") or correct_copy.contains("0 m") or not opposite_copy.contains("Use the center or RIGHT / DOWN") or not above_copy.contains("Follow the marked aisle"):
		_fail("Elevator guidance must distinguish the goal mat, the opposite mat and another elevation")
		return
	var correct_options: Array = office.call("lift_options",office.to_global(correct_mat),-1)
	var opposite_options: Array = office.call("lift_options",office.to_global(opposite_mat),-1)
	if not correct_options.any(func(row):return row["floor"]==-1) or opposite_options.any(func(row):return row["floor"]==-1):
		_fail("Elevator landing copy must agree with the actual directional floor filters")
		return
	for id in [rooms.MEN,rooms.WOMEN]:
		var prefix: String = str(id).capitalize()
		var basin := washrooms.get_node_or_null(prefix+"BasinCollision") as StaticBody3D
		var mirror := washrooms.get_node_or_null(prefix+"MirrorFrame") as MeshInstance3D
		var drain := washrooms.get_node_or_null(prefix+"Drain") as MeshInstance3D
		if basin==null or mirror==null or drain==null:
			_fail("Both wash stations need a physical basin, mounted mirror and drain")
			return
		var basin_shape := (basin.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if not basin_shape.size.is_equal_approx(rooms.BASIN_SIZE) or not is_equal_approx(basin.position.y+basin_shape.size.y*.5,rooms.BASIN_RIM_HEIGHT) or not is_equal_approx(absf(basin.position.x)+basin_shape.size.x*.5,rooms.WALL_INSIDE_X) or drain.position.y>=rooms.BASIN_RIM_HEIGHT:
			_fail("Basin must have a real recess, human-scale rim and wall attachment")
			return
		if not is_equal_approx(absf(mirror.position.x)+(mirror.mesh as BoxMesh).size.x*.5,rooms.WALL_INSIDE_X):
			_fail("Mirror frame must reach the physical wall")
			return
	if washrooms.position!=rooms.OFFSET or washrooms.get_node("ExtractorHaze").emitting:
		_fail("Restrooms must be perimeter rooms and haze must not leak into lift corridor")
		return
	var ground_lift:=office.get_node_or_null("LiftFrontage")
	if ground_lift==null or ground_lift.find_children("*","CollisionShape3D",true,false).size()!=3:
		_fail("Ground lift must have a recognizable collision-backed shaft frontage")
		return
	if office.call("lift_direction",office.to_global(Vector3(.65,1.15,4.35)))!=-1 or office.call("lift_direction",office.to_global(Vector3(-.65,1.15,4.35)))!=1:
		_fail("Visible elevator call area must be usable on approach")
		return
	for route in [[0,-1],[0,13],[-1,0],[13,0]]:
		var pad:Vector2=office.call("lift_goal_pad",route[0],route[1])
		if not is_equal_approx(pad.y,5.0) or not is_equal_approx(pad.x,.90 if route[1]<route[0] else -.90):
			_fail("Elevator objective marker must target the correct physical call mat")
			return
	if office.call("lift_direction",office.to_global(Vector3(0,1.15,5)))!=0 or not str(office.call("_lift_hint",-1,Vector3(0,1.15,5))).contains("RIGHT / DOWN"):
		_fail("Neutral space between elevator mats must guide the player without choosing a direction")
		return
	for id in [rooms.MEN,rooms.WOMEN]:
		player.global_position=washrooms.to_global(rooms.CENTERS[id])
		world.call("_process",0.0)
		if not (menu.call("get_buttons") as Dictionary).has("restroom_leave") or menu.get("_restroom_id")!=id:
			_fail("Entering each actual restroom triggers its distinct scene")
			return
		menu.call("_choice","restroom_leave")
		world.call("_process",0.0)
		if menu.call("is_open") or int(office.call("objective_stage",0))!=-2 or world.get("cash")!=before_severance:
			_fail("Restroom scene is optional, once per visit and cannot affect mission or wallet")
			return
	var breakroom_hq=preload("res://scripts/synaxis_office.gd")
	# Validate zones against actual campus coordinates, including outside space.
	for sample in [
		[Vector3(0,1.15,-9),0,false,false,"SYNAXIS_LOBBY"],
		[Vector3(2.5,1.15,2.5),0,false,false,"SYNAXIS_OFFICE"],
		[breakroom_hq.BREAKROOM_POINT,0,false,false,"SYNAXIS_FACILITIES"],
		[Vector3(-6.95,1.15,-2.15),0,false,false,"SYNAXIS_FACILITIES"],
		[Vector3(0,-2.5,4),-1,false,false,"SYNAXIS_BASEMENT"],
		[Vector3(0,1.15,5),0,false,true,"SYNAXIS_LIFT"],
		[Vector3(-9.5,1.15,18),0,true,false,"SYNAXIS_PARKING"],
		[Vector3(-9.5,1.15,18),0,false,false,""],
		[Vector3(10,13*3.65+1.15,-5),13,false,false,"SYNAXIS_PARKING"],
		[Vector3(40,1.15,40),0,true,false,""]]:
		if breakroom_hq.acoustic_zone(sample[0],sample[1],sample[2],sample[3])!=sample[4]:
			_fail("Chapter acoustic zone mismatch: "+str(sample))
			return
	var saved_audio_position:Vector3=player.global_position
	player.global_position=office.to_global(breakroom_hq.BREAKROOM_POINT)
	world.call("_update_opening_audio")
	var opening_audio:Node=world.get_node("WorldAudio")
	var audio_stats:Dictionary=opening_audio.call("get_audio_stats")
	var mix=preload("res://scripts/audio_mix.gd")
	var reverb:=AudioServer.get_bus_effect(AudioServer.get_bus_index(mix.ROOM_EFFECTS),0) as AudioEffectReverb
	if not audio_stats["inside"] or audio_stats["room_kind"]!="SYNAXIS_FACILITIES" or reverb==null or not is_equal_approx(reverb.wet,.20):
		_fail("Opening listener must apply the recovered room-specific reverb")
		return
	player.global_position=saved_audio_position
	opening_audio.call("reset_foot_tracking")
	world.call("_update_opening_audio")
	for id in ["BreakroomFront0Collision","BreakroomFront1Collision","BreakroomDoorHeaderCollision"]:
		if not office.has_node(id):
			_fail("Breakroom must have collision-backed room separation")
			return
	if office.call("breakroom_reachable",office.to_global(Vector3(-4.2,1.15,5.90))):
		_fail("Breakroom party cannot trigger through the corridor wall")
		return
	if not office.call("breakroom_reachable",office.to_global(breakroom_hq.BREAKROOM_POINT)):
		_fail("Breakroom encounter must still work inside the doorway")
		return
	var lift_arrows := office.find_children("ElevatorFloorDirection*","MeshInstance3D",false,false)
	if lift_arrows.size()!=4:
		_fail("Desk 04 and main aisle need physical elevator direction cues")
		return
	var primary_arrow := lift_arrows[0] as MeshInstance3D
	var arrow_quad := primary_arrow.mesh as QuadMesh
	var arrow_material := primary_arrow.material_override as StandardMaterial3D
	if arrow_quad == null or not arrow_quad.size.is_equal_approx(Vector2(.70,.70)) or arrow_material == null or arrow_material.albedo_texture != preload("res://assets/synaxis/elevator_floor_arrow.svg") or arrow_material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
		_fail("Elevator arrows must share their authored 70 cm transparent decal resources")
		return
	var arrow_positions: Array[Vector3] = [Vector3(2.15,.018,-.15),Vector3(2.15,.018,2.55),Vector3(3.10,.018,4.55),Vector3(1.70,.018,4.55)]
	for index in range(arrow_positions.size()):
		var arrow := lift_arrows[index] as MeshInstance3D
		var direction := Vector3.BACK if index<2 else Vector3.LEFT
		# Texture tip faces down in UV, which is the quad's local -Y.
		if arrow.mesh != arrow_quad or arrow.material_override != arrow_material or arrow.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not arrow.position.is_equal_approx(arrow_positions[index]) or not (arrow.basis * Vector3.DOWN).is_equal_approx(direction):
			_fail("Elevator arrow %d lost its shared resources, flush position or approach heading" % index)
			return
	player.global_position=office.to_global(breakroom_hq.BREAKROOM_POINT)
	world.call("_opening_interact")
	var party_sign := office.get_node_or_null("AppreciationDayDisplay/Inscription") as Label3D
	if not (menu.call("get_buttons") as Dictionary).has("breakroom_photo") or party_sign == null or not party_sign.text.contains("TALENT APPRECIATION DAY") or not office.has_node("AppreciationDayDisplay/Housing"):
		_fail("Optional breakroom party requires actual in-world proximity and branded decor")
		return
	menu.call("_choice","breakroom_decline")
	menu.call("_choice","breakroom_leave")
	if menu.call("is_open") or not office.get("_breakroom_seen") or menu.get("_opening_stage")!=0 or world.get("cash")!=before_severance:
		_fail("Optional party cannot alter mission stage or wallet")
		return
	world.call("_opening_interact")
	if menu.call("is_open"):
		_fail("Party cannot be replayed repeatedly in the same prologue")
		return
	player.global_position = office.call("point",0)
	world.call("_opening_interact")
	if menu.call("is_open") or office.call("errand_complete"):
		_fail("IT alert cannot be opened before collecting the folder")
		return
	player.global_position=office.call("point",-2)
	world.call("_opening_interact")
	if int(office.call("objective_stage",0))!=-1 or office.get("_folder_desk").visible:
		_fail("Folder pickup updates objective and removes desk prop")
		return
	world.call("_opening_interact")
	if office.call("errand_complete") or menu.get("screen")!="workstation":
		_fail("Desk terminal must be optional and cannot hand over folder remotely")
		return
	var terminal_data=preload("res://scripts/synaxis_workstation.gd")
	if ClassDB.class_has_method(&"Button", &"add_theme_sound_override"):
		var tabs: Dictionary = menu.call("get_buttons")
		var access: Button = tabs["terminal_access"]
		var legacy_click := menu.get_node("OriginalMenuSelect") as AudioStreamPlayer
		var ui_bus := AudioServer.get_bus_index("NightGridUI")
		if ui_bus < 0 or ProjectSettings.get_setting("audio/buses/gui_theme_bus") != "NightGridUI" or not access.call(&"has_theme_sound_override", &"pressed_sound") or tabs["terminal_inbox"].call(&"has_theme_sound_override", &"pressed_sound") or tabs["terminal_leave"].call(&"has_theme_sound_override", &"pressed_sound"):
			_fail("Native press sound must belong only to enabled workstation page tabs on the UI bus")
			return
		var old_sfx: float = menu.get_settings()["sfx_volume"]
		menu.call("update_setting", "sfx_volume", 0.0)
		if not AudioServer.is_bus_mute(ui_bus):
			_fail("SFX mute must also mute native GUI theme audio")
			return
		menu.call("update_setting", "sfx_volume", old_sfx)
		legacy_click.stop()
		access.call(&"press")
		if legacy_click.playing:
			_fail("A native workstation tab press must not double-play the legacy click")
			return
	else:
		menu.call("_choice", "terminal_access")
	if menu.get("_terminal_tab")!="access" or terminal_data.page("access",false).has("rows"):
		_fail("Unverified workstation must not expose restricted access records")
		return
	menu.call("_choice","terminal_ticket")
	menu.call("_choice","terminal_leave")
	if menu.call("is_open") or int(office.call("objective_stage",0))!=-1:
		_fail("Leaving cubicle terminal returns to unchanged errand")
		return
	player.global_position=office.to_global(Vector3(.9,1.15,5))
	world.call("_process",0.0)
	var goal_label: Label=office.get("_quest_goal")
	var route_label: Label=office.get("_quest_route")
	if not goal_label.text.contains("DROP OFF THE FOLDER") or not route_label.text.contains("B1 IT") or goal_label.get_parent().get_parent().anchor_right!=1.0:
		_fail("Chapter quest tracker must show the active goal and destination top right")
		return
	world.call("_opening_interact")
	var goal_button: Button=(menu.call("get_buttons") as Dictionary).get("lift_floor_-1")
	if goal_button==null or not goal_button.text.contains("QUEST DESTINATION"):
		_fail("Elevator recommends the actual quest floor")
		return
	goal_button.pressed.emit()
	office.call("tick_lift",3.0,player)
	var basement:Node3D=office.get_node("BasementIT")
	var bstats:Dictionary=basement.call("basement_stats")
	if int(office.get("_active_floor"))!=-1 or int(bstats["racks"])!=20 or not bool(bstats["hum"]):
		_fail("IT handoff requires real basement lift travel, twenty racks and local ambient hum")
		return
	world.call("_physics_process",0.0)
	if int(office.get("_active_floor"))!=-1 or office.to_local(player.global_position).y>0.0:
		_fail("Basement must not activate the ground-level fall recovery")
		return
	player.global_position=office.call("point",-1)
	world.call("_opening_interact")
	if not office.call("errand_complete") or not office.get("_folder_desk").visible or world.get("cash")!=before_severance:
		_fail("Actual IT handoff must precede alert without changing wages")
		return
	world.call("_opening_interact")
	menu.call("_choice","opening_inspect")
	menu.call("_choice","terminal_open")
	if menu.get("screen")!="workstation" or menu.get("_terminal_tab")!="access" or terminal_data.page("access",true)["rows"].size()!=5:
		_fail("Verified IT review exposes the three exports and executive exception")
		return
	menu.call("_choice","terminal_leave")
	if menu.get("screen")!="opening" or int(menu.get("_opening_stage"))!=1:
		_fail("Closing IT terminal preserves review stage")
		return
	menu.call("_choice","opening_brief")
	if menu.call("is_open"):
		_fail("Executive briefing requires walking to office")
		return
	player.global_position=office.to_global(Vector3(-.9,1.15-3.65,5))
	world.call("_opening_interact")
	menu.call("_choice","lift_floor_0")
	office.call("tick_lift",3.0,player)
	if int(office.get("_active_floor"))!=0 or bool(basement.call("basement_stats")["hum"]):
		_fail("Returning to ground floor stops server-room ambient audio")
		return
	player.global_position=office.to_global(Vector3(-.9,1.15,5))
	world.call("_opening_interact")
	menu.call("_choice","lift_floor_13")
	office.call("tick_lift",3.0,player)
	if int(office.get("_active_floor"))!=13:
		_fail("Executive briefing permits direct express travel to the crown")
		return
	player.global_position = office.call("point",2)
	world.call("_opening_interact")
	menu.call("_choice","opening_phone")
	var assistant: Node3D = office.get("_assistant")
	if staff["jetson_wang"].call("get_staff_state")["beat"]!=1:
		_fail("CEO performance follows the staged executive briefing")
		return
	if not is_instance_valid(assistant) or not assistant.get("_on_call") or not assistant.get("_phone").visible:
		_fail("Visible assistant speakerphone performance during Mandarin beat")
		return
	menu.call("_choice","opening_hangup")
	if assistant.get("_on_call") or assistant.get("_phone").visible:
		_fail("Hanging up clears the prop and phone pose")
		return
	if not (menu.call("get_buttons") as Dictionary).has("notes_open"):
		_fail("Executive report choice should allow review of actual interview notes")
		return
	menu.call("_choice","notes_open")
	menu.call("_choice","notes_back")
	if menu.get("screen")!="opening" or int(menu.get("_opening_stage"))!=2 or int(menu.get("_briefing_beat"))!=2:
		_fail("Reviewing interview notes cannot replay or advance the briefing")
		return
	menu.call("_choice","opening_security")
	if menu.get("_opening_report")!="opening_security":
		_fail("Security escalation has its own response")
		return
	menu.call("_choice","opening_read_notice")
	player.global_position = office.call("point",4)
	world.call("_opening_interact")
	if not (menu.call("get_buttons") as Dictionary).has("opening_exit_accept") or not (menu.call("get_buttons") as Dictionary).has("opening_exit_decline"):
		_fail("Exit interview presents both feedback choices")
		return
	menu.call("_choice","opening_accept")
	if not menu.call("is_open") or world.get("cash")!=before_severance:
		_fail("Cannot collect severance before offboarding")
		return
	menu.call("_choice","opening_exit_decline")
	for next_floor in [4,3,2,1,0]:
		player.global_position=office.to_global(Vector3(.9,int(office.get("_active_floor"))*3.65+1.15,5))
		world.call("_opening_interact")
		menu.call("_choice","lift_floor_%d"%next_floor)
		office.call("tick_lift",3.0,player)
		if int(office.get("_active_floor"))!=next_floor:
			_fail("Offboarding returns through the lift to reception")
			return
	player.global_position = office.call("point",5)
	world.call("_opening_interact")
	if menu.get("_opening_exit")!="opening_exit_decline":
		_fail("Declining exit interview has distinct response")
		return
	if not (menu.call("get_buttons") as Dictionary).has("opening_accept"):
		_fail("Final notice must expose QuotaDrop acceptance")
		return
	menu.call("_choice","opening_accept")
	var headquarters = preload("res://scripts/synaxis_office.gd")
	if not office.call("exit_active") or office.call("objective_stage",5)!=6 or world.get("cash")!=before_severance:
		_fail("Final notice starts physical property return without crediting severance")
		return
	world.call("_accept_opening")
	if world.get("cash")!=before_severance:
		_fail("Cannot bypass equipment return")
		return
	world.call("_opening_interact")
	if office.call("objective_stage",5)!=7 or not office.get("_returned_kit").visible or not office.get("_personal_bag").visible:
		_fail("Equipment return visibly deposits company property and makes personal belongings available")
		return
	player.global_position=office.call("point",7)
	world.call("_opening_interact")
	if office.call("objective_stage",5)!=8 or opening_visual.get("corporate_attire") or not bool(office.get("_gate_open")):
		_fail("Collecting belongings restores clothing and opens the public exit")
		return
	world.call("_accept_opening")
	if world.get("cash")!=before_severance:
		_fail("Severance remains pending until the player walks outside")
		return
	player.global_position=office.call("point",8)
	world.call("_accept_opening")
	world.call("_accept_opening")
	if world.get("_opening_office")!=null or player.global_position.distance_to(headquarters.ENTRY)>.01 or world.get("city_details").call("synaxis_headquarters")!=office:
		_fail("Office exit retains the real headquarters and places player at public entrance")
		return
	if opening_visual.get("corporate_attire") or opening_visual.get("skeleton")!=opening_rig:
		_fail("Offboarding restores personal clothing without replacing the rig")
		return
	if world.get("cash") != before_severance+75 or not world.get("courier_mission").gig_economy or menu.call("is_open"):
		_fail("Opening credits severance once and enables real QuotaDrop work")
		return
	if office.get_node_or_null("CorporatePropaganda")!=propaganda:
		_fail("Propaganda is permanent headquarters dressing, not a tutorial overlay")
		return
	world.call("_toggle_interior")
	if not str(world.get("notification")).contains("Public lobby open") or world.get("_opening_office")!=null:
		_fail("HQ has a public lobby, not a second prologue")
		return
	player.global_position=office.to_global(headquarters.LOBBY_CHECKPOINT)
	world.call("_toggle_interaction")
	if not str(world.get("notification")).contains("Badge access revoked") or not is_instance_valid(office.get_node_or_null("SecurityGateCollision")):
		_fail("Restricted office remains physically secured at the public checkpoint")
		return
	if bool(office.get("_staff_exit_open")) or not office.get_node("StaffExitDoor").visible:
		_fail("Offboarding revokes the parking-side staff entrance")
		return
	player.global_position=guard_position
	world.call("_toggle_interaction")
	if not menu.get("_guard_former") or not (menu.call("get_buttons") as Dictionary).has("guard_access") or not (menu.call("get_buttons") as Dictionary).has("guard_layoff"):
		_fail("Permanent guard recognizes revoked badge after offboarding")
		return
	menu.call("_choice","guard_layoff")
	if menu.get("_guard_topic")!="guard_layoff" or not guard_data.reply("guard_layoff",true).contains("access-revocation"):
		_fail("Former employee can ask about dismissal without restoring access")
		return
	menu.call("_choice","guard_back")
	if not (menu.call("get_buttons") as Dictionary).has("guard_followup") or not str(world.call("_journal_context")["synaxis_contact"]).contains("A FAMILIAR FACE"):
		_fail("Former employee with introduction receives optional check-in")
		return
	menu.call("_choice","guard_followup")
	if world.get("progression").synaxis_contact!=2 or world.get("cash")!=before_severance+75:
		_fail("Check-in completes without granting money or access")
		return
	menu.call("_choice","guard_back")
	menu.call("_choice","guard_followup")
	if world.get("progression").synaxis_contact!=2:
		_fail("Repeated check-in is idempotent")
		return
	menu.call("_choice","guard_leave")
	world.call("_update_hud")
	if not str(world.get("hud_prompt").text).contains("Talk to Marcus Vale"):
		_fail("Local guard interaction has discoverable contextual prompt after prologue")
		return
	menu.call("open_journal",world.call("_journal_context"))
	if not (menu.call("get_buttons") as Dictionary).has("synaxis_waypoint"):
		_fail("Synaxis has a persistent return waypoint")
		return
	menu.call("hide_for_game")
	var order = world.get("courier_mission")
	var restaurants: Node = world.get("venue_system")
	restaurants.call("set_hour",5.0)
	player.global_position = order.target()
	world.call("_toggle_interaction")
	if order.has_package():
		_fail("Closed kitchen cannot hand over a new order")
		return
	restaurants.call("set_hour",19.25)
	world.call("_toggle_interaction")
	if not order.has_package():
		_fail("Explicit on-foot pickup at actual restaurant")
		return
	var courier_visual: Node3D = player.get("visual")
	var bag: Node3D = courier_visual.get("_meal_bag")
	if not is_instance_valid(bag) or not bag.visible:
		_fail("Collected meal must appear as the actual reusable held bag")
		return
	var opening_save: Dictionary = world.call("_capture_snapshot")
	if int(opening_save["progression"].get("synaxis_contact",0))!=2:
		_fail("Contact completion must serialize")
		return
	var contact_ledger=preload("res://scripts/progression_ledger.gd")
	var legacy_contact:Dictionary=opening_save["progression"].duplicate(true)
	legacy_contact.erase("synaxis_contact")
	var restored_contact=contact_ledger.new()
	if not restored_contact.restore(opening_save["cash"],legacy_contact) or restored_contact.synaxis_contact!=0:
		_fail("Old progression saves restore with no prior introduction")
		return
	legacy_contact["synaxis_contact"]=3
	if contact_ledger.valid_snapshot(legacy_contact):
		_fail("Out-of-range contact state must be rejected")
		return
	legacy_contact["synaxis_contact"]=2
	legacy_contact["receipts"].erase(opening.RECEIPT)
	if contact_ledger.valid_snapshot(legacy_contact):
		_fail("Check-in completion requires actual severance receipt")
		return
	world.get("progression").synaxis_contact=0
	world.get("courier_mission").gig_economy = false
	world.call("_apply_snapshot",opening_save)
	if not world.get("courier_mission").gig_economy or world.get("cash") != before_severance+75 or world.get("progression").synaxis_contact!=2:
		_fail("Opening economy survives save restore")
		return
	if not bag.visible or courier_visual.get("_meal_bag")!=bag:
		_fail("Restored meal must reuse the same held bag")
		return
	player.global_position = order.target()
	var order_pay: int = order.payout()
	world.call("_toggle_interaction")
	if order.has_package() or bag.visible or world.get("cash")!=before_severance+75+order_pay:
		_fail("Physical handoff removes bag and pays actual order exactly once")
		return
	menu.call("hide_for_game")
	menu.call("open_sampler_practice",1)
	var rehearsal=menu.get("_rhythm")
	var feedback:Label=menu.get("_rhythm_status")
	if not feedback.text.contains("GET READY") or not feedback.text.contains("0 / 6 needed"):
		_fail("Rhythm HUD must show ready state and pass target")
		return
	rehearsal.advance(rehearsal.target_time()-rehearsal.elapsed)
	rehearsal.strike((int(rehearsal.pattern[rehearsal.index])+1)%3)
	menu.call("_refresh_rhythm")
	if not feedback.text.contains("WRONG PAD"):
		_fail("Incorrect pad feedback missing")
		return
	rehearsal.advance(rehearsal.target_time()-rehearsal.elapsed+rehearsal.hit_window+.01)
	menu.call("_refresh_rhythm")
	if not feedback.text.contains("MISSED"):
		_fail("Missed beat feedback missing")
		return
	rehearsal.advance(rehearsal.target_time()-rehearsal.elapsed)
	rehearsal.strike(rehearsal.pattern[rehearsal.index])
	menu.call("_refresh_rhythm")
	if not feedback.text.contains("ON BEAT") or not feedback.text.contains("1 / 6 needed"):
		_fail("Successful hit feedback missing")
		return
	rehearsal.advance(60.0)
	menu.call("_refresh_rhythm")
	if not feedback.text.contains("TRY ANOTHER SET") or not feedback.text.contains("need 6") or not menu.get("_rhythm_claim").disabled:
		_fail("Failed set must expose target and keep claim disabled")
		return
	menu.call("hide_for_game")
	print("MENU_GAMEPAD_SMOKE PASS: action_count=", input_spec.ACTIONS.size(),
		" / settings saved / pause & focus / controller context / title confirmation")
	quit(0)
