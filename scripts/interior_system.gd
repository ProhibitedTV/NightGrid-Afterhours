extends Node3D
const Street = preload("res://scripts/high_street.gd")
const Rig = preload("res://scripts/pedestrian_rig_visual.gd")
const Clerk = preload("res://assets/models/nightgrid/pedestrians/casual-walker.glb")
const Worker = preload("res://assets/models/nightgrid/pedestrians/road-worker.glb")
const AudioMix = preload("res://scripts/audio_mix.gd")
## One active, enterable room at a time. Exterior address/quest identity is
## authored; transient geometry is allocated on entry and freed on exit.
## This is a separate interior space, not a cut-through doorway in building mesh.
const Hospitality = preload("res://scripts/anubis_hospitality.gd")
const ServiceEquipment = preload("res://scripts/anubis_service_equipment.gd")
const ArcadeRoom = preload("res://scripts/arcade_room.gd")
const InstrumentArt = preload("res://scripts/instrument_art.gd")
const MUSIC_ROOMS = ["copper_cup", "dock_nine", "blue_hour", "static_room"]
const Materials = preload("res://scripts/material_library.gd")
const VenueAmbience = preload("res://scripts/venue_ambience.gd")
const LanternCupHero = preload("res://scripts/lantern_cup_hero.gd")
const HumanoidVisual = preload("res://scripts/humanoid_visual.gd")
const ORIGIN = Vector3(950.0, 0.0, 950.0)
const ENTRY_POINT = ORIGIN + Vector3(0.0, 1.18, 5.8)
const EXIT_POINT = ORIGIN + Vector3(0.0, 1.18, 6.9)
const COUNTER_POINT = ORIGIN + Vector3(0.0, 1.18, -3.45)
const COUNTER_RADIUS = 5.6
const EXIT_RADIUS = 4.8
var active_id := ""
var active_group := ""
var exterior_position := Vector3.ZERO
var _room: Node3D
var _material_cache: Dictionary = {}
var _created := 0
var _freed := 0

func is_inside() -> bool:
	return not active_id.is_empty()

func active_site_id() -> String:
	return active_id

func active_site_group() -> String:
	return active_group

func get_entry_point() -> Vector3:
	return ENTRY_POINT

func get_counter_point() -> Vector3:
	return COUNTER_POINT

func get_exit_point() -> Vector3:
	return EXIT_POINT

func counter_reachable(at: Vector3) -> bool:
	return is_inside() and at.distance_to(COUNTER_POINT) <= COUNTER_RADIUS

func exit_reachable(at: Vector3) -> bool:
	return is_inside() and at.distance_to(EXIT_POINT) <= EXIT_RADIUS

func refresh_arcade_scores(scores: Dictionary) -> void:
	if active_id != "insert_coin" or _room == null:
		return
	var kit := _room.get_node_or_null("ArcadeRoom")
	if kit != null:
		kit.call("refresh_scores",scores)

func arcade_cabinet_node(id: String) -> Node3D:
	if active_id != "insert_coin" or _room == null:
		return null
	var kit := _room.get_node_or_null("ArcadeRoom")
	return kit.call("cabinet_node",id) if kit != null else null

func arcade_cabinet_near(at: Vector3) -> String:
	if active_id != "insert_coin" or _room == null:
		return ""
	var kit := _room.get_node_or_null("ArcadeRoom")
	return str(kit.call("cabinet_near", at)) if kit != null else ""

func arcade_circuit_near(at: Vector3) -> bool:
	if active_id != "insert_coin" or _room == null:
		return false
	var kit := _room.get_node_or_null("ArcadeRoom")
	return bool(kit.call("circuit_near",at)) if kit != null else false

func arcade_exhibit_near(at: Vector3) -> Dictionary:
	if active_id != "insert_coin" or _room == null:
		return {}
	var kit := _room.get_node_or_null("ArcadeRoom")
	return kit.call("exhibit_near",at) if kit != null else {}

func arcade_regular_near(at: Vector3) -> Dictionary:
	if active_id != "insert_coin" or _room == null:
		return {}
	var kit := _room.get_node_or_null("ArcadeRoom")
	return kit.call("regular_near",at) if kit != null else {}

func arcade_talk_regular(at: Vector3) -> Dictionary:
	if active_id != "insert_coin" or _room == null:
		return {}
	var kit := _room.get_node_or_null("ArcadeRoom")
	return kit.call("talk_regular",at) if kit != null else {}

