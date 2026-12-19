extends "res://tools/qa/urban_review.gd"
## Reuse the same driver, car, camera and route, in a single isolated process.
var phase := ""

func _rain()->bool:
	if phase=="wet": return await super._rain()
	world.day_night.set_weather("clear")
	world.day_night.set_hour({"day":12.5,"dusk":18.5,"night":22.1}[phase])
	for i in 30: await RenderingServer.frame_post_draw
	return world.day_night.surface_film()==0.

func _drive(film:bool)->bool:
	if not film: return false
	var folder := out
	for key in ["day","dusk","night","wet"]:
		phase=key
		out=folder.path_join(key)
		if DirAccess.make_dir_absolute(out)!=OK or not await super._drive(true): return false
		info[key]=info["lap0"].duplicate()
		info[key]["hour"]=world.day_night.hour
	out=folder
	return true
