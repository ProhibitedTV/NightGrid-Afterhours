extends SceneTree
## This is an import and scope check, not native texture residency evidence.
## These are path prefixes, not standalone resource references. The final
## Texture2D paths are assembled from each prefix and one exact map suffix.
const PILOT = "res:" + "//assets/pbr/texture_pilot/brick_wall_001_"
const ORIGINAL = "res:" + "//assets/pbr/polyhaven/brick_wall_001_"
const ROAD = "res:" + "//assets/pbr/polyhaven/bitumen_"
const SUFFIXES = ["diffuse_2k.jpg", "nor_gl_2k.png", "rough_2k.png"]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["baseline", "streamed"]:
		_fail("Pass -- baseline or -- streamed")
		return
	var streamed := args[0] == "streamed"
	if ProjectSettings.get_setting("rendering/textures/streaming/enabled") != streamed:
		_fail("Shared project setting does not match variant")
		return
	for suffix: String in SUFFIXES:
		for path: String in [PILOT + suffix, ORIGINAL + suffix, ROAD + suffix]:
			var image := load(path) as Texture2D
			var expected := "StreamedTexture2D" if streamed and path.begins_with(PILOT) else "CompressedTexture2D"
			if image == null or image.get_class() != expected or image.get_width() != 2048 or image.get_height() != 2048:
				_fail("Invalid texture: " + path + "; expected " + expected + " at 2048²")
				return
			print(expected, " ", path)
	for shop in ["brickwater_retail.gltf", "afterhours_repair.gltf"]:
		if not (load("res://assets/models/nightgrid/central_exchange_storefront/" + shop) is PackedScene):
			_fail("Authored storefront import is incomplete: " + shop)
			return
	var facade_script := load("res://scripts/central_exchange_frontages.gd") as GDScript
	if facade_script == null or not facade_script.can_instantiate():
		_fail("Authored facade script did not compile")
		return
	var facade := facade_script.new() as Node3D
	var material := facade.call("_surface_material", "MASONRY") as StandardMaterial3D
	facade.free()
	if material == null or material.albedo_texture == null or material.normal_texture == null or material.roughness_texture == null:
		_fail("Actual facade failed to bind its three map channels")
		return
	var bound: Array[Texture2D] = [material.albedo_texture, material.normal_texture, material.roughness_texture]
	for index in range(SUFFIXES.size()):
		if bound[index].resource_path != PILOT + SUFFIXES[index]:
			_fail("Actual facade binding escaped the isolated map scope")
			return
	print("CENTRAL_TEXTURE_PILOT PASS: mode=", args[0], "; three facade maps; road and original facade inputs unchanged")
	quit()

func _fail(reason: String) -> void:
	push_error("CENTRAL_TEXTURE_PILOT: " + reason)
	quit(1)
