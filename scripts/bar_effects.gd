extends Control
## Sibling beneath the HUD. No screen copy when sober or disabled.
var blur := ColorRect.new()
var curtain := ColorRect.new()
var shader_material := ShaderMaterial.new()
var _level := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shader_material.shader = preload("res://shaders/bar_focus.gdshader")
	blur.material = shader_material
	for rect in [blur, curtain]:
		add_child(rect)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.hide()

func set_level(level: int) -> void:
	if level == _level:
		return
	_level = level
	blur.visible = level > 0
	shader_material.set_shader_parameter("spread", .66 * level)

func fade(amount: float) -> void:
	curtain.visible = amount > 0
	curtain.color = Color(0, 0, 0, smoothstep(0, 1, amount))
