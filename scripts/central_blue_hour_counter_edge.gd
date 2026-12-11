extends RefCounted
## Replacement of one flat cap, not extra scenery. A rolled 7 mm edge
## and continuous authored scan coordinates survive an eye-level approach.
const FLAG = "--blue-hour-counter-edge"
const EDGE_RADIUS: float = 0.007
const X_SAMPLES = [0.0, 0.085, 0.24, 0.355, 0.44, 0.54, 0.62, 0.75, 0.94, 1.0]
# The hand contact is where a customer actually reaches across the front rail,
# strongest just west of the docket. There is no stochastic wear.
const EDGE_POLISH = [0.0, 0.0, 0.05, 0.17, 0.55, 1.0, 0.74, 0.20, 0.02, 0.0]

static func enabled() -> bool:
	return OS.get_cmdline_user_args().has(FLAG)

static func stage(at: Vector3, dims: Vector3, walnut: StandardMaterial3D) -> MeshInstance3D:
	var material := walnut.duplicate() as StandardMaterial3D
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.uv1_scale = Vector3.ONE
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_material(material)
	var profile := _profile(dims.y * 0.5, dims.z * 0.5)
	var arc := PackedFloat32Array([0.0])
	for n in range(1, profile.size()):
		var previous := Vector2(profile[n - 1].x, profile[n - 1].y)
		var next := Vector2(profile[n].x, profile[n].y)
		arc.append(arc[n - 1] + previous.distance_to(next))
	for col in range(X_SAMPLES.size() - 1):
		for n in range(profile.size()):
			var after := (n + 1) % profile.size()
			var va := arc[n] / arc[arc.size() - 1]
			var vb := arc[after] / arc[arc.size() - 1]
			# Godot uses clockwise front faces. The supplied smoothed
			# normals follow the actual exposed material, not the reverse.
			_vertex(out, at, dims, col, profile[n], va)
			_vertex(out, at, dims, col + 1, profile[after], vb)
			_vertex(out, at, dims, col + 1, profile[n], va)
			_vertex(out, at, dims, col, profile[n], va)
			_vertex(out, at, dims, col, profile[after], vb)
			_vertex(out, at, dims, col + 1, profile[after], vb)
	for cap in [0, X_SAMPLES.size() - 1]:
		var sign_x := -1.0 if cap == 0 else 1.0
		var norm := Vector3(sign_x, 0.0, 0.0)
		for n in range(profile.size()):
			var after := (n + 1) % profile.size()
			var middle := Vector4(0.0, 0.0, 0.0, 0.0)
			_vertex(out, at, dims, cap, middle, 0.0, norm)
			_vertex(out, at, dims, cap, profile[after if cap == 0 else n], 0.0, norm)
			_vertex(out, at, dims, cap, profile[n if cap == 0 else after], 0.0, norm)
	out.generate_tangents()
	var cap_mesh := MeshInstance3D.new()
	cap_mesh.name = "SoundDeskRolledWoodCap"
	cap_mesh.mesh = out.commit()
	cap_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cap_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return cap_mesh

static func _profile(half_y: float, half_z: float) -> Array[Vector4]:
	# Position in YZ, then explicit smooth vertex normal in YZ. The top
	# continues into the front edge instead of exposing the BoxMesh UV strips.
	var list: Array[Vector4] = []
	for corner in range(4):
		var center_y := (half_y - EDGE_RADIUS) * (1.0 if corner in [0, 3] else -1.0)
		var center_z := (half_z - EDGE_RADIUS) * (-1.0 if corner < 2 else 1.0)
		for turn in range(5):
			var theta := (float(corner) + float(turn) * 0.25) * PI * 0.5
			list.append(Vector4(center_y + cos(theta) * EDGE_RADIUS,
				center_z - sin(theta) * EDGE_RADIUS, cos(theta), -sin(theta)))
	return list

static func _vertex(out: SurfaceTool, at: Vector3, dims: Vector3, col: int, section: Vector4, strip_v: float, cap_normal: Vector3 = Vector3.ZERO) -> void:
	var u: float = X_SAMPLES[col]
	var soft_front := clampf(section.w * -1.0, 0.0, 1.0) * clampf(section.z + 0.53, 0.0, 1.0)
	var contact: float = EDGE_POLISH[col] * soft_front
	out.set_normal(Vector3(0, section.z, section.w) if cap_normal == Vector3.ZERO else cap_normal)
	out.set_color(Color(0.89, 0.86, 0.81).lerp(Color(1.0, 0.99, 0.96), contact))
	var uv := Vector2(u, strip_v)
	if cap_normal != Vector3.ZERO:
		uv = Vector2(section.y / dims.z + 0.5, section.x / dims.y + 0.5)
	out.set_uv(Vector2(0.06 + uv.x * 0.88, 0.14 + uv.y * 0.72))
	out.add_vertex(at + Vector3((u - 0.5) * dims.x, section.x, section.y))
