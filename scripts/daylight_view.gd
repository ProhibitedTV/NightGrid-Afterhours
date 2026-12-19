extends Control
## Film guides are overlays only. This control is hidden for the entire take.
const Ui = preload("res://scripts/ui_style.gd")
const RATIOS = [0.0, 16.0 / 9.0, 2.39, 9.0 / 16.0]
const GUIDES = ["None", "16:9", "2.39:1", "9:16"]
var guide := 1
var grid := true
var compact := false
var rows: Array = []
var selected := 0
var status := "Still  /  full viewport PNG"
var subject := ""

func frame() -> Rect2:
	var extent := size
	if guide:
		var ratio: float = RATIOS[guide]
		extent = Vector2(minf(size.x, size.y * ratio), minf(size.y, size.x / ratio))
	return Rect2((size - extent) * .5, extent)

func _text(at: Vector2, value: String, color: Color, pixels := 18) -> void:
	draw_string(get_theme_default_font(), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)

func _draw() -> void:
	var rect := frame()
	if guide:
		draw_rect(rect.grow(-2), Color(Ui.TEXT, .65), false, 2)
	if grid:
		for i: int in [1, 2]:
			var x := rect.position.x + rect.size.x * i / 3.0
			var y := rect.position.y + rect.size.y * i / 3.0
			draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), Color(1,1,1,.4))
			draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(1,1,1,.4))
	if compact:
		return
	draw_rect(Rect2(34, 44, 398, 103 + 32 * rows.size()), Color(Ui.INK,.91))
	draw_rect(Rect2(34, 44, 4, 50), Ui.ACCENT)
	_text(Vector2(55, 75), "DAYLIGHT    /    " + subject, Ui.ACCENT, 21)
	_text(Vector2(55, 105), "↑ ↓   Select       ← →   Adjust       A / Enter   Set", Ui.MUTED, 16)
	for i in rows.size():
		var y := 141 + i * 32
		if i == selected:
			draw_rect(Rect2(46, y - 23, 374, 31), Ui.ACCENT)
		var ink := Ui.INK if i == selected else Ui.TEXT
		_text(Vector2(56, y), rows[i][0], ink)
		_text(Vector2(252, y), str(rows[i][1]), ink if i == selected else Ui.AMBER)
	var bottom := size.y - 108
	draw_rect(Rect2(34, bottom, 1030, 82), Color(Ui.INK,.92))
	var hint := status
	if selected < rows.size() and rows[selected][0] == "Cinematic Drive":
		hint = "Release Enter / A to drive     [ / LB   Hold shot     ] / RB   Next shot     Esc / Start   Exit"
	_text(Vector2(54, bottom + 30), hint, Ui.ACCENT)
	_text(Vector2(54, bottom + 61), "WASD / LS   Move     Mouse / RS   Aim     Q E / LB RB   Lift     Shift / L3   Fine     Tab / Y   Panel     Esc / Start   Exit", Ui.TEXT, 17)
