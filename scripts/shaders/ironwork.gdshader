shader_type spatial;

// One packed linear microsurface. UV2.y is flipped by the glTF exporter.
uniform sampler2D finish_map : filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	vec4 grain = texture(finish_map, UV);
	// The walnut finish alone uses the grain pattern. Its metallic code
	// is deliberately isolated from rubber and bare metal in the palette.
	float walnut = 1.0 - step(0.015, UV2.x);
	float rings = sin(UV.x * 151.0 + 2.9 * sin(UV.y * 13.0 + 5.1 * UV.x) + grain.r * 3.0);
	ALBEDO = COLOR.rgb * (0.90 + 0.20 * grain.r + walnut * 0.19 * rings);
	METALLIC = clamp(UV2.x, 0.0, 1.0);
	ROUGHNESS = clamp(1.0 - UV2.y + (grain.g - 0.5) * 0.42, 0.21, 0.91);
	NORMAL_MAP = vec3(grain.ba, 1.0);
	NORMAL_MAP_DEPTH = 0.46;
}
