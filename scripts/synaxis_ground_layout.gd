extends RefCounted
## Ground-floor zoning shared by physical collision, encounter and radar.
const BREAKROOM_FRONT=6.05
const BREAKROOM_WEST=-8.32
const BREAKROOM_EAST=-1.95
const BREAKROOM_REAR=9.85
const DOOR_LEFT=-5.15
const DOOR_RIGHT=-3.25
const BREAKROOM_EDGES=[
	[Vector2(BREAKROOM_WEST,BREAKROOM_FRONT),Vector2(DOOR_LEFT,BREAKROOM_FRONT)],
	[Vector2(DOOR_RIGHT,BREAKROOM_FRONT),Vector2(BREAKROOM_EAST,BREAKROOM_FRONT)]
]
static func in_breakroom(local:Vector3) -> bool:
	return local.is_finite() and local.x>BREAKROOM_WEST+.10 and local.x<BREAKROOM_EAST-.10 and local.z>BREAKROOM_FRONT+.12 and local.z<BREAKROOM_REAR and absf(local.y-1.15)<.8

# Shared human-scale workstation dimensions (Godot units = metres).
# Y is the finished desktop height, not its center or the actor origin.
const DESK_04 = Vector3(1.60,.75,.80)
const RECORDS_DESK = Vector3(1.80,.75,.80)
const IT_DESK = Vector3(1.80,.75,.80)
const LEGACY_DESK_HEIGHT = 1.08
const DESK_04_CENTER = Vector3(4.5,0,1.7)
const RECORDS_CENTER = Vector3(-5,0,2.55)
static func desktop_offset(dimensions:Vector3) -> float:
	return dimensions.y-LEGACY_DESK_HEIGHT

# Two analyst seats in the underused east-side office bay, outside the
# arrival lane, existing executive desk and employee folder interaction.
const ANALYST_DESK = Vector3(1.60,.75,.80)
const ANALYST_CENTERS = [Vector3(4.40,0,-2.70),Vector3(6.40,0,-2.70)]
const ANALYST_CHAIR_OFFSET = Vector3(0,0,.85)
const ANALYST_DIVIDER_CENTER = Vector3(5.40,.60,-2.70)
const ANALYST_DIVIDER_SIZE = Vector3(.065,1.20,.85)
