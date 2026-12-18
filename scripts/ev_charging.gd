extends CanvasLayer
## One pause owner, one immutable quote, one settlement path.
const Station=preload("res://scripts/relay_forecourt.gd")
const Catalog=preload("res://scripts/road_car_catalog.gd")
const DURATION=4.5
const MIN_MISSING=.001
const LOW=.1
enum Phase {OFF, QUOTE, LAPSE}
var phase:=Phase.OFF
var world
var car
var bay: Station
var stations: Array[Station]=[]
var started:=0.
var start_day:=0
var arrival:=0.
var minutes:=0
var elapsed:=0.
var _last_render:=-1.
var _last_hour:=-1.
var _shot:=Camera3D.new()
var _previous_camera: Camera3D
var _inside: Node3D
var _was_visible: Array[CanvasLayer]=[]
var _root:=PanelContainer.new()
var _title:=Label.new()
var _detail:=Label.new()
var _help:=Label.new()
var _bar:=ProgressBar.new()
var _pose:=Transform3D.IDENTITY

func install(game) -> void:
	world=game
	name="RelayCharging"
	layer=42
	process_mode=Node.PROCESS_MODE_ALWAYS
	game.add_child(self)
	visible=false
	for i in Station.SITES.size():
		var item:=Station.new()
		item.install(game,i)
		stations.append(item)
	for vehicle in game._drivable:
		var key: String=vehicle.model_id if vehicle.model_id!="" else Catalog.S6
		vehicle.ev_miles=Catalog.RANGE_MILES[key]
	_shot.name="ForecourtCamera"
	_shot.fov=49.
	game.add_child(_shot)
	add_child(_root)
	_root.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_root.offset_left=-360.
	_root.offset_right=360.
	_root.offset_top=-185.
	_root.offset_bottom=-16.
	_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var panel:=StyleBoxFlat.new()
	panel.bg_color=Color("09191ff2")
	panel.border_color=Color("5de8c4")
	panel.border_width_top=3
	panel.set_content_margin_all(10.)
	panel.set_corner_radius_all(9)
	_root.add_theme_stylebox_override("panel",panel)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",5)
	_root.add_child(col)
	for row in [_title,_detail,_bar,_help]:
		col.add_child(row)
		if row is Label:
			row.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			row.add_theme_font_size_override("font_size",23 if row==_detail else 18)
			row.add_theme_color_override("font_color",Color("83ffdf") if row==_title else Color("f0f5f5"))
	_bar.custom_minimum_size.y=10.
	_bar.show_percentage=false
	var fill:=StyleBoxFlat.new()
	fill.bg_color=Color("63e5bd")
	_bar.add_theme_stylebox_override("fill",fill)

func active() -> bool:
	return phase!=Phase.OFF

static func time_added(fraction: float) -> int:
	# Round to whole game minutes. Ignore sub-threshold plug-ins.
	return 0 if fraction>1.-MIN_MISSING else clampi(ceili(480.*(1.-fraction)-1e-8),1,480)

static func range_text(vehicle) -> String:
	var miles: float=vehicle.ev_miles*vehicle.charge
	var percent: String="%.1f%%"%(vehicle.charge*100.)
	if vehicle.charge>0. and vehicle.charge<.001:
		percent="<0.1%"
	return "%s%s   /   %.1f mi"%["LOW   " if vehicle.charge<=LOW else "EV   ",percent,miles]

func snapshot() -> Dictionary:
	var result: Dictionary={}
	for vehicle in world._drivable:
		result[str(vehicle.get_meta("vehicle_id"))]=vehicle.charge
	return result

func restore(values: Dictionary) -> void:
	if active():
		_close(false)
	for vehicle in world._drivable:
		vehicle.charge=float(values.get(str(vehicle.get_meta("vehicle_id")),1.))

func _near(vehicle) -> Station:
	for site in stations:
		if site.nearby(vehicle):
			return site
	return null