func arcade_rook_line() -> String:
	if active_id != "insert_coin" or _room == null:
		return ""
	var kit := _room.get_node_or_null("ArcadeRoom")
	return str(kit.call("rook_line")) if kit != null else ""

func get_patron_manifest() -> Array:
	if active_id != "lantern_cup" or active_group != "VENUE" or _room == null:
		return []
	var hero := _room.get_node_or_null("LanternCupHero")
	return hero.call("get_patron_manifest") if hero != null else []

func patron_near(at: Vector3) -> Dictionary:
	if active_id != "lantern_cup" or active_group != "VENUE" or _room == null:
		return {}
	var hero := _room.get_node_or_null("LanternCupHero")
	return hero.call("patron_near", _room.to_local(at)) if hero != null else {}

func talk_to_patron(at: Vector3, context: Dictionary) -> Dictionary:
	if active_id != "lantern_cup" or active_group != "VENUE" or _room == null:
		return {}
	var hero := _room.get_node_or_null("LanternCupHero")
	return hero.call("patron_dialogue", _room.to_local(at), context) if hero != null else {}

func get_mara_character() -> Node3D:
	if active_id != "lantern_cup" or active_group != "VENUE" or _room == null:
		return null
	return _room.get_node_or_null("LanternCupHero/MaraHero")

func get_mara_stats() -> Dictionary:
	var mara := get_mara_character()
	return mara.call("get_character_stats") if mara != null else {}

func mara_greeting(context: Dictionary) -> String:
	var mara := get_mara_character()
	return str(mara.call("greeting", context)) if mara != null else ""

func mara_talk(context: Dictionary) -> Dictionary:
	var mara := get_mara_character()
	return mara.call("next_dialogue", context) if mara != null else {}

func set_mara_attention(active: bool) -> void:
	var mara := get_mara_character()
	if mara != null:
		mara.call("set_attention", active)

func set_mara_focus(at: Vector3) -> void:
	var mara := get_mara_character()
	if mara != null:
		mara.call("set_look_target", at)

func mara_purchase_reaction() -> void:
	var mara := get_mara_character()
	if mara != null:
		mara.call("react_to_purchase")

func mara_discovery_reaction() -> void:
	var mara := get_mara_character()
	if mara != null:
		mara.call("react_to_discovery")

func get_hero_metrics() -> Dictionary:
	if active_id != "lantern_cup" or _room == null:
		return {}
	var hero := _room.get_node_or_null("LanternCupHero")
	return hero.call("get_visual_stats") if hero != null else {}

func get_hero_rumor_point() -> Vector3:
	return ORIGIN + LanternCupHero.RUMOR_POSITION

func inspect_hero_rumor(at: Vector3) -> Dictionary:
	if active_id != "lantern_cup" or active_group != "VENUE" or _room == null:
		return {}
	if at.distance_to(get_hero_rumor_point()) > 2.0:
		return {}
	var hero := _room.get_node_or_null("LanternCupHero")
	if hero == null:
		return {}
	return {"id": str(hero.call("rumor_id")), "text": str(hero.call("rumor_text"))}

func get_metrics() -> Dictionary:
	return {"loaded_rooms": 1 if _room != null else 0,
		"created": _created, "freed": _freed,
		"active": active_id, "group": active_group}

func snapshot() -> Dictionary:
	if not is_inside():
		return {}
	return {"id": active_id, "group": active_group,
		"outside": [exterior_position.x, exterior_position.y, exterior_position.z]}

func enter(site: Dictionary, group: String, outside: Vector3) -> Vector3:
	assert(group == "VENUE" or group == "CIVIC")
	if _room != null:
		_clear_room()
	active_id = str(site["id"])
	active_group = group
	exterior_position = outside
	_build_room(site)
	return ENTRY_POINT

func leave() -> Vector3:
	var outdoors := exterior_position
	_clear_room()
	active_id = ""
	active_group = ""
	exterior_position = Vector3.ZERO
	return outdoors

func restore(saved: Dictionary, site: Dictionary) -> bool:
	if site.is_empty() or saved.is_empty():
		return false
	var group := str(saved.get("group", ""))
	if group != "VENUE" and group != "CIVIC":
		return false
	var previous = saved.get("outside", [])
	if not previous is Array or previous.size() != 3:
		return false
	for axis in previous:
		if not (axis is int or axis is float) or not is_finite(float(axis)) or absf(float(axis)) > 10000.0:
			return false
	var point := Vector3(float(previous[0]), float(previous[1]), float(previous[2]))
	enter(site, group, point)
	return true

