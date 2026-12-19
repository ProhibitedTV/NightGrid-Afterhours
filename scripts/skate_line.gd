extends RefCounted
## One fixed-step input history and scoring ledger per equipped board.
## Only best_line survives a restore. Pending tricks must roll away first.
const NAMES = ["Ollie","Kickflip","Heelflip","BS shove-it","FS shove-it","360 flip"]
const POINTS = [60,180,190,145,155,320]
const MAX_SCORE = 9999999
const LINK_SECONDS = 1.45
const CATCH_TIME = .255
var best_line := 0
var total := 0
var line := 0
var multiplier := 0
var link := 0.
var pending := 0
var trick := -1
var spin := 0.
var switch_stance := false
var label := ""
var feedback := 0.
var charge := 0.
var power := 0.
var _neutral := 0.
var _scoop := 0
var _ready := false
var _last_trick := -1
var _rail_points := 0
var _rail_distance := 0.
var manual := false
var _manual_metres := 0.
var _manual_points := 0

func reset() -> void:
	total = 0
	switch_stance = false
	_ready = false
	_break_line()
	label = ""
	feedback = 0.

func _break_line() -> void:
	manual = false
	trick = -1
	spin = 0.
	charge = 0.
	_scoop = 0
	pending = 0
	_last_trick = -1
	multiplier = 0
	link = 0.
	line = 0

func tick(dt: float, rolling: bool) -> void:
	feedback = maxf(0.,feedback-dt)
	if rolling and link>0.:
		link = maxf(0.,link-dt)
		if link==0.:
			_last_trick = -1
			multiplier = 0
			line = 0

# A held back stick stores compression. Crossing center gets a short grace
# period, so real analog flicks can traverse neutral over several samples.
func sample(dt: float, support: bool) -> bool:
	var flick := Input.get_vector("skate_left","skate_right","skate_pop","skate_load")
	var stick := Input.get_vector("look_left","look_right","look_up","look_down")
	if stick.length_squared()>flick.length_squared():
		flick = stick
	var jump := Input.is_action_pressed("jump")
	if not jump and flick.length()<.25:
		_ready = true
	if not support:
		if jump or flick.length()>.5:
			_ready = false
		return false
	if not _ready:
		return false
	var chosen := -1
	if jump:
		chosen = 0
	elif Input.is_action_pressed("skate_left") or Input.is_action_pressed("skate_right"):
		chosen = 1 if flick.x<0 else 2
		if Input.is_action_pressed("skate_load") and Input.is_action_pressed("sprint"):
			chosen = 5
		elif Input.is_action_pressed("sprint"):
			chosen += 2
	elif flick.y>.52:
		charge = minf(1.,charge+dt*2.8)
		_neutral = .15
		if absf(flick.x)>.48:
			_scoop = int(signf(flick.x))
	elif charge>0.:
		_neutral -= dt
		if flick.y<-.48:
			chosen = 0 if absf(flick.x)<.34 else (1 if flick.x<0 else 2)
			if _scoop!=0 and _scoop*flick.x<-.4:
				chosen = 5
		elif absf(flick.x)>.77:
			chosen = 3 if flick.x<0 else 4
		elif _neutral<=0.:
			charge = 0.
			_scoop = 0
	if chosen<0:
		return false
	trick = chosen
	if pending==0:
		label = NAMES[trick]
	power = charge
	charge = 0.
	_scoop = 0
	_ready = false
	spin = 0.
	return true

func rotate_air(dt: float) -> void:
	if trick<0:
		return
	var axis := Input.get_axis("skate_spin_right","skate_spin_left")
	# Holding through a charged jump adds enough angular speed for a full turn.
	spin = clampf(spin+axis*dt*(8.15+4.15*power),-TAU,TAU)

func aligned() -> bool:
	return absf(spin-roundf(spin/PI)*PI)<.62

func catch_trick() -> void:
	if trick<0:
		return
	var half_turns := roundi(absf(spin)/PI)
	if half_turns%2==1:
		switch_stance = not switch_stance
	var name: String = NAMES[trick]
	if half_turns>0:
		name += " %d" % (half_turns*180)
	if pending>0:
		name = _append_trick(name)
	label = name
	var value: int = POINTS[trick] + 110*half_turns
	if trick==_last_trick and half_turns==0:
		value = roundi(value*.55)
	pending += value
	_last_trick = trick
	trick = -1
	spin = 0.

func _append_trick(name: String) -> String:
	# Keep long manual chains within the HUD while retaining their full value.
	return (label if label.length()<32 else "… "+label.get_slice(" + ",label.get_slice_count(" + ")-1))+" + "+name

func lock_rail(sideways: bool) -> void:
	catch_trick()
	label = _append_trick("Boardslide" if sideways else "50-50")
	_rail_distance = 0.
	_rail_points = 0

func grind(distance: float, sideways: bool) -> void:
	_rail_distance += distance
	var value := floori(_rail_distance*(90. if sideways else 65.))
	pending += value-_rail_points
	_rail_points = value

func roll_manual(distance: float) -> void:
	if not manual:
		manual = true
		_manual_metres = 0.
		_manual_points = 0
		label = _append_trick("Manual") if pending else "Manual"
	_manual_metres += distance
	# A tap at rest cannot award points. Cap a single hold at 12 metres.
	var value := floori(clampf(_manual_metres-.75,0.,12.)*32.)
	pending += value-_manual_points
	_manual_points = value

func bail() -> void:
	_break_line()
	label = "Bail  /  line lost"
	feedback = 1.2

func land(speed: float) -> void:
	catch_trick()
	if pending==0:
		return
	if speed<1.2:
		_break_line()
		label = "Roll away to score"
		feedback = 1.1
		return
	multiplier = mini(5,multiplier+1)
	var award := pending*multiplier
	line = mini(MAX_SCORE,line+award)
	total = mini(MAX_SCORE,total+award)
	best_line = maxi(best_line,line)
	pending = 0
	link = LINK_SECONDS
	feedback = LINK_SECONDS
	label += "  +%d  (×%d)" % [award,multiplier]

func readout() -> String:
	if trick>=0:
		var name: String = NAMES[trick] if pending==0 else _append_trick(NAMES[trick])
		return "%s  •  %d°" % [name,roundi(rad_to_deg(absf(spin)))]
	if pending>0 or manual:
		return "%s  •  %d pending" % [label,pending]
	if feedback>0.:
		return label + ("  •  Line %d" % line if line else "")
	if charge>0.:
		return "Loaded %d%%  •  flick up or across" % roundi(charge*100)
	return "Score %d  •  Best line %d" % [total,best_line]
