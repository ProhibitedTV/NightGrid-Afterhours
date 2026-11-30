extends RefCounted
## Offline / headless survey, never used in the frame loop or active layout.
const Plan = preload("res://scripts/world_plan.gd")
const HQ = preload("res://scripts/synaxis_office.gd")
const Forecourt = preload("res://scripts/synaxis_forecourt.gd")
# Matches city_details perimeter geometry. Measure inside of the .48 m curb.
const CURB_CENTER = 20.8
const CURB_WIDTH = .48
const FRONT_PODIUM_WIDTH = 30.0
const FRONT_PODIUM_DEPTH = 30.0
const PEDESTRIAN_BAND = 2.2
const SERVICE_LANE = 5.5

static func xz(v: Vector3) -> Vector2:
	return Vector2(v.x,v.z)

static func footprint(center: Vector3, size: Vector3) -> Rect2:
	return Rect2(xz(center)-xz(size)*.5,xz(size))

static func survey(office: Node3D) -> Dictionary:
	var center := Vector2(HQ.BLOCK)+Vector2(.5,.5)
	center *= Plan.BLOCK_SIZE
	var curb_half := CURB_CENTER-CURB_WIDTH*.5
	var site := Rect2(center-Vector2.ONE*curb_half,Vector2.ONE*curb_half*2.0)
	var origin := xz(HQ.ORIGIN)
	var floor_body := office.get_node("FloorCollision") as StaticBody3D
	var floor_shape := floor_body.get_child(0) as CollisionShape3D
	var old_floor := footprint(floor_body.position+HQ.ORIGIN,(floor_shape.shape as BoxShape3D).size)
	var parking := office.get_node("FounderParking/ParkingSurface") as MeshInstance3D
	var old_parking := footprint(parking.position+HQ.ORIGIN,(parking.mesh as BoxMesh).size)
	var frontage := Rect2(origin+Forecourt.FRONTAGE.position,Forecourt.FRONTAGE.size)
	var profile := Plan.lot_profile(HQ.BLOCK.x,HQ.BLOCK.y,1)
	var neighbor := Rect2(center.x+10.5-float(profile["width"])*.5,center.y-Plan.PUBLIC_FACADE_SETBACK,float(profile["width"]),float(profile["depth"]))
	var alley := Rect2(center+Vector2(-1.9,3.0-12.5),Vector2(3.8,25.0))
	# Deliberate asymmetric west / east setbacks, not a centered upscale.
	# Keep existing north facade plane and approach, reserve east servicing.
	var podium := Rect2(site.position.x+2.44,old_floor.position.y,FRONT_PODIUM_WIDTH,FRONT_PODIUM_DEPTH)
	var west := podium.position.x-site.position.x
	var east := site.end.x-podium.end.x
	var south := site.end.y-podium.end.y
	var north := podium.position.y-site.position.y
	return {"block":HQ.BLOCK,"site":site,"existing_hq":old_floor,"existing_parking":old_parking,
		"existing_forecourt":frontage,"neighbor":neighbor,"service_alley":alley,"candidate_podium":podium,
		"existing_area_m2":old_floor.get_area(),"candidate_area_m2":podium.get_area(),
		"neighbor_overlap_m2":podium.intersection(neighbor).get_area(),
		"parking_overlap_m2":podium.intersection(old_parking).get_area(),
		"alley_overlap_m2":podium.intersection(alley).get_area(),
		"forecourt_overlap_m2":podium.intersection(frontage).get_area(),
		"west_clear_m":west,"east_clear_m":east,"south_clear_m":south,"north_clear_m":north,
		"parking_over_curb_m":maxf(0.0,old_parking.end.y-site.end.y),
		"site_contains_candidate":site.encloses(podium),
		"candidate_preserves_entry_x":HQ.ENTRY.x>podium.position.x and HQ.ENTRY.x<podium.end.x,
		"candidate_requires_redevelopment":podium.intersects(neighbor) or podium.intersects(old_parking) or podium.intersects(alley)}
