extends CanvasLayer
## The door wipe and inset render conceal the collision-safe floor change.
const DOOR_TIME=.42
const Cabin = preload("res://scripts/synaxis_lift_cabin.gd")
const GeneratedAudio=preload("res://scripts/synaxis_generated_audio.gd")
const AudioMix=preload("res://scripts/audio_mix.gd")
var elapsed:=0.0
var duration:=0.0
var transferred:=false
var active:=false
var _left:ColorRect
var _right:ColorRect
var _display:Label
var _floor_display:Label
var _from_floor:=0
var _to_floor:=0
var _motor:AudioStreamPlayer
var _cabin:TextureRect
const Ui=preload("res://scripts/ui_style.gd")
var _ride_card: PanelContainer
var _ride_status: Label
var _ride_goal: Label
var _ride_progress: ProgressBar

func _ready() -> void:
	layer=7
	_left=_panel()
	_right=_panel()
	_left.anchor_left=0.0
	_left.anchor_right=.5
	_right.anchor_left=.5
	_right.anchor_right=1.0
	for panel in [_left,_right]:
		panel.anchor_bottom=1.0
		var seam:=ColorRect.new()
		seam.color=Color("88959a")
		seam.anchor_top=0.0
		seam.anchor_bottom=1.0
		seam.anchor_left=1.0 if panel==_left else 0.0
		seam.anchor_right=seam.anchor_left
		seam.offset_left=-3.0 if panel==_left else 0.0
		seam.offset_right=0.0 if panel==_left else 3.0
		panel.add_child(seam)
	# The cabin itself keeps its small physical display. This separate card
	# stays above the cabin and door wipe without another 3D render pass.
	_ride_card=PanelContainer.new()
	_ride_card.name="RideStatus"
	_ride_card.anchor_left=1.0
	_ride_card.anchor_right=1.0
	_ride_card.offset_left=-414.0
	_ride_card.offset_right=-24.0
	_ride_card.offset_top=24.0
	_ride_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_ride_card.add_theme_stylebox_override("panel",Ui.card(.86,12))
	add_child(_ride_card)
	var stack:=VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_ride_card.add_child(stack)
	_display=_ride_label(stack,"Destination",16,Ui.AMBER)
	_floor_display=_ride_label(stack,"PassingFloor",30,Ui.ACCENT)
	_ride_status=_ride_label(stack,"DoorStatus",15,Ui.TEXT)
	_ride_progress=ProgressBar.new()
	_ride_progress.name="RideProgress"
	_ride_progress.max_value=1.0
	_ride_progress.step=0.0
	_ride_progress.show_percentage=false
	_ride_progress.custom_minimum_size.y=5.0
	_ride_progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_ride_progress.add_theme_stylebox_override("background",Ui.meter(Color("29363e")))
	_ride_progress.add_theme_stylebox_override("fill",Ui.meter(Ui.ACCENT))
	stack.add_child(_ride_progress)
	_ride_goal=_ride_label(stack,"QuestGoal",15,Ui.MUTED)
	var motor_stream:=GeneratedAudio.stream("lift_motor",true)
	if motor_stream!=null:
		AudioMix.ensure()
		_motor=AudioStreamPlayer.new()
		_motor.name="CabinMotor"
		_motor.stream=motor_stream
		_motor.bus=AudioMix.ROOM_EFFECTS
		_motor.volume_db=-22.0
		add_child(_motor)
	hide()

func _ride_label(parent: Control, id: String, font_size: int, tint: Color) -> Label:
	var label:=Label.new()
	label.name=id
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label

static func public_floor(level: int) -> String:
	return "B%d"%absi(level) if level<0 else ("G" if level==0 else str(level+1))

func _panel() -> ColorRect:
	var panel:=ColorRect.new()
	panel.color=Color("414b50")
	# Static brushed-metal strips move with each panel.
	for i in range(12):
		var strip:=ColorRect.new()
		strip.color=Color(.72,.77,.79,.035 if i%2==0 else .075)
		strip.anchor_left=float(i)/12.0
		strip.anchor_right=float(i+1)/12.0
		strip.anchor_bottom=1.0
		strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		panel.add_child(strip)
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	return panel

func begin(from:int,to:int,title:String,goal:String="") -> void:
	elapsed=0.0
	transferred=false
	active=true
	_from_floor=from
	_to_floor=to
	# Express ride is perceptibly longer, not nine individual floor loads.
	duration=2.10 if absi(to-from)>1 else 1.35
	_display.text="CAR 02  /  DESTINATION: "+title
	_ride_goal.text="CURRENT GOAL  /  "+goal
	_ride_goal.visible=not goal.is_empty()
	if _cabin == null:
		_cabin = Cabin.new()
		add_child(_cabin)
		move_child(_cabin,_ride_card.get_index())
	show()
	_apply(0.0)
	_cabin.call("start", _floor_display.text, public_floor(_to_floor))

func _apply(closed:float) -> void:
	var half:=get_viewport().get_visible_rect().size.x*.5
	var offset:=half*(1.0-closed)
	_left.offset_left=-offset
	_left.offset_right=-offset
	_right.offset_left=offset
	_right.offset_right=offset
	var fraction:=clampf((elapsed-DOOR_TIME)/maxf(.01,duration-2.0*DOOR_TIME),0.0,1.0)
	var floor_number:=roundi(lerpf(float(_from_floor),float(_to_floor),fraction))
	var floor_text:=public_floor(floor_number)
	_floor_display.text=("↑  " if _to_floor>_from_floor else "↓  ")+floor_text
	var status:="DOORS CLOSING" if elapsed<DOOR_TIME else ("DOORS OPENING" if elapsed>=duration-DOOR_TIME else "CAR IN TRANSIT")
	if _ride_status.text!=status:
		_ride_status.text=status
	_ride_progress.value=fraction
	_cabin.call("update_presentation", _floor_display.text, smoothstep(.91, 1.0, closed))

## True once when the destination doors begin to open.
func advance(delta:float) -> bool:
	if not active:
		return false
	var opening_time:=duration-DOOR_TIME
	var was_opening:=elapsed>=opening_time
	elapsed=minf(duration,elapsed+maxf(0.0,delta))
	var closed:=smoothstep(0.0,DOOR_TIME,elapsed)*(1.0-smoothstep(opening_time,duration,elapsed))
	_apply(closed)
	var opening:=elapsed>=opening_time
	if is_instance_valid(_motor):
		if elapsed>=DOOR_TIME and not opening and not _motor.playing:
			_motor.play()
		elif opening and _motor.playing:
			_motor.stop()
	return opening and not was_opening

func transfer_ready() -> bool:
	return active and not transferred and elapsed>=DOOR_TIME

func complete() -> bool:
	return active and elapsed>=duration

func reset() -> void:
	if is_instance_valid(_motor):
		_motor.stop()
	active=false
	transferred=false
	if _cabin != null:
		_cabin.call("finish")
	hide()
