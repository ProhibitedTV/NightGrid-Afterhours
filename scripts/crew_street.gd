extends Node3D
## Fixed-step owner for the single nearby hangout. No statewide actor list.
const Ledger = preload("res://scripts/turf_ledger.gd")
const Member = preload("res://scripts/crew_member.gd")
const Plan = preload("res://scripts/world_plan.gd")
const Clearance = preload("res://scripts/sidewalk_certification.gd")
const CAP = 4
const LIMIT = 60.0
const HOLD = 5.0
const RADIUS = 26.0
const ADMIT = 52.0
const RETAIN = 65.0
const MIN_SPAWN = 9.0
const TOP = .14 # world.gd PhotographicSidewalk, above the road collision plane
var ledger := Ledger.new()
var members: Array[Member] = []
var district := ""
var center := Vector3.ZERO
var axis := Vector3.ZERO
var world: Node3D
var remaining := 0.0
var held := 0.0
var handover := false
var panel := false
var confirming := false
var feedback := ""
var _timer := 0.0
var _candidate := ""
var _links := {}
var _nearby := {}
var _clearance := Clearance.new()
var _flag := Label3D.new()
var _goods: Node3D

func install(owner_world: Node3D) -> void:
	world = owner_world
	name = "CrewStreet"
	world.add_child(self)
	for key in Ledger.SITES:
		var link := Ledger.strip(key)
		_links[key] = link
		var pin := Ledger.pin(key)
		var lo := Vector2i(((pin-Vector2.ONE*ADMIT)/Plan.BLOCK_SIZE).floor())
		var hi := Vector2i(((pin+Vector2.ONE*ADMIT)/Plan.BLOCK_SIZE).floor())
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var cell := Vector2i(x,z)
				if not _nearby.has(cell):
					_nearby[cell] = []
				_nearby[cell].append(key)
	_flag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_flag.visibility_range_end = 39.0
	_flag.font_size = 64
	_flag.pixel_size = .004
	_flag.outline_size = 14
	_flag.hide()
	add_child(_flag)

func restore(data: Dictionary) -> void:
	_clear()
	ledger.restore(data)
	_clearance = Clearance.new()
	_timer = 0.0

func _clear() -> void:
	if is_instance_valid(_goods):
		_goods.free()
	for member in members:
		member.free()
	members.clear()
	district = ""
	_candidate = ""
	handover = false
	_flag.hide()
	if panel:
		world._close_venue()

func _banner() -> void:
	var crew: Dictionary = Ledger.CREWS[ledger.owner(district)]
	_flag.global_position = center+Vector3.UP*3.05
	_flag.modulate = crew.color
	_flag.text = crew.mark+"  "+Ledger.SITES[district].name+"  /  "+crew.name
	_flag.show()

func _stage_corner() -> void:
	# Curb-side dressing leaves the certified 0.9 m walking lane and both
	# approaches to the trader clear. These goods stay with the address.
	const Fit = preload("res://scripts/anubis_fitted_dressing.gd")
	const Props = preload("res://scripts/brickwater_service_props.gd")
	const Art = preload("res://scripts/instrument_art.gd")
	_goods = Node3D.new()
	_goods.name = "CornerStock"
	add_child(_goods)
	_goods.global_position = center + Vector3.RIGHT*axis.z*.88
	_goods.rotation.y = axis.z*PI*.5
	match Ledger.SITES[district].home:
		"union":
			Fit.place(_goods,"Shift cart",Props.TRUCK,"hand_truck",Vector3(.68,1.35,.56),Vector3(-2,0,0))
			Fit.place(_goods,"Dispatch",Props.BOX,"cardboard_box_01",Vector3(.48,.5,.52),Vector3(-2.7,0,0))
		"choir":
			Art.place(_goods,"combo_amp",Vector3(-2.0,0,0))
			Art.place(_goods,"mic_stand",Vector3(-2.75,0,0))
		"relay":
			var bottom := Vector3(-2,0,0)
			for i in 2:
				var crate := Fit.place(_goods,"Returns%d" % i,Props.CRATE,"plastic_crate_01",Vector3(.78,.48,.55),bottom)
				if crate:
					bottom.y += (crate.transform*crate.get_aabb()).size.y
			Fit.place(_goods,"Salvage",preload("res://assets/art/anubis/arcade/spare-crt.glb"),"spare-crt",Vector3(.49,.50,.44),Vector3(-2.8,0,0))

func _find(at: Vector3) -> void:
	var cell := Vector2i(floori(at.x/Plan.BLOCK_SIZE),floori(at.z/Plan.BLOCK_SIZE))
	if not _nearby.has(cell):
		return
	for key in _nearby[cell]:
		var link: Dictionary = _links[key]
		var mid: Vector3 = link.start.lerp(link.end,.5)
		if at.distance_squared_to(mid) <= ADMIT*ADMIT and world.city_details.is_spawn_area_ready(mid,1.0):
			_candidate = key
			break

