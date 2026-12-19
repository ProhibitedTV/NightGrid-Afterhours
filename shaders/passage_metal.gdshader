shader_type spatial;
// One draw surface. R/B select zinc, enamel, primer or dark powder coat.
// Green holds Blender's short range hemisphere bake, independent of sun.
global uniform float cinder_surface_film;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec4 shelter : instance_index(0);
instance uniform float marine : instance_index(3);
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	vec2 uv = UV*1.5;
	vec3 coat = texture(paint,uv).rgb;
	vec3 surface = texture(arm,uv).rgb;
	vec3 base_normal = texture(relief,uv).rgb;
	float zinc = COLOR.r*(1.0-COLOR.b);
	float enamel = COLOR.b*(1.0-COLOR.r);
	float occlusion = clamp(COLOR.g,0.32,1.0);
	vec3 tint = mix(vec3(.145,.176,.19),vec3(.89,.88,.8),COLOR.r);
	tint = mix(tint,mix(vec3(.25,.61,.55),vec3(.72,.37,.14),COLOR.r),COLOR.b);
	vec2 d = min(local.xz-shelter.xz,shelter.yw-local.xz);
	float covered = smoothstep(-.24,.24,min(d.x,d.y))*(1.0-smoothstep(2.8,3.45,local.y));
	float exposed = 1.0-covered;
	vec3 world_normal = mat3(INV_VIEW_MATRIX)*NORMAL;
	float top = max(0.0,world_normal.y);
	float damp = cinder_surface_film*exposed*(.22+.66*top);
	float oxide = (1.0-occlusion)*smoothstep(.38,.83,surface.g)*exposed;
	float salt = marine*smoothstep(.68,.96,surface.g)*(1.0-smoothstep(.2,.96,local.y))*enamel;
	ALBEDO = mix(coat*tint,vec3(.19,.078,.035),oxide*.63)*(1.0-.21*damp);
	ALBEDO += vec3(.066,.068,.062)*salt;
	ROUGHNESS = clamp(.39+.39*surface.g-.17*zinc+.22*oxide-.27*damp,.19,.93);
	METALLIC = (.055+.64*zinc)*(1.0-oxide);
	AO = surface.r*occlusion;
	AO_LIGHT_AFFECT = .53;
	NORMAL_MAP = base_normal;
	NORMAL_MAP_DEPTH = mix(.46,.18,damp);
}