func _clear_room() -> void:
	if _room != null:
		_room.queue_free()
		_room = null
		_freed += 1

func _build_room(site: Dictionary) -> void:
	var kind: String = str(site["kind"])
	var accent := _kind_color(kind)
	var room := Node3D.new()
	room.name = "Interior_" + str(site["id"])
	room.position = ORIGIN
	add_child(room)
	_room = room
	_created += 1
	if active_id!="lantern_cup" and kind!="ARCADE":
		Street.put(room,"Coffer",Vector3.ZERO)
		for side: float in [-1,1]:
			for j in 4:
				Street.put(room,"Transom",Vector3(side*7.701,0,(j-1.5)*4.18),-side*PI*.5,posmod(j+active_id.hash(),3))
	# Architectural shell: load-bearing floor, solid back/side walls,
	# segmented front wall with an explicit three-meter passage.
	_box(room, Vector3(0.0, -0.17, 0.0), Vector3(16.0, 0.34, 18.0), Color("4c535b"), true, "PAVERS")
	_box(room, Vector3(0.0, 5.25, 0.0), Vector3(16.1, 0.35, 18.1), Color("202d3e"), true)
	_box(room, Vector3(-7.87, 2.50, 0.0), Vector3(0.30, 5.25, 18.0), Color("414e5c"), true)
	_box(room, Vector3(7.87, 2.50, 0.0), Vector3(0.30, 5.25, 18.0), Color("414e5c"), true)
	_box(room, Vector3(0.0, 2.50, -8.9), Vector3(16.0, 5.2, 0.30), Color("2d3a49"), true)
	for side in [-4.65, 4.65]:
		_box(room, Vector3(side, 2.45, 8.9), Vector3(6.55, 5.1, 0.30), Color("2e3d4e"), true)
	_box(room, Vector3(0.0, 4.38, 8.9), Vector3(3.0, 1.25, 0.30), Color("344858"), true)
	for side in [-1.55, 1.55]:
		_box(room, Vector3(side, 2.0, 8.9), Vector3(0.18, 3.2, 0.25), accent)
	# Ground the threshold mat. The original hero cafe has a fitted bar
	# and a raised host platform. Other rooms use a 1.05 m service desk.
	_box(room, Vector3(0.0,.009,7.15),Vector3(2.65,.018,1.35),Color("413f39"),false,"PAVERS")
	if active_id=="lantern_cup":
		_box(room,Vector3(0,.8625,-5.65),Vector3(4.1,1.725,1.15),Color("66747a"),true,"METAL")
		_box(room,Vector3(0,1.79,-5.65),Vector3(4.45,.19,1.40),Color("a49c8e"),true,"PAVERS")
	else:
		Street.put(room,"Till",Vector3(0,0,-5.65))
		for x: float in [-1.32,1.32]:
			Street.put(room,"Pendant",Vector3(x,0,-5.34))
		Street.spot(room,Vector3(0,2.97,-5.26),Color("ffe5ba"),1.72)
	_box(room, Vector3(0.0, 3.38, -8.72), Vector3(5.7, 2.28, .12),accent.darkened(.64),false,"METAL")
	_label(room, str(site["name"]), Vector3(0.0, 3.89, -8.61), accent, 40, true)
	_label(room, str(site.get("host", "NIGHT SHIFT")), Vector3(0.0, 2.79, -8.61), Color("f0dfcb"), 32, true)
	_label(room, "EXIT   /   STREET", Vector3(0.0, 3.93, 8.60), Color("f0bd78"), 29, false)
	# The public rig has feet at model origin. Retain optional creator
	# casting and the fitted hero cafe's independent host.
	if not (active_id=="lantern_cup" and active_group=="VENUE"):
		var host: Node3D
		if "--creator-character-bank" in OS.get_cmdline_user_args():
			host=HumanoidVisual.new()
			host.call("configure",posmod(active_id.hash(),6),kind)
		else:
			host=Rig.new()
			host.call("set_pedestrian_model",Worker if kind in ["WAREHOUSE","UTILITY","GARAGE","FIRE"] else Clerk)
		host.name="ContactHumanoid"
		host.position=Vector3(0,.58 if kind=="CLUB" else .0,-7.0)
		room.add_child(host)
		if host.has_node("CharacterBankVisual") and kind!="CLUB":
			host.position.y=.58
			var riser:=Node3D.new()
			riser.name="CreatorHostRiser"
			room.add_child(riser)
			_box(riser,Vector3(0,.29,-7.28),Vector3(2,.58,1.65),Color("50565b"),true,"METAL")
			_box(riser,Vector3(1.27,.145,-7.28),Vector3(.54,.29,1.2),Color("50565b"),true,"METAL")
	match kind:
		"ARCADE":
			var kit := ArcadeRoom.new()
			kit.name = "ArcadeRoom"
			room.add_child(kit)
		"GROCERY", "STALL":
			_stocked_market(room, accent)
		"CLINIC", "FIRE":
			_treatment_room(room, accent, kind == "FIRE")
		"LIBRARY", "CIVIC":
			if site.has("station_id"):
				_dispatch_room(room, accent, bool(site.get("headquarters", false)))
			else:
				_public_records(room, accent)
		"WAREHOUSE", "GARAGE", "UTILITY":
			_service_bay(room, accent, kind)
			if active_group == "CIVIC":
				ServiceEquipment.dress(room, kind)
		"CAFE":
			if active_id == "lantern_cup" and active_group == "VENUE":
				var cafe := LanternCupHero.new()
				cafe.name = "LanternCupHero"
				room.add_child(cafe)
			else:
				_lounge(room, accent, kind)
		"BAR", "CLUB":
			_lounge(room, accent, kind)
	# Preserve the authored Lantern Cup hero set and nightclub stages.
	if active_group == "VENUE" and active_id not in ["lantern_cup","helix_espresso"]:
		Hospitality.dress(room, kind)
	if active_group == "VENUE" and active_id in MUSIC_ROOMS:
		_build_music_backline(room, accent)
	# Set dressing and light fixtures remain bounded to the active room.
	for x in [-4.55, 4.55]:
		if active_id=="lantern_cup" or kind=="ARCADE":
			_box(room, Vector3(x, 4.97, -1.0), Vector3(3.1, 0.16, 1.0), Color("8c9299"))
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x, 4.5, -1.0)
		lamp.omni_range = 11.0
		lamp.light_energy = 0.58
		lamp.shadow_enabled = false
		lamp.light_color = Color("fff1d7").lerp(accent,.57 if kind=="CLUB" else .24)
		room.add_child(lamp)
	if kind == "BAR" or kind == "CAFE" or kind == "CLUB" or kind == "STALL":
		var sound := AudioStreamPlayer3D.new()
		sound.name = "OriginalAtmosphere"
		AudioMix.ensure()
		sound.bus = AudioMix.AMBIENCE
		sound.position = Vector3(0.0, 2.0, -2.5)
		sound.stream = VenueAmbience.soundscape(kind)
		sound.volume_db = -13.0
		sound.max_distance = 24.0
		room.add_child(sound)
		sound.play()