func _admit(at: Vector3) -> void:
	var link: Dictionary = _links[_candidate]
	var mid: Vector3 = link.start.lerp(link.end,.5)
	if at.distance_squared_to(mid) > ADMIT*ADMIT:
		_candidate = ""
		return
	var status := _clearance.evaluate(world.city_details,get_world_3d().direct_space_state,link)
	if status == Clearance.PENDING:
		return
	if status == Clearance.CLEAR:
		district = _candidate
		center = Vector3(mid.x,TOP,mid.z)
		axis = link.start.direction_to(link.end)
		_stage_corner()
		_banner()
	_candidate = ""

func _arrive(at: Vector3) -> void:
	# At most one new skeleton per tick. After a takeover or close arrival,
	# walk in from the far end instead of materializing at the counter.
	var index := members.size()
	var id := ledger.owner(district)
	var offset: float = Member.POSTS[id][index]
	var spawn: Vector3 = center + axis*offset
	if handover or spawn.distance_squared_to(at) < MIN_SPAWN*MIN_SPAWN:
		# Use the end nearest each post when both entrances are clear.
		var side := -1.0 if offset < 0 else 1.0
		spawn = center + axis*side*10.8
		if spawn.distance_squared_to(at) < MIN_SPAWN*MIN_SPAWN:
			spawn = center - axis*side*10.8
	for other in members:
		if spawn.distance_squared_to(other.global_position) < 1.5:
			return
	var member := Member.new()
	add_child(member)
	member.setup(id,Ledger.CREWS[id],index,center,axis,spawn)
	member.struck.connect(_hit)
	members.append(member)
	if members.size() == CAP:
		handover = false

func tick(delta: float, at: Vector3, street: bool) -> void:
	ledger.tick(delta)
	_timer -= delta
	if not ledger.contest.is_empty() and (not street or world.current_car != null or world.health <= 0 or at.distance_squared_to(center) > RADIUS*RADIUS):
		retreat()
	if district.is_empty():
		if not street:
			return
		if _timer <= 0 and _candidate.is_empty():
			_timer = .2
			_find(at)
		if not _candidate.is_empty():
			_admit(at)
		return
	if not street or at.distance_squared_to(center) > RETAIN*RETAIN:
		_clear()
		return
	if handover and not members.is_empty() and members[0].crew_id != ledger.owner(district):
		for i in range(members.size()-1,-1,-1):
			var old := members[i]
			# Split to either end. A player holding the middle must never
			# obstruct the entire defeated crew's exit.
			var end := center+axis*(10.8 if axis.dot(old.global_position-center) >= 0 else -10.8)
			old.advance(end,2.5,delta,end)
			if old.global_position.distance_squared_to(end) < .1 and at.distance_squared_to(end) > MIN_SPAWN*MIN_SPAWN:
				members.remove_at(i)
				old.free()
		return
	if members.size() < CAP:
		_arrive(at)
	if not ledger.contest.is_empty():
		_fight(delta,at)
		return
	if panel and _timer <= 0 and not can_talk():
		world._close_venue()
	if _timer <= 0:
		_timer = .2
	for member in members:
		member.idle(delta,at,world.weapons.equipped != "holstered")

func _hit(member: CharacterBody3D, amount: float) -> void:
	if ledger.contest.is_empty():
		var at: Vector3 = world.player.global_position
		if ledger.truce > 0:
			world._notify("TRUCE / Regroup for %ds." % ceili(ledger.truce))
			return
		if members.size() != CAP or handover or at.distance_squared_to(center) > RADIUS*RADIUS or Plan.district_at(at) != district or not ledger.challenge(district):
			return
		held = 0
		remaining = LIMIT
		_flag.text = "CONTEST  /  "+Ledger.SITES[district].name
		for defender in members:
			if defender.armed():
				defender.shot_in = 2.5 if defender.role == Member.GUARD else 5.0
				defender.tell("Guard • ready" if defender.role == Member.GUARD else "Backup inbound",true)
			else:
				defender.surrender()
		world._notify("TURF / Break both defenders' resolve. Hold the sign for 5s.")
	if member.armed():
		member.resolve -= amount
		if member.resolve <= 0:
			member.surrender()

func _fight(delta: float, at: Vector3) -> void:
	remaining -= delta
	if remaining <= 0:
		retreat()
		return
	var defenders := 0
	for member in members:
		if member.yielding:
			var side := -1.0 if member.role in [Member.GUARD,Member.LOOKOUT] else 1.0
			member.advance(center+axis*side*(7.0+member.role),1.8,delta,at)
			continue
		defenders += 1
		var guard := member.role == Member.GUARD
		member.advance(member.post if guard else center+axis*3.5,1.6,delta,at)
		member.shot_in -= delta
		if member.shot_in <= 0.0:
			var start := member.global_position+Vector3.UP*1.32
			var query := PhysicsRayQueryParameters3D.create(start,at,1,[world.player.get_rid()])
			if start.distance_squared_to(at) < 18.0*18.0 and get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				world.health -= 7.0 if guard else 10.0
				member.tell("Pulse • hit" if guard else "Arc • hit",true)
			else:
				member.tell("No sight")
			member.shot_in = 3.0 if guard else 4.0
		elif member.shot_in < 1.0:
			member.tell("Guard • aiming" if guard else "Backup • aiming",true)
	if defenders > 0:
		return
	held = held+delta if at.distance_squared_to(center) < 3.5*3.5 else 0.0
	var countdown := "HOLD  /  %ds" % ceili(maxf(0,HOLD-held))
	if _flag.text != countdown:
		_flag.text = countdown
	if held >= HOLD:
		ledger.resolve(true)
		handover = true
		_banner()
		world._notify("VICTORY / "+district+" now belongs to "+Ledger.CREWS[ledger.alliance].name)

