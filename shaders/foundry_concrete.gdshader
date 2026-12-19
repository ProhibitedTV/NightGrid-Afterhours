shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform float cinder_surface_film;
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Steel-trowelled paste mutes the coarse exposed aggregate in the source.
	vec2 uv = UV * 2.4;
	vec3 stone = texture(base_map, uv, 0.9).rgb;
	vec3 arm = texture(arm_map, uv).rgb;
	float fines = dot(stone, vec3(.24,.68,.08));
	float cloud = texture(base_map, UV*.36, 2.0).r;
	vec3 surface = tint * (.62 + .34*fines + .25*cloud);
	// Wheel polish along the flat bar and the foot of each return.
	float path = 1.0-smoothstep(.2,1.5,abs(local.z+6.));
	float radius = abs(length(vec2(abs(local.x)-10.2,local.z+6.0))-2.6);
	float wear = max(.62*path,1.-smoothstep(.1,.65,radius));
	float wet = clamp(cinder_surface_film*(1.04-arm.g*.31),0.,1.);
	ALBEDO = surface*(1.-wear*.052)*(1.-wet*.31);
	ROUGHNESS = mix(.5+.32*arm.g-.12*wear,.26,wet);
	AO = mix(1.,arm.r,.5);
	NORMAL_MAP = texture(normal_map, uv, .85).rgb;
	NORMAL_MAP_DEPTH = .24-.1*wet;
}
