extends RefCounted
## Shared weather response for existing photographic dielectric ground materials.
## Mutates material parameters only, not meshes, textures or collision.
static func apply(material: StandardMaterial3D, film: float, tint: Color,
		base_roughness: float, base_normal: float, drainage: float,
		base_coat: float = 0.0, base_coat_roughness: float = .22) -> void:
	var water := clampf(film, 0.0, 1.0)
	var retention := clampf(drainage, 0.0, 1.0)
	# Porous paving darkens before a continuous film forms. On drying,
	# the sheen disappears first while the concrete still holds moisture.
	var damp := retention * smoothstep(0., .66, water)
	var sheen := retention * smoothstep(.32, 1., water)
	material.albedo_color = tint.lerp(Color(tint.r * .57, tint.g * .60, tint.b * .63, tint.a), damp)
	material.roughness = lerpf(base_roughness, minf(base_roughness, .44), sheen)
	material.normal_scale = lerpf(base_normal, base_normal * .60, sheen)
	material.clearcoat = lerpf(base_coat, .42, sheen)
	material.clearcoat_roughness = lerpf(base_coat_roughness, .17, sheen)
	# Keep the feature enabled at zero coat so weather changes never force a
	# new material shader variant. No additional light or screen-copy pass.
