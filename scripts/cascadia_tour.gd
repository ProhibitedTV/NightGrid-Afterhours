extends Control
const Graph = preload("res://scripts/cascadia_graph.gd")
const ORIGIN = Vector2(506,392)
const SCALE = .088
const INK = Color("071622")
const AQUA = Color("61f0d4")
const PAPER = Color("f0f5eb")
const AMBER = Color("ffc264")
var world: Node3D
var graph: Graph
var opened := false
var selected := 1
var linework: Array[PackedVector2Array] = []
var origin_id := Graph.HOME
var marker := Vector2.ZERO
var heading := 0.0
var hint := ""
var _elapsed := 0.0
var water_runs := {}
var motor_pool: Control

func start(restored: bool) -> void:
	world = get_parent()
	world.day_night.regional_air = true
	graph = world.get_node("MorrowBayPerimeter/Cascadia").graph
	mouse_filter = MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	layer.layer = 25
	world.add_child(layer)
	reparent(layer,false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var network: Node3D = world.get_node("MorrowBayPerimeter/Cascadia")
	for road in graph.roads:
		var poly := PackedVector2Array()
		var line: PackedVector3Array = road.line
		for i in range(0,line.size(),6):
			poly.append(project(line[i]))
		poly.append(project(line[-1]))
		water_runs[linework.size()]=[]
		for span: Vector2i in network.crossings[linework.size()]:
			var crossing:=PackedVector2Array()
			for j in range(span.x,span.y,4):
				crossing.append(project(line[j]))
			crossing.append(project(line[span.y]))
			water_runs[linework.size()].append(crossing)
		linework.append(poly)
		# Keep radar work bounded by nearby 160 m sections.
		var chunks: Array = world.get("minimap").get("regional_sections")
		for i in range(0,line.size()-1,32):
			var section := PackedVector2Array()
			for j in range(i,mini(i+33,line.size())):
				section.append(Graph.xy(line[j]))
			chunks.append([Rect2(section[0],Vector2.ZERO).expand(section[-1]).grow(125),section])
	if world.assembly:
		if not restored:
			_seat_preview_driver()
		motor_pool = preload("res://scripts/cascadia_motor_pool.gd").new()
		add_child(motor_pool)
		motor_pool.setup(world)
	else:
		# The campaign retains its own parked cars, title and saved driver.
		motor_pool = world.fleet_directory
	refresh()
	print("CASCADIA ",graph.revision," restored=",restored," at=",actor().global_position," slot=",world.get("session").call("active_save_path")," profile=",OS.get_user_data_dir())
	if OS.get_environment("CASCADIA_QA") == "isolated" and OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/cascadia/"):
		var test := preload("res://scripts/cascadia_proof.gd").new()
		add_child(test)
		test.run.call_deferred(self,restored)

func _seat_preview_driver() -> void:
	var car: CharacterBody3D = world.get("cars")[0]
	car.global_position = Vector3(211,1,2.25)
	car.rotation.y = -PI*.5
	car.set_meta("claimed",true)
	var player: CharacterBody3D = world.get("player")
	player.global_position = car.global_position+Vector3.BACK*1.84
	world.get("city_details").call("set_focus",car.global_position)
	world.get("day_night").call("set_hour",17.35)
	world.call("_toggle_car")
	world.set("yaw",car.rotation.y)
	world.set("pitch",.21)
	world.call("_snap_camera")

func _available() -> bool:
	return world != null and not world.game_menu.is_open() and not is_instance_valid(world._opening_office) \
		and not world.venue_panel.visible and not world.equipment_wheel.visible and not get_tree().paused

func actor() -> Node3D:
	return world.call("_actor") as Node3D

func project(p: Vector3) -> Vector2:
	return ORIGIN+Graph.xy(p)*SCALE

# Room coordinates live outside the street grid. Keep the atlas, HUD
# and destination distances tied to the doorway used to enter the venue.
func _map_position(subject: Node3D) -> Vector3:
	return world.interiors.exterior_position if world.interiors.is_inside() else subject.global_position

func refresh() -> void:
	if not _available():
		opened = false
	var subject := actor()
	var at := _map_position(subject)
	marker = project(at)
	heading = -subject.rotation.y
	var nearest := INF
	for key: String in graph.sites:
		var dist := at.distance_to(graph.sites[key])
		if dist < nearest:
			nearest = dist
			origin_id = key
	var destination: String = graph.sites.keys()[selected]
	var meters := at.distance_to(graph.sites[destination])
	var label: String = graph.names[destination]
	hint = "%s   /   %.2f km direct" % [label,meters/1000.0]
	if nearest < 48:
		hint = "ARRIVAL    /    "+graph.names[origin_id]
	if maxf(absf(at.x),absf(at.z)) > 245:
		world.set("assembly_area",str(graph.names[origin_id]).to_upper() if nearest<85 else "CASCADIA  /  HIGHWAY")
	else:
		world.set("assembly_area","")
	queue_redraw()

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= (.033 if opened else .25):
		_elapsed = 0
		refresh()

func _input(event: InputEvent) -> void:
	if not _available():
		return
	if event.is_action_pressed("map_open") and not (event is InputEventKey and event.shift_pressed):
		opened = not opened
	elif opened and event.is_action_pressed("game_pause"):
		opened = false
	elif opened and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		selected = posmod(selected+(1 if event.is_action_pressed("ui_right") else -1),graph.sites.size())
	else:
		return
	get_viewport().set_input_as_handled()
	refresh()

func _label(at: Vector2,text: String,px: int,color: Color=PAPER) -> void:
	draw_string(ThemeDB.fallback_font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	if not _available():
		return
	draw_set_transform(Vector2.ZERO,0,size/Vector2(1920,1080))
	if not opened:
		if not world.assembly:
			return
		draw_rect(Rect2(686,21,548,46),Color("081625ed"))
		draw_rect(Rect2(686,21,5,46),AQUA)
		_label(Vector2(710,52),hint,22)
		return
	draw_rect(Rect2(0,0,1920,1080),Color("0e2d42"))
	for shore in graph.shores:
		var points := PackedVector2Array()
		for point in shore:
			points.append(ORIGIN+point*SCALE)
		draw_colored_polygon(points,Color("244d48"))
		points.append(points[0])
		draw_polyline(points,Color("438a80"),2,true)
	for hill in graph.hills:
		for i in 3:
			draw_arc(project(hill),5+4*i,0,TAU,24,Color("86a97c"),1.2,true)
	for i in 24:
		draw_line(Vector2(66+88*i,0),Vector2(66+88*i,1080),Color("9cdac412"))
		draw_line(Vector2(0,40+88*i),Vector2(1344,40+88*i),Color("9cdac412"))
	var target: String = graph.sites.keys()[selected]
	var route := graph.route(origin_id,target)
	var city := ORIGIN-Vector2.ONE*245*SCALE
	draw_rect(Rect2(city,Vector2.ONE*490*SCALE),Color("61968d"))
	for i in 9:
		var axis := (i-4)*58*SCALE
		draw_line(ORIGIN+Vector2(axis,-21),ORIGIN+Vector2(axis,21),INK,1)
		draw_line(ORIGIN+Vector2(-21,axis),ORIGIN+Vector2(21,axis),INK,1)
	for i in linework.size():
		var points := linework[i]
		draw_polyline(points,INK,11,true)
		draw_polyline(points,AQUA if i in route else Color("c4d6cc"),5,true)
		for crossing: PackedVector2Array in water_runs[i]:
			draw_polyline(crossing,AMBER,8,true)
			if i in route:
				draw_polyline(crossing,AQUA,4,true)
			var title: String = {"bay-crossing":"BAY CROSSING","north-bridge":"NORTH BRIDGE"}.get(graph.roads[i].kind,"VIADUCT")
			_label(crossing[crossing.size()/2]+Vector2(13,-12),title,15,AMBER)
	for key: String in graph.sites:
		var p := project(graph.sites[key])
		draw_circle(p,11,INK)
		draw_circle(p,6,AQUA if key==target else PAPER)
		var title: String = graph.names[key]
		var left := key in [Graph.HOME,"redwood-heights","saltmere"]
		var width := ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+24
		var anchor := p+Vector2(-width-36 if left else 30,-20)
		if key == "redwood-heights":
			anchor = p+Vector2(28,-20)
		draw_rect(Rect2(anchor,Vector2(width,40)),INK)
		_label(anchor+Vector2(12,29),title,24,AQUA if key==target else PAPER)
	draw_circle(marker,17,Color("0a192d"))
	draw_arc(marker,17,0,TAU,36,AQUA,2,true)
	var arrow := PackedVector2Array()
	for v: Vector2 in [Vector2(0,-14),Vector2(10,10),Vector2(0,6),Vector2(-10,10)]:
		arrow.append(marker+v.rotated(heading))
	draw_colored_polygon(arrow,AQUA)
	_label(Vector2(70,78),"STATE ROUTES     /     2036      +      N  ↑",19,AQUA)
	_label(Vector2(70,170),"Cascadia",42)
	draw_line(Vector2(70,992),Vector2(158,992),PAPER,5)
	_label(Vector2(70,1026),"1 km",18)
	draw_rect(Rect2(1344,0,576,1080),INK)
	_label(Vector2(1398,85),"AFTERHOURS    /    REGIONAL ROADS",20,AQUA)
	_label(Vector2(1398,155),"Drive atlas",48)
	_label(Vector2(1398,223),"NEAREST     "+str(graph.names[origin_id]).to_upper(),20)
	var origin := _map_position(actor())
	for i in graph.sites.size():
		var key: String = graph.sites.keys()[i]
		var y := 302+i*65
		if i==selected:
			draw_rect(Rect2(1381,y-38,492,57),Color("1a4246"))
		_label(Vector2(1400,y),graph.names[key],25,AQUA if i==selected else PAPER)
		_label(Vector2(1730,y),"%.2f km" % (origin.distance_to(graph.sites[key])*.001),20)
	_label(Vector2(1398,806),"Distances are direct. Roads only.",19)
	_label(Vector2(1398,842),"Six arrival sites are blockouts.",19)
	_label(Vector2(1398,907),"LIVE    /    Vehicle keeps moving",21,AMBER)
	_label(Vector2(1398,1015),graph.revision,16,Color("91acbb"))