func _busy() -> bool:
	return (world._driving_trial.active or world._taxi.active or world._freight.active
		or world.carrying or world.story_mission.status=="active"
		or not world.venue_job_active.is_empty() or not world.civic_job_active.is_empty())

func reason(vehicle,site: Station) -> String:
	if not is_instance_valid(vehicle) or world.current_car!=vehicle or not vehicle.occupied or vehicle.ev_miles==0 or vehicle.is_police or vehicle not in world._drivable:
		return "Enter a campaign EV."
	if not vehicle.is_on_floor() or absf(vehicle.speed)>.08 or vehicle.velocity.length()>.35:
		return "Stop on the marked pad."
	if vehicle.condition<=18.:
		return "Repair the vehicle first."
	if site==null or not site.aligned(vehicle):
		return "Center the car between the lines, facing along the bay."
	if time_added(vehicle.charge)==0:
		return "Nearly full. Drive %.2f mi more."%((vehicle.charge-1.+MIN_MISSING)*vehicle.ev_miles) if vehicle.charge<1. else "Battery full."
	if world.heat>.01 or _busy():
		return "Clear heat and finish active jobs before charging."
	if not site.clear_for(vehicle):
		return "Bay occupied. Wait for the area to clear."
	if world.day_night.day_index>=world.day_night.MAX_DAY_INDEX and world.day_night.hour+time_added(vehicle.charge)/60.>=24.:
		return "Calendar limit reached."
	return ""

func prompt(vehicle,pad: bool) -> String:
	var key:="R3" if pad else "J"
	var site:=_near(vehicle)
	if vehicle.charge<=0.:
		return key+"   •   Charge at bay or request 2 mi emergency reserve"
	if site!=null:
		return key+"   Relay charge   •   "+site.NAMES[site.site] if site.aligned(vehicle) else "Relay   •   Center the car, stop under the canopy"
	if vehicle.charge<=LOW and not _busy():
		return key+"   Route to nearest Relay"
	return ""

func request() -> void:
	var vehicle=world.current_car
	if active() or get_tree().paused or vehicle==null or vehicle.is_police or not vehicle.occupied or vehicle.ev_miles<=0 or vehicle not in world._drivable:
		return
	var site:=_near(vehicle)
	var refusal:=reason(vehicle,site)
	if not refusal.is_empty():
		if vehicle.charge<=0. and absf(vehicle.speed)<=.08 and vehicle.velocity.length()<=.35 and vehicle.is_on_floor() and vehicle.condition>18.:
			# Recovery never advances time or replaces a job waypoint.
			vehicle.charge=2./vehicle.ev_miles
			world._notify("Roadside reserve • 2 mi. Drive to a Relay bay.")
		elif site==null and _busy():
			world._notify("Finish your job before replacing its route.")
		elif site==null:
			var target:=stations[0]
			for s in stations:
				if s.position.distance_squared_to(vehicle.position)<target.position.distance_squared_to(vehicle.position):
					target=s
			world.set_navigation_waypoint(Station.SITES[target.site],false)
			world._notify("Relay charging   /   "+Station.NAMES[target.site])
		else:
			world._notify(refusal)
		return
	car=vehicle
	bay=site
	_pose=car.global_transform
	arrival=car.charge
	minutes=time_added(arrival)
	started=world.day_night.hour
	start_day=world.day_night.day_index
	elapsed=0.
	phase=Phase.QUOTE
	_root.offset_top=-185.
	visible=true
	get_tree().paused=true
	_title.text="RELAY    /    "+Station.NAMES[bay.site].to_upper()+"    •    NO FEE"
	_detail.text="%s   →   100%%   /   %d mi\n%s  →  %s    (+%dh %02dm)"%[range_text(car),car.ev_miles,_clock(0.),_clock(1.),int(minutes/60),minutes%60]
	_bar.value=arrival*100.
	_help.text="Enter / A   Charge       Esc / B   Cancel"

func _clock(f: float) -> String:
	var total:=floori(started*60.+minutes*f)
	return "%02d:%02d%s"%[int(total/60)%24,total%60," tomorrow" if total>=1440 else ""]

