extends RefCounted
## Import-time GLB scenes, shared meshes; no runtime GLTF decoding or frame callbacks.
const STOCK = [
	preload("res://assets/art/anubis/north_quay_market/produce-crate.glb"),
	preload("res://assets/art/anubis/north_quay_market/display-tray.glb"),
	preload("res://assets/art/anubis/north_quay_market/fish-tote.glb"),
]
const DELIVERY = [
	preload("res://assets/art/anubis/north_quay_market/delivery-a.glb"),
	preload("res://assets/art/anubis/north_quay_market/delivery-b.glb"),
]
const STOCK_IDS = ["produce-crate", "display-tray", "fish-tote"]
const DELIVERY_IDS = ["delivery-a", "delivery-b"]
static var _cache: Dictionary = {}

static func _asset(scene: PackedScene) -> Dictionary:
	var key: String = scene.resource_path
	if _cache.has(key):
		return _cache[key]
	var model := scene.instantiate() as Node3D
	if model == null:
		return {}
	var views := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		views.push_front(model)
	if views.size() != 1:
		model.free()
		return {}
	var view := views[0] as MeshInstance3D
	var source_transform := view.transform
	var parent := view.get_parent() as Node3D
	while parent != null:
		source_transform = parent.transform * source_transform
		parent = parent.get_parent() as Node3D
	var mesh := view.mesh
	if mesh != null:
		var bounds: AABB = source_transform * mesh.get_aabb()
		if bounds.size.is_finite() and bounds.position.is_finite() and bounds.size[bounds.size.min_axis_index()] > 0.00001:
			_cache[key] = {"mesh": mesh, "transform": source_transform, "bounds": bounds}
	model.free()
	return _cache.get(key, {})

static func _fit(view: MeshInstance3D, scene: PackedScene, id: String, envelope: Vector3, center: Vector3, ground: bool, orient: bool = true) -> bool:
	# Multi-object reconstructions cannot be repaired by rotating the mesh.
	# Leave the caller-owned stock/carton visual and collision contract intact.
	if id in ["fish-tote", "delivery-b"]:
		view.set_meta("anubis_market_fallback", id)
		return false
	var asset := _asset(scene)
	if asset.is_empty():
		return false
	var pose: Transform3D = asset["transform"]
	# The baked tray was reconstructed on edge. Its broad face normal in
	# source space is approximately (+.25,+.08,+.965). Rotate that face up
	# before computing fit bounds; do not apply this to unrelated assets.
	if orient and id == "display-tray":
		var correction := Basis(Quaternion(Vector3(.25,.08,.965).normalized(),Vector3.UP))
		pose = Transform3D(correction,Vector3.ZERO) * pose
	var bounds: AABB = pose * (asset["mesh"] as Mesh).get_aabb()
	var ratio := envelope / bounds.size
	var factor: float = minf(ratio.x, minf(ratio.y, ratio.z))
	if not is_finite(factor) or factor <= 0.0:
		return false
	var pivot := bounds.get_center()
	if ground:
		pivot.y = bounds.position.y
	view.mesh = asset["mesh"] as Mesh
	view.material_override = null
	view.transform = Transform3D(Basis.from_scale(Vector3.ONE * factor), center - pivot * factor) * pose
	view.set_meta("anubis_market_asset", id)
	return true

static func fit_stock(view: MeshInstance3D, index: int, envelope: Vector3, bottom: Vector3, orient: bool = true) -> bool:
	var slot := posmod(index, STOCK.size())
	return _fit(view, STOCK[slot], STOCK_IDS[slot], envelope, bottom, true, orient)

static func fit_delivery(view: MeshInstance3D, index: int, envelope: Vector3) -> bool:
	var slot := posmod(index, DELIVERY.size())
	return _fit(view, DELIVERY[slot], DELIVERY_IDS[slot], envelope, Vector3.ZERO, true)
