extends RefCounted
## East collaboration suite. Coordinates are floor-local metres. Leave the
## west equipment/stand-up path, engineering lab and lift untouched.
const WEST = 2.65
const EAST = 8.24
const FRONT = 5.75
const REAR = 9.78
const HEAD = 2.70
const DOOR_LEFT = 6.20
const DOOR_RIGHT = 7.70
const DOOR_HEIGHT = 2.35
const PANE = .024
const FRAME = .056
const DEPTH = .08

static func collision_schedule(level: int) -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	if level<2 or level>4:
		return rows
	rows.append({"at":Vector3(WEST,HEAD*.5,(FRONT+REAR)*.5),"size":Vector3(DEPTH,HEAD,REAR-FRONT)})
	for interval in [Vector2(WEST,DOOR_LEFT),Vector2(DOOR_RIGHT,EAST)]:
		rows.append({"at":Vector3((interval.x+interval.y)*.5,HEAD*.5,FRONT),"size":Vector3(interval.y-interval.x,HEAD,DEPTH)})
	rows.append({"at":Vector3((DOOR_LEFT+DOOR_RIGHT)*.5,(HEAD+DOOR_HEIGHT)*.5,FRONT),"size":Vector3(DOOR_RIGHT-DOOR_LEFT,HEAD-DOOR_HEIGHT,DEPTH)})
	return rows

static func schedule(level: int) -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	if level<2 or level>4:
		return rows
	# Pane edges live within the metal channels, with no coincident faces.
	for interval in [Vector2(WEST,DOOR_LEFT),Vector2(DOOR_RIGHT,EAST)]:
		_run(rows,interval.x,interval.y,FRONT,false)
	_run(rows,FRONT,REAR,WEST,true)
	# Door jambs lie outside the clear 1.50 m opening, using the ends of
	# the adjacent framed runs. Open portal; no implied animated door.
	_add(rows,"steel",Vector3((DOOR_LEFT+DOOR_RIGHT)*.5,DOOR_HEIGHT+FRAME*.5,FRONT),Vector3(DOOR_RIGHT-DOOR_LEFT,FRAME,DEPTH))
	_add(rows,"meeting_glass",Vector3((DOOR_LEFT+DOOR_RIGHT)*.5,(DOOR_HEIGHT+FRAME+HEAD-FRAME)*.5,FRONT),Vector3(DOOR_RIGHT-DOOR_LEFT,HEAD-DOOR_HEIGHT-2*FRAME,PANE))
	_add(rows,"steel",Vector3((DOOR_LEFT+DOOR_RIGHT)*.5,HEAD-FRAME*.5,FRONT),Vector3(DOOR_RIGHT-DOOR_LEFT,FRAME,DEPTH))
	_add(rows,"steel",Vector3((DOOR_LEFT+DOOR_RIGHT)*.5,.006,FRONT),Vector3(DOOR_RIGHT-DOOR_LEFT,.012,DEPTH))
	return rows

static func _add(rows: Array[Dictionary], material: String, at: Vector3, size: Vector3) -> void:
	rows.append({"material":material,"at":at,"size":size})

static func _run(rows: Array[Dictionary], lo: float, hi: float, fixed: float, along_z: bool) -> void:
	var length := hi-lo
	var count := maxi(1,ceili(length/1.25))
	var pitch := length/count
	for i in range(count+1):
		# At the meeting room's front-west corner the front wall owns the
		# corner post. The west run starts beyond the shared channel.
		if along_z and i==0:
			continue
		var pos := clampf(lo+float(i)*pitch,lo+FRAME*.5,hi-FRAME*.5)
		_piece(rows,"steel",pos,HEAD*.5,fixed,FRAME,HEAD,DEPTH,along_z)
	for i in range(count):
		var start := lo+float(i)*pitch
		var end := start+pitch
		var left := FRAME if i==0 else FRAME*.5
		var right := FRAME if i==count-1 else FRAME*.5
		var center := (start+left+end-right)*.5
		var clear := end-start-left-right
		_piece(rows,"meeting_glass",center,HEAD*.5,fixed,clear,HEAD-2*FRAME,PANE,along_z)
		# Two thin visual manifestation bands make clear panes readable.
		for y in [1.05,1.45]:
			_piece(rows,"meeting_band",center,y,fixed,clear,.055,PANE+.002,along_z)
	for y in [FRAME*.5,HEAD-FRAME*.5]:
		_piece(rows,"steel",(lo+hi)*.5,y,fixed,length,FRAME,DEPTH,along_z)

static func _piece(rows: Array[Dictionary], material: String, along: float, y: float, fixed: float, width: float, height: float, depth: float, along_z: bool) -> void:
	var at := Vector3(fixed,y,along) if along_z else Vector3(along,y,fixed)
	var size := Vector3(depth,height,width) if along_z else Vector3(width,height,depth)
	_add(rows,material,at,size)