func _start() -> void:
	if not _valid() or not reason(car,bay).is_empty():
		_close(false)
		return
	phase=Phase.LAPSE
	_root.offset_top=-151.
	for child in world.get_children():
		if child is CanvasLayer and child!=self and child!=world.game_menu and child.visible:
			_was_visible.append(child)
			child.hide()
	_inside=world._driver_view_station
	if is_instance_valid(_inside):
		_inside.call("camera_mode",false)
		world.player.visual.visible=world._rider_was_visible
	_previous_camera=world.get_viewport().get_camera_3d()
	_shot.global_position=bay.position+Vector3(-7.4,2.6,7.65)
	_shot.look_at(bay.position+Vector3(.32,1.6,0.))
	_shot.make_current()
	_shot.reset_physics_interpolation()
	_help.text="Enter / A   Skip to full       Esc / Start   Pause"
	_render(0.)

func _render(f: float) -> void:
	var hour:=started+minutes*f/60.
	_last_render=elapsed
	world.day_night.preview_light(hour)
	bay.light_for(hour)
	_bar.value=lerpf(arrival,1.,f)*100.
	_title.text="RELAY    /    "+Station.NAMES[bay.site].to_upper()+("    •    CHARGING" if f<1. else "    •    FULL")
	_detail.text="%s   →   %s     •     %.1f%%   →   %.1f%%"%[_clock(0.),_clock(f),arrival*100.,_bar.value]

func _valid() -> bool:
	return is_instance_valid(car) and world.current_car==car and car.occupied and car.global_transform.is_equal_approx(_pose) and car.charge==arrival and world.day_night.day_index==start_day and world.day_night.hour==started

func _process(delta: float) -> void:
	if not active():
		if floori(60.*_last_hour)!=floori(60.*world.day_night.hour):
			_last_hour=world.day_night.hour
			for site in stations:
				site.light_for(_last_hour)
		return
	if world.game_menu.is_open():
		visible=false
		return
	visible=true
	if not _valid():
		_close(false)
		return
	if phase==Phase.LAPSE:
		elapsed+=delta
		if elapsed>=DURATION:
			_close(true)
		elif elapsed-_last_render>=.05:
			_render(minf(1.,elapsed/(DURATION-.35)))

func _input(event: InputEvent) -> void:
	if not active() or world.game_menu.is_open() or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ev_charge"):
		if phase==Phase.QUOTE:
			_start()
		else:
			_close(true)
	elif event.is_action_pressed("game_pause") and phase==Phase.LAPSE:
		hide()
		world.game_menu.open_pause()
	elif phase==Phase.QUOTE and (event.is_action_pressed("game_back") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("game_pause")):
		_close(false)

func interrupt() -> void:
	_close(false)

func _close(complete: bool) -> void:
	if not active():
		return
	var commit_now:=complete and phase==Phase.LAPSE and _valid() and reason(car,bay).is_empty()
	phase=Phase.OFF
	hide()
	if commit_now:
		# No awaits or input between the energy, date and simulation updates.
		car.charge=1.
		world.day_night.advance_hour(minutes/60.)
		world.road_restrictions.advance(minutes)
		world.ambient_civic.advance(minutes)
		world._notify("Charged   •   "+range_text(car)+"   •   Ready "+_clock(1.))
	else:
		world.day_night.preview_light(world.day_night.hour)
	bay.light_for(world.day_night.hour)
	for layer_node in _was_visible:
		if is_instance_valid(layer_node):
			layer_node.show()
	_was_visible.clear()
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	if is_instance_valid(_inside) and world._driver_view_station==_inside:
		_inside.call("camera_mode",true)
		world.player.visual.hide()
	_inside=null
	_previous_camera=null
	car=null
	bay=null
	get_tree().paused=world.game_menu.is_open()

func _exit_tree() -> void:
	if active() and get_tree()!=null:
		get_tree().paused=false