func retreat() -> void:
	if ledger.contest.is_empty():
		return
	ledger.resolve(false)
	for member in members:
		member.stand_down()
	_banner()
	world._notify("TURF LOST / "+district+" held. Regroup for 15 seconds.")

func objective() -> String:
	if not ledger.contest.is_empty():
		var left := int(not members[Member.GUARD].yielding)+int(not members[Member.RESPONDER].yielding)
		var goal := "%d defenders left" % left if left else "Hold under sign • %ds" % ceili(HOLD-held)
		return "TURF  %ds  /  %s  /  Leave 26m to retreat" % [ceili(remaining),goal]
	if not ledger.cargo.is_empty():
		return "%s  /  Deliver to any OTHER crew pin (M)" % Ledger.Pack.FREIGHT[ledger.cargo]
	return ""

func can_talk() -> bool:
	if members.is_empty() or handover or not ledger.contest.is_empty() or world.current_car != null or world.current_transit != null or world.weapons.equipped != "holstered":
		return false
	var at: Vector3 = world.player.global_position
	var chest := members[0].global_position + Vector3.UP
	if chest.distance_squared_to(at) > 3.0*3.0:
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,chest,1,[world.player.get_rid()])).is_empty()

func talk() -> void:
	panel = true
	confirming = false
	feedback = ""
	world._show_venue_dialogue()
	refresh()

func refresh() -> void:
	var id := ledger.owner(district)
	var crew: Dictionary = Ledger.CREWS[id]
	var body := "%s  /  %s  •  %s  •  standing %d  •  $%d\n" % [Ledger.SITES[district].name,crew.name,ledger.relation(id),ledger.standing[id],world.cash]
	body += crew.speaker+"  —  "+crew.line+"\n"
	var carrying := not ledger.cargo.is_empty()
	var can_pledge: bool = ledger.alliance.is_empty() and ledger.standing[id] >= 2
	var offer: bool = ledger.can_supply(district) and Ledger.Pack.count(world.consumable_inventory) < Ledger.Pack.MAX_ITEMS
	if confirming:
		body += crew.perk+" Pledge permanently? Rivals stop supplying you. Attacking their crew on their turf starts a contest."
	elif carrying:
		body += Ledger.Pack.FREIGHT[ledger.cargo]+" from "+Ledger.SITES[ledger.origin].name+" • deliver at another crew pin."
	elif ledger.relation(id) == "rival":
		body += "Deliveries only. Attack a defender on this block to challenge us."
	elif ledger.cooldown > 0:
		body += "Next shipment in %ds." % ceili(ledger.cooldown)
	elif not offer:
		body += "Make room in your pack."
	else:
		body += "Deliver at another crew pin. Ghost coil +2 standing. Violet Veil +3 and police heat. Return with 2 standing to pledge."
	world.venue_label.text = body if feedback.is_empty() else body+"\n"+feedback
	var first: Button = world.venue_service_button
	var second: Button = world.venue_job_button
	var third: Button = world.venue_talk_button
	first.show()
	first.text = "1 / A  Cancel" if confirming else ("1 / A  Deliver $%d" % Ledger.PAY[ledger.cargo] if carrying else "1 / A  Hot coil → $45")
	first.disabled = not confirming and (district == ledger.origin if carrying else not offer)
	second.visible = not carrying and not confirming
	second.text = "2 / X  Veil $20 → $100"
	second.disabled = not offer or world.cash < Ledger.COST.veil
	third.visible = ledger.alliance.is_empty()
	third.text = "3 / Y  Confirm pledge" if confirming else "3 / Y  Pledge"
	third.disabled = not can_pledge

func action(option: int) -> void:
	if not panel or not world.venue_panel.visible or not can_talk():
		world._close_venue()
		return
	if confirming:
		if option == 3 and ledger.pledge(district):
			feedback = "Pledged to "+Ledger.CREWS[ledger.alliance].name+" • check the atlas."
		confirming = false
	elif option == 3:
		confirming = ledger.alliance.is_empty() and ledger.standing[ledger.owner(district)] >= 2
	elif not ledger.cargo.is_empty():
		if option == 1:
			var veil := ledger.cargo == "veil"
			var reward := ledger.deliver(district,world.progression,world.consumable_inventory)
			if reward > 0:
				if veil:
					world._report_incident("THEFT",world.player.global_position,false)
				feedback = "Paid $%d • standing earned with supplier." % reward
			else:
				feedback = "Delivery declined. Check destination and wallet."
	elif option in [1,2]:
		if ledger.accept(district,"coil" if option == 1 else "veil",world.progression,world.consumable_inventory):
			feedback = "Sealed in your pack."
	refresh()
