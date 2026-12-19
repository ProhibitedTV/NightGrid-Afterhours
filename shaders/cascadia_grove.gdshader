shader_type spatial;
render_mode diffuse_burley, cull_disabled;
global uniform float cinder_surface_film;
uniform sampler2D spray : filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool reed=false;
uniform float range_m=350.;
varying float tone;
varying float fade;
varying float height;
void vertex(){
	vec3 anchor=MODEL_MATRIX[3].xyz;
	float d=length(anchor-CAMERA_POSITION_WORLD);
	float phase=dot(anchor.xz,vec2(.34,.17));
	height=clamp(VERTEX.y/(reed?1.65:27.),0.,1.);
	tone=.5+.5*sin(phase*7.42);
	fade=1.-smoothstep(range_m*.76,range_m,d);
	float gust=sin(TIME*1.82+phase)+.34*sin(TIME*3.93+anchor.z*.18);
	VERTEX.x+=gust*height*height*(reed?.103:.14)*(.55+cinder_surface_film);
}
void fragment(){
	vec3 a=mix(vec3(.029,.064,.041),vec3(.092,.161,.076),tone);
	if(reed) a=mix(vec3(.103,.127,.034),vec3(.32,.246,.084),tone);
	float coverage=reed ? 1. : texture(spray,UV).r;
	float light=reed ? .96 : mix(.55,1.24,UV.y)*mix(.75,1.08,coverage);
	ALBEDO=a*light*mix(.54,1.12,height)*(1.-.29*cinder_surface_film);
	ROUGHNESS=.85-.24*cinder_surface_film;
	SPECULAR=.18;
	BACKLIGHT=a*.29;
	if(!FRONT_FACING) NORMAL=-NORMAL;
	ALPHA=coverage*fade;
	ALPHA_SCISSOR_THRESHOLD=.255;
}
