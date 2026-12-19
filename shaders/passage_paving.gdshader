shader_type spatial;
global uniform float cinder_surface_film;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D field : filter_linear_mipmap, repeat_disable;
uniform float night;
// Atlas slice centre and reflected light colour, set once on stream-in.
instance uniform vec4 spill : instance_index(1);
// Lamp plane in block coordinates. W is one for a pendant row, zero for a bar.
instance uniform vec4 fixture : instance_index(2);
// Ordered X range and ordered Z range of the overhead cover in block space.
instance uniform vec4 shelter : instance_index(0);
varying vec2 plan;

void vertex() {
	plan = VERTEX.xz;
}

void fragment() {
	vec2 uv = plan * .5;
	vec2 atlas = clamp((plan+vec2(3.2,14.0))/vec2(6.4,20.0),vec2(.012),vec2(.988));
	vec3 bake = texture(field,vec2(spill.x+(atlas.x-.5)*.25,atlas.y)).rgb;
	vec3 data = texture(arm,uv).rgb;
	vec3 aggregate = texture(concrete,uv).rgb;
	vec2 d = min(plan - shelter.xz, shelter.yw - plan);
	float cover = smoothstep(-.28, .52, min(d.x,d.y));
	float runoff = 1.0 - smoothstep(.0, .21, abs(d.x));
	runoff *= smoothstep(-.35,.0,d.y);
	float near_field = 1.0-smoothstep(7.0,17.0,length(VERTEX));
	vec2 broad = vec2(-uv.y,uv.x)*.32+vec2(.36,.51);
	float coarse = texture(arm,broad).g;
	float depth = bake.b+.27*(coarse-.55)+.28*(data.g-.58);
	float film = clamp(cinder_surface_film,0.,1.);
	float wet = film*(1.0-.94*cover);
	float damp = smoothstep(.0,.67,wet)*(.72+.28*bake.b);
	float pool = smoothstep(.81,1.23,wet*(.89+depth+.32*runoff))*smoothstep(.28,.67,wet);
	float joint = abs(fract((plan.y+13.9)/1.8+.5)-.5)*1.8;
	float seam = (1.-smoothstep(.006,.034+fwidth(plan.y),joint))*near_field;
	vec3 grain = texture(relief,uv).rgb;
	vec2 dx = dFdx(uv)*3.8;
	vec2 dy = dFdy(uv)*3.8;
	if (near_field>0.) {
		vec2 detail = textureGrad(relief,uv*3.8,dx,dy).rg-.5;
		grain.xy += detail*near_field*.26;
	}
	ALBEDO = aggregate*vec3(.42,.43,.46)*(.81+.32*coarse)*(1.-.47*damp)*(1.-.39*seam);
	ROUGHNESS = mix(clamp(.26+.69*data.g-.21*damp,.39,.92),.085+.072*coarse,pool);
	NORMAL_MAP = grain;
	NORMAL_MAP_DEPTH = mix(.68,.075,pool);
	AO = data.r*mix(.24,1.,bake.r);
	AO_LIGHT_AFFECT = .55;
	// Irradiance is modulated by the live clock and diffuse receiver.
	// No painted reflection or additional render pass.
	EMISSION = ALBEDO*spill.yzw*bake.g*bake.g*(.10+night*1.23);
	// Mirror-ray fallback for the physical sources above the top of frame.
	// Only catchments see a specular lobe. SSR still handles the street.
	if (pool>.03 && night>.01 && near_field>0.) {
		vec3 eye = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
		vec3 normal = normalize(vec3((grain.x-.5)*.075,1.,(grain.y-.5)*.075));
		vec3 ray = reflect(-eye,normal);
		float travel = (fixture.y-.159)/max(ray.y,.055);
		vec2 hit = plan+ray.xz*travel;
		float centre = clamp(floor(hit.y)+.5,shelter.z+.5,shelter.w-.5);
		float along_bar = max(0.,abs(hit.y-fixture.z)-.87);
		float across = length(vec2(hit.x-fixture.x,mix(along_bar,hit.y-centre,fixture.w)));
		float cone = .16+travel*.049;
		float spec = 1.-smoothstep(.025,cone,across);
		float grazing = .045+.955*pow(1.-clamp(eye.y,0.,1.),5.);
		EMISSION += spill.yzw*spec*pool*grazing*night*near_field*.82;
	}
}