func _build_music_backline(room: Node3D, accent: Color) -> void:
	# Real imported instrument meshes from #348. Rear side bays are outside
	# the central counter/exit path; no extra lights, actors or audio players.
	var backline := Node3D.new()
	backline.name = "MusicBackline"
	room.add_child(backline)
	var display_name := {"copper_cup":"COPPER CUP / REHEARSAL BACKLINE", "dock_nine":"DOCK NINE / OPEN MIC", "blue_hour":"BLUE HOUR / LIVE SESSIONS", "static_room":"STATIC ROOM / INDEPENDENT SOUND"}
	_label(backline, str(display_name[active_id]), Vector3(-3.9,3.45,-8.55), accent, 20, true)
	# Model origins differ; offsets derived from the imported OBJ bounds.
	InstrumentArt.place(backline,"mic_stand",Vector3(-3.18,.49,-7.15))
	InstrumentArt.place(backline,"combo_amp",Vector3(-4.05,.17,-7.35))
	InstrumentArt.place(backline,"road_case",Vector3(-3.28,.08,-8.10))
	# A real wall-side instrument display, not a purchase prompt.
	InstrumentArt.place(backline,"acoustic_guitar" if active_id == "copper_cup" or active_id == "dock_nine" else "punk_bass",Vector3(-3.65,1.20,-8.47))
	# Clear of the lounge's side cabinets and back counter.
	_box(backline,Vector3(3.35,.51,-7.12),Vector3(.88,1.02,.56),Color("41404a"),true,"METAL")
	InstrumentArt.place(backline,"portable_synth",Vector3(3.35,1.06,-7.12),Vector3(-90,0,0))
	if active_id == "copper_cup":
		InstrumentArt.place(backline,"punk_bass",Vector3(3.22,1.25,-8.47))
		_label(backline,"USED INSTRUMENTS / DISPLAY",Vector3(3.55,3.10,-8.53),accent,18,true)
	# Use the existing floor/counter shell and atmosphere. These props are
	# static dressing; the existing rhythm interface owns performances.

