shader_type spatial;
global uniform float cinder_surface_film;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;
// Ordered X range and ordered Z range of the overhead cover in block space.
instance uniform vec4 shelter;
varying vec2 plan;

void vertex() {
	plan = VERTEX.xz;
}

void fragment() {
	vec2 uv = plan * .46;
	vec3 data = texture(arm,uv).rgb;
	vec3 aggregate = texture(concrete,uv).rgb;
	vec2 d = min(plan - shelter.xz, shelter.yw - plan);
	float cover = smoothstep(-.28, .52, min(d.x,d.y));
	float runoff = 1.0 - smoothstep(.0, .21, abs(d.x));
	runoff *= smoothstep(-.35,.0,d.y);
	float low = texture(arm,uv*.41+vec2(.31,.7)).g;
	float wet = cinder_surface_film * clamp(.55 + .55 * low + runoff*.35 - cover*.69,0.,1.);
	float pool = smoothstep(.44,.91,wet + .45*(.64-data.g));
	ALBEDO = aggregate * vec3(.48,.49,.51) * (1.0 - .38*wet);
	ROUGHNESS = mix(clamp(data.g,.55,.92),.17,pool);
	NORMAL_MAP = texture(relief,uv).rgb;
	NORMAL_MAP_DEPTH = mix(.65,.17,pool);
	AO = data.r;
}
