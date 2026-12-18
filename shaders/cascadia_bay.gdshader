shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// Uses the same sampled seafloor as the visible shore and collision.
uniform sampler2D shelf : filter_linear, repeat_disable;
varying vec3 world_at;

void vertex() {
	world_at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float hash(vec2 p) {
	vec3 p3=fract(p.xyx*.1031);
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float swell(vec2 p) {
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	vec2 k=floor(p);
	return mix(mix(hash(k),hash(k+vec2(1,0)),f.x),mix(hash(k+vec2(0,1)),hash(k+vec2(1)),f.x),f.y);
}
void fragment() {
	vec2 p=world_at.xz;
	vec2 uv=((p+vec2(1440.,4320.))/7.5+.5)/vec2(textureSize(shelf,0));
	float shoal=texture(shelf,uv).r;
	float distance_to_eye=length(VERTEX);
	vec2 current=vec2(.27,-.12)*TIME;
	float wind=swell((p+current)*.092);
	float wave=swell(p*.54+current);
	float chop=swell(p*1.3-current*1.45);
	float energy=wind*.055+wave*.14+chop*.025;
	vec2 dd=vec2(dFdx(energy),dFdy(energy));
	vec2 d=vec2(length(dFdx(p)),length(dFdy(p)));
	vec2 ripple=clamp(dd/max(d,vec2(.001)),vec2(-.18),vec2(.18));
	vec3 axis=normalize(mat3(VIEW_MATRIX)*vec3(0,1,0));
	NORMAL=normalize(axis+vec3(-ripple.x,ripple.y,0.)*(1.-smoothstep(120.,360.,distance_to_eye)));
	float lip=smoothstep(.355,.57,shoal+wave*.12);
	float froth=lip*smoothstep(.46,.74,wave*.62+chop*.38);
	vec3 water=mix(vec3(.012,.046,.068),vec3(.033,.154,.145),smoothstep(.055,.61,shoal));
	ALBEDO=mix(water*(.77+wind*.35),vec3(.52,.67,.66),froth*.82);
	ROUGHNESS=.19+.068*wind+froth*.51;
	SPECULAR=.5;
}
