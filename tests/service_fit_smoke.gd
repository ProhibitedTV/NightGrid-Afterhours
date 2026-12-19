extends SceneTree
const Author = preload("res://tools/art/bake_service_fit.gd")
const Bank = preload("res://assets/art/anubis/hospitality/service_fit.res")

func _initialize() -> void:
	var failures := 0
	for key in ["plates","grinder","taps"]:
		var src := Author.plates() if key == "plates" else Author.appliance(key)
		var dst: ArrayMesh = Bank.get_meta(key)
		if src.get_surface_count() != dst.get_surface_count():
			failures += 1
			continue
		for i in src.get_surface_count():
			if src.surface_get_arrays(i) != dst.surface_get_arrays(i):
				failures += 1
			var mat := src.surface_get_material(i) as StandardMaterial3D
			var baked := dst.surface_get_material(i) as StandardMaterial3D
			if mat == null and baked == null:
				continue
			if not mat or not baked or mat.albedo_color != baked.albedo_color or mat.metallic != baked.metallic or mat.roughness != baked.roughness:
				failures += 1
	print("SERVICE FIT failures=",failures)
	quit(int(failures>0))
