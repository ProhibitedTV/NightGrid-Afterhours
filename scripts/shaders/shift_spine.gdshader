shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float cinder_surface_film;
uniform sampler2D substrate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scuffs : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D labels : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float practical = 0.0;
varying vec3 site;

void vertex() {
	site = VERTEX;
}

void fragment() {
	// All the small fitted parts use one opaque state, including the lenses.
	int slot = int(UV2.x * 32.);
	float shade = clamp(1.0 - UV2.y,0.,1.);
	vec2 metres = UV * .72;
	vec3 worn = texture(substrate,metres).rgb;
	float grain = texture(scuffs, metres).r;
	vec3 base = COLOR.rgb;
	float raw = clamp(dot(worn,vec3(.25,.6,.15))*1.55,0.,1.);
	float f = cinder_surface_film * smoothstep(.27,.76,shade);
	float metal = (slot==0 || slot==1 || slot==3 || slot==12) ? .76 : .06;
	float cavity = (1.-shade);
	float rough = clamp(.36 + grain*.32 + cavity*.14 - metal*.21 - f*.19,.19,.95);
	float power = 0.;
	if (slot==5 || slot==6 || slot==14) {
		rough = .86 - f*.16;
	} else if (slot==7) {
		base = site.x > 0. ? vec3(.65,.84,.93) : vec3(1.,.54,.21);
		power = mix(.20,3.8,practical);
	} else if (slot==8) {
		power = 1.6;
	} else if (slot>=20) {
		base = texture(labels,vec2(UV.x,1.-UV.y)).rgb;
		rough = .45;
		power = practical * ((slot==20 || slot==22) ? .18 : .08);
	}
	ALBEDO = base * mix(.62,1.25,raw) * (1.-.34*cavity);
	METALLIC = metal;
	ROUGHNESS = rough;
	NORMAL_MAP = texture(relief,metres).rgb;
	NORMAL_MAP_DEPTH = (power>.0 ? .04 : .23) * (1.-smoothstep(9.,22.,length(VERTEX)));
	AO = clamp(shade,.22,1.);
	// Reflected light on the hood, small tins and utility doors under the task lamps.
	float under = (1.-smoothstep(.32,1.45,abs(site.z+5.72)))*smoothstep(.35,1.87,site.y);
	vec3 spill = site.x > 0. ? vec3(.09,.16,.20) : vec3(.22,.105,.045);
	float top = site.x > 0. ? 2.14 : 2.73;
	EMISSION = power * base + base * practical * under * spill * (1.-smoothstep(top-.12,top,site.y))*shade;
}
