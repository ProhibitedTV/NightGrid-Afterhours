shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform float cinder_surface_film;
uniform sampler2D brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bump : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D receivers : filter_linear_mipmap, repeat_disable;
instance uniform float practical = 0.;
instance uniform vec3 origin;
varying vec3 metres;

void vertex() {
	metres = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 local = metres-origin;
	bool east = local.x>0.;
	vec2 uv = vec2(-metres.z,-metres.y)*.4;
	// Unwrap only planar, inward facing surfaces. Reuse the original scan.
	vec2 map_uv = vec2((clamp((local.y-.15)/4.65,.005,.995)+(east ? 2. : 1.))/3.,
		clamp((local.z+12.)*.05,.002,.998));
	vec4 field = texture(receivers,map_uv);
	float edge = smoothstep(-12.,-11.4,local.z)*(1.-smoothstep(7.4,8.,local.z));
	field *= edge;
	vec3 scan = texture(brick,uv).rgb;
	float grit = texture(grain,uv).r;
	vec3 small = texture(bump,uv).rgb;
	float patina = texture(grain,uv*.279+.14).r;
	float footing = 1.-smoothstep(.14,.54+patina*.45,local.y);
	float seep = field.a * smoothstep(.08,.85,grit);
	float wet = min(1.,cinder_surface_film*(1.-.77*field.b)+.32*footing+.27*seep);
	vec3 clay = scan * (east ? vec3(.66,.61,.56) : vec3(.74,.70,.66));
	clay *= mix(.78,1.13,patina)*(1.-.34*wet-.25*footing);
	clay = mix(clay,clay*vec3(1.06,.55,.29),seep);
	clay *= 1.-.44*field.r;
	ALBEDO = clay;
	NORMAL_MAP = vec3(east ? 1.-small.x : small.x,small.yz);
	NORMAL_MAP_DEPTH = .72;
	ROUGHNESS = clamp(grit*(.96-.24*wet)+.035,.42,.99);
	AO = 1.-.9*field.r;
	// Lambertian response, multiplied by reflected colour. No night value in the scan.
	vec3 hue = east ? vec3(.53,.76,.89) : vec3(1.,.53,.20);
	EMISSION = clay*hue*field.g*field.g*practical*3.6;
}
