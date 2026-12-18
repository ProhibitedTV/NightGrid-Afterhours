shader_type spatial;

// The six source jackets already contain different baked dyes. Use the
// weave's lightness for the new dye, keeping authored UVs and surface maps.
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normals : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 dye : source_color;
uniform float strength;
uniform float roughness;

void fragment() {
	vec3 cloth = texture(weave, UV).rgb;
	float lightness = sqrt(dot(cloth, vec3(0.2126, 0.7152, 0.0722)));
	ALBEDO = dye * clamp(lightness * 2.1 + 0.08, 0.08, 0.95);
	ROUGHNESS = roughness * texture(surface, UV).g;
	SPECULAR = 0.18;
	NORMAL_MAP = texture(normals, UV).rgb;
	NORMAL_MAP_DEPTH = strength;
}