func _stocked_market(room: Node3D, _accent: Color) -> void:
	for side: float in [-1,1]:
		for z: float in [-5.2,-1.18,3.35]:
			Street.put(room,"Market",Vector3(side*5.18,0,z),PI*.5)
		Street.put(room,"BenchSeat",Vector3(side*5.08,0,6.82),PI)
		Street.put(room,"Pendant",Vector3(side*4.15,0,-1.18))
		Street.spot(room,Vector3(side*4.15,2.97,-1.18),Color("fff1c6"),1.62)

func _treatment_room(room: Node3D, _accent: Color, rescue: bool) -> void:
	for side: float in [-1,1]:
		for z: float in [-3.25,1.44]:
			Street.put(room,"Cot",Vector3(side*5.12,0,z),PI if side>0 else 0.)
			Street.spot(room,Vector3(side*4.2,2.06,z),Color("cde8ff"),1.02)
		Street.put(room,"BenchSeat",Vector3(side*5.1,0,6.31),PI,1)
	if rescue:
		for x in [-5.0, 5.0]:
			_box(room, Vector3(x, 3.8, -7.6), Vector3(1.4, 1.55, 0.45), Color("ce5d65"))
			_box(room, Vector3(x, 4.05, -7.89), Vector3(0.21, 0.86, 0.10), Color("f8dbc2"))

func update_dispatch_board(status: String, responding: int, returning: int, transmission: String) -> void:
	if not is_instance_valid(_room):
		return
	var board := _room.get_node_or_null("DispatchBoard") as Label3D
	if board != null:
		board.text = "%s\nRESPONSE %d   RETURNING %d\n%s" % [status, responding, returning, transmission.left(76)]

func _dispatch_room(room: Node3D, accent: Color, hq: bool) -> void:
	# Original precinct interior set dressing, using existing textured room
	# shell, colliders, duty contact and a clear public walking axis.
	var blue := Color("77a7e0")
	_label(room, "CITYWIDE DISPATCH" if hq else "DISTRICT PRECINCT", Vector3(0, 4.68, -8.55), blue, 30, true)
	_box(room, Vector3(0, 3.65, -7.98), Vector3(6.0, 1.95, 0.15), Color("172b3b"), false, "METAL")
	var board := Label3D.new()
	board.name = "DispatchBoard"
	board.position = Vector3(0, 3.65, -7.86)
	board.font_size = 28
	board.pixel_size = 0.007
	board.modulate = blue
	board.text = "DISPATCH • AVAILABLE"
	room.add_child(board)
	for side in [-1.0, 1.0]:
		var staff := HumanoidVisual.new()
		staff.name = "RadioOperator_%d" % int(side)
		staff.configure(1 if side < 0 else 4, "DISPATCH")
		staff.position = Vector3(side * 5.15, 0, -5.15)
		staff.rotation.y = PI
		room.add_child(staff)
	for side in [-1.0, 1.0]:
		var x: float = side * 5.15
		for z in [-4.0, 0.0]:
			_box(room, Vector3(x, 0.85, z), Vector3(2.6, 1.55, 1.2), Color("394d60"), true, "METAL")
			_box(room, Vector3(x, 1.68, z), Vector3(2.8, 0.16, 1.4), Color("8a939b"), true)
			for dx in [-0.60, 0.60]:
				_box(room, Vector3(x + dx, 2.10, z - 0.30), Vector3(0.91, 0.64, 0.12), Color("152c40"))
				_box(room, Vector3(x + dx, 2.10, z - 0.225), Vector3(0.82, 0.54, 0.035), blue.darkened(0.55))
		_box(room, Vector3(x, 0.60, 5.0), Vector3(2.5, 0.18, 1.15), Color("788c97"), true)
		_box(room, Vector3(x, 1.0, 5.55), Vector3(2.5, 0.8, 0.18), Color("788c97"), true)
		_label(room, "DISPATCH / RECORDS" if hq else "PRECINCT SERVICES", Vector3(x, 3.9, -7.8), accent, 24, true)

