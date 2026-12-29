extends "res://tools/qa/surface_review.gd"
## Per-instance comparison only. Never change game materials or global shader parameters.
const SITE = Vector3(-87,0,87)
const MAPS = {
	"shift_masonry":["brick_wall_001","brick","bump","grain","receivers"],
	"shift_spine":["blue_metal_plate","substrate","relief","scuffs","labels"]
}
var directory := ""
var receipt := {}
var candidates := {}

func _texture(entry: Dictionary, normal: bool) -> ImageTexture:
	var digest: String = entry.sha256
	if digest.length()!=64 or not digest.is_valid_hex_number(false): return null
	if candidates.has(digest): return candidates[digest]
	var file := directory.path_join(digest+".png")
	if FileAccess.get_sha256(file)!=digest: return null
	var pixels := Image.load_from_file(file)
	if not pixels or pixels.get_size()!=Vector2i(1024,1024): return null
	if pixels.generate_mipmaps(normal)!=OK: return null
	var tex := ImageTexture.create_from_image(pixels)
	candidates[digest] = tex
	return tex

func _copy(material: ShaderMaterial, name: String, small: bool) -> ShaderMaterial:
	var keys: Array = MAPS[name]
	var outputs: Dictionary = receipt.materials[keys[0]].outputs
	var code := material.shader.code
	if not code.contains("global uniform float cinder_surface_film;"): return null
	code = code.replace("global uniform float cinder_surface_film;","uniform float local_wet;")
	code = code.replace("cinder_surface_film","local_wet")
	if small:
		# The source roughness is a single-channel texture. In ORM it moves to G.
		var lookups := ["texture(scuffs, metres)"] if name=="shift_spine" else ["texture(grain,uv)","texture(grain,uv*.279+.14)"]
		for lookup in lookups:
			if not code.contains(lookup+".r"): return null
			code = code.replace(lookup+".r",lookup+".g")
	var copy := ShaderMaterial.new()
	copy.shader = Shader.new()
	copy.shader.code = code
	for i in 4:
		var sampler: String = keys[i+1]
		var tex: Texture2D = material.get_shader_parameter(sampler)
		if small and i<3:
			tex = _texture(outputs[["color","normal","orm"][i]],i==1)
		if not tex: return null
		copy.set_shader_parameter(sampler,tex)
	return copy

func _drive(_film: bool) -> bool:
	directory = ProjectSettings.globalize_path("res://").path_join("qa-output/forge-materials")
	receipt = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("report.json")))
	if receipt.get("schema")!=1: return false
	world.city_details.set_focus(SITE)
	world.player.global_position = SITE+Vector3(.2,.85,-13.5)
	world.player.velocity = Vector3.ZERO
	world.day_night.set_weather("clear")
	for i in 36: await physics_frame
	env = world.world_environment.environment
	viewport = root.get_viewport_rid()
	lens = Camera3D.new()
	world.add_child(lens)
	lens.fov = 65.
	lens.far = world.camera.far
	lens.global_position = SITE+Vector3(.8,1.65,-4.45)
	lens.look_at(SITE+Vector3(-2.65,1.56,-1.75))
	lens.make_current()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var region: Node3D = world.city_details._loaded[Vector2i(-2,1)]
	var bindings := {}
	var copies := {}
	for view in region.find_children("*","MeshInstance3D",true,false):
		var mat := view.material_override as ShaderMaterial
		if not mat or not mat.shader: continue
		var name := mat.shader.resource_path.get_file().get_basename()
		if not MAPS.has(name): continue
		if not copies.has(mat):
			var big := _copy(mat,name,false)
			var small := _copy(mat,name,true)
			if not big or not small: return false
			copies[mat] = [big,small]
		bindings[view] = mat
	if copies.size()!=2 or candidates.size()!=6: return false
	var initial_ssr := env.ssr_enabled
	info["proof_surfaces"] = bindings.size()
	info["maps_sha256"] = FileAccess.get_sha256(directory.path_join("report.json"))
	for setting in [["noon",12.5,0.,true],["night",22.1,0.,true],["wet",22.1,.8,true],["wet-no-ssr",22.1,.8,false]]:
		world.day_night.set_hour(setting[1])
		env.ssr_enabled = setting[3]
		for i in 2:
			for view in bindings:
				var active: ShaderMaterial = copies[bindings[view]][i]
				active.set_shader_parameter("local_wet",setting[2])
				view.material_override = active
			var key: String = setting[0]+("-shared" if i else "-original")
			if not await _collect(key,true): return false
			records[key]["ssr"] = env.ssr_enabled
			records[key]["local_film"] = setting[2]
			if env.ssr_enabled!=setting[3]: return false
	for view in bindings:
		view.material_override = bindings[view]
	env.ssr_enabled = initial_ssr
	return true
