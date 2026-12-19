shader_type spatial;
render_mode diffuse_burley, cull_disabled;
global uniform float cinder_surface_film;
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D arm : filter_linear_mipmap,repeat_enable;
uniform sampler2D bedding : hint_normal,filter_linear_mipmap,repeat_enable;
uniform bool bluff=false;
varying vec3 pos;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 a=texture(pigment,UV).rgb;
	vec3 r=texture(arm,UV).rgb;
	vec3 n=texture(relief,UV).rgb;
	float wet=cinder_surface_film*.54;
	if(bluff){
		float course=pos.y+.13*pos.x+.038*pos.z;
		vec3 grain=texture(pigment,vec2(pos.x*.092+pos.z*.17,-pos.y*.123)).rgb;
		a=mix(a,grain,.43);
		a=mix(a,vec3(dot(a,vec3(.3,.59,.11))),.48);
		float strata=smoothstep(.09,.32,a.r+.11*cos(3.7*course));
		float algae=1.-smoothstep(-1.21,-.42,pos.y-.3*a.g);
		wet=max(wet,algae);
		a*=mix(vec3(.54,.52,.46),vec3(.75,.77,.72),strata);
		a=mix(a,a*vec3(.31,.53,.29),algae);
		n.rg+=(texture(bedding,UV*1.32).rg-.5)*.47;
	} else {
		a*=vec3(.67,.49,.39);
	}
	ALBEDO=a*(1.-.47*wet);
	ROUGHNESS=mix(r.g,.41,wet);
	AO=r.r;
	NORMAL_MAP=n;
	if(!FRONT_FACING) NORMAL=-NORMAL;
}
