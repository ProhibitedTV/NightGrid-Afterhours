shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaf_color : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal : hint_normal,filter_linear_mipmap;
uniform sampler2D leaf_arm : filter_linear_mipmap;
uniform sampler2D coverage : filter_linear_mipmap;
global uniform float cinder_surface_film;
uniform bool is_crown = false;
uniform float reach = 90.0;
varying float value;
varying float fade;
void vertex() {
	vec3 anchor = MODEL_MATRIX[3].xyz;
	float d = length(CAMERA_POSITION_WORLD-anchor);
	fade = 1.-smoothstep(reach*.75,reach,d);
	float phase = dot(anchor.xz,vec2(2.35,.37));
	value = .79+.19*sin(phase);
	VERTEX.x += max(VERTEX.y,0.)*(is_crown?.003:.045)*(1.+cinder_surface_film*.58)*(sin(phase+TIME*1.6)+.35*sin(TIME*4.2+anchor.x));
}
void fragment() {
	vec3 arm = texture(leaf_arm,UV).rgb;
	vec3 tint = mix(vec3(.29,.55,.39),vec3(.83,.78,.54),value*.93);
	ALBEDO = texture(leaf_color,UV).rgb*tint*value*(1.-.27*cinder_surface_film);
	AO = arm.r;
	ROUGHNESS = max(.46,arm.g)-.18*cinder_surface_film;
	NORMAL_MAP = texture(leaf_normal,UV).rgb;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALPHA = texture(coverage,UV).r * fade;
	ALPHA_SCISSOR_THRESHOLD = .24;
}
