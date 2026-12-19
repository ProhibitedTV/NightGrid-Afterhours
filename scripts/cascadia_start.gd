extends Control
## Only the unified Windows preset starts here. Both choices go through the
## studio handoff and the existing world, with separate slots in one profile.
const Mode = preload("res://scripts/cascadia_mode.gd")
const Graph = preload("res://scripts/cascadia_graph.gd")
const FACE = preload("res://assets/art/synaxis/DejaVuSansCondensed-Bold.ttf")
const PAPER = Color("f1f3e9")
const AQUA = Color("86e3cb")
const GOLD = Color("ffbd70")
const MUTED = Color("99b4be")
const NAVY = Color("091821")
const CANVAS = Vector2(1920,1080)
const ORIGIN = Vector2(1195,417)
const SCALE = .086
const CARDS = [Rect2(100,424,720,150),Rect2(100,600,720,150)]
var graph: Graph
var choice := 0
var starting := false
var _axis_down := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if Mode.regional or "--story-campaign" in args or "--verify-public-pck" in args:
		_start(Mode.regional)
		return
	graph = Graph.new()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resized.connect(queue_redraw)
	# Release templates ignore --script. Attach the keyboard replay only to
	# an explicitly isolated QA profile, as in the urban campaign harness.
	if "--verify-selector" in args and get_tree().get_script() == null:
		var folder := OS.get_environment("CASCADIA_OUT").replace("\\","/").to_lower()
		var user := OS.get_user_data_dir().replace("\\","/").to_lower()
		if folder.is_absolute_path() and "/qa-output/cascadia/" in folder and user.begins_with(folder+"/roaming/"):
			var tree := get_tree()
			tree.set_script(load("res://tests/cascadia_start_smoke.gd"))
			tree.call_deferred("_run")

func _start(regional: bool) -> void:
	if starting:
		return
	starting = true
	Mode.regional = regional
	set_process_input(false)
	queue_redraw()
	_handoff.call_deferred()

func _handoff() -> void:
	if get_tree().change_scene_to_file("res://scenes/studio_intro.tscn") != OK:
		push_error("Failed to open the studio scene")
		get_tree().quit(1)

func _scale() -> float:
	return minf(size.x / CANVAS.x, size.y / CANVAS.y)

func _input(event: InputEvent) -> void:
	if starting:
		return
	if event is InputEventMouse:
		var pos: Vector2 = (event.position-(size-CANVAS*_scale())*.5)/_scale()
		for i in CARDS.size():
			if CARDS[i].has_point(pos):
				choice = i
				queue_redraw()
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					_start(choice == 0)
		return
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_Y:
			if absf(event.axis_value) < .32:
				_axis_down = false
			elif not _axis_down and absf(event.axis_value) > .65:
				_axis_down = true
				choice = 1-choice
				queue_redraw()
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_focus_next"):
		choice = 1-choice
		queue_redraw()
	elif event.is_action_pressed("ui_accept"):
		_start(choice == 0)
	elif event.is_action_pressed("ui_cancel"):
		get_tree().quit()

func _text(at: Vector2, caption: String, height: int, ink: Color, bold := false) -> void:
	draw_string(FACE if bold else ThemeDB.fallback_font,at,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,height,ink)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),NAVY)
	if graph == null:
		return
	draw_set_transform((size-CANVAS*_scale())*.5,0,Vector2.ONE*_scale())
	draw_rect(Rect2(906,0,1014,1080),Color("102a37"))
	for polygon in graph.shores:
		var coast := PackedVector2Array()
		for p in polygon:
			coast.append(ORIGIN+p*SCALE)
		draw_colored_polygon(coast,Color("214744"))
		coast.append(coast[0])
		draw_polyline(coast,Color("45766d"),1.5,true)
	for n in 17:
		draw_line(Vector2(906+n*64,0),Vector2(906+n*64,1080),Color("a1e5dc11"))
		draw_line(Vector2(906,n*64),Vector2(1920,n*64),Color("a1e5dc11"))
	for road in graph.roads:
		var path := PackedVector2Array()
		var line: PackedVector3Array = road.line
		for i in range(0,line.size(),10):
			path.append(ORIGIN+Graph.xy(line[i])*SCALE)
		path.append(ORIGIN+Graph.xy(line[-1])*SCALE)
		draw_polyline(path,NAVY,8,true)
		draw_polyline(path,GOLD if choice == 0 else Color("547371"),3,true)
	for id: String in graph.sites:
		var p := ORIGIN+Graph.xy(graph.sites[id])*SCALE
		var home := id == Graph.HOME
		var ink := AQUA if home else PAPER
		var label: String = graph.names[id]
		var w := FACE.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
		var offset := Vector2(-w-23,7) if id in ["delta-junction","saltmere",Graph.HOME] else Vector2(19,7)
		if id == "delta-junction":
			offset = Vector2(-w+20,-26)
		draw_circle(p,12,NAVY)
		draw_circle(p,7,ink)
		if home:
			draw_arc(p,17,0,TAU,40,AQUA,2,true)
		draw_rect(Rect2(p+offset+Vector2(-6,-24),Vector2(w+12,32)),Color("091821dd"))
		_text(p+offset,label,23,ink,true)
	_text(Vector2(960,70),"C A S C A D I A     /     2 0 3 6",19,AQUA,true)
	_text(Vector2(960,1020),"N ↑     •     STATE ROAD ATLAS",17,MUTED,true)
	_text(Vector2(100,141),"B I T R I V E R    /    G A M I N G",19,AQUA,true)
	_text(Vector2(94,266),"NIGHTGRID",108,PAPER,true)
	_text(Vector2(100,325),"A F T E R H O U R S",38,GOLD,true)
	for i in 2:
		var r: Rect2 = CARDS[i]
		var active := i == choice
		draw_rect(r,AQUA if active else Color("142e39"))
		var ink := NAVY if active else PAPER
		_text(r.position+Vector2(32,65),"Explore Cascadia" if i == 0 else "Story Campaign",40,ink,true)
		_text(r.position+Vector2(32,110),"Drive from Morrow Bay to six regional destinations." if i == 0 else "Follow the Synaxis story and explore Morrow Bay.",24,ink if active else MUTED)
		if active:
			_text(r.position+Vector2(644,70),"→",42,NAVY)
	_text(Vector2(100,820),"Each mode keeps its own save. Relaunch to switch.",23,MUTED)
	_text(Vector2(100,988),"Opening world…" if starting else "↑ ↓   Choose       Enter / A   Play       Esc / B   Quit",23,PAPER)
