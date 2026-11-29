extends SceneTree
## Real screenshot capture from the actual playable Godot scene.
## Run with an actual display server (Xvfb+Mesa or desktop): NEVER --headless.
## Screenshots are PNGs straight from the rendering viewport; no mockups,
## AI images, stock images, compositing or external screenshot replacements.
const DIRECTORY = "res://docs/screenshots/anubis-placement-20261129"
var game: Node3D
var camera: Camera3D
var hud: CanvasLayer
var menu: CanvasLayer
var results: Array[String] = []

func _initialize() -> void:
	call_deferred("_capture_all")

func _abort(reason: String) -> void:
	push_error("SCREENSHOT_CAPTURE: " + reason)
	quit(1)

func _capture_all() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	game = packed.instantiate()
	root.add_child(game)
	await process_frame
	camera = game.get("camera")
	hud = game.get_node_or_null("HUD")
	menu = game.get_node_or_null("GameMenus")
	menu.call("hide_for_game")
	game.set_process(false)
	(game.get("player") as CharacterBody3D).set_physics_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	var clock: Node = game.get("day_night")
	clock.set("paused",true)
	clock.call("set_hour",12.5)
	var city: Node3D = game.get("city_details")
	if "--brickwater-props-only" in OS.get_cmdline_user_args():
		await _capture_brickwater(city)
		return
	var quay := Vector3(-29,1.15,-203)
	_stage_street(quay,quay+Vector3(5,3,6),quay,false)
	await _settle()
	var chunk := (city.get("_loaded") as Dictionary).get(Vector2i(-1,-4)) as Node3D
	var counter: Node3D
	if chunk != null:
		for child in chunk.get_children():
			if str(child.name).begins_with("MarketCounter_"):
				counter = child as Node3D
				break
	if counter == null:
		_abort("Missing real market counter")
		return
	var stock: Array = counter.get("_stock")
	var art = load("res://scripts/anubis_market_art.gd")
	var variant: int = counter.get("stock_variant")
	var target := counter.global_position + Vector3(0,1.30,0)
	camera.global_position = target + Vector3(1.0,1.25,2.55)
	camera.look_at(target,Vector3.UP)
	for i in range(stock.size()):
		art.fit_stock(stock[i],variant+i,Vector3(.55,.32,.45),Vector3(float(i-1),1.23,0),false)
	await _settle()
	if not await _screenshot("01-market-before.png"):
		return
	for i in range(stock.size()):
		art.fit_stock(stock[i],variant+i,Vector3(.55,.32,.45),Vector3(float(i-1),1.23,0))
	await _settle()
	if not await _screenshot("02-market-after.png"):
		return
	# North Quay has bins and bollards. Glassline has the planter category.
	# Explicitly visit both districts; the former single-block assumption
	# silently omitted planters and caused the screenshot verifier to fail.
	var seen: Dictionary = {}
	for block in [Vector2i(-3,-4),Vector2i(1,-1)]:
		var street := Vector3((float(block.x)+.5)*58.0,1.15,(float(block.y)+.5)*58.0)
		_stage_street(street,street+Vector3(5,3,6),street,false)
		await _settle()
		var sc := (city.get("_loaded") as Dictionary).get(block) as Node3D
		var group := sc.get_node_or_null("AnubisStreetFurniture") if sc != null else null
		if group == null:
			_abort("Missing street props in "+str(block))
			return
		for child in group.get_children():
			var view := child as MeshInstance3D
			var id: String = str(view.get_meta("anubis_dressing_asset"))
			var kind: String = id.get_slice("-",0)
			if seen.has(kind):
				continue
			seen[kind]=true
			var bounds: AABB = view.global_transform * view.mesh.get_aabb()
			var focus := bounds.get_center()
			var distance := maxf(1.3,bounds.size.length()*1.25)
			camera.global_position = focus+Vector3(distance*.7,distance*.65,distance)
			camera.look_at(focus,Vector3.UP)
			await _settle()
			if not await _screenshot("03-street-"+kind+".png"):
				return
	for required in ["bin","bollard","planter"]:
		if not seen.has(required):
			_abort("Missing required street category "+required)
			return
	# Helix is a continuous physical lot, not a remote interior. Stage the
	# real player inside the existing room and enable its local light.
	var cafe_at: Vector3 = game.get("venue_system").call("venue_position","helix_espresso")
	_stage_street(cafe_at,cafe_at+Vector3(3,3,5),cafe_at,false)
	var cafe: Node3D = city.get("_loaded")[Vector2i(0,-3)].get_node("WalkInLot_1")
	if cafe.get("physical_venue_id") != "helix_espresso":
		_abort("Missing physical cafe")
		return
	var player: CharacterBody3D = game.get("player")
	player.global_position = cafe.call("service_counter")
	city.call("update_walk_in_light",player.global_position)
	var cafe_props := cafe.get_node_or_null("AnubisHospitality")
	if cafe_props == null:
		_abort("Missing physical cafe art")
		return
	var focus: Vector3 = cafe_props.get_child(0).global_position
	camera.global_position = cafe.to_global(Vector3(-2.1,2.5,1.2))
	camera.look_at(focus,Vector3.UP)
	await _settle()
	if not await _screenshot("04-helix_espresso.png"):
		return
	# Open arcade at a valid local hour; preserve gameplay entry path.
	clock.call("set_hour",19.5)
	for id in ["copper_cup","ink_tonic","insert_coin"]:
		var at: Vector3 = game.get("venue_system").call("venue_position",id)
		_stage_street(at,at+Vector3(3,3,5),at,false)
		game.call("_toggle_interior")
		var rooms: Node = game.get("interiors")
		if not rooms.call("is_inside") or rooms.call("active_site_id") != id:
			_abort("Could not enter "+id)
			return
		var room: Node3D = rooms.get("_room")
		var prop: MeshInstance3D
		if id == "insert_coin":
			for item in room.find_children("*","MeshInstance3D",true,false):
				if item.get_meta("anubis_dressing_asset","") == "spare-crt":
					prop = item as MeshInstance3D
					break
		else:
			var furnishings := room.get_node_or_null("AnubisHospitality")
			if furnishings != null:
				prop = furnishings.get_child(0) as MeshInstance3D
		if prop == null:
			_abort("No imported asset at "+id)
			return
		var bounds: AABB = prop.global_transform * prop.mesh.get_aabb()
		var center := bounds.get_center()
		camera.global_position = center+Vector3(1.5,.9,2.0)
		camera.look_at(center,Vector3.UP)
		await _settle()
		if not await _screenshot("04-"+id+".png"):
			return
		if id == "insert_coin":
			var stool := room.get_node_or_null("ArcadeRoom/ArcadeDressing/BakedRepairStool") as MeshInstance3D
			if stool == null:
				_abort("Missing catalog stool")
				return
			var stool_box: AABB = stool.global_transform * stool.mesh.get_aabb()
			var stool_center := stool_box.get_center()
			camera.global_position = stool_center+Vector3(1.15,.90,1.55)
			camera.look_at(stool_center,Vector3.UP)
			await _settle()
			if not await _screenshot("05-arcade-stool.png"):
				return
		player.global_position = rooms.call("get_entry_point")
		game.call("_toggle_interior")
		await process_frame
	print("SCREENSHOT_CAPTURE PASS: ", results)
	quit(0)