func _public_records(room: Node3D, _accent: Color) -> void:
	for side: float in [-1,1]:
		for z: float in [-5.35,-3.3,-1.25]:
			Street.put(room,"Files",Vector3(side*5.49,0,z),-side*PI*.5)
		Street.put(room,"Workdesk",Vector3(side*5.3,0,2.05))
		Street.put(room,"Seat",Vector3(side*5.3,0,3.28),PI)
		Street.put(room,"BenchSeat",Vector3(side*5.22,0,6.47),PI)

func _service_bay(room: Node3D, _accent: Color, kind: String) -> void:
	for side: float in [-1,1]:
		Street.put(room,"Bench",Vector3(side*5.3,0,-4.6))
		Street.spot(room,Vector3(side*5.3,1.91,-4.48),Color("cde5ff"),1.04)
		if kind=="WAREHOUSE":
			Street.put(room,"Market",Vector3(side*5.3,0,.15),PI*.5)
		else:
			Street.put(room,"Bench",Vector3(side*6.75,0,1.46),-side*PI*.5)
		Street.put(room,"BenchSeat",Vector3(side*5.41,0,5.73),PI)

func _stock_bar(room: Node3D) -> void:
	var flight := preload("res://assets/bar/tide_marks.glb")
	for side: float in [-1, 1]:
		# Till stone and front lip of the low Backbar shelf, clear of the
		# existing stock. No new collision in the counter or exit aisle.
		for at in [Vector3(side*.84, 1.05, -5.42), Vector3(side*5.71, 1.049, -8.10)]:
			var bottles: Node3D = flight.instantiate()
			bottles.name = "TideMarks"
			bottles.position = at
			room.add_child(bottles, true)

func _lounge(room: Node3D, _accent: Color, kind: String) -> void:
	if kind == "BAR":
		_stock_bar(room)
	var style:=posmod(active_id.hash(),3)
	for side: float in [-1,1]:
		Street.put(room,"Backbar",Vector3(side*5.71,0,-8.31),.0,style)
		var count := 2 if kind=="CLUB" else 3
		for j in count:
			var z: float=[-4.1,.5,4.5][j] if kind!="CLUB" else [-2.55,3.94][j]
			var x:=side*(5.1 if kind!="CLUB" else 5.66)
			Street.put(room,"Table",Vector3(x,0,z))
			Street.put(room,"Pendant",Vector3(x,0,z),0.,style)
			for hand: float in [-1,1]:
				Street.put(room,"Seat",Vector3(x+hand*1.187,0,z),-hand*PI*.5,style)
			if j==1 or kind=="CLUB":
				Street.spot(room,Vector3(x,2.96,z),Color("ffd9a0"),1.29)
	if kind=="CLUB":
		_box(room,Vector3(0,.29,-7.33),Vector3(4.91,.58,2.23),Color("3c3b55"),true,"METAL")

func _kind_color(kind: String) -> Color:
	match kind:
		"ARCADE":
			return Color("72d7cf")
		"CAFE", "CLINIC":
			return Color("7ed4d8")
		"BAR", "FIRE":
			return Color("de8a9a")
		"CLUB":
			return Color("cf83e0")
		"GROCERY", "STALL":
			return Color("e1ba79")
		"LIBRARY", "CIVIC":
			return Color("b9accf")
		"WAREHOUSE", "GARAGE":
			return Color("d6a17a")
		_:
			return Color("9bd6bb")

func _label(parent: Node3D, message: String, at: Vector3, tint: Color, size: int, flip: bool) -> void:
	var label := Label3D.new()
	label.text = message
	label.position = at
	label.rotation.y = 0.0 if flip else PI
	label.font_size = size
	label.pixel_size = 0.008
	label.modulate = tint
	label.outline_size = 6
	label.outline_modulate = Color("141b2a")
	label.double_sided = true
	parent.add_child(label)

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color,
	collider: bool = false, surface: String = "") -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	instance.mesh = mesh
	instance.position = at
	if not surface.is_empty():
		instance.material_override = Materials.surface(surface, tint)
	else:
		var key := tint.to_html(false)
		if not _material_cache.has(key):
			var material := StandardMaterial3D.new()
			material.albedo_color = tint
			material.metallic = 0.12
			material.roughness = 0.70
			_material_cache[key] = material
		instance.material_override = _material_cache[key]
	if collider:
		var solid := StaticBody3D.new()
		solid.name = "Solid"
		solid.position = at
		instance.position = Vector3.ZERO
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = dimensions
		shape.shape = box
		solid.add_child(shape)
		solid.add_child(instance)
		parent.add_child(solid)
	else:
		parent.add_child(instance)
