shader_type spatial;
// A single surface per lane. Vertex RGB carries visibility, sqrt irradiance
// and windward rain exposure. The wall itself still owns the shadow silhouette.
global uniform float cinder_surface_film;
uniform sampler2D mineral : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D prints : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float night;
instance uniform vec4 spill : instance_index(1);
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = vec2(sign(local.x)*local.z, local.y);
	vec2 uv = p + vec2(local.x*.91,spill.x);
	vec3 cast = texture(mineral,uv).rgb;
	vec3 surface = texture(arm,uv).rgb;
	vec3 grain = texture(relief,uv).rgb;
	float broad = texture(mineral,vec2(uv.x*.31,uv.y*.12)).r;
	float marine = step(.8,spill.x);
	float market = 1.-step(.5,spill.x);
	float wet = clamp(cinder_surface_film,0.,1.)*COLOR.b;
	float skirt = 1.-smoothstep(.47,.49,p.y);
	float base = (1.-smoothstep(.16,.93,p.y))*(.42+.58*broad);
	float band = step(.51,p.y)*(1.-step(.545,p.y));
	vec3 paint = mix(vec3(.48,.39,.46),vec3(.89,.82,.66),market);
	paint = mix(paint,vec3(.68,.83,.79),marine);
	vec3 lower = mix(vec3(.21,.12,.17),vec3(.17,.35,.27),market);
	lower = mix(lower,vec3(.15,.29,.34),marine);
	vec2 grid = vec2(1.48,1.17);
	vec2 seam = abs(fract(p/grid+.5)-.5)*grid;
	vec2 width = max(fwidth(p),vec2(.001));
	vec2 joint = (1.-smoothstep(vec2(0.),width+.008,seam))*clamp(.013/width,0.,1.);
	float panel = max(joint.x,joint.y);
	vec3 wall = cast*mix(paint,lower,skirt+.63*band)*(.65+.93*broad);
	wall *= (1.-.29*base-.15*wet)*(1.-.42*panel);
	wall += vec3(.105,.105,.093)*marine*base*smoothstep(.58,.8,surface.g);
	float enamel = 1.-step(1.5,UV.x);
	float steel = step(3.5,UV.x);
	vec3 print = texture(prints,UV).rgb;
	ALBEDO = mix(mix(wall,print*(.91+.12*surface.g),enamel),vec3(.35,.32,.28),steel);
	ROUGHNESS = mix(.41+.46*surface.g,.20+.27*surface.g,enamel+steel)-.11*wet;
	METALLIC = steel*.84;
	AO = COLOR.r*surface.r;
	AO_LIGHT_AFFECT = .48;
	NORMAL_MAP = grain;
	NORMAL_MAP_DEPTH = mix(.52,.08,enamel+steel);
	float bounce = mix(.68,1.,enamel)*(1.-METALLIC);
	EMISSION = ALBEDO*spill.yzw*COLOR.g*COLOR.g*(.08+1.06*night)*bounce*COLOR.r;
}