func _capture_brickwater(city: Node3D) -> void:
	# Actual permanent city parcel and contiguous workshop, never isolated mesh previews.
	var center := Vector3(-87,1.15,87)
	_stage_street(center,center+Vector3(0,2,6),center,false)
	await _settle()
	var loaded: Dictionary = city.get("_loaded")
	var chunk := loaded.get(Vector2i(-2,1)) as Node3D
	var alley := chunk.get_node_or_null("BrickwaterServiceAlley") as Node3D if chunk != null else null
	var props := alley.get_node_or_null("AuthoredStreetProps") as Node3D if alley != null else null
	var shop := city.call("repair_storefront") as Node3D
	if props == null or shop == null:
		_abort("Permanent Brickwater parcel or workshop missing")
		return
	var sites := [
		[props,"DeliveryCarton/AuthoredMesh","carton-a",1.0],
		[props,"ReturnCarton/AuthoredMesh","carton-b",-1.0],
		[props,"AnubisBottle","bottle",1.0],
		[props,"AnubisInsulatedPipe","pipe",-1.0],
		[props,"AnubisTiePlateA","tie-plate",1.0],
		[props,"AnubisTiePlateB","tie-plate",1.0],
		[props,"AnubisHoseStation","hose-station",-1.0],
		[shop,"AnubisPunchClock","clock",1.0],
		[shop,"AnubisPartsDrawer","drawer",1.0],
		[shop,"AnubisDrillPress","drill",1.0],
	]
	var index := 0
	for site in sites:
		var owner := site[0] as Node3D
		var view := owner.get_node_or_null(site[1]) as MeshInstance3D
		if view == null or view.mesh == null or view.get_meta("anubis_candidate_slot","") != site[2]:
			_abort("Wrong runtime asset at "+str(site[1]))
			return
		var bounds: AABB = owner.global_transform.affine_inverse() * view.global_transform * view.mesh.get_aabb()
		var focus := bounds.get_center()
		var distance := clampf(bounds.size.length()*1.9,.85,2.1)
		var side := float(site[3])
		# Offset toward the usable corridor, not through the wall.
		camera.global_position = owner.to_global(focus+Vector3(side*distance,distance*.40,distance*.50))
		camera.look_at(owner.to_global(focus),Vector3.UP)
		await _settle()
		index += 1
		var label := "%02d-brickwater-%s.png" % [index,str(site[2])]
		print("BRICKWATER_SITE: ",label," local_bounds=",bounds," camera=",camera.global_position)
		if not await _screenshot(label):
			return
	print("SCREENSHOT_CAPTURE PASS: ",results)
	quit(0)

