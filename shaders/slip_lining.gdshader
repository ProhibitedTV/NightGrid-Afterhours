shader_type spatial;
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D packed_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pores : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;
void vertex() {
	at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
	vec2 uv=vec2(-at.z,-at.y)*.39;
	vec3 base=texture(aggregate,uv).rgb;
	vec3 arm=texture(packed_arm,uv).rgb;
	float stain=texture(aggregate,uv*.347).r;
	float y=at.y+.56+.19*(base.r-.3)+.22*(stain-.4);
	float wet=1.-smoothstep(.16,.55,y);
	float salt=smoothstep(.16,.33,y)*(1.-smoothstep(.35,.44,y));
	float growth=(1.-smoothstep(.01,.24,y))*smoothstep(-1.3,-.47,y);
	float iron=1.-smoothstep(.015,.09+stain*.13,abs(fract((at.z+254.)*.5)-.5));
	vec3 finish=mix(vec3(.66,.70,.69),vec3(.39,.19,.09),iron*wet);
	finish=mix(finish,vec3(.13,.22,.086),growth*.86);
	ALBEDO=base*finish*(1.-.37*wet)+salt*.059;
	AO=arm.r;
	ROUGHNESS=clamp(arm.g*(1.-.55*wet),.22,.94);
	NORMAL_MAP=texture(pores,uv).rgb;
}
