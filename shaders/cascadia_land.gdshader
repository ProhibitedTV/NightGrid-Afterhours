shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D meadow_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_n : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D scarp_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scarp_n : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scarp_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D shingle_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D shingle_n : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D shingle_arm : repeat_enable,filter_linear_mipmap;
varying vec3 position;
varying vec3 terrain_normal;

void vertex() {
	position = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	terrain_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(terrain_normal);
	vec2 p = position.xz;
	vec2 gravel_uv = p*.324;
	vec2 grass_uv = p*.065;
	vec2 cliff_uv = (p + position.y*vec2(.31,.87))*.125;
	vec3 grass = texture(meadow_color,grass_uv).rgb;
	vec3 large = texture(meadow_color,mat2(vec2(.008,-.005),vec2(.005,.008))*p).rgb;
	vec3 earth = texture(shingle_color,gravel_uv).rgb;
	vec3 rock = texture(scarp_color,cliff_uv).rgb;
	float strata = smoothstep(.08,.38,1.-n.y + .042*sin(position.y*2.+p.x*.24));
	float growth = smoothstep(.03,.47,UV.x + (large.g-.18)*.86+(.11-earth.r)*.49);
	float tide = 1.-smoothstep(-1.07,-.20,position.y);
	vec3 weights = vec3((1.-growth)*(1.-strata),growth*(1.-strata),strata);
	// Fine shingle, larger scrub patches, darker damp rock at the tideline.
	vec3 soil = earth*mix(vec3(.68,.69,.67),vec3(.39,.49,.56),UV.y);
	vec3 cover = grass*vec3(.43,.83,.61);
	vec3 albedo = mat3(soil,cover,rock*vec3(.64,.73,.83))*weights;
	albedo *= .64 + min(.82,large.g*2.5);
	albedo *= mix(1.,.40,tide*(1.-UV.y));
	vec3 arm = mat3(texture(shingle_arm,gravel_uv).rgb,texture(meadow_arm,grass_uv).rgb,texture(scarp_arm,cliff_uv).rgb)*weights;
	vec3 bump = mat3(texture(shingle_n,gravel_uv).rgb,texture(meadow_n,grass_uv).rgb,texture(scarp_n,cliff_uv).rgb)*weights;
	vec3 tangent = normalize(vec3(n.y,-n.x,0.));
	vec3 bitangent = cross(tangent,n);
	NORMAL = normalize(mat3(VIEW_MATRIX)*(n+.72*(tangent*(2.*bump.x-1.)+bitangent*(2.*bump.y-1.))));
	ALBEDO = albedo;
	AO = arm.r;
	SPECULAR = mix(.18,.28,tide);
	ROUGHNESS = mix(clamp(arm.g,.77,.99),.46,tide*(1.-UV.y));
}