func _stage_street(at: Vector3, position: Vector3, look: Vector3, show_hud: bool) -> void:
	var player: CharacterBody3D = game.get("player")
	player.global_position = at
	player.velocity = Vector3.ZERO
	var city: Node3D = game.get("city_details")
	city.call("set_focus", at)
	game.get("street_lights").call("set_focus", at)
	game.get("venue_system").call("set_focus", at)
	game.get("civic_services").call("set_focus", at)
	game.get("venue_system").call("set_hour", float(game.get("day_night").get("hour")))
	game.get("civic_services").call("set_hour", float(game.get("day_night").get("hour")))
	camera.global_position = position
	camera.look_at(look, Vector3.UP)
	hud.visible = show_hud
	if show_hud:
		game.call("_update_hud")

func _settle() -> void:
	# Renderer frame_post_draw is required. process_frame alone can capture an
	# incomplete or uninitialized framebuffer with the X11 software renderer.
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw

func _screenshot(filename: String) -> bool:
	var image: Image = root.get_texture().get_image()
	if image == null or image.is_empty():
		_abort("Renderer returned an empty framebuffer for " + filename)
		return false
	if image.get_width() < 960 or image.get_height() < 540:
		_abort("Unusable screenshot dimensions for " + filename +
			": " + str(image.get_size()))
		return false
	var unique_colors := {}
	for ix in range(13):
		for iy in range(8):
			var px := (ix * (image.get_width() - 1)) / 12
			var py := (iy * (image.get_height() - 1)) / 7
			var color: Color = image.get_pixel(px, py)
			unique_colors[color.to_html(false)] = true
	if unique_colors.size() < 10:
		_abort("Screenshot is blank or almost uniform: " + filename)
		return false
	var path := DIRECTORY + "/" + filename
	if image.save_png(path) != OK:
		_abort("Unable to save screenshot " + path)
		return false
	var file_size := FileAccess.get_file_as_bytes(path).size()
	if file_size < 16000:
		_abort("PNG looks suspiciously small: %s (%d bytes)" % [filename, file_size])
		return false
	results.append("%s %dx%d %d bytes" % [filename, image.get_width(),
		image.get_height(), file_size])
	print("CAPTURED: ", results[results.size() - 1])
	return true
