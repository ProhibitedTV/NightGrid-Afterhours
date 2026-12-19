extends Node
## Live title camera uses the existing paused playable world, not a second city.
## Only the visual clock, camera, streaming focus and temporary fog are touched.
const ORIGIN = Vector3(-87.0, 0.0, 87.0)
const SHOT = Vector3(0.20, 1.75, -10.6)
const LOOK = Vector3(1.25, 2.25, 6.5)
const CYCLE_SECONDS = 240.0
const RoadCarVisual = preload("res://scripts/road_car_visual.gd")
const Alley = preload("res://scripts/brickwater_alley.gd")
# Nose toward camera, on screen right (camera faces +Z). Keep the corridor
# walls, workshop entrance and fixed street props clear.
const R9_POSITION = Vector3(-0.65, Alley.FLOOR_Y - RoadCarVisual.GROUND, -3.0)
const R9_YAW = 0.26
const NeonFaults = preload("res://scripts/title_neon_faults.gd")
const CONTACT_SHADOW = preload("res://shaders/vehicle_contact_shadow.gdshader")
var active := false
var motion_enabled := true
var _world: Node3D
var _camera: Camera3D
var _previous_camera: Camera3D
var _clock: Node
var _city: Node
var _hud: CanvasLayer
var _environment: Environment
var _neon := NeonFaults.new()
var _r9: Node3D
var _steam: CPUParticles3D
var _saved_steam_process := Node.PROCESS_MODE_INHERIT
var _saved_steam_speed := 1.0
var _fog: FogVolume
var _fog_material: FogMaterial
var _saved_hour := 0.0
var _saved_day := 0
var _saved_hud := true
var _saved_volumetric := false
var _saved_fog_length := 64.0
var _restore_focus := Vector3.ZERO
var _elapsed := 0.0
var _clock_tick := 0.0

func begin(world: Node3D, animate: bool, allow_headless: bool = false) -> bool:
	if active:
		set_motion_enabled(animate)
		return true
	if not is_instance_valid(world) or not get_tree().paused:
		return false
	if DisplayServer.get_name() == "headless" and not allow_headless:
		return false
	# Don't stream away a loaded interior or the opening office set.
	if is_instance_valid(world.get("_opening_office")) or bool(world.get("interiors").call("is_inside")) or is_instance_valid(world.get("current_car")) or is_instance_valid(world.get("current_transit")):
		return false
	_world = world
	_city = world.get("city_details")
	_clock = world.get("day_night")
	_previous_camera = world.get_viewport().get_camera_3d()
	_hud = world.get_node_or_null("HUD") as CanvasLayer
	var world_env: WorldEnvironment = world.get("world_environment")
	var actor: Node3D = world.call("_actor")
	if not is_instance_valid(_city) or not is_instance_valid(_clock) or not is_instance_valid(_previous_camera) or not is_instance_valid(actor) or world_env == null:
		return false
	_environment = world_env.environment
	_saved_hour = float(_clock.get("hour"))
	_saved_day = int(_clock.get("day_index"))
	_saved_volumetric = _environment.volumetric_fog_enabled
	_saved_fog_length = _environment.volumetric_fog_length
	_restore_focus = actor.global_position
	motion_enabled = animate
	process_mode = Node.PROCESS_MODE_ALWAYS
	_city.call("set_focus", ORIGIN)
	var alley: Node3D = _city.find_child("BrickwaterServiceAlley", true, false) as Node3D
	if not is_instance_valid(alley):
		_city.call("set_focus", _restore_focus)
		return false
	_world.get("street_lights").call("set_focus", ORIGIN)
	_neon.attach(alley)
	_camera = Camera3D.new()
	_camera.name = "TitleAlleyCamera"
	_camera.fov = 70.0
	_camera.near = 0.08
	_camera.far = 720.0
	_world.add_child(_camera)
	_camera.global_position = ORIGIN + SHOT
	_camera.look_at(ORIGIN + LOOK)
	_camera.make_current()
	_r9 = RoadCarVisual.new()
	_r9.name = "TitleCinderR9"
	_r9.call("configure_title_display", Color("9c2338"))
	_world.add_child(_r9)
	_r9.global_position = ORIGIN + R9_POSITION
	_r9.rotation.y = R9_YAW
	# Use the gameplay underbody occlusion material against the exact floor.
	var shadow := MeshInstance3D.new()
	shadow.name = "TitleRoadContactOcclusion"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.95, 3.6)
	shadow.mesh = plane
	var shadow_material := ShaderMaterial.new()
	shadow_material.shader = CONTACT_SHADOW
	shadow.material_override = shadow_material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = RoadCarVisual.GROUND + 0.009
	_r9.add_child(shadow)
	# Reuse the actual authored drain plume rather than add another emitter.
	_steam = alley.get_node_or_null("StreetAtmosphere/DrainSteam") as CPUParticles3D
	if is_instance_valid(_steam):
		_saved_steam_process = _steam.process_mode
		_saved_steam_speed = _steam.speed_scale
		_steam.process_mode = Node.PROCESS_MODE_ALWAYS
		_steam.speed_scale = 0.75 if motion_enabled else 0.0
	if _hud != null:
		_saved_hud = _hud.visible
		_hud.hide()
	# Local volumetrics only on Forward+. Respect the existing fog option.
	if RenderingServer.get_current_rendering_method() == "forward_plus" and _environment.fog_enabled:
		_environment.volumetric_fog_enabled = true
		_environment.volumetric_fog_length = 36.0
		_fog = FogVolume.new()
		_fog.name = "TitleAlleyMist"
		_fog.size = Vector3(3.3, 2.4, 11.0)
		_fog_material = FogMaterial.new()
		_fog_material.density = 0.07
		_fog_material.albedo = Color("b1c1cb")
		var noise := FastNoiseLite.new()
		noise.frequency = 0.10
		var texture := NoiseTexture3D.new()
		texture.width = 32
		texture.height = 32
		texture.depth = 32
		texture.noise = noise
		texture.seamless = true
		_fog_material.density_texture = texture
		_fog.material = _fog_material
		_world.add_child(_fog)
		_fog.global_position = ORIGIN + Vector3(0.2, 1.3, 3.8)
	_elapsed = 0.0
	_clock_tick = 0.0
	active = true
	_set_visual_hour(22.1)
	_neon.apply(0.0, 1.0 - float(_clock.call("daylight_amount")), motion_enabled)
	set_process(motion_enabled)
	return true

