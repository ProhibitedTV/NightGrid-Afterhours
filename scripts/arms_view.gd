extends TextureRect
## One redraw per selection. The inspection camera never renders the city.
const Gear = preload("res://scripts/arcade_equipment.gd")
var stage := SubViewport.new()
var camera := Camera3D.new()
var model: MeshInstance3D
var showing := ""

func _ready() -> void:
	name = "CounterInspection"
	custom_minimum_size.y = 300
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.world_3d = World3D.new()
	stage.transparent_bg = true
	stage.size = Vector2i(1200, 500)
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	texture = stage.get_texture()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = .01
	camera.far = 3
	var studio := Environment.new()
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Color("b8cad9")
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color("c3d0e0")
	studio.ambient_light_energy = .70
	camera.environment = studio
	_softbox(Vector3(.75, 1, -.65), Color("ffedda"), 2.2)
	_softbox(Vector3(-.48, .7, .85), Color("c2ddff"), 2.7)
	_softbox(Vector3(1, -.4, .2), Color("ffe7d9"), .48)

func _softbox(at: Vector3, tint: Color, energy: float) -> void:
	var lamp := DirectionalLight3D.new()
	stage.add_child(lamp)
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.position = at
	lamp.look_at(Vector3.ZERO)

func inspect(id: String) -> void:
	if id == showing:
		return
	showing = id
	if is_instance_valid(model):
		model.free()
	model = Gear.piece(id)
	stage.add_child(model)
	var bounds := model.get_aabb()
	model.position = -bounds.get_center()
	camera.position = Vector3(.65, .16, .30)
	camera.look_at(Vector3.ZERO)
	camera.size = maxf(bounds.size.y * 1.29, bounds.size.z * .55)
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
