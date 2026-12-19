extends RefCounted
## Imported scene resources shared across repeated static placements.
static var _cache: Dictionary = {}
const ESPRESSO_FIT = preload("res://assets/art/anubis/hospitality/espresso_fit.res")

static func place(parent: Node3D, label: String, scene: PackedScene, id: String, envelope: Vector3, bottom: Vector3, solid: bool = false, min_coverage: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var key: String = scene.resource_path
	if not _cache.has(key):
		var model := scene.instantiate() as Node3D
		if model == null:
			return null
		var meshes := model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D:
			meshes.push_front(model)
		if meshes.size() != 1:
			model.free()
			return null
		var source := meshes[0] as MeshInstance3D
		var pose := source.transform
		var ancestor := source.get_parent() as Node3D
		while ancestor != null:
			pose = ancestor.transform * pose
			ancestor = ancestor.get_parent() as Node3D
		if source.mesh != null:
			pose = Transform3D(_source_orientation(key), Vector3.ZERO) * pose
			var mesh: Mesh = source.mesh
			# Oblique yaw needs a tight vertex fit. Bake precisely that operation
			# offline and keep materials on the original imported source.
			var finishes: Array[Material] = []
			if key == "res://assets/art/anubis/hospitality/espresso.glb":
				if pose.is_equal_approx(ESPRESSO_FIT.get_meta("pose")) and mesh.get_surface_count() == ESPRESSO_FIT.get_surface_count():
					for surface in mesh.get_surface_count():
						finishes.append(source.get_active_material(surface))
					mesh = ESPRESSO_FIT
				else:
					# Preserve the original fit while authoring a changed source.
					var corrected := ArrayMesh.new()
					for surface in mesh.get_surface_count():
						var builder := SurfaceTool.new()
						builder.begin(Mesh.PRIMITIVE_TRIANGLES)
						builder.append_from(mesh,surface,pose)
						builder.set_material(source.get_active_material(surface))
						builder.commit(corrected)
					mesh = corrected
				pose = Transform3D.IDENTITY
			var box: AABB = pose * mesh.get_aabb()
			if box.position.is_finite() and box.size.is_finite() and box.size[box.size.min_axis_index()] > 0.00001:
				_cache[key] = {"mesh":mesh,"pose":pose,"box":box,"finishes":finishes}
		model.free()
	if not _cache.has(key):
		return null
	var asset: Dictionary = _cache[key]
	var bounds: AABB = asset["box"]
	var ratios := envelope / bounds.size
	var factor: float = minf(ratios.x,minf(ratios.y,ratios.z))
	if not is_finite(factor) or factor <= 0.0:
		return null
	# A fit that technically stays inside its envelope can still be useless.
	# Check only caller-defined functional axes; never stretch the source mesh.
	var coverage: Vector3 = bounds.size * factor / envelope
	if not coverage.is_finite() or coverage.x < min_coverage.x or coverage.y < min_coverage.y or coverage.z < min_coverage.z:
		return null
	var anchor := bounds.get_center()
	anchor.y = bounds.position.y
	var view := MeshInstance3D.new()
	view.name = label
	view.mesh = asset["mesh"] as Mesh
	for slot in asset["finishes"].size():
		view.set_surface_override_material(slot,asset["finishes"][slot])
	view.transform = Transform3D(Basis.from_scale(Vector3.ONE*factor),bottom-anchor*factor)*(asset["pose"] as Transform3D)
	view.set_meta("anubis_dressing_asset",id)
	view.set_meta("anubis_envelope_coverage",coverage)
	parent.add_child(view)
	if solid:
		var fitted: AABB = view.transform * view.mesh.get_aabb()
		var body := StaticBody3D.new()
		body.name = label+"Collision"
		body.position = fitted.get_center()
		var shape := BoxShape3D.new()
		shape.size = fitted.size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)
	return view

## Signed orientation established from six orthogonal imported-resource views.
## +Z source up becomes +Y. For the CRT only, +X screen becomes +Z.
static func _source_orientation(path: String) -> Basis:
	match path:
		"res://assets/art/anubis/street_furniture/bollard-1.glb":
			return Basis(Vector3.RIGHT,-PI*.5)
		"res://assets/art/anubis/street_furniture/bollard-2.glb":
			return Basis(Vector3.RIGHT,-PI*.5)
		"res://assets/art/anubis/street_furniture/bin-1.glb":
			return Basis(Vector3.RIGHT,-PI*.5)
		"res://assets/art/anubis/street_furniture/planter-2.glb":
			return Basis(Vector3.RIGHT,-PI*.5)
		"res://assets/art/anubis/hospitality/espresso.glb":
			# Feet visible from -Z, top from +Z; service face is oblique +X/+Y.
			# Establish +Y up and provisional service direction -Z (host side).
			return Basis(Vector3.UP,PI-atan2(.906,-.421)) * Basis(Vector3.RIGHT,-PI*.5)
		"res://assets/art/anubis/hospitality/cup.glb":
			return Basis(Vector3.RIGHT,-PI*.5)
		"res://assets/art/anubis/hospitality/shaker.glb":
			return Basis(Vector3.RIGHT,-PI*.5)
		"res://assets/art/anubis/arcade/spare-crt.glb":
			return Basis(Vector3.UP,-PI*.5) * Basis(Vector3.RIGHT,-PI*.5)
	return Basis.IDENTITY