# A title UI refresh must not rebuild the camera, car or streamed alley.
# Freeze in place, restore steady neon, and resume from the same visual time.
func set_motion_enabled(value: bool) -> void:
	if motion_enabled == value:
		return
	motion_enabled = value
	if not active:
		return
	if is_instance_valid(_steam):
		_steam.speed_scale = 0.75 if value else 0.0
	_neon.apply(_elapsed, 1.0 - float(_clock.call("daylight_amount")), value)
	set_process(value)

func _set_visual_hour(hour: float) -> void:
	_clock.call("set_hour", hour)
	if is_instance_valid(_r9):
		_r9.call("set_title_display_hour", hour)
	_world.get("venue_system").call("set_hour", hour)
	_world.get("civic_services").call("set_hour", hour)

func _process(delta: float) -> void:
	if not active or not motion_enabled:
		return
	_elapsed = fposmod(_elapsed + minf(delta, 0.1), CYCLE_SECONDS)
	var cycle := _elapsed * TAU / CYCLE_SECONDS
	_camera.global_position = ORIGIN + SHOT + Vector3(sin(cycle * 3.0) * 0.16, sin(cycle * 2.0) * 0.035, sin(cycle) * 0.12)
	_camera.look_at(ORIGIN + LOOK)
	if is_instance_valid(_fog):
		_fog.global_position = ORIGIN + Vector3(0.2 + sin(cycle * 5.0) * 0.36, 1.3, 3.8 + sin(cycle * 3.0) * 0.8)
		_fog_material.density = 0.07 + sin(cycle * 4.0) * 0.018
	_clock_tick += delta
	if _clock_tick >= 0.25:
		_clock_tick = 0.0
		_set_visual_hour(fposmod(22.1 + _elapsed * 24.0 / CYCLE_SECONDS, 24.0))
	_neon.apply(_elapsed, 1.0 - float(_clock.call("daylight_amount")), motion_enabled)

func finish() -> void:
	_finish(true)

func _finish(detach_now: bool) -> void:
	if not active:
		return
	active = false
	set_process(false)
	_neon.detach(1.0 - float(_clock.call("daylight_amount")))
	if is_instance_valid(_steam):
		_steam.speed_scale = _saved_steam_speed
		_steam.process_mode = _saved_steam_process
		_steam = null
	if is_instance_valid(_r9):
		_r9.hide()
		if detach_now:
			_world.remove_child(_r9)
		_r9.queue_free()
		_r9 = null
	if is_instance_valid(_fog):
		_fog.hide()
		if detach_now:
			_world.remove_child(_fog)
		_fog.queue_free()
		_fog = null
	if is_instance_valid(_environment):
		_environment.volumetric_fog_enabled = _saved_volumetric
		_environment.volumetric_fog_length = _saved_fog_length
	if is_instance_valid(_world) and is_instance_valid(_city):
		_city.call("set_focus", _restore_focus)
		_world.get("street_lights").call("set_focus", _restore_focus)
		_clock.set("day_index", _saved_day)
		_set_visual_hour(_saved_hour)
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	if is_instance_valid(_camera):
		if detach_now:
			_world.remove_child(_camera)
		_camera.queue_free()
		_camera = null
	if is_instance_valid(_hud):
		_hud.visible = _saved_hud

func _exit_tree() -> void:
	# During scene shutdown the world is traversing its children. Queue the
	# props for release without mutating that list. Normal menu transitions
	# still detach synchronously so gameplay never sees the preview.
	if active and is_instance_valid(_world) and not _world.is_queued_for_deletion():
		_finish(false)
